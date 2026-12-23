-- Grid pathfinding for something 70 studs tall. PathfindingService agents are not meant
-- for that size, and the house never moves, so a baked grid is simpler and cheaper.
local Nav = {}
Nav.__index = Nav

local STEP_OVER = 4 -- he steps over anything lower than this
local HEAD = 72

function Nav.new(layout, aabb, radius, cell)
	local self = setmetatable({ cell = cell or 8, origin = -244 }, Nav)
	self.n = math.floor(488 / self.cell)
	self.free = table.create(self.n * self.n, true)
	for _, p in layout.parts do
		local x0, x1, y0, y1, z0, z1 = aabb(p)
		if not p.noCollide and y1 > STEP_OVER and y0 < HEAD then
			for ix = self:index(x0 - radius), self:index(x1 + radius) do
				for iz = self:index(z0 - radius), self:index(z1 + radius) do
					local cx, cz = self:centre(ix, iz)
					local dx = math.max(x0 - cx, 0, cx - x1)
					local dz = math.max(z0 - cz, 0, cz - z1)
					if dx * dx + dz * dz < radius * radius then
						self.free[iz * self.n + ix + 1] = false
					end
				end
			end
		end
	end
	-- Keep only floor he can walk to, so nearest() never picks a sealed-off pocket.
	local n, start = self.n, layout.giantStart
	local reach, queue = table.create(self.n * self.n, false), { { self:index(start.x), self:index(start.z) } }
	reach[queue[1][2] * n + queue[1][1] + 1] = true
	local at = 1
	while queue[at] do
		local x, z = queue[at][1], queue[at][2]
		at += 1
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local nx, nz = x + d[1], z + d[2]
			if self:isFree(nx, nz) and not reach[nz * n + nx + 1] then
				reach[nz * n + nx + 1] = true
				table.insert(queue, { nx, nz })
			end
		end
	end
	self.free = reach
	return self
end

function Nav:index(v)
	return math.clamp(math.floor((v - self.origin) / self.cell), 0, self.n - 1)
end

function Nav:centre(ix, iz)
	return self.origin + (ix + 0.5) * self.cell, self.origin + (iz + 0.5) * self.cell
end

function Nav:isFree(ix, iz)
	return ix >= 0 and iz >= 0 and ix < self.n and iz < self.n and self.free[iz * self.n + ix + 1]
end

-- Closest walkable cell to a point (he stops at the edge of the bed, not inside it).
function Nav:nearest(x, z)
	local cx, cz = self:index(x), self:index(z)
	local best, bx, bz = math.huge, nil, nil
	for r = 0, self.n do
		if best < math.huge and (r - 1) * self.cell > math.sqrt(best) then break end
		for dx = -r, r do
			local step = math.abs(dx) == r and 1 or math.max(2 * r, 1)
			for dz = -r, r, step do
				if self:isFree(cx + dx, cz + dz) then
					local wx, wz = self:centre(cx + dx, cz + dz)
					local d = (wx - x) ^ 2 + (wz - z) ^ 2
					if d < best then best, bx, bz = d, cx + dx, cz + dz end
				end
			end
		end
	end
	return bx, bz
end

function Nav:lineFree(x0, z0, x1, z1)
	local steps = math.max(1, math.ceil(math.sqrt((x1 - x0) ^ 2 + (z1 - z0) ^ 2) / (self.cell / 6)))
	for i = 0, steps do
		local t = i / steps
		if not self:isFree(self:index(x0 + (x1 - x0) * t), self:index(z0 + (z1 - z0) * t)) then
			return false
		end
	end
	return true
end

local DIRS = { { 1, 0, 1 }, { -1, 0, 1 }, { 0, 1, 1 }, { 0, -1, 1 }, { 1, 1, 1.4142 }, { 1, -1, 1.4142 }, { -1, 1, 1.4142 }, { -1, -1, 1.4142 } }

-- A* with a binary heap, then string-pulling. Returns { {x=,z=}, ... } or nil.
function Nav:path(x0, z0, x1, z1)
	local n = self.n
	local sx, sz = self:nearest(x0, z0)
	local gx, gz = self:nearest(x1, z1)
	if not sx or not gx then return nil end
	local start, goal = sz * n + sx, gz * n + gx
	local g, from, closed = { [start] = 0 }, {}, {}
	local heap, prio = { start }, { 0 }

	local function push(node, p)
		local i = #heap + 1
		while i > 1 do
			local up = i // 2
			if prio[up] <= p then break end
			heap[i], prio[i] = heap[up], prio[up]
			i = up
		end
		heap[i], prio[i] = node, p
	end
	local function pop()
		local top, size = heap[1], #heap
		local node, p = heap[size], prio[size]
		heap[size], prio[size] = nil, nil
		size -= 1
		if size > 0 then
			local i = 1
			while true do
				local c = i * 2
				if c > size then break end
				if c < size and prio[c + 1] < prio[c] then c += 1 end
				if prio[c] >= p then break end
				heap[i], prio[i] = heap[c], prio[c]
				i = c
			end
			heap[i], prio[i] = node, p
		end
		return top
	end

	while #heap > 0 do
		local cur = pop()
		if cur == goal then break end
		if not closed[cur] then
			closed[cur] = true
			local cx, cz = cur % n, cur // n
			for _, d in DIRS do
				local nx, nz = cx + d[1], cz + d[2]
				if self:isFree(nx, nz) and self:isFree(nx, cz) and self:isFree(cx, nz) then
					local node, cost = nz * n + nx, g[cur] + d[3]
					if not closed[node] and cost < (g[node] or math.huge) then
						g[node], from[node] = cost, cur
						push(node, cost + math.sqrt((nx - gx) ^ 2 + (nz - gz) ^ 2))
					end
				end
			end
		end
	end
	if not g[goal] then return nil end

	local cells, node = {}, goal
	while node do
		local x, z = self:centre(node % n, node // n)
		table.insert(cells, 1, { x = x, z = z })
		node = from[node]
	end
	local out, anchor = {}, cells[1]
	if #cells == 1 then return cells end
	for i = 2, #cells - 1 do
		local nxt = cells[i + 1]
		if not self:lineFree(anchor.x, anchor.z, nxt.x, nxt.z) then
			anchor = cells[i]
			table.insert(out, anchor)
		end
	end
	table.insert(out, cells[#cells])
	return out
end

return Nav
