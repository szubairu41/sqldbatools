-- Plays whole rounds with the real server and client scripts on the mock engine.
local M = require("./mock")
local V3 = (require("@lune/roblox") :: any).Vector3
local CF = (require("@lune/roblox") :: any).CFrame
local a = M.addPlayer("Ann")
local b = M.addPlayer("Bo")
M.localPlayer = a
M.boot()
local State = M.services.ReplicatedStorage.State
local Action = M.services.ReplicatedStorage.Action
local E = (require("@lune/roblox") :: any).Enum
local function st(p) return p:GetAttribute("Status") end
local function put(p, x, y, z) p.Character.HumanoidRootPart.CFrame = CF.new(x, y, z) end
local function pos(p) return p.Character.HumanoidRootPart.CFrame.Position end
local function untilPhase(name) assert(M.advance(600, function() return State:GetAttribute("Phase") == name end), "never reached " .. name) end
local function press(prompt, p) prompt.Triggered:Fire(p) end
local house = M.workspace.House
local function promptOf(name) return house:FindFirstChild(name):FindFirstChildOfClass("ProximityPrompt") end
local function batteries() return M.workspace.Batteries:GetChildren() end

-- ROUND 1: hide, light, capture, jar rescue, win
untilPhase("Round")
assert(st(a) == "Free" and a:GetAttribute("Lives") == 3 and pos(a).Y < 5)
local need = State:GetAttribute("Need")
assert(need == 4 and #batteries() == need + 2)
M.actions.Light(nil, E.UserInputState.Begin)
assert(a.Character.HumanoidRootPart.Flashlight.Enabled)
press(promptOf("Shoebox"), a)
assert(st(a) == "Hidden" and a.Character.Head.Transparency == 1 and a.Character.HumanoidRootPart.Anchored)
assert(not a.Character.HumanoidRootPart.Flashlight.Enabled and M.actions.Out and not promptOf("Shoebox").Enabled)
press(promptOf("Shoebox"), b)
assert(st(b) == "Free", "two players in one box")
M.actions.Out(nil, E.UserInputState.Begin)
assert(st(a) == "Free" and a.Character.Head.Transparency == 0 and not a.Character.HumanoidRootPart.Anchored and promptOf("Shoebox").Enabled)
-- sprint drains stamina and regenerates
M.actions.Sprint(nil, E.UserInputState.Begin)
a.Character.Humanoid.MoveDirection = V3.new(1, 0, 0)
M.advance(2)
assert(a.Character.Humanoid.WalkSpeed == 25 and a:GetAttribute("Stamina") < 0.7)
M.advance(4)
assert(a.Character.Humanoid.WalkSpeed == 14, "sprints forever")
M.actions.Sprint(nil, E.UserInputState.End)
a.Character.Humanoid.MoveDirection = V3.zero
-- carry a battery, get caught in the open
local bat = batteries()[1]
press(bat:FindFirstChildOfClass("ProximityPrompt"), a)
assert(a:GetAttribute("Carrying") and #batteries() == need + 1 and a.Character.CarriedBattery)
local ok = M.advance(120, function()
	if st(a) == "Free" then local g = State:GetAttribute("GiantCF") * V3.new(0, 0, -20) put(a, math.clamp(g.X, -240, 240), 3, math.clamp(g.Z, -240, 240)) end
	return st(a) == "Caught"
end)
assert(ok, "never caught in front of him")
assert(not a:GetAttribute("Carrying") and #batteries() == need + 2, "battery lost on capture")
M.advance(3)
assert(st(a) == "Jar" and a:GetAttribute("Lives") == 2)
put(b, -200, 3, -230) -- under the bed
press(promptOf("JarLatch"), a)
assert(st(a) == "Jar", "opened the jar from inside")
press(promptOf("JarLatch"), b)
assert(st(a) == "Free")
-- deposit everything
put(a, -200, 3, -230)
for i = 1, need do
	press(batteries()[1]:FindFirstChildOfClass("ProximityPrompt"), b)
	assert(b:GetAttribute("Carrying"))
	press(promptOf("BatteryBox"), b)
	assert(State:GetAttribute("Placed") == i)
end
assert(State:GetAttribute("DoorOpen") and not house.CatDoor.CanCollide)
put(b, 124, 3, 265) M.advance(0.2)
assert(st(b) == "Escaped" and b.leaderstats.Escapes.Value == 1)
put(a, 124, 3, 265) M.advance(0.2)
assert(M.actions.Watch, "no spectate button")
untilPhase("End") untilPhase("Intermission")
assert(st(a) == "Lobby" and #batteries() == 0)

-- ROUND 2: resetting costs lives, all out ends the round; leaving drops the battery
untilPhase("Round")
assert(not State:GetAttribute("DoorOpen") and house.CatDoor.CanCollide)
press(batteries()[1]:FindFirstChildOfClass("ProximityPrompt"), b)
local n = #batteries()
table.remove(M.players, table.find(M.players, b))
M.services.Players.PlayerRemoving:Fire(b)
assert(#batteries() == n + 1, "battery left with the player")
for i = 1, 3 do
	a.Character.Humanoid.Health = 0
	a.Character.Humanoid.Died:Fire()
	M.spawnCharacter(a)
	M.advance(0.5)
	assert(st(a) == (i < 3 and "Jar" or "Out"), st(a))
	if i < 3 then M.advance(9) assert(st(a) == "Free", "solo player stuck in the jar") end
end
untilPhase("End")

-- ROUND 3: nobody does anything; clock runs out while hidden, player is restored
untilPhase("Round")
press(promptOf("Slipper"), a)
untilPhase("End")
assert(st(a) ~= "Hidden" and a.Character.Head.Transparency == 0)
untilPhase("Intermission")
assert(st(a) == "Lobby" and pos(a).Y > 190)
print("game ok")
