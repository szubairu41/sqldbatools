-- Rounds, objectives, hiding, capture and rescue. The server owns every rule;
-- clients only send "I want to sprint / use my light / stop hiding".
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Layout = require(Shared:WaitForChild("Layout"))
local Nav = require(Shared:WaitForChild("Nav"))
local Brain = require(Shared:WaitForChild("Brain"))
local HouseBuilder = require(script.Parent:WaitForChild("HouseBuilder"))

local LOBBY = Vector3.new(0, 200, 0)
local rng = Random.new()

local layout = Layout.build()
local _, partById, hideParts = HouseBuilder.build(layout)
HouseBuilder.lobby(LOBBY)
local nav = Nav.new(layout, Layout.aabb, Config.Giant.Radius)

-- Replicated state, read by every client
local State = Instance.new("Folder")
State.Name = "State"
State:SetAttribute("Phase", "Waiting")
State:SetAttribute("TimeLeft", 0)
State:SetAttribute("Need", 0)
State:SetAttribute("Placed", 0)
State:SetAttribute("DoorOpen", false)
State:SetAttribute("GiantState", "Sleep")
State:SetAttribute("GiantCF", CFrame.new(layout.giantStart.x, 0, layout.giantStart.z))
State.Parent = ReplicatedStorage

local Action = Instance.new("RemoteEvent")
Action.Name = "Action"
Action.Parent = ReplicatedStorage
local Fx = Instance.new("RemoteEvent")
Fx.Name = "Fx"
Fx.Parent = ReplicatedStorage

local data = {} -- [Player] = per-player round data
local phase = "Waiting"
local placed, need, doorOpen = 0, 0, false
local spotUser = {} -- [spot index] = Player
local prompts = {}
local batteryFolder = Instance.new("Folder")
batteryFolder.Name = "Batteries"
batteryFolder.Parent = workspace

local function setStatus(player, status)
	data[player].status = status
	player:SetAttribute("Status", status)
end

