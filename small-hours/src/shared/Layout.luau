-- The house, described as plain data (no Instances) so it can be tested outside Roblox.
-- Scale: players are ~5 studs tall and the house is built at roughly 12 studs per foot.
-- Floor is y = 0. Bedroom (-x,-z), living room (+x,-z), study (-x,+z), kitchen (+x,+z).
local Layout = {}

local WALL_H = 110
local INNER, OUTER = 4, 244

local WOOD = { 92, 62, 42 }
local DARKWOOD = { 58, 38, 28 }
local WALLPAPER = { 96, 92, 84 }
local CREAM = { 190, 180, 160 }
local METAL = { 130, 134, 140 }
local CARD = { 164, 124, 80 }
local WARM = { 255, 190, 110 }
local MOON = { 130, 160, 255 }

function Layout.build()
	local parts, hides, batteries, spawns = {}, {}, {}, {}

	-- Centre + size. Cylinders stand upright: size is (diameter, height, diameter).
	local function add(name, x, y, z, sx, sy, sz, color, material, o)
		local p = o or {}
		p.name, p.x, p.y, p.z, p.sx, p.sy, p.sz = name, x, y, z, sx, sy, sz
		p.color, p.material = color, material or "SmoothPlastic"
		table.insert(parts, p)
		return p
	end
	-- Same, from min/max corners: easier to reason about for furniture.
	local function box(name, x0, x1, y0, y1, z0, z1, color, material, o)
		return add(name, (x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, x1 - x0, y1 - y0, z1 - z0, color, material, o)
	end
	local function legs(x0, x1, z0, z1, h, t, color)
		for _, x in { x0 + t / 2, x1 - t / 2 } do
			for _, z in { z0 + t / 2, z1 - t / 2 } do
				add("Leg", x, h / 2, z, t, h, t, color, "Wood")
			end
		end
	end
	-- Climbable cable or cord.
	local function climb(x, z, h, y0)
		add("Cable", x, (y0 or 0) + h / 2, z, 2, h, 2, { 30, 30, 34 }, "Metal", { truss = true })
	end
	-- Staircase of books rising along +/-x or +/-z.
	local function books(x, z, dx, dz, count)
		local colors = { { 120, 40, 40 }, { 40, 70, 110 }, { 60, 100, 60 }, { 130, 100, 40 }, { 90, 50, 100 } }
		for i = 1, count do
			local h = i * 5
			add("Books", x + dx * (i - 1) * 7, h / 2, z + dz * (i - 1) * 7, 7 + math.abs(dz) * 5, h, 7 + math.abs(dx) * 5, colors[(i - 1) % 5 + 1], "Fabric")
		end
	end
	-- Hiding place: solid part, the player is tucked inside it.
	local function hide(label, x, z, sx, sy, sz, exitX, exitZ, color, material, o)
		local p = add(label, x, sy / 2, z, sx, sy, sz, color, material, o)
		p.hide = #hides + 1
		table.insert(hides, { label = label, x = x, y = 3, z = z, exitX = exitX, exitZ = exitZ })
	end
	local function battery(x, y, z)
		table.insert(batteries, { x = x, y = y + 1.5, z = z })
	end

	-- Wall along an axis with openings {centre, width, height}.
	local function wall(axis, at, from, to, thick, gaps)
		local function seg(a, b, y0, y1)
			if b - a < 0.01 then return end
			if axis == "x" then
				box("Wall", a, b, y0, y1, at - thick / 2, at + thick / 2, WALLPAPER, "Plaster")
			else
				box("Wall", at - thick / 2, at + thick / 2, y0, y1, a, b, WALLPAPER, "Plaster")
			end
		end
		table.sort(gaps, function(p, q) return p[1] < q[1] end)
		local cursor = from
		for _, g in gaps do
			local a, b = g[1] - g[2] / 2, g[1] + g[2] / 2
			seg(cursor, a, 0, WALL_H)
			seg(a, b, g[3], WALL_H)
			cursor = b
		end
		seg(cursor, to, 0, WALL_H)
	end

	---------------------------------------------------------------- shell
	box("FloorBedroom", -252, 0, -4, 0, -252, 0, { 74, 62, 66 }, "Carpet")
	box("FloorLiving", 0, 252, -4, 0, -252, 0, { 84, 58, 40 }, "WoodPlanks")
	box("FloorStudy", -252, 0, -4, 0, 0, 252, { 66, 48, 36 }, "WoodPlanks")
	box("FloorKitchen", 0, 252, -4, 0, 0, 252, { 120, 120, 114 }, "Marble")
	box("Ceiling", -252, 252, WALL_H, WALL_H + 4, -252, 252, { 70, 68, 66 }, "Plaster")
	wall("x", -248, -252, 252, 8, {})
	wall("x", 248, -252, 252, 8, { { 124, 14, 14 } }) -- the cat door
	wall("z", -248, -244, 244, 8, {})
	wall("z", 248, -244, 244, 8, {})
	-- Doorways for him, mouse holes for you.
	wall("z", 0, -244, 244, 8, { { -124, 44, 86 }, { 124, 44, 86 }, { -212, 8, 8 }, { 212, 8, 8 } })
	wall("x", 0, -244, -4, 8, { { -124, 44, 86 }, { -226, 8, 8 } })
	wall("x", 0, 4, 244, 8, { { 124, 44, 86 }, { 190, 8, 8 } })

	-- Moonlit windows
	for _, w in { { -90, -243.8 }, { 200, -243.8 }, { -170, 243.8 }, { 50, 243.8 } } do
		add("Window", w[1], 70, w[2], 36, 44, 0.4, { 70, 90, 150 }, "Neon", {
			noCollide = true, transparency = 0.35,
			light = { range = 60, brightness = 1.2, color = MOON },
		})
		add("WindowBar", w[1], 70, w[2], 1.6, 44, 1.2, DARKWOOD, "Wood")
		add("WindowBar", w[1], 70, w[2], 36, 1.6, 1.2, DARKWOOD, "Wood")
	end

	---------------------------------------------------------------- bedroom
	add("Rug", -110, 0.2, -110, 90, 0.4, 70, { 90, 34, 40 }, "Fabric")
	box("BedFrame", -216, -146, 12, 20, -242, -146, DARKWOOD, "Wood")
	legs(-216, -146, -242, -146, 12, 6, DARKWOOD)
	box("Mattress", -214, -148, 20, 30, -240, -148, CREAM, "Fabric")
	box("Blanket", -215, -147, 30, 31, -210, -147, { 70, 80, 110 }, "Fabric")
	box("Pillow", -206, -184, 30, 35, -238, -220, { 205, 200, 190 }, "Fabric")
	box("Pillow", -178, -156, 30, 35, -238, -220, { 205, 200, 190 }, "Fabric")
	box("Headboard", -218, -144, 0, 56, -244, -242, DARKWOOD, "Wood")
	box("Nightstand", -146, -112, 0, 26, -242, -214, WOOD, "Wood")
	climb(-126, -212.5, 28)
	add("LampBase", -120, 32, -234, 4, 12, 4, METAL, "Metal", { shape = "Cylinder" })
	add("LampShade", -120, 43, -234, 14, 11, 14, WARM, "Neon", { shape = "Cylinder", transparency = 0.2, light = { range = 60, brightness = 1.6, color = WARM } })
	box("AlarmClock", -138, -128, 26, 32, -240, -236, { 180, 30, 30 }, "Neon")
	-- Wardrobe with one door ajar: you can walk inside.
	box("WardrobeBack", -64, -8, 0, 90, -244, -242, DARKWOOD, "Wood")
	box("WardrobeSide", -64, -62, 0, 90, -242, -212, DARKWOOD, "Wood")
	box("WardrobeSide", -10, -8, 0, 90, -242, -212, DARKWOOD, "Wood")
	box("WardrobeTop", -64, -8, 88, 90, -242, -212, DARKWOOD, "Wood")
	box("WardrobeDoor", -62, -30, 0, 88, -212, -210, WOOD, "Wood")
	box("HangingCoat", -56, -34, 14, 80, -236, -220, { 30, 30, 36 }, "Fabric")
	box("ToyBox", -242, -212, 0, 20, -84, -36, { 60, 90, 130 }, "WoodPlanks")
	add("ToyBlock", -208.5, 3, -60, 6, 6, 6, { 180, 60, 50 }, "Wood")
	add("ToyBlock", -208.5, 6, -53, 7, 12, 7, { 60, 130, 70 }, "Wood")
	add("ToyBlock", -208.5, 9, -45, 7, 18, 7, { 200, 160, 60 }, "Wood")
	add("ToyBall", -178, 9, -28, 18, 18, 18, { 170, 40, 60 }, "Plastic", { shape = "Ball" })
	hide("Shoebox", -60, -60, 16, 8, 10, -60, -70, CARD, "Cardboard")
	hide("Slipper", -132, -164, 9, 7, 20, -132, -150, { 110, 60, 80 }, "Fabric", { ry = 12 })
	hide("Sock", -226, -130, 8, 6, 18, -226, -116, { 150, 150, 160 }, "Fabric", { ry = -10 })
	battery(-168, 31, -180)
	battery(-134, 26, -224)
	battery(-20, 0, -230)
	battery(-226, 20, -60)
	battery(-234, 0, -232)

	---------------------------------------------------------------- living room
	add("Rug", 150, 0.2, -120, 110, 0.4, 90, { 60, 44, 70 }, "Fabric")
	box("SofaBase", 206, 240, 7, 20, -178, -66, { 70, 84, 70 }, "Fabric")
	legs(206, 240, -178, -66, 7, 4, DARKWOOD)
	box("SofaBack", 230, 243, 20, 46, -178, -66, { 64, 78, 64 }, "Fabric")
	box("SofaArm", 206, 240, 20, 30, -178, -168, { 64, 78, 64 }, "Fabric")
	box("SofaArm", 206, 240, 20, 30, -76, -66, { 64, 78, 64 }, "Fabric")
	climb(222, -64.5, 32)
	box("CoffeeTable", 136, 176, 16, 20, -154, -90, WOOD, "Wood")
	legs(136, 176, -154, -90, 16, 4, WOOD)
	books(152, -66, 0, -1, 4)
	-- The jar: eight glass panels and a lid.
	local jx, jz = 158, -132
	for i = 0, 7 do
		local a = math.rad(i * 45)
		add("JarGlass", jx + math.sin(a) * 9, 28, jz + math.cos(a) * 9, 7.8, 16, 0.6, { 170, 210, 220 }, "Glass", { transparency = 0.7, ry = i * 45 })
	end
	add("JarLid", jx, 36.6, jz, 20, 1.2, 20, METAL, "DiamondPlate", { shape = "Cylinder" })
	add("JarLatch", jx, 22, jz + 12, 3, 4, 2, { 220, 180, 70 }, "Neon", { id = "JarLatch" })
	box("TVStand", 80, 170, 6, 24, -242, -218, DARKWOOD, "Wood")
	legs(80, 170, -242, -218, 6, 4, DARKWOOD)
	box("TV", 94, 156, 26, 64, -236, -232, { 14, 14, 16 }, "Metal")
	box("TVFoot", 112, 138, 24, 26, -238, -228, { 14, 14, 16 }, "Metal")
	box("TVScreen", 96, 154, 28, 62, -232, -231.6, { 150, 170, 200 }, "Neon", { id = "TVScreen", noCollide = true, light = { range = 60, brightness = 2, color = { 170, 190, 255 } } })
	climb(172, -230, 26)
	box("ShelfBack", 14, 66, 0, 84, -244, -242, DARKWOOD, "Wood")
	box("ShelfSide", 14, 16, 0, 84, -242, -222, DARKWOOD, "Wood")
	box("ShelfSide", 64, 66, 0, 84, -242, -222, DARKWOOD, "Wood")
	for i, y in { 2, 22, 42, 62, 82 } do
		box("Shelf", 16, 64, y - 2, y, -242, -222, WOOD, "Wood")
		if i < 5 then
			for b = 0, 3 do
				box("ShelfBook", 18 + b * 5, 22 + b * 5, y, y + 12 + (b * 5 + i * 3) % 5, -241, -230, { 60 + (b * 47 + i * 30) % 90, 40 + (b * 31) % 60, 40 + (i * 37) % 70 }, "Fabric")
			end
		end
	end
	climb(52, -220.5, 44)
	box("ClockBody", 216, 238, 0, 76, -240, -218, DARKWOOD, "Wood")
	add("ClockFace", 227, 62, -217.6, 16, 16, 0.6, { 230, 215, 170 }, "Neon")
	add("ClockHand", 227, 65, -217, 0.8, 7, 0.4, { 10, 10, 10 }, "Metal")
	add("PlantPot", 28, 10, -28, 22, 20, 22, { 130, 70, 50 }, "Brick", { shape = "Cylinder" })
	add("PlantLeaves", 28, 42, -28, 34, 44, 34, { 40, 66, 40 }, "Grass", { shape = "Ball", noCollide = true })
	add("FloorLampPole", 232, 38, -40, 2, 76, 2, METAL, "Metal", { shape = "Cylinder" })
	add("FloorLampShade", 232, 74, -40, 20, 14, 20, WARM, "Neon", { shape = "Cylinder", transparency = 0.2, light = { range = 60, brightness = 1.4, color = WARM } })
	hide("Tissue box", 66, -70, 14, 8, 10, 66, -60, { 120, 150, 170 }, "Cardboard")
	hide("Popcorn bag", 190, -196, 10, 9, 12, 190, -186, { 170, 60, 50 }, "Fabric", { ry = 20 })
	hide("Game box", 90, -170, 18, 7, 12, 90, -160, { 60, 110, 80 }, "Cardboard")
	battery(218, 20, -120)
	battery(44, 42, -227)
	battery(100, 24, -224)
	battery(236, 0, -120)

	---------------------------------------------------------------- kitchen
	box("Counter", 210, 244, 7, 36, 14, 196, { 110, 120, 116 }, "Wood")
	box("CounterPlinth", 224, 244, 0, 7, 14, 196, DARKWOOD, "Wood")
	box("CounterTop", 208, 244, 36, 39, 14, 196, { 70, 70, 74 }, "Granite")
	climb(206.5, 60, 41)
	box("Stove", 212, 240, 39, 40, 100, 134, { 20, 20, 22 }, "Metal")
	add("StoveRing", 226, 40.2, 117, 14, 0.6, 14, { 200, 60, 20 }, "Neon", { shape = "Cylinder", light = { range = 36, brightness = 2, color = { 255, 90, 30 } } })
	add("Toaster", 230, 45, 34, 12, 12, 20, METAL, "Metal")
	add("Mug", 218, 43, 80, 7, 8, 7, { 170, 170, 160 }, "Marble", { shape = "Cylinder" })
	box("KnifeBlock", 230, 240, 39, 53, 150, 160, DARKWOOD, "Wood")
	box("Fridge", 206, 244, 0, 88, 202, 242, { 150, 154, 158 }, "Metal")
	box("FridgeHandle", 203.5, 205, 30, 60, 208, 210, METAL, "Metal")
	box("DiningTable", 26, 92, 30, 34, 160, 208, WOOD, "Wood")
	legs(26, 92, 160, 208, 30, 5, WOOD)
	box("ChairSeat", 46, 72, 16, 19, 132, 158, WOOD, "Wood")
	legs(46, 72, 132, 158, 16, 3, WOOD)
	box("ChairBack", 46, 72, 19, 50, 132, 135, WOOD, "Wood")
	climb(59, 159, 36)
	add("Plate", 78, 34.4, 190, 18, 0.8, 18, { 200, 200, 195 }, "Marble", { shape = "Cylinder" })
	add("Bin", 24, 16, 28, 22, 32, 22, METAL, "Metal", { shape = "Cylinder" })
	add("CeilingLamp", 124, 104, 124, 24, 10, 24, { 200, 220, 210 }, "Neon", { shape = "Cylinder", noCollide = true, light = { range = 60, brightness = 1.2, color = { 200, 230, 215 } } })
	add("PetBowl", 176, 2, 226, 16, 4, 16, { 150, 50, 50 }, "Plastic", { shape = "Cylinder" })
	hide("Cereal box", 164, 40, 22, 8, 14, 164, 52, { 200, 140, 40 }, "Cardboard", { ry = 8 })
	hide("Soup can", 60, 70, 10, 8, 14, 60, 82, { 150, 40, 40 }, "Metal")
	hide("Takeaway box", 22, 224, 12, 9, 12, 34, 224, { 210, 200, 180 }, "Cardboard")
	hide("Oven glove", 190, 150, 10, 7, 16, 180, 150, { 60, 80, 120 }, "Fabric", { ry = -14 })
	battery(218, 39, 175)
	battery(70, 34, 172)
	battery(9, 0, 9)
	battery(217, 0, 180)

	-- Cat door, fuse box and the porch beyond.
	box("CatDoorFrame", 115, 117, 0, 16, 242, 244, WOOD, "Wood")
	box("CatDoorFrame", 131, 133, 0, 16, 242, 244, WOOD, "Wood")
	box("CatDoorFrame", 115, 133, 14, 16, 242, 244, WOOD, "Wood")
	box("CatDoor", 117, 131, 0, 14, 246, 248, { 60, 64, 70 }, "Metal", { id = "CatDoor" })
	box("BatteryBox", 100, 110, 0, 7, 238, 244, { 50, 54, 58 }, "Metal", { id = "BatteryBox" })
	add("ExitSign", 124, 20, 243.6, 14, 4, 0.8, { 60, 200, 110 }, "Neon", { light = { range = 30, brightness = 1.5, color = { 60, 220, 120 } } })
	box("Porch", 94, 154, -4, 0, 252, 300, { 60, 70, 60 }, "Grass")
	for _, w in { { 94, 95, 252, 300 }, { 153, 154, 252, 300 }, { 94, 154, 299, 300 } } do
		box("PorchEdge", w[1], w[2], 0, 40, w[3], w[4], CREAM, "SmoothPlastic", { transparency = 1 })
	end

	---------------------------------------------------------------- study
	add("Rug", -120, 0.2, 130, 80, 0.4, 80, { 40, 60, 60 }, "Fabric")
	box("DeskTop", -242, -204, 30, 33, 76, 172, WOOD, "Wood")
	box("DeskDrawers", -240, -208, 6, 30, 140, 170, DARKWOOD, "Wood")
	legs(-242, -204, 76, 172, 30, 4, DARKWOOD)
	climb(-202.5, 100, 35)
	box("Monitor", -238, -236, 38, 62, 104, 146, { 14, 14, 16 }, "Metal")
	box("MonitorStand", -240, -232, 33, 38, 120, 130, { 14, 14, 16 }, "Metal")
	box("MonitorScreen", -236, -235.6, 40, 60, 106, 144, { 70, 110, 90 }, "Neon", { noCollide = true, light = { range = 50, brightness = 1.4, color = { 120, 220, 160 } } })
	box("Keyboard", -224, -214, 33, 34.4, 108, 140, { 40, 40, 44 }, "Plastic")
	add("ChairBase", -178, 8, 124, 6, 16, 6, METAL, "Metal", { shape = "Cylinder" })
	add("ChairSeat", -178, 18, 124, 26, 4, 26, { 30, 30, 34 }, "Fabric", { shape = "Cylinder" })
	box("FilingCabinet", -242, -214, 0, 52, 18, 48, METAL, "Metal")
	box("PianoBody", -112, -36, 0, 50, 226, 243, { 18, 14, 14 }, "Wood")
	box("PianoKeybed", -112, -36, 22, 27, 210, 226, { 24, 18, 18 }, "Wood")
	box("PianoKeys", -108, -40, 27, 28, 212, 224, { 215, 210, 195 }, "Marble")
	box("PianoLeg", -112, -108, 0, 22, 210, 214, { 18, 14, 14 }, "Wood")
	box("PianoLeg", -40, -36, 0, 22, 210, 214, { 18, 14, 14 }, "Wood")
	books(-143, 218, 1, 0, 5)
	-- Dollhouse: finally something your size.
	box("DollFloor", -240, -200, 0, 0.6, 204, 240, { 150, 100, 110 }, "WoodPlanks")
	box("DollBack", -240, -200, 0, 22, 239, 240, { 190, 140, 150 }, "WoodPlanks")
	box("DollSide", -240, -239, 0, 22, 204, 239, { 190, 140, 150 }, "WoodPlanks")
	box("DollSide", -201, -200, 0, 22, 204, 239, { 190, 140, 150 }, "WoodPlanks")
	box("DollFront", -239, -223, 0, 22, 204, 205, { 190, 140, 150 }, "WoodPlanks")
	box("DollFront", -217, -201, 0, 22, 204, 205, { 190, 140, 150 }, "WoodPlanks")
	box("DollLintel", -223, -217, 9, 22, 204, 205, { 190, 140, 150 }, "WoodPlanks")
	box("DollRoof", -242, -198, 22, 24, 202, 242, { 100, 44, 50 }, "WoodPlanks")
	add("DollLight", -220, 19, 222, 3, 3, 3, WARM, "Neon", { shape = "Ball", noCollide = true, light = { range = 26, brightness = 1.2, color = { 255, 120, 120 } } })
	box("MovingBox", -38, -10, 0, 26, 14, 42, CARD, "Cardboard")
	box("MovingBox", -34, -14, 26, 46, 18, 38, CARD, "Cardboard")
	hide("Envelope box", -70, 60, 16, 8, 12, -70, 72, CARD, "Cardboard", { ry = 15 })
	hide("Glasses case", -160, 190, 20, 7, 9, -160, 178, { 50, 40, 60 }, "Fabric")
	hide("Doll bed", -234, 214, 9, 6, 14, -224, 214, { 170, 90, 120 }, "Fabric")
	hide("Paper bag", -20, 170, 10, 9, 12, -32, 170, { 150, 120, 80 }, "Cardboard")
	battery(-222, 33, 90)
	battery(-60, 28, 218)
	battery(-206, 0.6, 232)
	battery(-228, 0, 58)

	-- Everybody wakes up under the bed.
	for i = 0, 11 do
		table.insert(spawns, { x = -200 + (i % 4) * 12, y = 3.5, z = -220 + math.floor(i / 4) * 16 })
	end

	-- Clear floor the Landlord likes to stand on.
	local patrol = {
		{ x = -100, z = -110, room = "Bedroom" }, { x = -180, z = -120, room = "Bedroom" }, { x = -40, z = -180, room = "Bedroom" }, { x = -120, z = -40, room = "Bedroom" },
		{ x = 100, z = -120, room = "Living" }, { x = 190, z = -30, room = "Living" }, { x = 120, z = -196, room = "Living" }, { x = 40, z = -190, room = "Living" },
		{ x = 124, z = 100, room = "Kitchen" }, { x = 180, z = 90, room = "Kitchen" }, { x = 124, z = 215, room = "Kitchen" }, { x = 30, z = 90, room = "Kitchen" },
		{ x = -110, z = 110, room = "Study" }, { x = -180, z = 60, room = "Study" }, { x = -50, z = 180, room = "Study" }, { x = -170, z = 160, room = "Study" },
	}

	return {
		parts = parts, hides = hides, batteries = batteries, spawns = spawns, patrol = patrol,
		giantStart = { x = 124, z = 60 },
		jar = { x = jx, y = 24, z = jz },
		jarExit = { x = 158, y = 24, z = -104 },
		exit = { x = 124, z = 262 },
	}
end

-- World-space bounding box of a part, including rotation about Y.
function Layout.aabb(p)
	local hx, hz = p.sx / 2, p.sz / 2
	if p.ry then
		local c, s = math.abs(math.cos(math.rad(p.ry))), math.abs(math.sin(math.rad(p.ry)))
		hx, hz = hx * c + hz * s, hx * s + hz * c
	end
	return p.x - hx, p.x + hx, p.y - p.sy / 2, p.y + p.sy / 2, p.z - hz, p.z + hz
end

return Layout
