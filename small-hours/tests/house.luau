-- Can a tiny player reach every battery, hiding place and the exit? Can he walk everywhere?
local util = require("./util")
local Layout = util.load("src/shared/Layout.luau")()
local Nav = util.load("src/shared/Nav.luau")()
local Config = util.load("src/shared/Config.luau")()
local layout = Layout.build()
local failed = 0
local function check(ok, msg) if not ok then failed += 1 print("FAIL " .. msg) end end

-- Column grid: for each 2-stud cell, every surface with standing room above it.
local C, N, O = 2, 280, -252
local STEP, HEAD, R = 6.5, 5.2, 0.9 -- jump height 7.2 minus a margin; body half-width
local solids = table.create(N * N)
for i = 1, N * N do solids[i] = {} end
local trusses = {}
local function cell(v) return math.clamp((v - O) // C, 0, N - 1) end
for _, p in layout.parts do
	if not p.noCollide and p.name ~= "CatDoor" then
		local x0, x1, y0, y1, z0, z1 = Layout.aabb(p)
		if p.truss then table.insert(trusses, { p.x, p.z, y0, y1 }) end
		for ix = cell(x0 - R), cell(x1 + R) do
			for iz = cell(z0 - R), cell(z1 + R) do
				local cx, cz = O + (ix + 0.5) * C, O + (iz + 0.5) * C
				if cx > x0 - R and cx < x1 + R and cz > z0 - R and cz < z1 + R then
					table.insert(solids[iz * N + ix + 1], { y0, y1, cx > x0 and cx < x1 and cz > z0 and cz < z1 })
				end
			end
		end
	end
end
local surfaces = table.create(N * N)
for i, list in solids do
	local s = {}
	for _, a in list do
		if a[3] then
			local ok = true
			for _, b in list do
				if b[1] < a[2] + HEAD and b[2] > a[2] + 0.7 then ok = false break end
			end
			if ok then table.insert(s, a[2]) end
		end
	end
	surfaces[i] = s
end
local seen, queue = {}, {}
local function visit(ix, iz, y)
	local k = (iz * N + ix) * 256 + math.floor(y * 2 + 10)
	if not seen[k] then seen[k] = true table.insert(queue, { ix, iz, y }) end
end
local s0 = layout.spawns[1]
visit(cell(s0.x), cell(s0.z), 0)
-- Two-cell moves are little hops: the air in between must be open.
local function clear(ix, iz, dx, dz, y)
	if math.abs(dx) < 2 and math.abs(dz) < 2 then return true end
	for _, m in { { math.floor(dx / 2), math.floor(dz / 2) }, { math.ceil(dx / 2), math.ceil(dz / 2) } } do
		for _, b in solids[(iz + m[2]) * N + ix + m[1] + 1] do
			if b[1] < y + HEAD and b[2] > y + 0.7 then return false end
		end
	end
	return true
end
local at = 1
while queue[at] do
	local ix, iz, y = queue[at][1], queue[at][2], queue[at][3]
	at += 1
	for dx = -2, 2 do for dz = -2, 2 do
		local nx, nz = ix + dx, iz + dz
		if nx >= 0 and nz >= 0 and nx < N and nz < N then
			for _, sy in surfaces[nz * N + nx + 1] do
				if sy - y <= STEP and clear(ix, iz, dx, dz, math.max(y, sy)) then visit(nx, nz, sy) end
			end
		end
	end end
	local wx, wz = O + (ix + 0.5) * C, O + (iz + 0.5) * C
	for _, t in trusses do
		if math.abs(wx - t[1]) <= 4 and math.abs(wz - t[2]) <= 4 and y >= t[3] - STEP and y <= t[4] then
			for ax = cell(t[1] - 5), cell(t[1] + 5) do for az = cell(t[2] - 5), cell(t[2] + 5) do
				for _, sy in surfaces[az * N + ax + 1] do if sy <= t[4] + 3 then visit(ax, az, sy) end end
			end end
		end
	end
end
local function reachable(x, y, z, r)
	for ix = cell(x - r), cell(x + r) do for iz = cell(z - r), cell(z + r) do
		for _, sy in surfaces[iz * N + ix + 1] do
			if math.abs(sy - y) < 4 and seen[(iz * N + ix) * 256 + math.floor(sy * 2 + 10)] then return true end
		end
	end end
	return false
end
for i, b in layout.batteries do check(reachable(b.x, b.y - 1.5, b.z, 4), `battery {i} at {b.x},{b.y},{b.z} unreachable`) end
for _, h in layout.hides do
	check(reachable(h.exitX, 0, h.exitZ, 1), `exit of "{h.label}" is blocked`)
	check(reachable(h.x, 0, h.z, 10), `"{h.label}" unreachable`)
end
for i, s in layout.spawns do check(reachable(s.x, 0, s.z, 1), `spawn {i} blocked`) end
check(reachable(layout.jarExit.x, 20, layout.jarExit.z, 3), "jar rescue table unreachable")
check(reachable(105, 0, 234, 3), "battery box unreachable")
check(reachable(layout.exit.x, 0, layout.exit.z, 2), "porch unreachable through the cat door")

local nav = Nav.new(layout, Layout.aabb, Config.Giant.Radius)
for i, p in layout.patrol do
	check(nav:isFree(nav:index(p.x), nav:index(p.z)), `patrol {i} ({p.x},{p.z}) is inside furniture`)
	local path = nav:path(layout.giantStart.x, layout.giantStart.z, p.x, p.z)
	check(path, `patrol {i} has no path`)
end
for _, h in layout.hides do
	local ix, iz = nav:nearest(h.x, h.z)
	local x, z = nav:centre(ix, iz)
	check(math.sqrt((x - h.x) ^ 2 + (z - h.z) ^ 2) < Config.Giant.HideReach - 4, `he cannot reach "{h.label}"`)
	check(nav:path(0, 124, h.x, h.z), `no path to "{h.label}"`)
end
local t = os.clock()
for i = 1, 50 do nav:path(-200, -100, 180, 90 + i) end
print(string.format("%d parts, %d batteries, %d hides, path %.2f ms", #layout.parts, #layout.batteries, #layout.hides, (os.clock() - t) * 20))
assert(failed == 0, failed .. " house checks failed")
print("house ok")