local function rootOf(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if root and hum and hum.Health > 0 then return root, hum, char end
	return nil
end

local function moveTo(player, pos)
	local root, _, char = rootOf(player)
	if root then
		root.Anchored = false
		root.AssemblyLinearVelocity = Vector3.zero
		char:PivotTo(CFrame.new(pos))
	end
end

local function message(text, player)
	if player then Fx:FireClient(player, "Message", text) else Fx:FireAllClients("Message", text) end
end

---------------------------------------------------------------- vision
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include
rayParams.FilterDescendantsInstances = { workspace:WaitForChild("House") }

local brain
local function newBrain()
	brain = Brain.new(nav, layout, Config.Giant, {
		random = function() return rng:NextNumber() end,
		los = function(x0, y0, z0, x1, y1, z1)
			local from, to = Vector3.new(x0, y0, z0), Vector3.new(x1, y1, z1)
			return workspace:Raycast(from, to - from, rayParams) == nil
		end,
	})
end
newBrain()

---------------------------------------------------------------- prompts
local function makePrompt(part, action, object, hold, callback)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText, prompt.ObjectText = action, object
	prompt.HoldDuration = hold
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt.Parent = part
	prompt.Triggered:Connect(function(player)
		local d = data[player]
		if d and phase == "Round" and rootOf(player) then callback(player, d, prompt) end
	end)
	return prompt
end

---------------------------------------------------------------- batteries
local function spawnBattery(pos)
	local cell = Instance.new("Part")
	cell.Name = "Battery"
	cell.Shape = Enum.PartType.Cylinder
	cell.Size = Vector3.new(3, 1.6, 1.6)
	cell.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
	cell.Anchored, cell.CanCollide, cell.CanQuery = true, false, false
	cell.Color, cell.Material = Color3.fromRGB(255, 214, 60), Enum.Material.Neon
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color = 14, 1.5, cell.Color
	light.Parent = cell
	makePrompt(cell, "Take", "Battery", 0.4, function(player, d, prompt)
		if d.status ~= "Free" then return end
		if d.carrying then
			message("You can only carry one battery", player)
			return
		end
		prompt.Enabled = false
		cell:Destroy()
		d.carrying = true
		player:SetAttribute("Carrying", true)
		Fx:FireClient(player, "Pickup")
		message("Take it to the battery box by the cat door", player)
		-- A glowing battery on your back: teammates can see it, and so can he.
		local root, _, char = rootOf(player)
		if not root then return end
		local pack = Instance.new("Part")
		pack.Name = "CarriedBattery"
		pack.Shape = Enum.PartType.Cylinder
		pack.Size = Vector3.new(3, 1.4, 1.4)
		pack.Color, pack.Material = Color3.fromRGB(255, 214, 60), Enum.Material.Neon
		pack.CanCollide, pack.Massless, pack.CanQuery = false, true, false
		pack.CFrame = root.CFrame * CFrame.new(0, 0.4, 1.3) * CFrame.Angles(0, 0, math.rad(90))
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = root, pack
		weld.Parent = pack
		pack.Parent = char
	end)
	cell.Parent = batteryFolder
end

local function stopCarrying(player, d, dropAt)
	if not d.carrying then return end
	d.carrying = false
	player:SetAttribute("Carrying", false)
	local pack = player.Character and player.Character:FindFirstChild("CarriedBattery")
	if pack then pack:Destroy() end
	if dropAt then
		-- Never lose a battery outside the house.
		if dropAt.Y < -2 or dropAt.Y > 105 or math.abs(dropAt.X) > 243 or math.abs(dropAt.Z) > 243 then
			dropAt = Vector3.new(124, 2, 220)
		end
		spawnBattery(dropAt)
	end
end

---------------------------------------------------------------- hiding
local function setHiddenLook(char, hidden)
	for _, item in char:GetDescendants() do
		if (item:IsA("BasePart") and item.Name ~= "HumanoidRootPart") or item:IsA("Decal") then
			if hidden then
				if item:GetAttribute("Shown") == nil then item:SetAttribute("Shown", item.Transparency) end
				item.Transparency = 1
			else
				item.Transparency = item:GetAttribute("Shown") or item.Transparency
				item:SetAttribute("Shown", nil)
			end
		end
	end
end

local function unhide(player, d, stay)
	if d.status ~= "Hidden" then return end
	local index = d.spot
	d.spot = nil
	spotUser[index] = nil
	prompts[index].Enabled = true
	setStatus(player, "Free")
	local root, _, char = rootOf(player)
	if root then
		setHiddenLook(char, false)
		root.Anchored = false
		if not stay then
			local h = layout.hides[index]
			char:PivotTo(CFrame.new(h.exitX, 3.5, h.exitZ))
		end
	end
end

local function setLight(player, d, on)
	d.light = on
	local root = rootOf(player)
	if not root then return end
	local lamp = root:FindFirstChild("Flashlight")
	if not lamp then
		lamp = Instance.new("SpotLight")
		lamp.Name = "Flashlight"
		lamp.Face = Enum.NormalId.Front
		lamp.Range, lamp.Angle, lamp.Brightness = 60, 65, 3
		lamp.Color = Color3.fromRGB(255, 240, 210)
		lamp.Shadows = true
		lamp.Parent = root
	end
	lamp.Enabled = on
end

for i, h in layout.hides do
	prompts[i] = makePrompt(hideParts[i], "Hide", h.label, 0.25, function(player, d, prompt)
		if d.status ~= "Free" or spotUser[i] then return end
		local root, _, char = rootOf(player)
		if not root then return end
		spotUser[i] = player
		prompt.Enabled = false
		d.spot, d.hideStart, d.rustled = i, os.clock(), false
		setStatus(player, "Hidden")
		setLight(player, d, false)
		root.Anchored = true
		local look = Vector3.new(h.exitX, h.y, h.exitZ)
		char:PivotTo(CFrame.lookAt(Vector3.new(h.x, h.y, h.z), look))
		setHiddenLook(char, true)
	end)
end

---------------------------------------------------------------- the jar
local function freeFromJar(player, d)
	if d.status ~= "Jar" then return end
	setStatus(player, "Free")
	d.safeUntil = os.clock() + Config.FreedGrace
	local e = layout.jarExit
	moveTo(player, Vector3.new(e.x + rng:NextNumber(-5, 5), e.y, e.z + rng:NextNumber(-3, 3)))
	message("You're out of the jar. Move!", player)
end

makePrompt(partById.JarLatch, "Open the jar", "Free your friends", 3, function(player, d)
	if d.status ~= "Free" then return end
	local count = 0
	for other, od in data do
		if od.status == "Jar" then
			freeFromJar(other, od)
			count += 1
		end
	end
	if count > 0 then
		message(player.DisplayName .. " opened the jar!")
	else
		message("The jar is empty", player)
	end
end)

local function putInJar(player, d)
	setStatus(player, "Jar")
	d.jarSince = os.clock()
	moveTo(player, Vector3.new(layout.jar.x + rng:NextNumber(-3, 3), layout.jar.y, layout.jar.z + rng:NextNumber(-3, 3)))
	message("He put you in the jar. Wait for a friend, or wriggle free.", player)
end

local function loseLife(player, d)
	d.lives -= 1
	player:SetAttribute("Lives", d.lives)
	return d.lives > 0
end

local function toLobby(player, status)
	setStatus(player, status)
	moveTo(player, LOBBY + Vector3.new(rng:NextNumber(-10, 10), 4, rng:NextNumber(-6, 14)))
end

local function catch(player)
	local d = data[player]
	if not d then return end
	local root = rootOf(player)
	unhide(player, d, true)
	stopCarrying(player, d, root and root.Position)
	setStatus(player, "Caught")
	if root then root.Anchored = true end
	Fx:FireClient(player, "Jumpscare")
	local round = d.round
	task.delay(2.4, function()
		if data[player] ~= d or d.round ~= round or d.status ~= "Caught" or phase ~= "Round" then return end
		if loseLife(player, d) then
			putInJar(player, d)
			message(player.DisplayName .. " is in the jar on the coffee table")
		else
			toLobby(player, "Out")
			message(player.DisplayName .. " is gone.")
		end
	end)
end

---------------------------------------------------------------- the way out
local doorClosed = partById.CatDoor.CFrame
local boxLight = Instance.new("PointLight")
boxLight.Range, boxLight.Brightness, boxLight.Color = 24, 1.5, Color3.fromRGB(255, 80, 60)
boxLight.Parent = partById.BatteryBox

local function setDoor(open)
	doorOpen = open
	State:SetAttribute("DoorOpen", open)
	partById.CatDoor.CFrame = open and doorClosed * CFrame.new(0, 14.5, 0) or doorClosed
	partById.CatDoor.CanCollide = not open
	boxLight.Color = open and Color3.fromRGB(80, 255, 120) or Color3.fromRGB(255, 80, 60)
end

makePrompt(partById.BatteryBox, "Insert battery", "Cat door", 1, function(player, d)
	if d.status ~= "Free" or doorOpen then return end
	if not d.carrying then
		message("The cat door needs " .. (need - placed) .. " more", player)
		return
	end
	stopCarrying(player, d)
	placed += 1
	brain.placed = placed
	State:SetAttribute("Placed", placed)
	player.leaderstats.Batteries.Value += 1
	if placed >= need then
		setDoor(true)
		message("THE CAT DOOR IS OPEN. RUN.")
		-- The motor is loud. He comes to look.
		if brain.state ~= "Chase" and brain.state ~= "Grab" then
			brain:go(124, 215)
			brain.state = "Investigate"
		end
	else
		message((need - placed) .. " to go. He's getting faster.")
	end
end)

---------------------------------------------------------------- players
local function onCharacter(player, char)
	local hum = char:WaitForChild("Humanoid", 10)
	local root = char:WaitForChild("HumanoidRootPart", 10)
	if not hum or not root then return end
	hum.WalkSpeed = Config.WalkSpeed
	hum.Died:Connect(function()
		local d = data[player]
		if d and phase == "Round" then
			unhide(player, d, true)
			stopCarrying(player, d, root.Position)
		end
	end)
	task.wait(0.2) -- let Roblox finish placing the character
	local d = data[player]
	-- Resetting mid-round counts as being caught.
	if d and phase == "Round" and (d.status == "Free" or d.status == "Caught" or d.status == "Jar") then
		if loseLife(player, d) then putInJar(player, d) else toLobby(player, "Out") end
	end
end

local function onPlayer(player)
	if data[player] then return end
	data[player] = { status = "Lobby", lives = 0, stamina = 1, round = 0 }
	player:SetAttribute("Status", "Lobby")
	player:SetAttribute("Stamina", 1)
	player:SetAttribute("Carrying", false)
	player:SetAttribute("Lives", 0)
	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"
	for _, name in { "Escapes", "Batteries" } do
		local v = Instance.new("IntValue")
		v.Name = name
		v.Parent = stats
	end
	stats.Parent = player
	player.CharacterAdded:Connect(function(char) onCharacter(player, char) end)
	if player.Character then task.spawn(onCharacter, player, player.Character) end
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do onPlayer(player) end

Players.PlayerRemoving:Connect(function(player)
	local d = data[player]
	if not d then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	unhide(player, d, true)
	if phase == "Round" then
		stopCarrying(player, d, root and root.Position or Vector3.new(124, 2, 220))
	end
	data[player] = nil
end)

Action.OnServerEvent:Connect(function(player, kind, value)
	local d = data[player]
	if not d then return end
	if kind == "Sprint" then
		d.sprint = value == true
	elseif kind == "Light" and (d.status == "Free" or d.status == "Jar") then
		setLight(player, d, value == true)
	elseif kind == "Unhide" then
		unhide(player, d)
	end
end)

---------------------------------------------------------------- simulation, 20 times a second
local STEP = 1 / 20
local function updatePlayer(player, d, now, targets)
	local root, hum = rootOf(player)
	if not root then return end
	local moving = hum.MoveDirection.Magnitude > 0.1
	local sprinting = d.sprint and moving and d.stamina > 0 and not d.tired and d.status ~= "Hidden"
	if sprinting then
		d.stamina = math.max(0, d.stamina - STEP / Config.StaminaSeconds)
		if d.stamina == 0 then d.tired = true end
	else
		d.stamina = math.min(1, d.stamina + STEP / Config.StaminaRegenSeconds)
		if d.stamina > 0.3 then d.tired = false end
	end
	local shown = math.floor(d.stamina * 50) / 50
	if player:GetAttribute("Stamina") ~= shown then player:SetAttribute("Stamina", shown) end
	local speed = (sprinting and Config.SprintSpeed or Config.WalkSpeed) * (d.carrying and Config.CarryMultiplier or 1)
	if hum.WalkSpeed ~= speed then hum.WalkSpeed = speed end

	if d.status == "Free" or d.status == "Hidden" then
		local pos = root.Position
		if d.status == "Free" and doorOpen and pos.Z > 257 and math.abs(pos.X - 124) < 30 then
			player.leaderstats.Escapes.Value += 1
			toLobby(player, "Escaped")
			Fx:FireClient(player, "Escaped")
			message(player.DisplayName .. " escaped!")
			return
		end
		local safe = now < (d.safeUntil or 0)
		local noise = sprinting and Config.SprintNoise or 0
		if d.status == "Hidden" then
			local held = now - d.hideStart
			if held > Config.HideLimit then
				noise = Config.HideNoise
				d.hideStart = now - Config.HideLimit + 8 -- again in 8 seconds
				message("Something rustled... that was you. Move!", player)
			elseif held > Config.HideLimit - 6 and not d.rustled then
				d.rustled = true
				message("You can't keep still much longer", player)
			end
		end
		table.insert(targets, {
			id = player, x = pos.X, y = pos.Y + 1, z = pos.Z,
			hidden = d.spot, noise = safe and 0 or noise, flashlight = d.light, safe = safe,
		})
	elseif d.status == "Jar" then
		local anyoneFree = false
		for _, od in data do
			if od.status == "Free" or od.status == "Hidden" then anyoneFree = true end
		end
		if now - d.jarSince > (anyoneFree and Config.JarTime or Config.JarTimeNobodyFree) then
			freeFromJar(player, d)
		end
	end
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc = math.min(acc + dt, 0.25)
	while acc >= STEP do
		acc -= STEP
		local now, targets = os.clock(), {}
		for player, d in data do updatePlayer(player, d, now, targets) end
		if phase == "Round" then
			for _, e in brain:step(STEP, targets) do
				if e.kind == "caught" then
					catch(e.id)
				elseif e.kind == "spotted" then
					Fx:FireClient(e.id, "Spotted")
				end
			end
			-- His model faces -Z, the brain's yaw 0 is +Z.
			State:SetAttribute("GiantCF", CFrame.new(brain.x, 0, brain.z) * CFrame.Angles(0, brain.yaw + math.pi, 0))
			if State:GetAttribute("GiantState") ~= brain.state then State:SetAttribute("GiantState", brain.state) end
		end
	end
end)

