--[[
	Fly + Luna UI  |  LocalPlayer
	------------------------------------------------------------
	• สวิตช์ "Fly" ใน GUI  = เปิด/ปิดการบิน  (บน PC กดปุ่ม F ได้ด้วย)
	• สไลเดอร์ "Fly Speed"  = ปรับความเร็วการบิน
	• ปุ่มลอย 4 แผง (ลากย้ายได้ทุกแผง แยกอิสระต่อกัน)
	    - Fly : แตะ = เปิด/ปิดบิน | [-] [+] = ลด/เพิ่มความเร็วทีละ 20
	    - ESP : แตะ = เปิด/ปิดเส้น ESP
	    - Aim : แตะ = เปิด/ปิด Silent Aim | [-] [+] = ลด/เพิ่ม FOV ทีละ 20
	    - Fast: แตะ = เปิด/ปิด Fast Attack (ตีมอน/ผู้เล่นในระยะอัตโนมัติ)
	    - ทุกปุ่มซิงก์กับสวิตช์/สไลเดอร์ใน Luna
	• แท็บ ESP = เปิดเส้นลากจากกลางจอไปหาผู้เล่นทุกคน
	• แท็บ Aim = Silent Aim (เป้าหมาย = ผู้เล่น/มอนที่ใกล้กลางจอที่สุดในวง FOV)
	    - ปลอมค่าเมาส์ (Hit/Target/X/Y/UnitRay/GetMouseLocation) + แก้ตำแหน่งใน remote สกิลของอาวุธ (ดาบ ฯลฯ)
	    - ใต้วงกลมแสดงสกิลล่าสุดที่เกมยิง: aimed / not redirected / no position arg
	    - สไลเดอร์ "FOV Radius" ปรับขนาดวงกลมที่กลางจอ
	• แท็บ Fast Attack = ตีถี่อัตโนมัติใส่มอน (workspace.Enemies) และ/หรือ ผู้เล่น (workspace.Characters)
	    - รองรับ Blox Fruits Net remotes (RE/RegisterAttack, RE/RegisterHit) ทันที + จำ remote สำรองอัตโนมัติ
	• ควบคุม:
	    WASD / จอยสติ๊กมือถือ = บินไปตามทิศที่กล้องมอง
	    Space หรือ E = ขึ้น   |   Shift หรือ Q = ลง
	    (มือถือ: เงยกล้องขึ้น/ก้มลง เพื่อบินขึ้น/ลง)
]]

--// ตั้งค่า (แก้ตรงนี้ได้)
local CONFIG = {
	DefaultSpeed = 60,               -- ความเร็วเริ่มต้น (studs/วินาที)
	MinSpeed     = 20,               -- ค่าต่ำสุด
	MaxSpeed     = 300,              -- ค่าสูงสุด
	SpeedStep    = 20,               -- ปุ่มลอย +/- ทีละเท่าไหร่
	Smoothness   = 12,               -- สูง = เร่ง/หยุดไว | ต่ำ = ลอยนุ่ม
	ToggleKey    = Enum.KeyCode.F,   -- ปุ่มลัดเปิด/ปิดบิน (PC)
	UpKeys       = { Enum.KeyCode.Space, Enum.KeyCode.E },
	DownKeys     = { Enum.KeyCode.LeftShift, Enum.KeyCode.Q },

	-- ESP
	ESPUseTeamColor = true,                      -- ใช้สีทีมของผู้เล่น (ถ้ามีทีม)
	ESPColor        = Color3.fromRGB(255, 70, 70), -- สีเส้นปกติ
	ESPThickness    = 2,                         -- ความหนาเส้น (px)

	-- Silent Aim
	AimDefaultFov  = 150,                        -- รัศมี FOV เริ่มต้น (px)
	AimMinFov      = 30,
	AimMaxFov      = 400,
	AimFovStep     = 20,                         -- ปุ่มลอย +/- FOV ทีละเท่าไหร่
	AimEnemyFolder = "Enemies",                  -- โฟลเดอร์มอนสเตอร์ใน workspace (Blox Fruits)
	AimRemoteNames = { RemoteEvent = true },     -- ชื่อ remote ที่ส่งตำแหน่งสกิลไปเซิร์ฟเวอร์ (ดูจาก Debug Log)
	AimPart        = "HumanoidRootPart",         -- ส่วนที่เล็ง (เช่น "Head")
	AimPrediction  = 0.1,                        -- ชดเชยการเคลื่อนที่ (วินาที) 0 = ปิด
	AimFovColor    = Color3.fromRGB(255, 255, 255),

	-- Fast Attack
	FastAttackRange      = 60,                   -- ระยะที่ตีได้ (studs)
	FastAttackInterval   = 0.08,                 -- ห่างกี่วินาทีต่อการตี 1 รอบ (ต่ำ = เร็ว)
	FastAttackMaxTargets = 4,                    -- ตีกี่ตัวต่อรอบ (ใกล้สุดก่อน)
	FastAttackRemotes    = { ["RE/RegisterAttack"] = "attack", ["RE/RegisterHit"] = "hit" },
}

local COLORS = {
	Panel  = Color3.fromRGB(22, 22, 28),
	Button = Color3.fromRGB(55, 55, 65),
	On     = Color3.fromRGB(46, 160, 90),
	Off    = Color3.fromRGB(150, 55, 55),
}

local HUB_VERSION = "2026-12-24 r12 (FastAttack)"

local LUNA_URLS = {
	"https://raw.githubusercontent.com/Nebula-Softworks/Luna-Interface-Suite/refs/heads/main/source.lua",
	"https://raw.githubusercontent.com/Nebula-Softworks/Luna-Interface-Suite/master/source.lua",
}

--// Services
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer
local UP = Vector3.new(0, 1, 0)

--// ถ้าเคยรันสคริปต์นี้ไปแล้ว ให้ล้างของเก่าก่อน (กัน GUI/ลูปซ้อนกัน)
local env = (getgenv and getgenv()) or _G
if env.__FlyLunaCleanup then
	pcall(env.__FlyLunaCleanup)
end

--// State
local Luna, FlyToggle, SpeedSlider, ESPToggle, AimToggle, FovSlider, FastToggle
local speed = CONFIG.DefaultSpeed
local wantFly = false   -- ผู้ใช้เปิดสวิตช์ไว้ไหม
local flying = false    -- กำลังบินอยู่จริงไหม
local syncing = false   -- กัน callback วนซ้ำตอนอัปเดตสวิตช์จากปุ่มลัด
local velocity = Vector3.zero

local attachment, linearVelocity, alignOrientation, stepConnection
local connections = {}

-- ปุ่มลอย
local floatGui, flyButton, speedLabel, espButton, aimButton, fovLabel, fastButton, fastStatus
local floatPanels = {}

-- ESP
local espGui
local espLines = {}
local ESP_BIND_NAME = "FlyHub_ESP"

-- Silent Aim
local aimGui, fovCircle, aimStatus
local aimEnabled = false
local aimShowFov = true
local aimTeamCheck = false
local aimTargetPlayers = true
local aimTargetNpcs = true
local aimFov = CONFIG.AimDefaultFov

-- Fast Attack
local fastEnabled = false
local fastTargetNpcs = true
local fastTargetPlayers = true
local fastTeamCheck = true
local fastAutoSwing = true


