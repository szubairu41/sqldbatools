local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local util = { roblox = roblox }
-- File reads yield in Lune, so sources can be fetched ahead of time.
local sources = {}
function util.prefetch(path) sources[path] = sources[path] or fs.readFile(path) return sources[path] end
function util.load(path, env)
	env = env or {}
	for _, k in { "Vector3", "Vector2", "CFrame", "Color3", "UDim2", "UDim", "Enum", "NumberSequence" } do
		env[k] = env[k] or (roblox :: any)[k]
	end
	return luau.load(util.prefetch(path), { debugName = path, environment = env })
end
-- Segment vs. the same boxes the server raycasts against.
function util.los(layout, aabb)
	local boxes = {}
	for _, p in layout.parts do
		if not p.noCollide and (p.transparency or 0) < 0.6 then table.insert(boxes, { aabb(p) }) end
	end
	return function(x0, y0, z0, x1, y1, z1)
		local dx, dy, dz = x1 - x0, y1 - y0, z1 - z0
		for _, b in boxes do
			local t0, t1 = 0, 1
			for _, a in { { x0, dx, b[1], b[2] }, { y0, dy, b[3], b[4] }, { z0, dz, b[5], b[6] } } do
				if math.abs(a[2]) < 1e-9 then
					if a[1] < a[3] or a[1] > a[4] then t1 = -1 end
				else
					local p, q = (a[3] - a[1]) / a[2], (a[4] - a[1]) / a[2]
					t0, t1 = math.max(t0, math.min(p, q)), math.min(t1, math.max(p, q))
				end
			end
			if t0 <= t1 then return false end
		end
		return true
	end
end
return util
