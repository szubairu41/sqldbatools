-- The Landlord's mind. No Instances: the server feeds it targets each step and gets events back.
-- target = { id, x, y, z, hidden (spot index or nil), noise (studs), flashlight (bool) }
local Brain = {}
Brain.__index = Brain

-- env.los(x0,y0,z0, x1,y1,z1) -> boolean, env.random() -> 0..1
function Brain.new(nav, layout, cfg, env)
	return setmetatable({
		nav = nav, layout = layout, cfg = cfg, env = env,
		x = layout.giantStart.x, z = layout.giantStart.z, yaw = 0,
		state = "Sleep", time = 0, placed = 0,
		wait = 0, repath = 0, grab = 0,
		notice = {}, wasHidden = {},
	}, Brain)
end

local function dist(ax, az, bx, bz)
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

function Brain:go(x, z)
	self.path = self.nav:path(self.x, self.z, x, z)
	self.step_i = 1
end

function Brain:wake()
	self.state, self.path, self.wait = "Patrol", nil, 0
end

function Brain:sees(t)
	if t.hidden or t.safe then return false end
	local c = self.cfg
	local d = dist(self.x, self.z, t.x, t.z)
	if d > c.SightRange * (t.flashlight and c.FlashlightSight or 1) then return false end
	-- Within arm's length he notices you whichever way he is facing.
	if d > c.Reach then
		local dot = (math.sin(self.yaw) * (t.x - self.x) + math.cos(self.yaw) * (t.z - self.z)) / d
		if dot < math.cos(math.rad(c.SightHalfAngle)) then return false end
	end
	return self.env.los(self.x, c.EyeHeight, self.z, t.x, t.y, t.z)
end

-- Walk the current path. Returns true on arrival.
function Brain:walk(dt, speed)
	local wp = self.path and self.path[self.step_i]
	if not wp then return true end
	local dx, dz = wp.x - self.x, wp.z - self.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d > 0.5 then self:face(dt, wp.x, wp.z) end
	local move = speed * dt
	if d <= move then
		self.x, self.z = wp.x, wp.z
		self.step_i += 1
		return self.path[self.step_i] == nil
	end
	self.x += dx / d * move
	self.z += dz / d * move
	return false
end

function Brain:face(dt, x, z)
	local want = math.atan2(x - self.x, z - self.z)
	local diff = (want - self.yaw + math.pi) % (2 * math.pi) - math.pi
	local m = self.cfg.TurnRate * dt
	self.yaw += math.clamp(diff, -m, m)
end

function Brain:search()
	self.state, self.searchEnd = "Search", self.time + self.cfg.SearchTime
	self.path, self.wait, self.target, self.knows = nil, 1, nil, nil
end