--// ControlModule ของ Roblox (อ่านค่า WASD / จอยสติ๊กมือถือ / จอยเกมแพด)
local ControlModule
do
	local ok, result = pcall(function()
		local scripts = LocalPlayer:WaitForChild("PlayerScripts", 5)
		local playerModule = scripts:WaitForChild("PlayerModule", 5)
		return require(playerModule:WaitForChild("ControlModule", 5))
	end)
	if ok then
		ControlModule = result
	end
end

local function notify(title, content)
	if not Luna then
		return
	end
	pcall(function()
		Luna:Notification({
			Title = title,
			Icon = "flight",
			ImageSource = "Material",
			Content = content,
		})
	end)
end

local function isAnyKeyDown(keys)
	for _, key in ipairs(keys) do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	return false
end

--// ห่อลูปรายเฟรมด้วย pcall: ถ้า error จะพิมพ์ข้อความจริงแค่ 3 ครั้ง (ไม่ท่วมคอนโซล)
--// และปิดลูปนั้นเมื่อ error ซ้ำครบ 20 ครั้ง
local function safeLoop(name, fn)
	local errors = 0
	return function(...)
		if errors >= 20 then
			return
		end
		local ok, err = pcall(fn, ...)
		if not ok then
			errors = errors + 1
			if errors <= 3 then
				warn("[Hub] error in " .. name .. ": " .. tostring(err))
			end
			if errors == 20 then
				warn("[Hub] " .. name .. " disabled after repeated errors")
			end
		end
	end
end

--// สร้าง ScreenGui (พยายามใส่ใน gethui/CoreGui ก่อน ถ้าไม่ได้ใช้ PlayerGui)
local function createGui(name, displayOrder)
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = displayOrder or 100

	local ok = pcall(function()
		gui.Parent = (gethui and gethui()) or game:GetService("CoreGui")
	end)
	if not ok or not gui.Parent then
		gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	end
	return gui
end

--// ตั้งค่าตัวควบคุมใน Luna จากโค้ด (ลองแบบ table ก่อน ถ้าไม่ได้ลองแบบค่าเดี่ยว)
local function syncLuna(control, settings, fallback)
	if not control then
		return
	end
	local ok = pcall(function()
		control:Set(settings)
	end)
	if not ok then
		pcall(function()
			control:Set(fallback)
		end)
	end
end

--// อัปเดตหน้าตาปุ่มลอยทั้ง 3 แผง (สถานะ ON/OFF + ตัวเลข)
local function setButtonState(button, label, on)
	if button then
		button.Text = label .. (on and ": ON" or ": OFF")
		button.BackgroundColor3 = on and COLORS.On or COLORS.Off
	end
end

local function refreshFloating()
	setButtonState(flyButton, "Fly", wantFly)
	setButtonState(espButton, "ESP", espGui ~= nil)
	setButtonState(aimButton, "Aim", aimEnabled)
	setButtonState(fastButton, "Fast", fastEnabled)
	if speedLabel then
		speedLabel.Text = "SPD " .. tostring(math.floor(speed + 0.5))
	end
	if fovLabel then
		fovLabel.Text = "FOV " .. tostring(math.floor(aimFov + 0.5))
	end
end

--// ทิศทางที่ผู้เล่นกดเดิน (อิงกล้อง รวมการเงย/ก้ม)
local function getMoveDirection(humanoid, camCF)
	if ControlModule then
		local ok, moveVector = pcall(ControlModule.GetMoveVector, ControlModule)
		if ok and typeof(moveVector) == "Vector3" then
			return camCF.RightVector * moveVector.X - camCF.LookVector * moveVector.Z
		end
	end
	return humanoid.MoveDirection -- แผนสำรอง (แนวราบอย่างเดียว)
end

--// ลบของที่ใช้บิน (ไม่แตะสถานะ Humanoid)
local function releaseFly()
	flying = false
	if stepConnection then
		stepConnection:Disconnect()
		stepConnection = nil
	end
	if linearVelocity then
		linearVelocity:Destroy()
		linearVelocity = nil
	end
	if alignOrientation then
		alignOrientation:Destroy()
		alignOrientation = nil
	end
	if attachment then
		attachment:Destroy()
		attachment = nil
	end
end

--// ลูปบินทุกเฟรม
local function onStep(dt)
	local character = LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera

	if not (humanoid and root and camera and humanoid.Health > 0 and linearVelocity
		and linearVelocity.Parent == root) then
		-- ตัวละครตาย/เปลี่ยน → หยุดชั่วคราว (CharacterAdded จะเริ่มบินใหม่ให้เอง)
		releaseFly()
		return
	end

	local camCF = camera.CFrame
	local direction = getMoveDirection(humanoid, camCF)

	if not UserInputService:GetFocusedTextBox() then
		if isAnyKeyDown(CONFIG.UpKeys) then
			direction = direction + UP
		end
		if isAnyKeyDown(CONFIG.DownKeys) then
			direction = direction - UP
		end
	end

	if direction.Magnitude > 1 then
		direction = direction.Unit
	end

	-- เร่ง/หยุดแบบนุ่ม ๆ
	local alpha = 1 - math.exp(-CONFIG.Smoothness * dt)
	velocity = velocity:Lerp(direction * speed, alpha)
	linearVelocity.VectorVelocity = velocity

	-- หันตัวละครตามทิศกล้อง (แนวราบ)
	local look = camCF.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > 0.05 then
		alignOrientation.CFrame = CFrame.lookAt(Vector3.zero, flat)
	end
end

local function startFly()
	local character = LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not (humanoid and root and humanoid.Health > 0) then
		return false
	end

	releaseFly()

	attachment = Instance.new("Attachment")
	attachment.Name = "FlyAttachment"
	attachment.Parent = root

	linearVelocity = Instance.new("LinearVelocity")
	linearVelocity.Name = "FlyVelocity"
	linearVelocity.Attachment0 = attachment
	linearVelocity.RelativeTo = Enum.ActuatorRelativeTo.World
	linearVelocity.MaxForce = math.huge
	linearVelocity.VectorVelocity = Vector3.zero
	linearVelocity.Parent = root

	alignOrientation = Instance.new("AlignOrientation")
	alignOrientation.Name = "FlyOrientation"
	alignOrientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
	alignOrientation.Attachment0 = attachment
	alignOrientation.MaxTorque = math.huge
	alignOrientation.Responsiveness = 60
	alignOrientation.CFrame = root.CFrame.Rotation
	alignOrientation.Parent = root

	humanoid.PlatformStand = true
	velocity = root.AssemblyLinearVelocity
	flying = true
	stepConnection = RunService.RenderStepped:Connect(safeLoop("fly", onStep))
	return true
end

local function stopFly()
	local wasFlying = flying
	local character = LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")

	releaseFly()

	if root and wasFlying then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
	if humanoid and (wasFlying or humanoid.PlatformStand) then
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

--// เปิด/ปิดบิน (fromUI = true เมื่อสั่งจากสวิตช์ใน GUI)
local setFly

local function onToggleChanged(value)
	if syncing then
		return
	end
	setFly(value, true)
end

