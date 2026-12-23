-- Draws the Landlord, his footsteps, and what his presence does to the lights and camera.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Rig = require(Shared:WaitForChild("Rig"))

local GiantView = {}
GiantView.shake = 0

local model = Instance.new("Model")
model.Name = "Landlord"
local pieces, eyes = {}, {}
for _, p in Rig.Parts do
	local part = Instance.new("Part")
	part.Name = p[1]
	part.Shape = (Enum.PartType :: any)[p[2]]
	part.Size = Vector3.new(p[3][1], p[3][2], p[3][3])
	part.Color = Color3.fromRGB(p[5][1], p[5][2], p[5][3])
	part.Material = p[6] and Enum.Material.Neon or Enum.Material.Fabric
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
	part.Parent = model
	if p[6] then table.insert(eyes, part) end
	table.insert(pieces, { part = part, bone = p[1], offset = CFrame.new(p[4][1], p[4][2], p[4][3]) })
end
local eyeLight = Instance.new("SpotLight")
eyeLight.Face = Enum.NormalId.Front
eyeLight.Range, eyeLight.Angle, eyeLight.Brightness = 60, 50, 1.5
eyeLight.Parent = eyes[1]
model.Parent = workspace

local function sound(def, parent)
	local s = Instance.new("Sound")
	s.SoundId, s.PlaybackSpeed, s.Volume = def.Id, def.Speed, def.Volume
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance, s.RollOffMaxDistance = 40, 320
	s.Parent = parent
	return s
end
local stepSound = sound(Config.Sounds.GiantStep, pieces[1].part)

local shown = nil
local phase, moving, lastStep = 0, 0, 0
local STRIDE = 24

function GiantView.head()
	return GiantView.headCF or CFrame.new(0, 60, 0)
end

function GiantView.update(dt, state, listener)
	local target = state:GetAttribute("GiantCF")
	local mood = state:GetAttribute("GiantState")
	if not target then return end
	if not shown or (shown.Position - target.Position).Magnitude > 60 then shown = target end
	local before = shown.Position
	shown = shown:Lerp(target, 1 - math.exp(-dt * 10))
	local travelled = (shown.Position - before).Magnitude
	local speed = dt > 0 and travelled / dt or 0
	moving += (math.clamp(speed / 12, 0, 1) - moving) * math.min(1, dt * 6)
	phase += travelled / STRIDE * math.pi

	local bones = Rig.pose(shown, mood, phase, moving, os.clock())
	GiantView.headCF = bones.Head
	for _, p in pieces do p.part.CFrame = bones[p.bone] * p.offset end

	local eyeColor = (mood == "Chase" or mood == "Grab") and Color3.fromRGB(255, 40, 30)
		or (mood == "Search" or mood == "Investigate") and Color3.fromRGB(255, 160, 40)
		or Color3.fromRGB(255, 244, 200)
	for _, e in eyes do
		e.Color = eyeColor
		e.Transparency = mood == "Sleep" and 1 or 0
	end
	eyeLight.Color = eyeColor
	eyeLight.Enabled = mood ~= "Sleep"

	local distance = (listener - shown.Position).Magnitude
	-- A foot lands each half cycle.
	local step = math.floor(phase / math.pi + 0.5)
	if step ~= lastStep then
		lastStep = step
		if moving > 0.2 then
			stepSound:Play()
			GiantView.shake = math.max(GiantView.shake, math.clamp(1 - distance / 170, 0, 1) ^ 1.5)
		end
	end
	GiantView.shake = math.max(0, GiantView.shake - dt * 2.5)

	-- Lights misbehave near him.
	for _, light in CollectionService:GetTagged("HouseLight") do
		local base = light:GetAttribute("Base")
		local parent = light.Parent
		if base and parent and parent:IsA("BasePart") then
			local near = (parent.Position - shown.Position) * Vector3.new(1, 0, 1)
			local level = 1
			if parent.Name == "TVScreen" then
				level = 0.6 + math.random() * 0.4
			elseif mood ~= "Sleep" and near.Magnitude < 110 then
				level = math.noise(os.clock() * 9, parent.Position.X) > -0.1 and 0.9 or 0.15
			end
			light.Brightness = base * level
		end
	end
	return distance
end

return GiantView
