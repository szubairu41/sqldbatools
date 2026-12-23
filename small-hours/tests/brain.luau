-- Simulates the Landlord against scripted players.
local util = require("./util")
local Layout = util.load("src/shared/Layout.luau")()
local Nav = util.load("src/shared/Nav.luau")()
local Brain = util.load("src/shared/Brain.luau")()
local cfg = util.load("src/shared/Config.luau")().Giant
local layout = Layout.build()
local nav = Nav.new(layout, Layout.aabb, cfg.Radius)
local los = util.los(layout, Layout.aabb)
local rand = math.random
local function new() local b = Brain.new(nav, layout, cfg, { los = los, random = function() return rand() end }) b:wake() return b end
local function run(b, seconds, targets, each)
	local log = {}
	for i = 1, seconds * 20 do
		if each then each(b, i / 20) end
		for _, e in b:step(0.05, targets) do table.insert(log, e.kind) if e.kind == "caught" then return log, i / 20 end end
		assert(b.x == b.x and math.abs(b.x) < 244 and math.abs(b.z) < 244, "left the house")
		local cx, cz = nav:centre(nav:nearest(b.x, b.z))
		assert((cx - b.x) ^ 2 + (cz - b.z) ^ 2 < 64, `walked into furniture at {b.x},{b.z} ({b.state})`)
	end
	return log, nil
end
local function T(x, z, o) local t = o or {} t.id, t.x, t.y, t.z = t.id or "p", x, t.y or 4, z return t end

-- Patrol visits every room
local b, rooms = new(), {}
run(b, 600, {}, function(g) rooms[(g.x > 0 and "E" or "W") .. (g.z > 0 and "S" or "N")] = true end)
assert(rooms.EN and rooms.ES and rooms.WN and rooms.WS, "patrol misses a room")
-- Standing in the open in front of him: caught, but not instantly
b = new(); b.yaw = 0
local log, t = run(b, 30, { T(124, 160) })
assert(log[1] == "spotted" and log[#log] == "caught" and t > 1.5, "open target: " .. tostring(t))
print("open target caught after", t)
-- Hidden and quiet before he sees you: never chased in patrol
b = new()
log = run(b, 300, { T(-60, 60, { hidden = 1 }) })
assert(not table.find(log, "spotted"), "saw a hidden player")
-- Seen climbing into a box: dragged out
b = new(); b.yaw = math.pi / 2
local tt = T(180, 40)
log, t = run(b, 30, { tt }, function(g) if g.state == "Chase" and not tt.hidden then tt.hidden = 1 tt.x = 164 end end)
assert(log[#log] == "caught" and t < 15, "ignored a player he watched hide")
-- Sprinting nearby draws him
b = new(); b.yaw = math.pi
run(b, 1, { T(60, 60, { y = 4, noise = 75, hidden = 1 }) })
assert(b.state == "Investigate", "deaf: " .. b.state)
-- Freed players get their grace
b = new()
log = run(b, 3, { T(124, 100, { safe = true }) })
assert(#log == 0, "ignored grace")
-- Sprinting outruns a chase, walking does not
local C = util.load("src/shared/Config.luau")()
assert(C.SprintSpeed > cfg.ChaseSpeed and C.WalkSpeed < cfg.PatrolSpeed)
-- Player he can see but not reach does not lock him up forever
b = new(); b.nav = setmetatable({ path = function() return { { x = 124, z = 60 } } end, isFree = nav.isFree, index = nav.index }, nil) :: any
local left = false
run(b, 40, { T(124, 120) }, function(g) if g.state == "Search" then left = true end end)
assert(left, "stares forever at an unreachable player")
-- Long soak with random walkers
for _ = 1, 5 do
	b = new()
	local ts = { T(-100, 60, { id = 1 }), T(180, -30, { id = 2 }), T(60, 40, { id = 3 }) }
	run(b, 240, ts, function() for _, q in ts do q.x = math.clamp(q.x + rand(-1, 1), -240, 240) q.z = math.clamp(q.z + rand(-1, 1), -240, 240) q.noise = rand() < 0.01 and 75 or 0 end end)
end
print("brain ok")