function Brain:pickPatrol(targets)
	local r = self.env.random
	if #targets > 0 and r() < self.cfg.HuntBias then
		local t = targets[math.floor(r() * #targets) + 1]
		self:go(t.x + (r() - 0.5) * 100, t.z + (r() - 0.5) * 100)
	else
		local p = self.layout.patrol[math.floor(r() * #self.layout.patrol) + 1]
		self:go(p.x, p.z)
	end
end

-- Returns a list of events: { kind = "spotted" | "caught", id = ... }
function Brain:step(dt, targets)
	local c, events = self.cfg, {}
	self.time += dt
	if self.state == "Sleep" then return events end
	if self.state == "Grab" then
		if self.time >= self.grabEnd then
			self.state, self.path = "Patrol", nil
			-- Walk off to a far corner so teammates get a breather.
			local far, best = nil, -1
			for _, p in self.layout.patrol do
				local d = dist(self.x, self.z, p.x, p.z)
				if d > best then far, best = p, d end
			end
			self:go(far.x, far.z)
		end
		return events
	end

	local boost = 1 + c.SpeedPerBattery * self.placed
	local byId, seen = {}, {}
	for _, t in targets do
		byId[t.id] = t
		local visible = self:sees(t)
		seen[t.id] = visible
		local d = dist(self.x, self.z, t.x, t.z)
		if visible then
			local closeness = 1 + 2 * math.clamp(1 - d / c.SightRange, 0, 1)
			self.notice[t.id] = math.min(1, (self.notice[t.id] or 0) + dt * closeness / c.NoticeTime)
		else
			self.notice[t.id] = math.max(0, (self.notice[t.id] or 0) - dt * 0.5)
		end
		-- Did he just watch his target climb into a hiding spot?
		if t.hidden and not self.wasHidden[t.id] and self.state == "Chase" and self.target == t.id and self.time - self.seenAt < 1 then
			self.knows = t.id
		end
		if self.knows == t.id and not t.hidden then self.knows = nil end
		self.wasHidden[t.id] = t.hidden ~= nil

		if self.state ~= "Chase" and self.notice[t.id] >= 1 then
			self.state, self.target, self.seenAt, self.repath, self.knows = "Chase", t.id, self.time, 0, nil
			self.lastX, self.lastZ = t.x, t.z
			table.insert(events, { kind = "spotted", id = t.id })
		elseif self.state ~= "Chase" and (t.noise or 0) > d and (self.state ~= "Investigate" or self.time > self.repath) then
			self.state, self.wait, self.repath = "Investigate", 0, self.time + 1
			self:go(t.x + (self.env.random() - 0.5) * 24, t.z + (self.env.random() - 0.5) * 24)
		end
	end

	if self.state == "Chase" then
		local t = byId[self.target]
		if not t then
			self:search()
			return events
		end
		local visible, knows = seen[t.id], self.knows == t.id
		if visible or knows then
			self.seenAt, self.lastX, self.lastZ = self.time, t.x, t.z
		end
		-- He may switch to somebody much closer.
		for _, o in targets do
			if o.id ~= t.id and seen[o.id] and self.notice[o.id] >= 1 and dist(self.x, self.z, o.x, o.z) < 0.5 * dist(self.x, self.z, t.x, t.z) then
				self.target, self.knows = o.id, nil
				self.seenAt, self.lastX, self.lastZ, self.repath = self.time, o.x, o.z, 0
				table.insert(events, { kind = "spotted", id = o.id })
				return events
			end
		end
		if self.time >= self.repath then
			self:go(self.lastX, self.lastZ)
			self.repath = self.time + 0.4
		end
		local d = dist(self.x, self.z, t.x, t.z)
		if (visible and d <= c.Reach) or (knows and d <= c.HideReach) then
			self:face(dt, t.x, t.z)
			self.grab += dt
			if self.grab >= c.GrabTime then
				self.grab, self.target, self.knows, self.notice = 0, nil, nil, {}
				self.state, self.grabEnd = "Grab", self.time + 3
				table.insert(events, { kind = "caught", id = t.id })
				return events
			end
		else
			self.grab = 0
		end
		local arrived = self:walk(dt, c.ChaseSpeed * boost)
		local unseen = self.time - self.seenAt
		-- Somebody is in plain view but out of arm's reach: give up eventually.
		self.stuck = if arrived and self.grab == 0 then (self.stuck or 0) + dt else 0
		if self.stuck > 8 then
			self.stuck, self.notice = 0, {}
			self:search()
			return events
		end
		if unseen > c.LoseTime or (arrived and unseen > 1.5) then self:search() end
	elseif self.state == "Search" then
		if self.time > self.searchEnd then
			self:wake()
		elseif self.wait > 0 then
			self.wait -= dt
			self.yaw += math.sin(self.time * 2) * dt * 1.2
			if self.wait <= 0 then
				local r = self.env.random
				-- Lifts the lid on whatever is closest, sometimes.
				for _, t in targets do
					if t.hidden and dist(self.x, self.z, t.x, t.z) < c.HideReach and r() < c.CheckSpotChance then
						self.notice = {}
						self.state, self.grabEnd = "Grab", self.time + 3
						table.insert(events, { kind = "caught", id = t.id })
						return events
					end
				end
				self:go(self.x + (r() - 0.5) * 110, self.z + (r() - 0.5) * 110)
			end
		elseif self:walk(dt, c.InvestigateSpeed) then
			self.wait = 1.6
		end
	elseif self.state == "Investigate" then
		if self:walk(dt, c.InvestigateSpeed * boost) then self:search() end
	else -- Patrol
		if self.wait > 0 then
			self.wait -= dt
			self.yaw += math.sin(self.time * 1.3) * dt * 0.9
			if self.wait <= 0 then self:pickPatrol(targets) end
		elseif self:walk(dt, c.PatrolSpeed * boost) then
			self.wait = 1.5 + self.env.random() * 2.5
		end
	end
	return events
end

return Brain
