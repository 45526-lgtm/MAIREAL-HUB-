-- MAIREAL HUB  |  Block Studio (UI + 3D preview only, does not touch the game)
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

-- LOGO: put your uploaded asset id here, e.g. "rbxassetid://123456789"
-- or place maireal_logo.png in your runner's workspace folder
local LOGO_ASSET_ID = ""
local LOGO_FILE = "maireal_logo.png"

local player = Players.LocalPlayer or Players.PlayerAdded:Wait()
local playerGui = player:WaitForChild("PlayerGui")

local old = playerGui:FindFirstChild("MAIREAL_HUB_PRO_UI")
if old then old:Destroy() end

local C = {
	bg = Color3.fromRGB(10, 9, 12),
	panel = Color3.fromRGB(17, 15, 19),
	item = Color3.fromRGB(28, 25, 31),
	line = Color3.fromRGB(58, 34, 40),
	red = Color3.fromRGB(222, 28, 48),
	redDark = Color3.fromRGB(104, 14, 26),
	redSoft = Color3.fromRGB(255, 88, 104),
	white = Color3.fromRGB(245, 245, 248),
	muted = Color3.fromRGB(143, 137, 150),
}

-- ---------- state ----------
local PARTS = {
	{ id = "HEAD", name = "หัว", pos = Vector3.new(0, 4.6, 0), size = Vector3.new(1.2, 1.2, 1.2) },
	{ id = "LSH", name = "ไหล่ซ้าย", pos = Vector3.new(-1.52, 3.5, 0), size = Vector3.new(1, 1, 1) },
	{ id = "RSH", name = "ไหล่ขวา", pos = Vector3.new(1.52, 3.5, 0), size = Vector3.new(1, 1, 1) },
}
local SIDES = {
	{ id = "F", name = "หน้า", normal = Vector3.new(0, 0, -1), yaw = 0 },
	{ id = "B", name = "หลัง", normal = Vector3.new(0, 0, 1), yaw = 180 },
	{ id = "L", name = "ซ้าย", normal = Vector3.new(-1, 0, 0), yaw = 90 },
	{ id = "R", name = "ขวา", normal = Vector3.new(1, 0, 0), yaw = -90 },
}
local ZONE_DEFAULT = { crit = 25, expand = 0, reach = 0, hitbox = 100, width = 100, height = 0, alpha = 45 }
local BONE_DEFAULT = { tilt = 0, swing = 0, twist = 0 }
local LINK_NAMES = { "ปรับเดี่ยว", "เชื่อมด้านเดียวกัน", "เชื่อมทุกจุด" }

local zones, bones = {}, {}
local function freshZone()
	local z = { on = false }
	for k, v in pairs(ZONE_DEFAULT) do z[k] = v end
	return z
end
for _, p in ipairs(PARTS) do
	for _, s in ipairs(SIDES) do zones[p.id .. s.id] = freshZone() end
	bones[p.id] = { tilt = 0, swing = 0, twist = 0 }
end

local sel = { part = 1, side = 1 }
local linkMode = 1
local tab = 1
local yaw, pitch, dist = 25, 8, 11

local function zoneKey() return PARTS[sel.part].id .. SIDES[sel.side].id end

