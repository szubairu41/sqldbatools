-- A small fake Roblox: real class/property definitions from Lune, fake events, physics-free.
local util = require("./util")
local roblox = util.roblox
local process = require("@lune/process")
local M = { now = 1000, players = {} }

-------- scheduler on a virtual clock
local sleeping = {}
local function resume(co, ...)
	local ok, err = coroutine.resume(co, ...)
	if not ok then
		print("SCRIPT ERROR: " .. tostring(err))
		process.exit(1)
	end
end
M.task = {
	wait = function(t) table.insert(sleeping, { M.now + (t or 0.03), coroutine.running() }) return coroutine.yield() end,
	spawn = function(f, ...) local co = type(f) == "thread" and f or coroutine.create(f) resume(co, ...) return co end,
	delay = function(t, f, ...) local args = { ... } table.insert(sleeping, { M.now + t, coroutine.create(function() f(table.unpack(args)) end) }) end,
}
local function signal()
	local s = { list = {} }
	function s:Connect(f) table.insert(s.list, f) return { Disconnect = function() end } end
	function s:Fire(...) for _, f in s.list do M.task.spawn(f, ...) end end
	return s
end
M.signal = signal

-------- instances
local EVENTS = { Triggered = true, OnServerEvent = true, OnClientEvent = true, Died = true, CharacterAdded = true, PlayerAdded = true, PlayerRemoving = true, Heartbeat = true, RenderStepped = true }
-- Runtime-only properties Lune does not know because they are never saved to file.
local LOOSE = { AssemblyLinearVelocity = true, MoveDirection = true, CameraSubject = true, CameraType = true, CurrentCamera = true, LocalPlayer = true, Character = true, DisplayName = true, CameraMode = true, Position = true, Health = true }
local proto = {}
local mt = {}
local function wrap(class, name)
	local o = setmetatable({ _real = roblox.Instance.new(class), _kids = {}, _loose = {}, _ev = {}, _attr = {}, _attrEv = {}, _class = class }, mt)
	if name then o.Name = name end
	return o
end
M.wrap = wrap
function mt.__index(o, k)
	if proto[k] then return proto[k] end
	local ev = rawget(o, "_ev")
	if EVENTS[k] then ev[k] = ev[k] or signal() return ev[k] end
	if k == "Parent" then return rawget(o, "_parent") end
	if k == "ClassName" then return rawget(o, "_class") end
	if k == "Position" and o:IsA("BasePart") then return o.CFrame.Position end
	local loose = rawget(o, "_loose")
	if loose[k] ~= nil then return loose[k] end
	for _, c in rawget(o, "_kids") do if c.Name == k then return c end end
	if LOOSE[k] then return nil end
	local ok, v = pcall(function() return rawget(o, "_real")[k] end)
	if not ok then error(`{o._class}.{k}: {v}`, 2) end
	return v
end
function mt.__newindex(o, k, v)
	if k == "Parent" then
		local old = rawget(o, "_parent")
		if old then table.remove(old._kids, table.find(old._kids, o)) end
		rawset(o, "_parent", v)
		if v then table.insert(v._kids, o) end
	elseif k == "Position" and o:IsA("BasePart") then o.CFrame = roblox.CFrame.new(v)
	elseif LOOSE[k] or type(v) == "table" then rawget(o, "_loose")[k] = v
	else
		local ok, e = pcall(function() rawget(o, "_real")[k] = v end)
		if not ok then error(`{o._class}.{k} = {tostring(v)}: {e}`, 2) end
	end
end
function proto:IsA(c) return self._real:IsA(c) end
function proto:FindFirstChild(n) for _, c in self._kids do if c.Name == n then return c end end return nil end
function proto:WaitForChild(n) return self:FindFirstChild(n) or error(`WaitForChild({n}) on {self.Name} would hang`, 2) end
function proto:FindFirstChildOfClass(n) for _, c in self._kids do if c._class == n then return c end end return nil end
function proto:GetChildren() return table.clone(self._kids) end
function proto:GetDescendants() local out = {} local function go(o) for _, c in o._kids do table.insert(out, c) go(c) end end go(self) return out end
function proto:ClearAllChildren() for _, c in table.clone(self._kids) do c:Destroy() end end
function proto:Destroy() self.Parent = nil end
function proto:GetAttribute(k) return self._attr[k] end
function proto:SetAttribute(k, v) if self._attr[k] ~= v then self._attr[k] = v if self._attrEv[k] then self._attrEv[k]:Fire() end end end
function proto:GetAttributeChangedSignal(k) self._attrEv[k] = self._attrEv[k] or signal() return self._attrEv[k] end
function proto:PivotTo(cf) local r = self:FindFirstChild("HumanoidRootPart") r.CFrame = cf end
function proto:Play() self._loose.Played = (self._loose.Played or 0) + 1 end
M.fx = {}
function proto:FireClient(p, ...) table.insert(M.fx, { p, ... }) if p == M.localPlayer then self.OnClientEvent:Fire(...) end end
function proto:FireAllClients(...) for _, p in M.players do self:FireClient(p, ...) end end
function proto:FireServer(...) self.OnServerEvent:Fire(M.localPlayer, ...) end

