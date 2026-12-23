-- The Landlord's body and walk cycle. Built and animated on each client, so he moves
-- smoothly even though the server only sends his position 20 times a second.
local Rig = {}

local SKIN = { 176, 168, 152 }
local SHIRT = { 74, 72, 78 }
local TROUSER = { 34, 32, 38 }
local BLACK = { 6, 6, 8 }
local EYE = { 255, 244, 200 }
local TOOTH = { 214, 204, 170 }

-- bone, shape, size {x,y,z}, offset from bone {x,y,z}, colour, neon?
-- Limb bones pivot at the joint, so limbs hang down from y = 0. He faces -Z.
Rig.Parts = {
	{ "Torso", "Block", { 17, 14, 9 }, { 0, 17, 0 }, SHIRT },
	{ "Torso", "Block", { 14, 12, 8 }, { 0, 5, 0 }, SHIRT },
	{ "Torso", "Block", { 3, 11, 0.6 }, { 0, 16, -4.6 }, { 90, 20, 24 } }, -- tie
	{ "Torso", "Cylinder", { 5, 5, 5 }, { 0, 25, 0 }, SKIN },
	{ "Head", "Block", { 9, 13, 9 }, { 0, 6, 0 }, SKIN },
	{ "Head", "Block", { 9.6, 2.5, 9.6 }, { 0, 12.6, 0 }, BLACK }, -- hat brim
	{ "Head", "Block", { 8, 6, 8 }, { 0, 16, 0 }, BLACK },
	{ "Head", "Ball", { 3, 3, 3 }, { -2.3, 8, -4 }, BLACK },
	{ "Head", "Ball", { 3, 3, 3 }, { 2.3, 8, -4 }, BLACK },
	{ "Head", "Ball", { 0.9, 0.9, 0.9 }, { -2.3, 8, -5.4 }, EYE, true },
	{ "Head", "Ball", { 0.9, 0.9, 0.9 }, { 2.3, 8, -5.4 }, EYE, true },
	{ "Head", "Block", { 7.4, 2, 0.8 }, { 0, 3.6, -4.4 }, BLACK },
	{ "Jaw", "Block", { 7, 2.4, 7 }, { 0, -1, -1 }, SKIN },
	{ "Jaw", "Block", { 6.4, 0.9, 0.6 }, { 0, 0.5, -4.4 }, TOOTH },
	{ "Head", "Block", { 6.4, 0.9, 0.6 }, { 0, 4, -4.8 }, TOOTH },
}
for _, side in { "L", "R" } do
	for _, p in {
		{ side .. "Thigh", "Block", { 6, 18, 6.4 }, { 0, -8.5, 0 }, TROUSER },
		{ side .. "Shin", "Block", { 5, 16, 5.4 }, { 0, -8, 0 }, TROUSER },
		{ side .. "Shin", "Block", { 5.6, 3, 11 }, { 0, -15.5, -2.4 }, BLACK },
		{ side .. "Arm", "Block", { 4.4, 18, 4.6 }, { 0, -8.5, 0 }, SHIRT },
		{ side .. "Fore", "Block", { 3.2, 18, 3.4 }, { 0, -9, 0 }, SKIN },
		{ side .. "Fore", "Block", { 4.6, 4.4, 2 }, { 0, -19.5, 0 }, SKIN },
	} do
		table.insert(Rig.Parts, p)
	end
	for f = 0, 3 do -- fingers a little too long
		table.insert(Rig.Parts, { side .. "Fore", "Block", { 0.8, 7, 0.8 }, { -1.8 + f * 1.2, -24.5, 0 }, SKIN })
	end
end

-- Pose for one frame. root: CFrame on the floor, facing -Z. phase advances pi per step.
function Rig.pose(root, state, phase, moving, t)
	local A = CFrame.Angles
	local chase, grab, search = state == "Chase", state == "Grab", state == "Search"
	local swing = math.sin(phase) * 0.5 * moving
	local bob = math.abs(math.cos(phase)) * 1.4 * moving - 1.4 * moving
	local lean = grab and -0.75 or chase and -0.22 or search and -0.45 or -0.08
	local sleepy = state == "Sleep"

	local hips = root * CFrame.new(0, 34 + bob, 0)
	local bones = {}
	bones.Torso = hips * A(lean, 0, math.sin(phase) * 0.03 * moving)
	local scan = search and math.sin(t * 1.4) * 0.8 or state == "Patrol" and math.sin(t * 0.7) * 0.35 or 0
	local twitch = chase and math.sin(t * 31) * 0.03 or 0
	bones.Head = bones.Torso * CFrame.new(0, 26, 0) * A(sleepy and -0.5 or -lean * 0.6, scan, twitch + math.sin(t * 0.5) * 0.08)
	bones.Jaw = bones.Head * CFrame.new(0, 2 - (grab and 2.6 or chase and 1.2 or 0), 0)
	for _, s in { { "L", -1 }, { "R", 1 } } do
		local n, k = s[1], s[2]
		bones[n .. "Thigh"] = hips * CFrame.new(3.8 * k, 0, 0) * A(swing * k, 0, 0)
		local knee = math.max(0, math.cos(phase) * k) * 0.8 * moving
		bones[n .. "Shin"] = bones[n .. "Thigh"] * CFrame.new(0, -17, 0) * A(-knee, 0, 0)
		local raise = grab and 1.5 or chase and 1.1 + math.sin(t * 5 + k) * 0.12 or -swing * k * 0.7
		bones[n .. "Arm"] = bones.Torso * CFrame.new(10.6 * k, 22, 0) * A(raise, 0, 0.06 * k)
		bones[n .. "Fore"] = bones[n .. "Arm"] * CFrame.new(0, -17, 0) * A(chase and 0.5 or 0.15, 0, -0.05 * k)
	end
	return bones
end

return Rig