-- ---------- ui helpers ----------
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end
local function corner(o, r) new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o) end
local function stroke(o, color, thickness, transparency)
	return new("UIStroke", {
		Color = color or C.line, Thickness = thickness or 1, Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, o)
end
local function frame(parent, x, y, w, h, color, radius)
	local f = new("Frame", {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = color or C.panel, BorderSizePixel = 0,
	}, parent)
	corner(f, radius)
	return f
end
local function label(parent, text, x, y, w, h, size, color, font, align)
	return new("TextLabel", {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundTransparency = 1,
		Text = text, TextSize = size or 11, TextColor3 = color or C.white,
		Font = font or Enum.Font.GothamBold, TextXAlignment = align or Enum.TextXAlignment.Left,
	}, parent)
end
local function button(parent, text, x, y, w, h, onTap, size)
	local b = new("TextButton", {
		Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = C.item,
		BorderSizePixel = 0, AutoButtonColor = false, Text = text, TextColor3 = C.white,
		TextSize = size or 10, Font = Enum.Font.GothamBold,
	}, parent)
	corner(b, 7)
	local s = stroke(b, C.line)
	b.Activated:Connect(function()
		s.Color = C.redSoft
		TweenService:Create(s, TweenInfo.new(0.35), { Color = C.line }):Play()
		onTap()
	end)
	return b
end
local function paint(b, active)
	b.BackgroundColor3 = active and C.red or C.item
end

-- ---------- root ----------
local gui = new("ScreenGui", {
	Name = "MAIREAL_HUB_PRO_UI", ResetOnSpawn = false, IgnoreGuiInset = true,
	DisplayOrder = 50, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, playerGui)

local connections = {}
local function track(conn) table.insert(connections, conn) end
gui.Destroying:Connect(function()
	for _, c in ipairs(connections) do c:Disconnect() end
end)

-- one drag handler for mouse and touch
local drag = nil
local function beginDrag(input, onMove, onEnd)
	if drag then return end
	drag = { input = input, start = input.Position, moved = 0, onMove = onMove, onEnd = onEnd }
end
local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
end
track(UIS.InputChanged:Connect(function(input)
	if not drag then return end
	local mouse = drag.input.UserInputType == Enum.UserInputType.MouseButton1
		and input.UserInputType == Enum.UserInputType.MouseMovement
	if input ~= drag.input and not mouse then return end
	drag.moved = math.max(drag.moved, (input.Position - drag.start).Magnitude)
	drag.onMove(input.Position)
end))
track(UIS.InputEnded:Connect(function(input)
	if not drag then return end
	local mouse = drag.input.UserInputType == Enum.UserInputType.MouseButton1
		and input.UserInputType == Enum.UserInputType.MouseButton1
	if input ~= drag.input and not mouse then return end
	local d = drag
	drag = nil
	if d.onEnd then d.onEnd(input.Position, d.moved) end
end))

-- ---------- logo ----------
local logoId = LOGO_ASSET_ID
if logoId == "" then
	pcall(function()
		if getcustomasset and isfile and isfile(LOGO_FILE) then logoId = getcustomasset(LOGO_FILE) end
	end)
end
local function makeLogo(parent, x, y, w, h)
	local box = frame(parent, x, y, w, h, Color3.new(0, 0, 0), 8)
	stroke(box, C.red, 1.5)
	if logoId ~= "" then
		local img = new("ImageLabel", {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = logoId,
			ScaleType = Enum.ScaleType.Crop,
		}, box)
		corner(img, 8)
	else
		label(box, "MAIREAL", 0, h * 0.14, w, h * 0.46, math.floor(h * 0.34), C.white,
			Enum.Font.GothamBlack, Enum.TextXAlignment.Center)
		label(box, "— HUB —", 0, h * 0.58, w, h * 0.28, math.floor(h * 0.22), C.red,
			Enum.Font.GothamBlack, Enum.TextXAlignment.Center)
	end
	return box
end

-- ---------- window ----------
local WIN_W, WIN_H = 660, 356
local win = frame(gui, 0, 0, WIN_W, WIN_H, C.bg, 14)
win.AnchorPoint = Vector2.new(0.5, 0.5)
win.Position = UDim2.fromScale(0.5, 0.52)
win.Active = true
stroke(win, C.redDark, 1.5)
local winScale = new("UIScale", { Scale = 1 }, win)
local fitScale = 1

local header = frame(win, 8, 8, WIN_W - 16, 40, C.panel, 10)
header.Active = true
new("UIGradient", {
	Color = ColorSequence.new(Color3.fromRGB(255, 150, 160), Color3.fromRGB(255, 255, 255)),
}, header)
makeLogo(header, 6, 5, 54, 30)
label(header, "MAIREAL HUB", 70, 4, 200, 20, 16, C.white, Enum.Font.GothamBlack)
label(header, "BLOCK STUDIO  •  PREVIEW", 70, 23, 220, 12, 8, C.redSoft)

header.InputBegan:Connect(function(input)
	if not isPress(input) then return end
	local origin = win.Position
	local start = input.Position
	beginDrag(input, function(pos)
		local d = pos - start
		win.Position = UDim2.new(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y)
	end)
end)

local refresh -- defined after all widgets exist

local linkBtn = button(header, "", 418, 8, 140, 24, function()
	linkMode = linkMode % #LINK_NAMES + 1
	refresh()
end)

local setOpen
button(header, "X", 608, 8, 28, 24, function() setOpen(false) end, 13)

-- ---------- 3D preview ----------
local stage = frame(win, 8, 54, 250, 294, C.panel, 10)
stroke(stage, C.line)
local vp = new("ViewportFrame", {
	Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(242, 252),
	BackgroundColor3 = Color3.fromRGB(12, 10, 15), BorderSizePixel = 0,
	Ambient = Color3.fromRGB(150, 130, 140), LightColor = Color3.fromRGB(255, 235, 235),
	LightDirection = Vector3.new(-0.5, -1, 0.7), Active = true,
}, stage)
corner(vp, 8)
local camera = new("Camera", { FieldOfView = 40 }, vp)
vp.CurrentCamera = camera

local function block(size, pos, color, material, transparency)
	return new("Part", {
		Anchored = true, CanCollide = false, Size = size, CFrame = CFrame.new(pos),
		Color = color, Material = material or Enum.Material.SmoothPlastic,
		Transparency = transparency or 0,
		TopSurface = Enum.SurfaceType.Smooth, BottomSurface = Enum.SurfaceType.Smooth,
	}, vp)
end

local skin = Color3.fromRGB(84, 78, 92)
local dark = Color3.fromRGB(42, 38, 48)
local headPart = block(Vector3.new(1.2, 1.2, 1.2), PARTS[1].pos, skin)
block(Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), dark)
block(Vector3.new(0.95, 2, 1), Vector3.new(-0.5, 1, 0), skin)
block(Vector3.new(0.95, 2, 1), Vector3.new(0.5, 1, 0), skin)
local arms = {
	LSH = block(Vector3.new(1, 2, 1), Vector3.new(-1.52, 3, 0), skin),
	RSH = block(Vector3.new(1, 2, 1), Vector3.new(1.52, 3, 0), skin),
}
local eyeL = block(Vector3.new(0.18, 0.12, 0.04), Vector3.new(-0.24, 4.72, -0.62), C.red, Enum.Material.Neon)
local eyeR = block(Vector3.new(0.18, 0.12, 0.04), Vector3.new(0.24, 4.72, -0.62), C.red, Enum.Material.Neon)

local plates, shells, joints = {}, {}, {}
for _, p in ipairs(PARTS) do
	shells[p.id] = block(p.size, p.pos, C.red, Enum.Material.ForceField, 1)
	joints[p.id] = block(Vector3.new(0.26, 0.26, 0.26), p.pos, C.white, Enum.Material.Neon)
	joints[p.id].Shape = Enum.PartType.Ball
	for _, s in ipairs(SIDES) do
		plates[p.id .. s.id] = block(Vector3.new(1, 1, 0.1), p.pos, C.red, Enum.Material.Neon, 0.8)
	end
end

-- frame of each body part after bone rotation
local function partFrame(index)
	local p = PARTS[index]
	local b = bones[p.id]
	local rot = CFrame.Angles(math.rad(b.swing), math.rad(b.twist), math.rad(b.tilt))
	if index == 1 then
		local neck = Vector3.new(0, 4, 0)
		return CFrame.new(neck) * rot * CFrame.new(p.pos - neck)
	end
	local pivot = p.pos + Vector3.new(0, 0.35, 0)
	return CFrame.new(pivot) * rot * CFrame.new(p.pos - pivot)
end

local function updateCamera()
	local target = Vector3.new(0, 3, 0)
	local rot = CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(pitch), 0, 0)
	local eye = target + rot:VectorToWorldSpace(Vector3.new(0, 0, -dist))
	camera.CFrame = CFrame.lookAt(eye, target)