local function syncToggle(state)
	if not FlyToggle then
		return
	end
	syncing = true
	local ok = pcall(function()
		FlyToggle:Set({
			Name = "Fly",
			Description = "Turn flight on / off",
			CurrentValue = state,
			Callback = onToggleChanged,
		})
	end)
	if not ok then
		pcall(function()
			FlyToggle:Set(state)
		end)
	end
	syncing = false
end

setFly = function(state, fromUI)
	state = (state == true)
	wantFly = state
	if state then
		if not flying then
			startFly()
		end
	else
		stopFly()
	end
	refreshFloating()
	if not fromUI then
		syncToggle(state)
	end
end

--// ความเร็ว (fromUI = true เมื่อสั่งจากสไลเดอร์ใน Luna)
local function onSpeedSlider(value)
	local v = tonumber(value)
	if v then
		speed = math.clamp(v, CONFIG.MinSpeed, CONFIG.MaxSpeed)
		refreshFloating()
	end
end

local function syncSlider(value)
	if not SpeedSlider then
		return
	end
	local ok = pcall(function()
		SpeedSlider:Set({
			Name = "Fly Speed",
			Range = { CONFIG.MinSpeed, CONFIG.MaxSpeed },
			Increment = 5,
			CurrentValue = value,
			Callback = onSpeedSlider,
		})
	end)
	if not ok then
		pcall(function()
			SpeedSlider:Set(value)
		end)
	end
end

local function changeSpeed(delta)
	speed = math.clamp(speed + delta, CONFIG.MinSpeed, CONFIG.MaxSpeed)
	refreshFloating()
	syncSlider(speed)
end

--// ---------------------------------------------------------------
--// ESP: เส้นจากกลางจอไปหาผู้เล่นทุกคน
--// ---------------------------------------------------------------
local function removeEspLine(player)
	local line = espLines[player]
	if line then
		line:Destroy()
		espLines[player] = nil
	end
end

local function getEspLine(player)
	local line = espLines[player]
	if line and line.Parent then
		return line
	end
	line = Instance.new("Frame")
	line.Name = "ESP_" .. player.Name
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.BorderSizePixel = 0
	line.BackgroundColor3 = CONFIG.ESPColor
	line.Visible = false
	line.Parent = espGui
	espLines[player] = line
	return line
end

local function onEspStep()
	local camera = workspace.CurrentCamera
	if not (camera and espGui) then
		return
	end
	local center = camera.ViewportSize / 2

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local drawn = false

			if root and not (humanoid and humanoid.Health <= 0) then
				local point = camera:WorldToViewportPoint(root.Position)
				if point.Z > 0 then -- อยู่ด้านหน้ากล้อง
					local delta = Vector2.new(point.X, point.Y) - center
					local dist = delta.Magnitude
					if dist > 1 then
						if dist > 4000 then
							delta = delta.Unit * 4000
							dist = 4000
						end
						local line = getEspLine(player)
						line.Size = UDim2.fromOffset(dist, CONFIG.ESPThickness)
						line.Position = UDim2.fromOffset(center.X + delta.X / 2, center.Y + delta.Y / 2)
						line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
						if CONFIG.ESPUseTeamColor and player.Team then
							line.BackgroundColor3 = player.TeamColor.Color
						else
							line.BackgroundColor3 = CONFIG.ESPColor
						end
						line.Visible = true
						drawn = true
					end
				end
			end

			if not drawn then
				local line = espLines[player]
				if line then
					line.Visible = false
				end
			end
		end
	end
end

local function stopESP()
	pcall(function()
		RunService:UnbindFromRenderStep(ESP_BIND_NAME)
	end)
	if espGui then
		espGui:Destroy()
		espGui = nil
	end
	table.clear(espLines)
end

local function startESP()
	if espGui then
		return
	end
	espGui = createGui("FlyHub_ESP", 50)
	-- รันหลังกล้องอัปเดต เพื่อไม่ให้เส้นหน่วง
	RunService:BindToRenderStep(ESP_BIND_NAME, Enum.RenderPriority.Camera.Value + 1, safeLoop("esp", onEspStep))
end

local setESP

local function onEspToggle(value)
	setESP(value == true, true)
end

setESP = function(state, fromUI)
	state = (state == true)
	if state then
		startESP()
	else
		stopESP()
	end
	refreshFloating()
	if not fromUI then
		syncLuna(ESPToggle, {
			Name = "ESP Lines",
			Description = "Draw a line from screen center to every player",
			CurrentValue = state,
			Callback = onEspToggle,
		}, state)
	end
end