---------------------------------------------------------------- rounds
local function setPhase(p)
	phase = p
	State:SetAttribute("Phase", p)
end

local function countdown(seconds, stop)
	for left = seconds, 1, -1 do
		State:SetAttribute("TimeLeft", left)
		task.wait(1)
		if stop and stop() then return end
	end
	State:SetAttribute("TimeLeft", 0)
end

local function playRound()
	local list = {}
	for player in data do
		if rootOf(player) then table.insert(list, player) end
	end
	if #list == 0 then return end

	placed = 0
	need = math.clamp(Config.BaseBatteries + #list, Config.MinBatteries, Config.MaxBatteries)
	State:SetAttribute("Placed", 0)
	State:SetAttribute("Need", need)
	setDoor(false)
	newBrain()
	State:SetAttribute("GiantState", "Sleep")
	batteryFolder:ClearAllChildren()
	local spots = table.clone(layout.batteries)
	for _ = 1, math.min(#spots, need + Config.ExtraBatteries) do
		local s = table.remove(spots, rng:NextInteger(1, #spots))
		spawnBattery(Vector3.new(s.x, s.y, s.z))
	end
	for i, player in list do
		local d = data[player]
		d.lives, d.round, d.carrying, d.stamina, d.safeUntil = Config.Lives, d.round + 1, false, 1, 0
		player:SetAttribute("Lives", d.lives)
		player:SetAttribute("Carrying", false)
		setStatus(player, "Free")
		local s = layout.spawns[(i - 1) % #layout.spawns + 1]
		moveTo(player, Vector3.new(s.x, s.y, s.z))
	end
	setPhase("Round")
	message("Find " .. need .. " batteries. Don't wake him... too late.")
	local thisBrain = brain
	task.delay(Config.HeadStart, function()
		if brain == thisBrain and phase == "Round" then
			brain:wake()
			message("He's awake.")
		end
	end)

	countdown(Config.RoundTime, function()
		for _, d in data do
			if d.status == "Free" or d.status == "Hidden" or d.status == "Jar" or d.status == "Caught" then return false end
		end
		return true
	end)

	local escaped = 0
	for player, d in data do
		if d.status == "Escaped" then escaped += 1 end
		unhide(player, d)
	end
	setPhase("End")
	State:SetAttribute("GiantState", "Sleep")
	message(escaped > 0 and (escaped .. " of " .. #list .. " made it out.") or "Nobody made it out.")
	countdown(Config.EndScreen)
	for player, d in data do
		stopCarrying(player, d)
		toLobby(player, "Lobby")
	end
	batteryFolder:ClearAllChildren()
end

while true do
	setPhase("Waiting")
	while next(data) == nil do task.wait(1) end
	setPhase("Intermission")
	countdown(Config.Intermission)
	playRound()
end