end

local function updateModel()
	for i, p in ipairs(PARTS) do
		local cf = partFrame(i)
		if i == 1 then
			headPart.CFrame = cf
			eyeL.CFrame = cf * CFrame.new(-0.24, 0.12, -0.62)
			eyeR.CFrame = cf * CFrame.new(0.24, 0.12, -0.62)
		else
			arms[p.id].CFrame = cf * CFrame.new(0, -0.5, 0)
		end
		joints[p.id].CFrame = cf * CFrame.new(0, i == 1 and -0.6 or 0.35, 0)
		joints[p.id].Transparency = tab == 3 and 0 or 1

		local biggest = 100
		for j, s in ipairs(SIDES) do
			local z = zones[p.id .. s.id]
			local chosen = i == sel.part and j == sel.side
			if z.on then biggest = math.max(biggest, z.hitbox) end

			local scale = z.hitbox / 100
			local grow = 1 + z.expand / 100 * 0.6
			local faceW = (s.normal.X ~= 0) and p.size.Z or p.size.X
			local w = faceW * 0.9 * scale * grow * (z.width / 100)
			local baseH = p.size.Y * 0.9 * scale * grow
			local extra = z.reach / 100 * 1.4 -- stretches downward, top edge stays
			local h = baseH + extra
			local thick = 0.07 + z.expand / 100 * 0.35
			local out = (s.normal.X ~= 0 and p.size.X or p.size.Z) / 2 * scale + thick / 2 + 0.04
			local local_ = s.normal * out + Vector3.new(0, z.height / 100 - extra / 2, 0)
			local face = CFrame.lookAt(local_, local_ + s.normal)

			local plate = plates[p.id .. s.id]
			plate.Size = Vector3.new(w, h, thick)
			plate.CFrame = cf * face
			plate.Color = chosen and C.redSoft or (z.on and C.red or C.muted)
			if chosen then
				plate.Transparency = z.alpha / 100 * 0.6
			elseif z.on then
				plate.Transparency = z.alpha / 100
			else
				plate.Transparency = 0.93
			end
		end

		local shell = shells[p.id]
		shell.Size = p.size * (biggest / 100)
		shell.CFrame = cf
		shell.Transparency = biggest > 100 and 0.2 or 1
	end
