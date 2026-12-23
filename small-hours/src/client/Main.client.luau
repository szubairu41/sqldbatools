local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local State = ReplicatedStorage:WaitForChild("State")
local Action = ReplicatedStorage:WaitForChild("Action")
local Fx = ReplicatedStorage:WaitForChild("Fx")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local GiantView = require(script.Parent:WaitForChild("GiantView"))
local Hud = require(script.Parent:WaitForChild("Hud"))

---------------------------------------------------------------- sounds
local sounds = {}
for name, def in Config.Sounds do
	local s = Instance.new("Sound")
	s.Name, s.SoundId, s.PlaybackSpeed, s.Volume = name, def.Id, def.Speed, def.Volume
	s.Parent = SoundService
	sounds[name] = s
end
sounds.Wind.Looped = true
sounds.Wind:Play()

---------------------------------------------------------------- input (keyboard, gamepad and touch buttons)
local function status()
	return player:GetAttribute("Status")
end

local lightOn = false
ContextActionService:BindAction("Sprint", function(_, inputState)
	Action:FireServer("Sprint", inputState == Enum.UserInputState.Begin)
	return Enum.ContextActionResult.Pass
end, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)

ContextActionService:BindAction("Light", function(_, inputState)
	if inputState == Enum.UserInputState.Begin and (status() == "Free" or status() == "Jar") then
		lightOn = not lightOn
		Action:FireServer("Light", lightOn)
	end
	return Enum.ContextActionResult.Pass
end, true, Enum.KeyCode.F, Enum.KeyCode.ButtonY)

local watching = nil
local function nextToWatch()
	local list = {}
	for _, p in Players:GetPlayers() do
		local s = p:GetAttribute("Status")
		if p ~= player and (s == "Free" or s == "Hidden" or s == "Jar") then table.insert(list, p) end
	end
	local at = watching and table.find(list, watching) or 0
	watching = list[at + 1] -- past the end: back to yourself
end

-- Only offer "Climb out" and "Watch" when they mean something.
local function onStatus()
	ContextActionService:UnbindAction("Out")
	ContextActionService:UnbindAction("Watch")
	local s = status()
	watching = nil
	if s == "Hidden" then
		lightOn = false
		player.CameraMode = Enum.CameraMode.LockFirstPerson
		ContextActionService:BindAction("Out", function(_, inputState)
			if inputState == Enum.UserInputState.Begin then Action:FireServer("Unhide") end
			return Enum.ContextActionResult.Sink
		end, true, Enum.KeyCode.Q, Enum.KeyCode.ButtonB)
		ContextActionService:SetTitle("Out", "Climb out")
	elseif player.CameraMode ~= Enum.CameraMode.Classic then
		player.CameraMode = Enum.CameraMode.Classic
		-- Roblox stays zoomed in after first person; nudge the camera back out.
		player.CameraMinZoomDistance = 10
		task.delay(0.2, function() player.CameraMinZoomDistance = 0.5 end)
	end
	if s == "Lobby" or s == "Out" or s == "Escaped" then
		ContextActionService:BindAction("Watch", function(_, inputState)
			if inputState == Enum.UserInputState.Begin then nextToWatch() end
			return Enum.ContextActionResult.Pass
		end, true, Enum.KeyCode.V, Enum.KeyCode.ButtonX)
		ContextActionService:SetTitle("Watch", "Watch")
	end
end
ContextActionService:SetTitle("Sprint", "Run")
ContextActionService:SetTitle("Light", "Light")
player:GetAttributeChangedSignal("Status"):Connect(onStatus)
onStatus()
player.CharacterAdded:Connect(function() lightOn = false end)

---------------------------------------------------------------- effects from the server
local scareUntil = 0
Fx.OnClientEvent:Connect(function(kind, value)
	if kind == "Message" then
		Hud.message(value)
	elseif kind == "Pickup" then
		sounds.Pickup:Play()
	elseif kind == "Spotted" then
		sounds.Spotted:Play()
		GiantView.shake = 0.8
		Hud.message("HE SEES YOU")
	elseif kind == "Escaped" then
		Hud.flash(Color3.new(1, 1, 1), 1.5)
	elseif kind == "Jumpscare" then
		scareUntil = os.clock() + 2.1
		sounds.Jumpscare:Play()
		Hud.flash(Color3.fromRGB(160, 0, 0), 0.5)
		task.wait(1.7)
		Hud.black(true, 0.35)
		task.wait(1)
		Hud.black(false, 0.8)
	end
end)

---------------------------------------------------------------- every frame, after the default camera
local beat = 0
RunService:BindToRenderStep("SmallHours", Enum.RenderPriority.Camera.Value + 1, function(dt)
	local camera = workspace.CurrentCamera
	local now, s = os.clock(), status()
	local inHouse = s == "Free" or s == "Hidden" or s == "Jar" or s == "Caught"

	-- Spectating
	if watching and (not watching.Parent or not table.find({ "Free", "Hidden", "Jar" }, watching:GetAttribute("Status"))) then
		watching = nil
	end
	local subjectOwner = watching or player
	local hum = subjectOwner.Character and subjectOwner.Character:FindFirstChildOfClass("Humanoid")
	if hum and camera.CameraSubject ~= hum then camera.CameraSubject = hum end

	local distance = GiantView.update(dt, State, camera.CFrame.Position) or 1000

	-- Dread: heartbeat and vignette rise as he approaches
	local awake = State:GetAttribute("Phase") == "Round" and State:GetAttribute("GiantState") ~= "Sleep"
	local dread = (awake and inHouse) and math.clamp(1 - (distance - 40) / 110, 0, 1) or 0
	beat -= dt
	if dread > 0.05 and beat <= 0 then
		beat = 1.1 - dread * 0.7
		sounds.Heartbeat.Volume = Config.Sounds.Heartbeat.Volume * dread
		sounds.Heartbeat:Play()
	end

	if now < scareUntil then
		-- Held up to his face
		camera.CameraType = Enum.CameraType.Scriptable
		local head = GiantView.head()
		local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, 0) * 0.8
		local close = 13 + (scareUntil - now) * 5
		local eye = head * (Vector3.new(0, 5, -close) + jitter)
		camera.CFrame = CFrame.lookAt(eye, head * Vector3.new(0, 5, 0))
	else
		if camera.CameraType == Enum.CameraType.Scriptable then camera.CameraType = Enum.CameraType.Custom end
		local k = GiantView.shake
		if k > 0 and inHouse then
			camera.CFrame *= CFrame.new((math.random() - 0.5) * k, (math.random() - 0.5) * k * 1.6, 0)
				* CFrame.Angles(0, 0, (math.random() - 0.5) * k * 0.04)
		end
	end
	Hud.update(State, player, dread, s == "Hidden", watching and watching.DisplayName)
end)