-------- services
local services = {}
local function service(name, extra) local s = wrap("Folder", name) for k, v in extra or {} do rawset(s, k, v) end services[name] = s return s end
M.workspace = service("Workspace", {})
M.workspace.CurrentCamera = wrap("Camera")
M.workspace.CurrentCamera.CFrame = roblox.CFrame.new()
service("ReplicatedStorage") service("SoundService")
local tagged = {}
service("CollectionService", { AddTag = function(_, o, t) tagged[t] = tagged[t] or {} table.insert(tagged[t], o) end, GetTagged = function(_, t) return tagged[t] or {} end })
service("Players", { GetPlayers = function() return table.clone(M.players) end })
service("RunService", { BindToRenderStep = function(_, _, _, f) M.render = f end })
service("TweenService", { Create = function(_, o, _, goal) return { Play = function() for k, v in goal do o[k] = v end end } end })
M.actions = {}
service("ContextActionService", {
	BindAction = function(_, n, f) M.actions[n] = f end, UnbindAction = function(_, n) M.actions[n] = nil end,
	SetTitle = function(_, n) assert(M.actions[n], "SetTitle before BindAction: " .. n) end,
})
M.services = services
local game = { GetService = function(_, n) return services[n] or error("no service " .. n) end }

local layout, los
local env = {
	game = game, workspace = M.workspace, task = M.task, Instance = { new = wrap },
	os = setmetatable({ clock = function() return M.now end }, { __index = os }),
	Random = { new = function() return { NextNumber = function(_, a, b) a, b = a or 0, b or 1 return a + math.random() * (b - a) end, NextInteger = function(_, a, b) return math.random(a, b) end } end },
	RaycastParams = { new = function() return {} end },
	TweenInfo = { new = function(t) return { t } end },
}
rawset(M.workspace, "Raycast", function(_, from, dir)
	return if los(from.X, from.Y, from.Z, from.X + dir.X, from.Y + dir.Y, from.Z + dir.Z) then nil else {}
end)
rawset(M.workspace, "CurrentCamera", M.workspace._loose.CurrentCamera)

local cache = {}
local function module(path, parent) local s = wrap("ModuleScript", path:match("([^/]+)%.luau$")) rawset(s, "_path", path) util.prefetch(path) s.Parent = parent return s end
function env.require(s)
	if cache[s] == nil then cache[s] = M.run(s._path, s) end
	return cache[s]
end
function M.run(path, scriptObj)
	local e = table.clone(env)
	e.script = scriptObj
	return util.load(path, e)()
end
function M.boot()
	local shared = wrap("Folder", "Shared") shared.Parent = services.ReplicatedStorage
	for _, n in { "Config", "Layout", "Nav", "Brain", "Rig" } do module(`src/shared/{n}.luau`, shared) end
	local L = env.require(shared.Layout)
	M.config, M.layout = env.require(shared.Config), L.build()
	los = util.los(M.layout, L.aabb)
	local srv, cli = wrap("Folder", "Game"), wrap("Folder", "Client")
	module("src/server/HouseBuilder.luau", srv) module("src/client/GiantView.luau", cli) module("src/client/Hud.luau", cli)
	local main, cmain = wrap("Script", "Main") , wrap("LocalScript", "Main")
	main.Parent, cmain.Parent = srv, cli
	util.prefetch("src/server/Main.server.luau") util.prefetch("src/client/Main.client.luau")
	M.task.spawn(function() M.run("src/server/Main.server.luau", main) end)
	services.Players.LocalPlayer = M.localPlayer
	M.task.spawn(function() M.run("src/client/Main.client.luau", cmain) end)
end
function M.addPlayer(name)
	local p = wrap("Player", name)
	p.DisplayName = name
	p.CameraMinZoomDistance, p.CameraMode = 0.5, roblox.Enum.CameraMode.Classic
	wrap("PlayerGui", "PlayerGui").Parent = p
	table.insert(M.players, p)
	M.spawnCharacter(p)
	return p
end
function M.spawnCharacter(p)
	local c = wrap("Model", p.Name)
	local r = wrap("Part", "HumanoidRootPart") r.Parent = c
	r.CFrame = roblox.CFrame.new(0, 203, 0)
	wrap("Part", "Head").Parent = c
	local h = wrap("Humanoid", "Humanoid") h.Health = 100 h.MoveDirection = roblox.Vector3.zero h.Parent = c
	c.Parent = M.workspace
	p.Character = c
	p.CharacterAdded:Fire(c)
end
function M.advance(seconds, each)
	for _ = 1, math.ceil(seconds * 20) do
		M.now += 0.05
		local due = {}
		for i = #sleeping, 1, -1 do if sleeping[i][1] <= M.now then table.insert(due, 1, table.remove(sleeping, i)) end end
		for _, d in due do resume(d[2]) end
		services.RunService.Heartbeat:Fire(0.05)
		if M.render then M.render(0.05) end
		if each and each() then return true end
	end
	return false
end
return M