end

-- tap on a block: ray against each plate (works inside a ViewportFrame)
local function pick(screenPos)
	local size, at = vp.AbsoluteSize, vp.AbsolutePosition
	if size.X <= 0 or size.Y <= 0 then return end
	local nx = (screenPos.X - at.X) / size.X * 2 - 1
	local ny = 1 - (screenPos.Y - at.Y) / size.Y * 2
	local t = math.tan(math.rad(camera.FieldOfView) / 2)
	local cf = camera.CFrame
	local dir = (cf.LookVector + cf.RightVector * (nx * t * size.X / size.Y) + cf.UpVector * (ny * t)).Unit
	local best, bestPart, bestSide = math.huge, nil, nil
	for i, p in ipairs(PARTS) do
		for j, s in ipairs(SIDES) do
			local plate = plates[p.id .. s.id]
			local o = plate.CFrame:PointToObjectSpace(cf.Position)
			local d = plate.CFrame:VectorToObjectSpace(dir)
			local half = plate.Size / 2
			local near, far = -math.huge, math.huge
			local hit = true
			for _, axis in ipairs({ "X", "Y", "Z" }) do
				if math.abs(d[axis]) < 1e-6 then
					if math.abs(o[axis]) > half[axis] then hit = false end
				else
					local a = (-half[axis] - o[axis]) / d[axis]
					local b = (half[axis] - o[axis]) / d[axis]
					near = math.max(near, math.min(a, b))
					far = math.min(far, math.max(a, b))
				end
			end
			if hit and near <= far and near > 0 and near < best then
				best, bestPart, bestSide = near, i, j
			end
		end
	end
	if bestPart then
		sel.part, sel.side = bestPart, bestSide
		refresh()
	end
end

vp.InputBegan:Connect(function(input)
	if not isPress(input) then return end
	local startYaw, startPitch, start = yaw, pitch, input.Position
	beginDrag(input, function(pos)
		yaw = startYaw - (pos.X - start.X) * 0.7
		pitch = math.clamp(startPitch + (pos.Y - start.Y) * 0.4, -20, 55)
		updateCamera()
	end, function(pos, moved)
		if moved < 8 then pick(pos) end
	end)
end)

label(vp, "ลากเพื่อหมุน • แตะบล็อกเพื่อเลือก", 0, 4, 242, 14, 8, C.muted,
	Enum.Font.Gotham, Enum.TextXAlignment.Center)
button(vp, "+", 214, 22, 22, 22, function() dist = math.max(7, dist - 1); updateCamera() end, 14)
button(vp, "−", 214, 48, 22, 22, function() dist = math.min(16, dist + 1); updateCamera() end, 14)
for i, s in ipairs(SIDES) do
	button(stage, "มอง" .. s.name, 6 + (i - 1) * 60, 262, 57, 26, function()
		yaw, pitch = s.yaw, 8
		updateCamera()
	end, 9)
end

