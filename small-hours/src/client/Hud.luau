-- All on-screen UI, built in code.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Hud = {}
local INK = Color3.fromRGB(235, 225, 200)
local RED = Color3.fromRGB(150, 14, 14)

local gui = Instance.new("ScreenGui")
gui.Name = "SmallHours"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do (o :: any)[k] = v end
	o.Parent = parent or gui
	return o
end
local function label(pos, size, textSize, anchor)
	return make("TextLabel", {
		Position = pos, Size = size, AnchorPoint = anchor or Vector2.new(0.5, 0),
		BackgroundTransparency = 1, TextColor3 = INK, Font = Enum.Font.SpecialElite,
		TextSize = textSize, Text = "", TextStrokeTransparency = 0.4, TextWrapped = true,
	})
end

-- Dread vignette: four edge gradients that close in as he gets closer.
local edges = {}
for i, e in {
	{ UDim2.fromScale(0, 0), UDim2.fromScale(0.35, 1), 0 },
	{ UDim2.fromScale(0.65, 0), UDim2.fromScale(0.35, 1), 180 },
	{ UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.4), 90 },
	{ UDim2.fromScale(0, 0.6), UDim2.fromScale(1, 0.4), 270 },
} do
	local f = make("Frame", { Position = e[1], Size = e[2], BorderSizePixel = 0, BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 0 })
	make("UIGradient", { Rotation = e[3], Transparency = NumberSequence.new(0, 1) }, f)
	edges[i] = f
end

local clock = label(UDim2.new(0.5, 0, 0, 44), UDim2.fromOffset(400, 40), 34)
local goal = label(UDim2.new(0.5, 0, 0, 84), UDim2.fromOffset(500, 26), 20)
local lives = label(UDim2.new(0.5, 0, 0, 110), UDim2.fromOffset(500, 24), 18)
local toast = label(UDim2.fromScale(0.5, 0.68), UDim2.new(0.9, 0, 0, 60), 26)
local tip = label(UDim2.new(0.5, 0, 1, -76), UDim2.new(0.9, 0, 0, 24), 16)
local bar = make("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -34), Size = UDim2.fromOffset(220, 6), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.4, BorderSizePixel = 0 })
local fill = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BorderSizePixel = 0 }, bar)
local cover = make("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 10 })

local toastId = 0
function Hud.message(text)
	toastId += 1
	local id = toastId
	toast.Text = text
	toast.TextTransparency, toast.TextStrokeTransparency = 0, 0.4
	task.delay(3.5, function()
		if id == toastId then
			TweenService:Create(toast, TweenInfo.new(0.6), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

function Hud.flash(color, seconds)
	cover.BackgroundColor3 = color
	cover.BackgroundTransparency = 0.2
	TweenService:Create(cover, TweenInfo.new(seconds), { BackgroundTransparency = 1 }):Play()
end

function Hud.black(on, seconds)
	cover.BackgroundColor3 = Color3.new(0, 0, 0)
	TweenService:Create(cover, TweenInfo.new(seconds), { BackgroundTransparency = on and 0 or 1 }):Play()
end

function Hud.update(state, player, dread, hidden, spectating)
	local phase, t = state:GetAttribute("Phase"), state:GetAttribute("TimeLeft") or 0
	local status = player:GetAttribute("Status")
	local playing = phase == "Round" and (status == "Free" or status == "Hidden" or status == "Jar" or status == "Caught")
	if phase == "Round" then
		clock.Text = string.format("%d:%02d", t // 60, t % 60)
		clock.TextColor3 = t <= 60 and Color3.fromRGB(230, 70, 60) or INK
		goal.Text = state:GetAttribute("DoorOpen") and "THE CAT DOOR IS OPEN"
			or string.format("Batteries %d / %d%s", state:GetAttribute("Placed"), state:GetAttribute("Need"), player:GetAttribute("Carrying") and "   (carrying one)" or "")
	else
		clock.Text = phase == "Intermission" and ("Lights out in " .. t) or phase == "End" and "Round over" or "Waiting for players"
		clock.TextColor3 = INK
		goal.Text = ""
	end
	lives.Text = playing and ("Lives " .. string.rep("I ", player:GetAttribute("Lives") or 0)) or ""
	tip.Text = hidden and "Look around. Press Q to climb out"
		or status == "Jar" and "In the jar. Friends can open the latch"
		or playing and "Shift: sprint (loud)   F: flashlight (visible)   E: hide / use"
		or phase == "Round" and (spectating and ("Watching " .. spectating .. "   V: next") or "V: watch the others")
		or ""
	bar.Visible = playing
	fill.Size = UDim2.fromScale(player:GetAttribute("Stamina") or 1, 1)
	for _, e in edges do
		e.BackgroundColor3 = hidden and Color3.new(0, 0, 0) or Color3.new(0, 0, 0):Lerp(RED, dread)
		e.BackgroundTransparency = hidden and 0 or 1 - dread * 0.8
	end
end

return Hud