connections[#connections + 1] = Players.PlayerRemoving:Connect(removeEspLine)

--// ---------------------------------------------------------------
--// Silent Aim: ไม่หมุนกล้อง แต่ปลอมค่า Mouse.Hit / Mouse.Target ให้ชี้ไปที่เป้าหมาย
--// + แก้อาร์กิวเมนต์ตำแหน่งของ RemoteEvent สกิล (FireServer) ให้ชี้ไปที่เป้าหมาย
--// (ต้องใช้ executor ที่มี hookmetamethod  หรือ getrawmetatable + setreadonly)
--// ---------------------------------------------------------------
local AimState = env.__FlyHubAim
if not AimState then
	AimState = { active = false, pos = Vector3.zero, part = nil, debug = false }
	env.__FlyHubAim = AimState
end

AimState.captured = AimState.captured or {}

--// hook ทำงานเมื่อ active หรือ debug เป็นจริง (debug ใช้เป็นตัว "ปลุก hook")
local function refreshWake()
	AimState.debug = (AimState.log == true) or (AimState.capture == true)
end

local HOOK_VERSION = 2
local debugLast = {}

--// พิมพ์ log (กันสแปม: แต่ละหัวข้อพิมพ์ไม่เกินทุก 0.4 วินาที)
local function dbg(tag, text)
	local now = os.clock()
	if now - (debugLast[tag] or 0) >= 0.4 then
		debugLast[tag] = now
		print("[AimDebug] " .. text)
	end
end

local function hookMeta(metaName, fn)
	local wrapped = newcclosure and newcclosure(fn) or fn
	if hookmetamethod then
		return hookmetamethod(game, metaName, wrapped)
	end
	local mt = getrawmetatable(game)
	local old = mt[metaName]
	setreadonly(mt, false)
	mt[metaName] = wrapped
	setreadonly(mt, true)
	return old
end

--// ตัวทำงานจริงของ hook (ถูกแทนที่ใหม่ทุกครั้งที่รันสคริปต์ จึงอัปเดตได้โดยไม่ต้อง rejoin)
local function setupAimImpl()
	local state = AimState
	local mouse = LocalPlayer:GetMouse()
	local isCaller = checkcaller or function()
		return false
	end

	local uis = game:GetService("UserInputService")

	--// remote ที่อยู่ในตัวละคร/อาวุธที่ถืออยู่ (สกิลของดาบ/ผลมักยิงผ่าน remote ในอาวุธ)
	local function isToolRemote(remote)
		local character = LocalPlayer.Character
		if not character then
			return false
		end
		local p = remote.Parent
		for _ = 1, 3 do
			if p == nil then
				return false
			end
			if p == character then
				return true
			end
			p = p.Parent
		end
		return false
	end

	local function faceTarget()
		local character = LocalPlayer.Character
		local root = character.HumanoidRootPart
		local pos = root.Position
		root.CFrame = CFrame.lookAt(pos, Vector3.new(state.pos.X, pos.Y, state.pos.Z))
	end

	env.__FlyHubAimIndex = function(old, self, key)
		if self == mouse and not isCaller() then
			if key == "Hit" or key == "Target" or key == "X" or key == "Y" or key == "UnitRay" then
				if state.log then
					dbg("mouse", "game read Mouse." .. key .. " (active=" .. tostring(state.active) .. ")")
				end
				if state.active then
					if key == "Hit" then
						return CFrame.new(state.pos)
					elseif key == "Target" then
						return state.part
					elseif key == "X" and state.screen then
						return state.screen.X
					elseif key == "Y" and state.screen then
						return state.screen.Y - (state.inset or 0)
					elseif key == "UnitRay" and state.camPos then
						return Ray.new(state.camPos, (state.pos - state.camPos).Unit)
					end
				end
			end
		end
		return old(self, key)
	end

	env.__FlyHubAimNamecall = function(old, self, ...)
		local method = getnamecallmethod()

		-- เกมอ่านตำแหน่งเมาส์ตรง ๆ จาก UserInputService
		if method == "GetMouseLocation" then
			if state.active and state.screen and self == uis and not isCaller() then
				if state.log then
					dbg("mouseloc", "game read GetMouseLocation (spoofed)")
				end
				return state.screen
			end
			return old(self, ...)
		end

		if (method == "FireServer" or method == "InvokeServer") and not isCaller() then
			local args = table.pack(...)
			local name = tostring(self.Name)

			if state.capture and not state.replaying and method == "FireServer" then
				local kind = CONFIG.FastAttackRemotes[name]
				if kind then
					state.captured[kind] = { remote = self, args = args }
				end
			end

			-- Silent Aim: หา "อาร์กิวเมนต์ตำแหน่ง" แรก
			local firstPos = nil
			for i = 1, args.n do
				local t = typeof(args[i])
				if t == "Vector3" or t == "CFrame" then
					firstPos = i
					break
				end
			end

			-- remote สกิล = ชื่ออยู่ในรายการ AimRemoteNames หรืออยู่ในอาวุธ/ตัวละครที่ถือ (ปิดได้ที่ toolRemotes)
			local named = CONFIG.AimRemoteNames[name] == true
			local toolRemote = (not named) and state.toolRemotes ~= false and isToolRemote(self)
			local skillLike = named or toolRemote
			local redirect = state.active and skillLike and firstPos ~= nil

			if state.active and skillLike then
				state.lastSkill = { name = name, pos = firstPos ~= nil, redirected = redirect, t = os.clock() }
				if state.face then
					pcall(faceTarget)
				end
			end

			if firstPos and state.log then
				local types = {}
				for i = 1, args.n do
					types[i] = typeof(args[i])
				end
				dbg("remote_" .. name, string.format("%s %s(%s) active=%s skillLike=%s redirected=%s",
					method, name, table.concat(types, ", "), tostring(state.active), tostring(skillLike), tostring(redirect)))
			end

			if redirect then
				if typeof(args[firstPos]) == "CFrame" then
					args[firstPos] = CFrame.new(state.pos)
				else
					args[firstPos] = state.pos
				end
				if setnamecallmethod then
					setnamecallmethod(method)
				end
				return old(self, table.unpack(args, 1, args.n))
			end

			if setnamecallmethod then
				setnamecallmethod(method)
			end
		end
		return old(self, ...)
	end
end

local function installAimHook()
	if not (hookmetamethod or (getrawmetatable and setreadonly)) then
		return false
	end

	setupAimImpl()

	local ok = true
	if env.__FlyHubIndexHooked ~= HOOK_VERSION then
		ok = pcall(function()
			local oldIndex
			oldIndex = hookMeta("__index", function(self, key)
				local st = env.__FlyHubAim
				if st and (st.active or st.debug) then
					local impl = env.__FlyHubAimIndex
					if impl then
						return impl(oldIndex, self, key)
					end
				end
				return oldIndex(self, key)
			end)
		end)
		if ok then
			env.__FlyHubIndexHooked = HOOK_VERSION
		end
	end

	if getnamecallmethod and env.__FlyHubNamecallHooked ~= HOOK_VERSION then
		local ncOk = pcall(function()
			local oldNamecall
			oldNamecall = hookMeta("__namecall", function(self, ...)
				local st = env.__FlyHubAim
				if st and (st.active or st.debug) then
					local impl = env.__FlyHubAimNamecall
					if impl then
						return impl(oldNamecall, self, ...)
					end
				end
				return oldNamecall(self, ...)
			end)
		end)
		if ncOk then
			env.__FlyHubNamecallHooked = HOOK_VERSION
		else
			warn("[Fly] hook __namecall ไม่สำเร็จ — จะแก้ได้เฉพาะ Mouse.Hit")
		end
	elseif not getnamecallmethod then
		warn("[Fly] executor ไม่มี getnamecallmethod — จะแก้ได้เฉพาะ Mouse.Hit")
	end

	return ok
end

local function refreshAim()
	if fovCircle then
		fovCircle.Visible = aimEnabled and aimShowFov
		fovCircle.Size = UDim2.fromOffset(aimFov * 2, aimFov * 2)
	end
	refreshFloating()
end

local function createFovCircle()
	aimGui = createGui("FlyHub_Aim", 60)

	fovCircle = Instance.new("Frame")
	fovCircle.Name = "FOV"
	fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
	fovCircle.Position = UDim2.fromScale(0.5, 0.5) -- กลางจอ
	fovCircle.BackgroundTransparency = 1
	fovCircle.BorderSizePixel = 0
	fovCircle.Visible = false

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = fovCircle

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = CONFIG.AimFovColor
	stroke.Parent = fovCircle

	aimStatus = Instance.new("TextLabel")
	aimStatus.Name = "Status"
	aimStatus.AnchorPoint = Vector2.new(0.5, 0)
	aimStatus.Position = UDim2.new(0.5, 0, 1, 6)
	aimStatus.Size = UDim2.fromOffset(380, 18)
	aimStatus.BackgroundTransparency = 1
	aimStatus.Font = Enum.Font.GothamBold
	aimStatus.TextSize = 13
	aimStatus.TextColor3 = Color3.new(1, 1, 1)
	aimStatus.TextStrokeTransparency = 0.5
	aimStatus.Text = "No target in FOV"
	aimStatus.Parent = fovCircle

	fovCircle.Parent = aimGui
	refreshAim()
end

--// หาเป้าหมาย: ผู้เล่น/มอนสเตอร์ที่ใกล้กลางจอที่สุดและอยู่ในวง FOV
local function updateAim()
	local camera = workspace.CurrentCamera
	if not (aimEnabled and camera) then
		AimState.active = false
		AimState.part = nil
		return
	end

	local center = camera.ViewportSize / 2
	local localTeam = LocalPlayer.Team
	local bestPart, bestDist, bestName = nil, aimFov, nil

	local function consider(character, label)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local part = character:FindFirstChild(CONFIG.AimPart) or character:FindFirstChild("HumanoidRootPart")
		if not (humanoid and part and humanoid.Health > 0) then
			return
		end
		local point = camera:WorldToViewportPoint(part.Position)
		if point.Z <= 0 then
			return
		end
		local dist = (Vector2.new(point.X, point.Y) - center).Magnitude
		if dist <= bestDist then
			bestDist = dist
			bestPart = part
			bestName = label
		end
	end

	if aimTargetPlayers then
		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LocalPlayer and not (aimTeamCheck and localTeam and player.Team == localTeam) then
				local character = player.Character
				if character then
					consider(character, player.Name)
				end
			end
		end
	end

	if aimTargetNpcs then
		local folder = workspace:FindFirstChild(CONFIG.AimEnemyFolder)
		if folder then
			for _, model in ipairs(folder:GetChildren()) do
				consider(model, model.Name)
			end
		end
	end

	if bestPart then
		AimState.part = bestPart
		AimState.pos = bestPart.Position + bestPart.AssemblyLinearVelocity * CONFIG.AimPrediction
		AimState.active = true
		local sp = camera:WorldToViewportPoint(AimState.pos)
		AimState.screen = Vector2.new(sp.X, sp.Y)
		AimState.camPos = camera.CFrame.Position
		if not AimState.inset then
			local okI, inset = pcall(function()
				return game:GetService("GuiService"):GetGuiInset().Y
			end)
			AimState.inset = okI and inset or 0
		end
	else
		AimState.active = false
		AimState.part = nil
	end

	if aimStatus then
		local text = bestName and ("Target: " .. bestName) or "No target in FOV"
		local skill = AimState.lastSkill
		if skill and os.clock() - skill.t < 4 then
			if skill.redirected then
				text = text .. "  |  skill " .. skill.name .. ": aimed"
			elseif skill.pos then
				text = text .. "  |  skill " .. skill.name .. ": not redirected"
			else
				text = text .. "  |  skill " .. skill.name .. ": no position arg"
			end
		end
		if aimStatus.Text ~= text then
			aimStatus.Text = text
		end
	end
end

local setAim, setFov

local function onAimToggle(value)
	setAim(value == true, true)
end

local function onFovSlider(value)
	setFov(value, true)
end

local function aimToggleSettings(state)
	return {
		Name = "Silent Aim",
		Description = "Aim at the nearest player inside the FOV circle",
		CurrentValue = state,
		Callback = onAimToggle,
	}
end

setAim = function(state, fromUI)
	state = (state == true)
	if state and not installAimHook() then
		warn("[Fly] executor ไม่รองรับ hookmetamethod/newcclosure/checkcaller — Silent Aim ใช้ไม่ได้")
		notify("Silent Aim", "Executor not supported (needs hookmetamethod)")
		aimEnabled = false
		AimState.active = false
		AimState.part = nil
		refreshAim()
		syncLuna(AimToggle, aimToggleSettings(false), false)
		return
	end
	aimEnabled = state
	if not state then
		AimState.active = false
		AimState.part = nil
	end
	refreshAim()
	if not fromUI then
		syncLuna(AimToggle, aimToggleSettings(state), state)
	end
end

setFov = function(value, fromUI)
	local v = tonumber(value)
	if not v then
		return
	end
	aimFov = math.clamp(v, CONFIG.AimMinFov, CONFIG.AimMaxFov)
	refreshAim()
	if not fromUI then
		syncLuna(FovSlider, {
			Name = "FOV Radius",
			Range = { CONFIG.AimMinFov, CONFIG.AimMaxFov },
			Increment = 5,
			CurrentValue = aimFov,
			Callback = onFovSlider,
		}, aimFov)
	end
end

local function setDebug(state)
	AimState.log = (state == true)
	refreshWake()
	if AimState.log then
		if not installAimHook() then
			warn("[Fly] executor ไม่รองรับ hook — Debug Log ใช้ไม่ได้")
			AimState.log = false
			refreshWake()
			return
		end
		print("[AimDebug] ON — ลองกดใช้สกิล แล้วดูบรรทัด [AimDebug] ใน Developer Console (พิมพ์ /console ในแชท)")
	end
end

local function stopAim()
	aimEnabled = false
	AimState.log = false
	refreshWake()
	AimState.active = false
	AimState.part = nil
	if aimGui then
		aimGui:Destroy()
		aimGui = nil
		fovCircle = nil
		aimStatus = nil
	end
end

connections[#connections + 1] = RunService.RenderStepped:Connect(safeLoop("aim", updateAim))

--// ---------------------------------------------------------------
--// Fast Attack: ตีถี่อัตโนมัติใส่มอน (workspace.Enemies) และผู้เล่น (workspace.Characters)
--// ใช้ RE/RegisterAttack + RE/RegisterHit จาก ReplicatedStorage.Modules.Net โดยตรง
--// (และมีระบบสำรองจาก hook ถ้าเกมใช้ชื่ออื่น)
--// ---------------------------------------------------------------
local fastConnection
local fastLast = 0
local fastSwingLast = 0
local fastStatusText = ""
local netAttackRemote, netHitRemote

local function setFastStatus(text)
	if fastStatus and fastStatusText ~= text then
		fastStatusText = text
		fastStatus.Text = text
	end
end

local function resolveNetRemotes()
	if netAttackRemote and netAttackRemote.Parent and netHitRemote and netHitRemote.Parent then
		return netAttackRemote, netHitRemote
	end
	local ok, atk, hit = pcall(function()
		local modules = ReplicatedStorage:FindFirstChild("Modules")
		local net = modules and modules:FindFirstChild("Net")
		if not net then
			return nil, nil
		end
		return net:FindFirstChild("RE/RegisterAttack"), net:FindFirstChild("RE/RegisterHit")
	end)
	if ok and atk and hit then
		netAttackRemote = atk
		netHitRemote = hit
		return atk, hit
	end
	return nil, nil
end

local function retargetArgs(value, enemy, part, depth)
	local t = typeof(value)
	if t == "Instance" then
		if value:IsA("BasePart") then
			return part
		elseif value:IsA("Model") then
			return enemy
		end
		return value
	elseif t == "table" and depth < 4 then
		local copy = {}
		for k, v in pairs(value) do
			copy[k] = retargetArgs(v, enemy, part, depth + 1)
		end
		return copy
	end
	return value
end

local function collectFastTargets(rootPos)
	local targets = {}
	local range = CONFIG.FastAttackRange

	if fastTargetNpcs then
		local folder = workspace:FindFirstChild(CONFIG.AimEnemyFolder)
		if folder then
			for _, enemy in ipairs(folder:GetChildren()) do
				local hum = enemy:FindFirstChildOfClass("Humanoid")
				local part = enemy:FindFirstChild("HumanoidRootPart") or enemy:FindFirstChild("Head")
				if hum and part and hum.Health > 0 then
					local dist = (part.Position - rootPos).Magnitude
					if dist <= range then
						targets[#targets + 1] = { model = enemy, part = part, dist = dist }
					end
				end
			end
		end
	end

	if fastTargetPlayers then
		local localTeam = LocalPlayer.Team
		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LocalPlayer and not (fastTeamCheck and localTeam and player.Team == localTeam) then
				local char = player.Character
				if char then
					local hum = char:FindFirstChildOfClass("Humanoid")
					local part = char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Head")
					if hum and part and hum.Health > 0 then
						local dist = (part.Position - rootPos).Magnitude
						if dist <= range then
							targets[#targets + 1] = { model = char, part = part, dist = dist }
						end
					end
				end
			end
		end
	end

	table.sort(targets, function(a, b)
		return a.dist < b.dist
	end)
	return targets
end

local function fastStep()
	local now = os.clock()
	if now - fastLast < CONFIG.FastAttackInterval then
		return
	end

	local character = LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not (humanoid and root and humanoid.Health > 0 and tool) then
		setFastStatus("Hold weapon")
		return
	end

	local targets = collectFastTargets(root.Position)
	if #targets == 0 then
		setFastStatus("No target")
		return
	end

	local count = math.min(#targets, CONFIG.FastAttackMaxTargets)
	local atk, hit = resolveNetRemotes()

	if atk and hit then
		fastLast = now
		if fastAutoSwing and now - fastSwingLast >= 0.25 then
			fastSwingLast = now
			pcall(function()
				tool:Activate()
			end)
		end

		local bladeHits = {}
		for i = 1, count do
			bladeHits[i] = { targets[i].model, targets[i].part }
		end

		pcall(function()
			atk:FireServer(0)
			hit:FireServer(targets[1].part, bladeHits)
		end)
		setFastStatus("Hit " .. tostring(count))
		return
	end

	-- แผนสำรอง: ใช้ remote ที่จับได้จาก hook
	local hitTemplate = AimState.captured.hit
	if not hitTemplate then
		setFastStatus("Tap attack 1x")
		return
	end

	fastLast = now
	AimState.replaying = true
	local atkTemplate = AimState.captured.attack
	if atkTemplate then
		pcall(function()
			atkTemplate.remote:FireServer(table.unpack(atkTemplate.args, 1, atkTemplate.args.n))
		end)
	end
	for i = 1, count do
		local args = hitTemplate.args
		local out = { n = args.n }
		for j = 1, args.n do
			out[j] = retargetArgs(args[j], targets[i].model, targets[i].part, 0)
		end
		pcall(function()
			hitTemplate.remote:FireServer(table.unpack(out, 1, out.n))
		end)
	end
	AimState.replaying = false
	setFastStatus("Hit " .. tostring(count))
end

local setFast

local function onFastToggle(value)
	setFast(value == true, true)
end

local function fastToggleSettings(state)
	return {
		Name = "Fast Attack",
		Description = "Auto fast attack nearby enemies / players (hold a weapon)",
		CurrentValue = state,
		Callback = onFastToggle,
	}
end

setFast = function(state, fromUI)
	state = (state == true)
	fastEnabled = state

	local atk, hit = resolveNetRemotes()
	if state and not (atk and hit) then
		if installAimHook() then
			AimState.capture = true
			refreshWake()
		end
	else
		AimState.capture = false
		refreshWake()
	end

	setFastStatus(state and "ready" or "off")

	if state then
		if not fastConnection then
			fastConnection = RunService.Heartbeat:Connect(safeLoop("fastattack", fastStep))
		end
	elseif fastConnection then
		fastConnection:Disconnect()
		fastConnection = nil
	end

	refreshFloating()
	if not fromUI then
		syncLuna(FastToggle, fastToggleSettings(state), state)
	end
end

local function stopFast()
	fastEnabled = false
	AimState.capture = false
	AimState.replaying = false
	refreshWake()
	if fastConnection then
		fastConnection:Disconnect()
		fastConnection = nil
	end
end

--// ---------------------------------------------------------------
--// ปุ่มลอย (ลากย้ายได้ / แตะเพื่อเปิด-ปิดบิน / +- ความเร็ว)
--// ---------------------------------------------------------------
local function makeDraggable(handle, target, onClick)
	local activeInput, startInputPos, startAbs, moved

	local function isSame(input)
		return input == activeInput
			or (activeInput.UserInputType == Enum.UserInputType.MouseButton1
				and input.UserInputType == Enum.UserInputType.MouseButton1)
	end

	handle.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if activeInput then
			return
		end
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			activeInput = input
			startInputPos = input.Position
			startAbs = target.AbsolutePosition
			moved = false
		end
	end)

	connections[#connections + 1] = UserInputService.InputChanged:Connect(function(input)
		if not activeInput then
			return
		end
		local isMouseDrag = activeInput.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		if input ~= activeInput and not isMouseDrag then
			return -- นิ้ว/เมาส์อื่น (เช่น นิ้วที่ใช้จอยสติ๊ก) ไม่เกี่ยว
		end

		local delta = Vector2.new(input.Position.X - startInputPos.X, input.Position.Y - startInputPos.Y)
		if not moved and delta.Magnitude > 8 then
			moved = true
		end
		if moved and floatGui then
			local screen = floatGui.AbsoluteSize
			local size = target.AbsoluteSize
			local x = math.clamp(startAbs.X + delta.X, 0, math.max(0, screen.X - size.X))
			local y = math.clamp(startAbs.Y + delta.Y, 0, math.max(0, screen.Y - size.Y))
			target.Position = UDim2.fromOffset(x, y)
		end
	end)

	connections[#connections + 1] = UserInputService.InputEnded:Connect(function(input)
		if not activeInput or not isSame(input) then
			return
		end
		local wasMoved = moved
		activeInput = nil
		if not wasMoved and onClick then
			onClick()
		end
	end)
end

local function addCorner(instance, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
end

local function newButton(parent, text, position, size)
	local button = Instance.new("TextButton")
	button.Text = text
	button.Font = Enum.Font.GothamBold
	button.TextSize = 18
	button.TextColor3 = Color3.new(1, 1, 1)
	button.BackgroundColor3 = COLORS.Button
	button.BorderSizePixel = 0
	button.AutoButtonColor = true
	button.Position = position
	button.Size = size
	addCorner(button, 8)
	button.Parent = parent
	return button
end

local function createPanel(name, height, yOffset, xOffset)
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.Active = true
	panel.Size = UDim2.fromOffset(148, height)
	panel.Position = UDim2.new(0, xOffset or 16, 0.12, yOffset)
	panel.BackgroundColor3 = COLORS.Panel
	panel.BackgroundTransparency = 0.1
	panel.BorderSizePixel = 0
	addCorner(panel, 12)
	panel.Parent = floatGui
	makeDraggable(panel, panel) -- ลากจากพื้นหลังแผงก็ย้ายได้
	return panel
end

--// ปุ่มหลัก: แตะ = สลับ ON/OFF, ลาก = ย้ายแผง
local function addMainButton(panel, onClick)
	local button = newButton(panel, "", UDim2.fromOffset(8, 8), UDim2.fromOffset(132, 40))
	makeDraggable(button, panel, onClick)
	return button
end

--// แถว  [-]  ตัวเลข  [+]  (คืนค่า label ตัวเลข)
local function addStepper(panel, onMinus, onPlus)
	local minusButton = newButton(panel, "-", UDim2.fromOffset(8, 56), UDim2.fromOffset(32, 32))
	minusButton.Activated:Connect(onMinus)

	local label = Instance.new("TextLabel")
	label.Active = true
	label.Position = UDim2.fromOffset(44, 56)
	label.Size = UDim2.fromOffset(60, 32)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 14
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = ""
	label.Parent = panel
	makeDraggable(label, panel) -- ลากจากตัวเลขก็ย้ายได้

	local plusButton = newButton(panel, "+", UDim2.fromOffset(108, 56), UDim2.fromOffset(32, 32))
	plusButton.Activated:Connect(onPlus)

	return label
end

local function createFloatingPanels()
	floatGui = createGui("FlyHub_Float", 1000)

	-- 1) Fly: เปิด/ปิดบิน + ความเร็ว
	local flyPanel = createPanel("FlyPanel", 96, 0)
	flyButton = addMainButton(flyPanel, function()
		setFly(not wantFly, false)
	end)
	speedLabel = addStepper(flyPanel, function()
		changeSpeed(-CONFIG.SpeedStep)
	end, function()
		changeSpeed(CONFIG.SpeedStep)
	end)

	-- 2) ESP: เปิด/ปิดเส้น
	local espPanel = createPanel("ESPPanel", 56, 108)
	espButton = addMainButton(espPanel, function()
		setESP(espGui == nil, false)
	end)

	-- 3) Silent Aim: เปิด/ปิด + FOV
	local aimPanel = createPanel("AimPanel", 96, 176)
	aimButton = addMainButton(aimPanel, function()
		setAim(not aimEnabled, false)
	end)
	fovLabel = addStepper(aimPanel, function()
		setFov(aimFov - CONFIG.AimFovStep, false)
	end, function()
		setFov(aimFov + CONFIG.AimFovStep, false)
	end)

	-- 4) Fast Attack: เปิด/ปิด (คอลัมน์ขวา)
	local fastPanel = createPanel("FastPanel", 84, 0, 172)
	fastButton = addMainButton(fastPanel, function()
		setFast(not fastEnabled, false)
	end)

	fastStatus = Instance.new("TextLabel")
	fastStatus.Active = true
	fastStatus.Position = UDim2.fromOffset(8, 52)
	fastStatus.Size = UDim2.fromOffset(132, 26)
	fastStatus.BackgroundTransparency = 1
	fastStatus.Font = Enum.Font.Gotham
	fastStatus.TextSize = 11
	fastStatus.TextWrapped = true
	fastStatus.TextColor3 = Color3.fromRGB(200, 200, 210)
	fastStatus.Text = "off"
	fastStatus.Parent = fastPanel
	makeDraggable(fastStatus, fastPanel)

	floatPanels.fly = flyPanel
	floatPanels.esp = espPanel
	floatPanels.aim = aimPanel
	floatPanels.fast = fastPanel

	refreshFloating()
end

--// ปุ่มลัด (PC)
connections[#connections + 1] = UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or input.KeyCode ~= CONFIG.ToggleKey then
		return
	end
	setFly(not wantFly, false)
	notify("Fly", wantFly and "Fly: ON" or "Fly: OFF")
end)

--// เกิดใหม่หลังตาย → ถ้ายังเปิดสวิตช์อยู่ ให้บินต่อ
connections[#connections + 1] = LocalPlayer.CharacterAdded:Connect(function(character)
	releaseFly()
	if not wantFly then
		return
	end
	local humanoid = character:WaitForChild("Humanoid", 10)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	task.wait(0.3)
	if wantFly and humanoid and root and LocalPlayer.Character == character then
		startFly()
	end
end)

--// ล้างตัวเองเมื่อรันสคริปต์ซ้ำ
env.__FlyLunaCleanup = function()
	wantFly = false
	stopFly()
	stopESP()
	stopAim()
	stopFast()
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	if floatGui then
		floatGui:Destroy()
		floatGui = nil
	end
	if Luna then
		pcall(function()
			Luna:Destroy()
		end)
	end
end

print("[Hub] version " .. HUB_VERSION)

--// รายงานความสามารถของ executor (ดูใน /console ถ้า Aim ไม่ทำงาน)
print(string.format("[Hub] executor: hookmetamethod=%s getrawmetatable=%s setreadonly=%s getnamecallmethod=%s checkcaller=%s newcclosure=%s",
	tostring(hookmetamethod ~= nil), tostring(getrawmetatable ~= nil), tostring(setreadonly ~= nil),
	tostring(getnamecallmethod ~= nil), tostring(checkcaller ~= nil), tostring(newcclosure ~= nil)))

--// สร้างปุ่มลอยก่อน (ใช้ได้แม้โหลด Luna ไม่สำเร็จ)
createFloatingPanels()
createFovCircle()

--// โหลด Luna UI (ลองหลายลิงก์เผื่อ branch เปลี่ยน)
--// ทดสอบแบบไม่ใช้ Luna: รัน  getgenv().HubNoLuna = true  ก่อนโหลดสคริปต์ (เหลือแค่ปุ่มลอย)
if env.HubNoLuna then
	print("[Hub] Luna skipped (HubNoLuna = true)")
else
	for _, url in ipairs(LUNA_URLS) do
		local ok, library = pcall(function()
			return loadstring(game:HttpGet(url, true))()
		end)
		if ok and library then
			Luna = library
			break
		end
	end
end

local function buildLunaUI()
	local Window = Luna:CreateWindow({
		Name = "Hub",
		Subtitle = "LocalPlayer",
		LoadingEnabled = false,
		ConfigSettings = {
			ConfigFolder = "FlyHub",
		},
		KeySystem = false,
	})

	--// แท็บ Fly
	local Tab = Window:CreateTab({
		Name = "Fly",
		Icon = "flight",
		ImageSource = "Material",
		ShowTitle = true,
	})

	FlyToggle = Tab:CreateToggle({
		Name = "Fly",
		Description = "Turn flight on / off",
		CurrentValue = false,
		Callback = onToggleChanged,
	}, "FlyToggle")

	SpeedSlider = Tab:CreateSlider({
		Name = "Fly Speed",
		Range = { CONFIG.MinSpeed, CONFIG.MaxSpeed },
		Increment = 5,
		CurrentValue = CONFIG.DefaultSpeed,
		Callback = onSpeedSlider,
	}, "FlySpeed")

	Tab:CreateToggle({
		Name = "Fly Button",
		Description = "Show / hide the floating fly button",
		CurrentValue = true,
		Callback = function(value)
			if floatPanels.fly then
				floatPanels.fly.Visible = (value == true)
			end
		end,
	}, "FlyButtonVisible")

	Tab:CreateLabel({
		Text = "Move: WASD / Joystick (flies where the camera looks)",
		Style = 2,
	})
	Tab:CreateLabel({
		Text = "Up: Space / E   |   Down: Shift / Q   |   Toggle: " .. CONFIG.ToggleKey.Name,
		Style = 2,
	})

	--// แท็บ ESP
	local EspTab = Window:CreateTab({
		Name = "ESP",
		Icon = "visibility",
		ImageSource = "Material",
		ShowTitle = true,
	})

	ESPToggle = EspTab:CreateToggle({
		Name = "ESP Lines",
		Description = "Draw a line from screen center to every player",
		CurrentValue = false,
		Callback = onEspToggle,
	}, "ESPLines")

	EspTab:CreateToggle({
		Name = "ESP Button",
		Description = "Show / hide the floating ESP button",
		CurrentValue = true,
		Callback = function(value)
			if floatPanels.esp then
				floatPanels.esp.Visible = (value == true)
			end
		end,
	}, "ESPButtonVisible")

	EspTab:CreateLabel({
		Text = "Line color = team color (if the game has teams)",
		Style = 2,
	})

	--// แท็บ Aim
	local AimTab = Window:CreateTab({
		Name = "Aim",
		Icon = "my_location",
		ImageSource = "Material",
		ShowTitle = true,
	})

	AimToggle = AimTab:CreateToggle({
		Name = "Silent Aim",
		Description = "Aim at the nearest player inside the FOV circle",
		CurrentValue = false,
		Callback = onAimToggle,
	}, "SilentAim")

	FovSlider = AimTab:CreateSlider({
		Name = "FOV Radius",
		Range = { CONFIG.AimMinFov, CONFIG.AimMaxFov },
		Increment = 5,
		CurrentValue = CONFIG.AimDefaultFov,
		Callback = onFovSlider,
	}, "AimFov")

	AimTab:CreateToggle({
		Name = "Aim Button",
		Description = "Show / hide the floating silent aim button",
		CurrentValue = true,
		Callback = function(value)
			if floatPanels.aim then
				floatPanels.aim.Visible = (value == true)
			end
		end,
	}, "AimButtonVisible")

	AimTab:CreateToggle({
		Name = "Show FOV Circle",
		Description = "Draw the FOV circle at screen center",
		CurrentValue = true,
		Callback = function(value)
			aimShowFov = (value == true)
			refreshAim()
		end,
	}, "AimShowFov")

	AimTab:CreateToggle({
		Name = "Team Check",
		Description = "Ignore players on your team",
		CurrentValue = false,
		Callback = function(value)
			aimTeamCheck = (value == true)
		end,
	}, "AimTeamCheck")

	AimTab:CreateToggle({
		Name = "Target Players",
		Description = "Lock onto other players",
		CurrentValue = true,
		Callback = function(value)
			aimTargetPlayers = (value == true)
		end,
	}, "AimTargetPlayers")

	AimTab:CreateToggle({
		Name = "Target NPCs",
		Description = "Lock onto enemies in workspace." .. CONFIG.AimEnemyFolder,
		CurrentValue = true,
		Callback = function(value)
			aimTargetNpcs = (value == true)
		end,
	}, "AimTargetNpcs")

	AimTab:CreateToggle({
		Name = "Debug Log",
		Description = "Print remote / mouse activity to the console (type /console)",
		CurrentValue = false,
		Callback = function(value)
			setDebug(value == true)
		end,
	}, "AimDebug")

	AimTab:CreateToggle({
		Name = "Redirect Tool Remotes",
		Description = "Also aim skills fired from the weapon's own remote (swords, etc.)",
		CurrentValue = true,
		Callback = function(value)
			AimState.toolRemotes = (value == true)
		end,
	}, "AimToolRemotes")

	AimTab:CreateToggle({
		Name = "Face Target On Skill",
		Description = "Turn your character toward the target when a skill fires (for skills that aim by facing)",
		CurrentValue = false,
		Callback = function(value)
			AimState.face = (value == true)
		end,
	}, "AimFace")

	pcall(function()
		AimTab:CreateInput({
			Name = "Extra Aim Remote Name",
			Description = "Type a remote name from the Debug Log to aim it too",
			PlaceholderText = "remote name",
			CurrentValue = "",
			Numeric = false,
			Enter = true,
			Callback = function(text)
				text = tostring(text or "")
				if text ~= "" then
					CONFIG.AimRemoteNames[text] = true
					print("[Aim] added aim remote: " .. text)
					notify("Silent Aim", "Added remote: " .. text)
				end
			end,
		}, "AimExtraRemote")
	end)

	AimTab:CreateLabel({
		Text = "Target = nearest player/NPC to screen center, inside the circle. Text under the circle shows the current target.",
		Style = 2,
	})

	--// แท็บ Fast Attack
	local FastTab = Window:CreateTab({
		Name = "Fast Attack",
		Icon = "bolt",
		ImageSource = "Material",
		ShowTitle = true,
	})

	FastToggle = FastTab:CreateToggle(fastToggleSettings(false), "FastAttack")

	FastTab:CreateSlider({
		Name = "Attack Interval (ms)",
		Range = { 20, 300 },
		Increment = 10,
		CurrentValue = math.floor(CONFIG.FastAttackInterval * 1000 + 0.5),
		Callback = function(value)
			local ms = tonumber(value)
			if ms then
				CONFIG.FastAttackInterval = ms / 1000
			end
		end,
	}, "FastInterval")

	FastTab:CreateSlider({
		Name = "Attack Range (studs)",
		Range = { 20, 150 },
		Increment = 5,
		CurrentValue = CONFIG.FastAttackRange,
		Callback = function(value)
			local v = tonumber(value)
			if v then
				CONFIG.FastAttackRange = v
			end
		end,
	}, "FastRange")

	FastTab:CreateSlider({
		Name = "Max Targets",
		Range = { 1, 10 },
		Increment = 1,
		CurrentValue = CONFIG.FastAttackMaxTargets,
		Callback = function(value)
			local v = tonumber(value)
			if v then
				CONFIG.FastAttackMaxTargets = math.max(1, math.floor(v + 0.5))
			end
		end,
	}, "FastMaxTargets")

	FastTab:CreateToggle({
		Name = "Target Players (PvP)",
		Description = "Hit nearby players in workspace.Characters",
		CurrentValue = true,
		Callback = function(value)
			fastTargetPlayers = (value == true)
		end,
	}, "FastTargetPlayers")

	FastTab:CreateToggle({
		Name = "Target NPCs",
		Description = "Hit nearby enemies in workspace." .. CONFIG.AimEnemyFolder,
		CurrentValue = true,
		Callback = function(value)
			fastTargetNpcs = (value == true)
		end,
	}, "FastTargetNpcs")

	FastTab:CreateToggle({
		Name = "Team Check",
		Description = "Ignore players on your team",
		CurrentValue = true,
		Callback = function(value)
			fastTeamCheck = (value == true)
		end,
	}, "FastTeamCheck")

	FastTab:CreateToggle({
		Name = "Auto Swing",
		Description = "Trigger tool swing animation automatically",
		CurrentValue = true,
		Callback = function(value)
			fastAutoSwing = (value == true)
		end,
	}, "FastAutoSwing")

	FastTab:CreateToggle({
		Name = "Fast Button",
		Description = "Show / hide the floating fast attack button",
		CurrentValue = true,
		Callback = function(value)
			if floatPanels.fast then
				floatPanels.fast.Visible = (value == true)
			end
		end,
	}, "FastButtonVisible")

	FastTab:CreateLabel({
		Text = "Hold a weapon and turn on Fast Attack. Uses RE/RegisterAttack & RE/RegisterHit automatically.",
		Style = 2,
	})
end

if Luna then
	local okUI, errUI = pcall(buildLunaUI)
	if not okUI then
		warn("[Hub] Luna UI error: " .. tostring(errUI))
	else
		print("[Hub] Luna UI ready")
	end
elseif not env.HubNoLuna then
	warn("[Fly] โหลด Luna UI ไม่สำเร็จ — ใช้ปุ่มลอย หรือปุ่ม " .. CONFIG.ToggleKey.Name .. " เปิด/ปิดบินแทน")
end