-- ---------- zone picker ----------
local picker = frame(win, 264, 54, 124, 294, C.panel, 10)
stroke(picker, C.line)
label(picker, "ส่วน", 8, 5, 108, 14, 9, C.muted)
local partBtns = {}
for i, p in ipairs(PARTS) do
	partBtns[i] = button(picker, p.name, 8, 21 + (i - 1) * 28, 108, 24, function()
		sel.part = i
		refresh()
	end)
end
label(picker, "มุม", 8, 108, 108, 14, 9, C.muted)
local sideBtns = {}
local sidePos = { { 44, 124 }, { 44, 188 }, { 6, 156 }, { 82, 156 } }
for j, s in ipairs(SIDES) do
	sideBtns[j] = button(picker, s.name, sidePos[j][1], sidePos[j][2], 36, 28, function()
		sel.side = j
		yaw = s.yaw
		updateCamera()
		refresh()
	end)
end
button(picker, "เปิดทุกมุมของส่วนนี้", 8, 226, 108, 28, function()
	for _, s in ipairs(SIDES) do zones[PARTS[sel.part].id .. s.id].on = true end
	refresh()
end, 9)
button(picker, "รีเซ็ตทั้งหมด", 8, 258, 108, 28, function()
	for key in pairs(zones) do zones[key] = freshZone() end
	for id in pairs(bones) do
		for k, v in pairs(BONE_DEFAULT) do bones[id][k] = v end
	end
	refresh()
end)

-- ---------- tuning panel ----------
local tune = frame(win, 394, 54, 258, 294, C.panel, 10)
stroke(tune, C.line)
local titleLbl = label(tune, "", 10, 5, 190, 16, 12, C.redSoft, Enum.Font.GothamBlack)
local subLbl = label(tune, "", 10, 21, 190, 12, 8, C.muted, Enum.Font.Gotham)
local onBtn = button(tune, "", 202, 8, 48, 22, function()
	local z = zones[zoneKey()]
	z.on = not z.on
	refresh()
end)

local tabBtns, pages, sliders = {}, {}, {}
for i, name in ipairs({ "CRITICAL", "ขยาย / HITBOX", "กระดูก" }) do
	tabBtns[i] = button(tune, name, 8 + (i - 1) * 82, 39, 78, 24, function()
		tab = i
		refresh()
	end, 9)
	pages[i] = new("ScrollingFrame", {
		Position = UDim2.fromOffset(8, 69), Size = UDim2.fromOffset(242, 218),
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 2,
		ScrollBarImageColor3 = C.red, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
	}, tune)
end

local function targets()
	local list = {}
	for i, p in ipairs(PARTS) do
		for j, s in ipairs(SIDES) do
			local same = i == sel.part and j == sel.side
			if same or linkMode == 3 or (linkMode == 2 and j == sel.side) then
				table.insert(list, zones[p.id .. s.id])
			end
		end
	end
	return list
end

local function slider(page, row, text, min, max, step, suffix, isBone, key)
	local box = frame(pages[page], 0, (row - 1) * 50, 238, 46, C.item, 8)
	label(box, text, 8, 4, 150, 14, 9, C.muted)
	local value = label(box, "", 150, 3, 80, 16, 12, C.white, Enum.Font.GothamBlack, Enum.TextXAlignment.Right)
	local bar = new("TextButton", {
		Position = UDim2.fromOffset(34, 22), Size = UDim2.fromOffset(170, 20),
		BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
	}, box)
	local rail = frame(bar, 0, 7, 170, 6, C.bg, 3)
	local fill = frame(rail, 0, 0, 0, 6, C.red, 3)
	local knob = frame(rail, 0, -4, 14, 14, C.white, 7)
	stroke(knob, C.red, 2)

	local function read()
		if isBone then return bones[PARTS[sel.part].id][key] end
		return zones[zoneKey()][key]
	end
	local function write(v)
		v = math.clamp(math.floor((v - min) / step + 0.5) * step + min, min, max)
		if isBone then
			bones[PARTS[sel.part].id][key] = v
		else
			for _, z in ipairs(targets()) do
				z[key] = v
				z.on = true
			end
		end
		refresh()
	end
	button(box, "−", 6, 22, 22, 20, function() write(read() - step) end, 14)
	button(box, "+", 210, 22, 22, 20, function() write(read() + step) end, 14)

	bar.InputBegan:Connect(function(input)
		if not isPress(input) or drag then return end
		local function move(pos)
			local alpha = math.clamp((pos.X - rail.AbsolutePosition.X) / math.max(rail.AbsoluteSize.X, 1), 0, 1)
			write(min + (max - min) * alpha)
		end
		pages[page].ScrollingEnabled = false
		beginDrag(input, move, function() pages[page].ScrollingEnabled = true end)
		move(input.Position)
	end)

	table.insert(sliders, function()
		local v = read()
		local alpha = (v - min) / (max - min)
		value.Text = tostring(v) .. suffix
		fill.Size = UDim2.new(alpha, 0, 1, 0)
		knob.Position = UDim2.new(alpha, -7, 0, -4)
	end)
	pages[page].CanvasSize = UDim2.fromOffset(0, math.max(pages[page].CanvasSize.Y.Offset, row * 50))
	return write
