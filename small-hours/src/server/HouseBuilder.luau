-- Turns the plain-data layout into parts.
local CollectionService = game:GetService("CollectionService")

local HouseBuilder = {}

local function rgb(c)
	return Color3.fromRGB(c[1], c[2], c[3])
end

function HouseBuilder.build(layout)
	local model = Instance.new("Model")
	model.Name = "House"
	local byId, hideParts = {}, {}

	for _, p in layout.parts do
		local part
		local cf = CFrame.new(p.x, p.y, p.z) * CFrame.Angles(0, math.rad(p.ry or 0), 0)
		local size = Vector3.new(p.sx, p.sy, p.sz)
		if p.truss then
			part = Instance.new("TrussPart")
		else
			part = Instance.new("Part")
			if p.shape == "Cylinder" then
				part.Shape = Enum.PartType.Cylinder -- Roblox cylinders lie along X
				size = Vector3.new(p.sy, p.sx, p.sz)
				cf *= CFrame.Angles(0, 0, math.rad(90))
			elseif p.shape == "Ball" then
				part.Shape = Enum.PartType.Ball
				local d = math.min(p.sx, p.sy, p.sz)
				size = Vector3.new(d, d, d)
			end
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
		end
		part.Name = p.name
		part.Anchored = true
		part.Size = size
		part.CFrame = cf
		part.Color = rgb(p.color)
		part.Material = (Enum.Material :: any)[p.material]
		part.Transparency = p.transparency or 0
		part.CanCollide = not p.noCollide
		-- Glass and invisible walls should not block his view.
		part.CanQuery = not p.noCollide and (p.transparency or 0) < 0.6
		part.CastShadow = p.material ~= "Neon" and p.material ~= "Glass"
		if p.light then
			local light = Instance.new("PointLight")
			light.Range = p.light.range
			light.Brightness = p.light.brightness
			light.Color = rgb(p.light.color)
			light.Shadows = true
			light:SetAttribute("Base", p.light.brightness)
			light.Parent = part
			CollectionService:AddTag(light, "HouseLight")
		end
		part.Parent = model
		if p.id then byId[p.id] = part end
		if p.hide then hideParts[p.hide] = part end
	end
	model.Parent = workspace
	return model, byId, hideParts
end

-- Waiting room above the ceiling: "inside the attic".
function HouseBuilder.lobby(centre)
	local model = Instance.new("Model")
	model.Name = "Lobby"
	local function part(name, offset, size, color, material)
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.Size = name, true, size
		p.Position = centre + offset
		p.Color, p.Material = color, material
		p.Parent = model
		return p
	end
	local wood = Color3.fromRGB(70, 52, 40)
	part("Floor", Vector3.new(0, -1, 0), Vector3.new(64, 2, 64), wood, Enum.Material.WoodPlanks)
	part("Roof", Vector3.new(0, 25, 0), Vector3.new(64, 2, 64), wood, Enum.Material.WoodPlanks)
	for _, s in { 1, -1 } do
		part("Wall", Vector3.new(32 * s, 12, 0), Vector3.new(2, 24, 64), wood, Enum.Material.WoodPlanks)
		part("Wall", Vector3.new(0, 12, 32 * s), Vector3.new(64, 24, 2), wood, Enum.Material.WoodPlanks)
	end
	local lamp = part("Bulb", Vector3.new(0, 20, 0), Vector3.new(3, 3, 3), Color3.fromRGB(255, 200, 120), Enum.Material.Neon)
	lamp.Shape = Enum.PartType.Ball
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color = 60, 1.5, lamp.Color
	light.Parent = lamp

	local board = part("Board", Vector3.new(0, 11, -30.8), Vector3.new(44, 16, 0.4), Color3.fromRGB(20, 20, 22), Enum.Material.SmoothPlastic)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.CanvasSize = Vector2.new(1100, 400)
	gui.Parent = board
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextColor3 = Color3.fromRGB(235, 225, 200)
	text.Font = Enum.Font.SpecialElite
	text.TextScaled = true
	text.Text = "SMALL HOURS\nYou are two inches tall. He is not.\nFind batteries. Power the cat door in the kitchen. Get out.\nHe hears running. He sees flashlights. He checks boxes."
	text.Parent = gui

	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Anchored, spawnPad.Neutral = true, true
	spawnPad.Size = Vector3.new(24, 1, 24)
	spawnPad.Position = centre + Vector3.new(0, 0.1, 8)
	spawnPad.Transparency = 1
	spawnPad.CanCollide = false
	spawnPad.Duration = 0
	spawnPad.Parent = model
	model.Parent = workspace
end

return HouseBuilder