end

local setCrit = slider(1, 1, "CRITICAL", 1, 100, 1, "%", false, "crit")
for i, v in ipairs({ 1, 25, 50, 75, 100 }) do
	button(pages[1], v .. "%", (i - 1) * 48, 52, 45, 28, function() setCrit(v) end)
end
local summary = label(pages[1], "", 4, 90, 232, 120, 10, C.muted, Enum.Font.GothamMedium)
summary.TextYAlignment = Enum.TextYAlignment.Top

slider(2, 1, "ขยายบล็อก", 0, 100, 1, "%", false, "expand")
slider(2, 2, "ลากยาวลงถึงไหล่", 0, 100, 1, "%", false, "reach")
slider(2, 3, "ขนาด HITBOX (พรีวิว)", 100, 250, 5, "%", false, "hitbox")
slider(2, 4, "ความกว้าง", 50, 200, 5, "%", false, "width")
slider(2, 5, "เลื่อนขึ้น / ลง", -100, 100, 5, "", false, "height")
slider(2, 6, "ความโปร่งใส", 0, 80, 5, "%", false, "alpha")

slider(3, 1, "เอียงข้าง (Tilt)", -45, 45, 1, "°", true, "tilt")
slider(3, 2, "แกว่งหน้าหลัง (Swing)", -45, 45, 1, "°", true, "swing")
slider(3, 3, "บิดหมุน (Twist)", -45, 45, 1, "°", true, "twist")

refresh = function()
	local p, s = PARTS[sel.part], SIDES[sel.side]
	local z = zones[zoneKey()]
	titleLbl.Text = p.name .. " • ด้าน" .. s.name
	subLbl.Text = "ZONE " .. zoneKey() .. "  |  " .. LINK_NAMES[linkMode]
	linkBtn.Text = LINK_NAMES[linkMode]
	paint(linkBtn, linkMode > 1)
	onBtn.Text = z.on and "ON" or "OFF"
	paint(onBtn, z.on)
	for i, b in ipairs(partBtns) do paint(b, i == sel.part) end
	for j, b in ipairs(sideBtns) do paint(b, j == sel.side) end
	for i, b in ipairs(tabBtns) do
		paint(b, i == tab)
		pages[i].Visible = i == tab
	end
	for _, update in ipairs(sliders) do update() end
	local lines = { "Critical ของ" .. p.name }
	for _, side in ipairs(SIDES) do
		local other = zones[p.id .. side.id]
		table.insert(lines, side.name .. "  —  " .. other.crit .. "%   " .. (other.on and "● ON" or "○ OFF"))
	end
	summary.Text = table.concat(lines, "\n")
	updateModel()
end

-- ---------- logo toggle (drag to move, tap to open/close) ----------
local toggle = makeLogo(gui, 14, 90, 92, 52)
toggle.Active = true
local isOpen = true

setOpen = function(open)
	isOpen = open
	if open then
		win.Visible = true
		winScale.Scale = fitScale * 0.9
		TweenService:Create(winScale, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = fitScale }):Play()
	else
		win.Visible = false
	end
end

toggle.InputBegan:Connect(function(input)
	if not isPress(input) then return end
	local origin, start = toggle.Position, input.Position
	beginDrag(input, function(pos)
		local d = pos - start
		toggle.Position = UDim2.new(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y)
	end, function(_, moved)
		if moved < 8 then setOpen(not isOpen) end
	end)
end)

-- fit any phone screen
local function fit()
	local s = gui.AbsoluteSize
	if s.X <= 0 or s.Y <= 0 then return end
	fitScale = math.min(1.4, (s.X - 16) / WIN_W, (s.Y - 40) / WIN_H)
	winScale.Scale = fitScale
end
track(gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit))

fit()
updateCamera()
refresh()
