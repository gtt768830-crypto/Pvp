--[[
	Fly + Noclip + ESP + Aim Lock & Silent Aim + Luna UI
	------------------------------------------------------------
	• แท็บ Fly : Fly (กด F บน PC) / Fly Speed / Noclip / Auto Noclip on Fly
	• แท็บ ESP : เส้น + ชื่อ/ทีม/ระยะ เปลี่ยนสีตามทีมของผู้เล่น
	• แท็บ Aim : Aim Lock (ล็อกกล้องที่หัว) + Silent Aim + เลือกส่วนที่เล็ง + เลือกทีม + FOV
	• ปุ่มลอย 3 แผง (ลากย้ายได้อิสระ ซิงก์กับ Luna UI): Fly / ESP / Aim
]]

local CONFIG = {
	-- Fly
	DefaultSpeed = 60,
	MinSpeed     = 20,
	MaxSpeed     = 300,
	SpeedStep    = 20,
	Smoothness   = 12,
	ToggleKey    = Enum.KeyCode.F,
	UpKeys       = { Enum.KeyCode.Space, Enum.KeyCode.E },
	DownKeys     = { Enum.KeyCode.LeftShift, Enum.KeyCode.Q },

	-- ESP
	ESPUseTeamColor = true,
	ESPColor        = Color3.fromRGB(255, 70, 70),
	ESPThickness    = 2,

	-- Aim & Silent Aim
	AimDefaultFov  = 150,
	AimMinFov      = 30,
	AimMaxFov      = 400,
	AimFovStep     = 20,
	AimEnemyFolder = "Enemies",
	AimRemoteNames = { RemoteEvent = true },
	AimPart        = "Head",
	AimPrediction  = 0.08,
	AimFovColor    = Color3.fromRGB(255, 255, 255),

	-- Fast Attack
	FastAttackRange         = 60,
	FastAttackInterval      = 0.12,
	FastAttackWindow        = 1.0,
	FastAttackClickInterval = 0.3,
	FastAttackMaxTargets    = 3,
	FastAttackRemotes       = { ["RE/RegisterAttack"] = "attack", ["RE/RegisterHit"] = "hit" },
	FastAttackAutoDetect    = true,
}

local COLORS = {
	Panel  = Color3.fromRGB(22, 22, 28),
	Button = Color3.fromRGB(55, 55, 65),
	On     = Color3.fromRGB(46, 160, 90),
	Off    = Color3.fromRGB(150, 55, 55),
}

local HUB_VERSION = "2026-12-25 r14"

local LUNA_URLS = {
	"https://raw.githubusercontent.com/Nebula-Softworks/Luna-Interface-Suite/refs/heads/main/source.lua",
	"https://raw.githubusercontent.com/Nebula-Softworks/Luna-Interface-Suite/refs/heads/master/source.lua",
	"https://raw.githubusercontent.com/Nebula-Softworks/Luna-Interface-Suite/main/source.lua",
	"https://raw.githubusercontent.com/Nebula-Softworks/Luna-Interface-Suite/master/source.lua",
}

--// Services
if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TeamsService = game:GetService("Teams")

local LocalPlayer = Players.LocalPlayer
while not LocalPlayer do
	task.wait()
	LocalPlayer = Players.LocalPlayer
end

local UP = Vector3.new(0, 1, 0)

--// ล้างสคริปต์ตัวเก่าก่อนรันใหม่
local env = (getgenv and getgenv()) or _G
if env.__FlyLunaCleanup then
	pcall(env.__FlyLunaCleanup)
end

--// State
local Luna, FlyToggle, SpeedSlider, NoclipToggle, ESPToggle, AimLockToggle, SilentAimToggle, FovSlider, TeamDropdown, FastToggle
local speed = CONFIG.DefaultSpeed
local wantFly = false
local flying = false
local syncing = false
local velocity = Vector3.zero

local attachment, linearVelocity, alignOrientation, stepConnection
local noclipEnabled = false
local autoNoclipWithFly = false
local noclipConnection
local noclipSaved = {}
local connections = {}

-- Floating UI
local floatGui, flyButton, speedLabel, espButton, aimButton, fovLabel, fastButton, fastStatus
local floatPanels = {}

-- ESP
local espGui
local espEnabled = false
local espShowLines = true
local espShowNames = true
local espObjects = {}
local ESP_BIND_NAME = "FlyHub_ESP"

-- Aim & Silent Aim
local aimGui, fovCircle, aimStatus
local aimLockEnabled = false
local silentAimEnabled = false
local floatAimMode = "Both" -- "Both" | "Aim Lock" | "Silent Aim"
local aimSmooth = 3         -- 0 = ล็อกทันที | 1-15 = นุ่มนวล
local aimShowFov = true
local aimTeamCheck = false
local aimWallCheck = false
local aimTargetPlayers = true
local aimTargetNpcs = true
local aimTargetTeam = "All"
local aimFov = CONFIG.AimDefaultFov
local AIM_BIND_NAME = "FlyHub_Aim"

-- Fast Attack
local fastEnabled = false
local fastAuto = true
local fastContinuous = true
local fastTargetNpcs = true
local fastTargetPlayers = true
local fastTeamCheck = true

--// ControlModule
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
	if Luna then
		pcall(function()
			Luna:Notification({
				Title = title,
				Icon = "notifications",
				ImageSource = "Material",
				Content = content,
			})
		end)
	else
		pcall(function()
			game:GetService("StarterGui"):SetCore("SendNotification", {
				Title = title,
				Text = content,
				Duration = 4,
			})
		end)
	end
end

local function isAnyKeyDown(keys)
	for _, key in ipairs(keys) do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	return false
end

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

local function syncLuna(control, settings, fallback)
	if not control then
		return
	end
	syncing = true
	local ok = pcall(function()
		control:Set(settings)
	end)
	if not ok then
		pcall(function()
			control:Set(fallback)
		end)
	end
	syncing = false
end

local function extractOption(option, defaultVal)
	if type(option) == "table" then
		return tostring(option[1] or defaultVal)
	elseif option ~= nil then
		return tostring(option)
	end
	return defaultVal
end

local function getTeamList()
	local list = { "All" }
	pcall(function()
		for _, team in ipairs(TeamsService:GetTeams()) do
			table.insert(list, team.Name)
		end
	end)
	return list
end

local function setButtonState(button, label, on)
	if button then
		button.Text = label .. (on and ": ON" or ": OFF")
		button.BackgroundColor3 = on and COLORS.On or COLORS.Off
	end
end

local function isAnyAimOn()
	return aimLockEnabled or silentAimEnabled
end

local function refreshFloating()
	setButtonState(flyButton, "Fly", wantFly)
	setButtonState(espButton, "ESP", espEnabled)
	setButtonState(aimButton, "Aim", isAnyAimOn())
	setButtonState(fastButton, "Fast", fastEnabled)
	if speedLabel then
		speedLabel.Text = "SPD " .. tostring(math.floor(speed + 0.5))
	end
	if fovLabel then
		fovLabel.Text = "FOV " .. tostring(math.floor(aimFov + 0.5))
	end
end

--// ---------------------------------------------------------------
--// Fly & Noclip
--// ---------------------------------------------------------------
local setFly, setNoclip

local function getMoveDirection(humanoid, camCF)
	if ControlModule then
		local ok, moveVector = pcall(ControlModule.GetMoveVector, ControlModule)
		if ok and typeof(moveVector) == "Vector3" then
			return camCF.RightVector * moveVector.X - camCF.LookVector * moveVector.Z
		end
	end
	return humanoid.MoveDirection
end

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

local function onStep(dt)
	local character = LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera

	if not (humanoid and root and camera and humanoid.Health > 0 and linearVelocity and linearVelocity.Parent == root) then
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

	local alpha = 1 - math.exp(-CONFIG.Smoothness * dt)
	velocity = velocity:Lerp(direction * speed, alpha)
	linearVelocity.VectorVelocity = velocity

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

local function onToggleChanged(value)
	if syncing then
		return
	end
	setFly(value, true)
end

local function onSpeedSlider(value)
	if syncing then
		return
	end
	local v = tonumber(value)
	if v then
		speed = math.clamp(v, CONFIG.MinSpeed, CONFIG.MaxSpeed)
		refreshFloating()
	end
end

local function changeSpeed(delta)
	speed = math.clamp(speed + delta, CONFIG.MinSpeed, CONFIG.MaxSpeed)
	refreshFloating()
	syncLuna(SpeedSlider, {
		Name = "Fly Speed",
		Range = { CONFIG.MinSpeed, CONFIG.MaxSpeed },
		Increment = 5,
		CurrentValue = speed,
		Callback = onSpeedSlider,
	}, speed)
end

--// Noclip
local function onNoclipStep()
	local character = LocalPlayer.Character
	if not character then
		return
	end
	for _, part in ipairs(character:GetChildren()) do
		if part:IsA("BasePart") and part.CanCollide then
			if noclipSaved[part] == nil then
				noclipSaved[part] = true
			end
			part.CanCollide = false
		end
	end
end

local function stopNoclip()
	noclipEnabled = false
	if noclipConnection then
		noclipConnection:Disconnect()
		noclipConnection = nil
	end
	for part, wasCollidable in pairs(noclipSaved) do
		if part and part.Parent then
			part.CanCollide = wasCollidable
		end
	end
	table.clear(noclipSaved)
end

local function startNoclip()
	if noclipConnection then
		return
	end
	noclipEnabled = true
	noclipConnection = RunService.Stepped:Connect(safeLoop("noclip", onNoclipStep))
end

local function onNoclipToggle(value)
	if syncing then
		return
	end
	setNoclip(value == true, true)
end

setNoclip = function(state, fromUI)
	state = (state == true)
	if state then
		startNoclip()
	else
		stopNoclip()
	end
	if not fromUI then
		syncLuna(NoclipToggle, {
			Name = "Noclip",
			Description = "Pass through walls and obstacles",
			CurrentValue = state,
			Callback = onNoclipToggle,
		}, state)
	end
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
	if autoNoclipWithFly then
		setNoclip(state, false)
	end
	refreshFloating()
	if not fromUI then
		syncLuna(FlyToggle, {
			Name = "Fly",
			Description = "Turn flight on / off",
			CurrentValue = state,
			Callback = onToggleChanged,
		}, state)
	end
end

--// ---------------------------------------------------------------
--// ESP: เส้น + ชื่อ/ทีม/ระยะ (เปลี่ยนสีตามทีม)
--// ---------------------------------------------------------------
local function removeEspPlayer(player)
	local obj = espObjects[player]
	if obj then
		if obj.line then obj.line:Destroy() end
		if obj.label then obj.label:Destroy() end
		espObjects[player] = nil
	end
end

local function getEspPlayer(player)
	local obj = espObjects[player]
	if obj and obj.line and obj.line.Parent and obj.label and obj.label.Parent then
		return obj
	end
	if obj then
		removeEspPlayer(player)
	end

	local line = Instance.new("Frame")
	line.Name = "ESPLine_" .. player.Name
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.BorderSizePixel = 0
	line.BackgroundColor3 = CONFIG.ESPColor
	line.Visible = false
	line.Parent = espGui

	local label = Instance.new("TextLabel")
	label.Name = "ESPLabel_" .. player.Name
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Size = UDim2.fromOffset(220, 20)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.TextColor3 = CONFIG.ESPColor
	label.TextStrokeTransparency = 0.2
	label.TextStrokeColor3 = Color3.new(0, 0, 0)
	label.Visible = false
	label.Parent = espGui

	obj = { line = line, label = label }
	espObjects[player] = obj
	return obj
end

local function getPlayerEspColor(player)
	if CONFIG.ESPUseTeamColor then
		if player.Team then
			return player.Team.TeamColor.Color
		elseif not player.Neutral then
			return player.TeamColor.Color
		end
	end
	return CONFIG.ESPColor
end

local function onEspStep()
	local camera = workspace.CurrentCamera
	if not (camera and espGui) then
		return
	end
	local center = camera.ViewportSize / 2
	local camPos = camera.CFrame.Position

	for _, player in ipairs(Players:GetPlayers()) do
		if player ~= LocalPlayer then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local head = character and (character:FindFirstChild("Head") or root)
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			local drawnLine = false
			local drawnLabel = false

			if root and not (humanoid and humanoid.Health <= 0) then
				local color = getPlayerEspColor(player)
				local obj = getEspPlayer(player)

				if espShowLines then
					local point = camera:WorldToViewportPoint(root.Position)
					if point.Z > 0 then
						local delta = Vector2.new(point.X, point.Y) - center
						local dist = delta.Magnitude
						if dist > 1 then
							if dist > 4000 then
								delta = delta.Unit * 4000
								dist = 4000
							end
							obj.line.Size = UDim2.fromOffset(dist, CONFIG.ESPThickness)
							obj.line.Position = UDim2.fromOffset(center.X + delta.X / 2, center.Y + delta.Y / 2)
							obj.line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
							obj.line.BackgroundColor3 = color
							obj.line.Visible = true
							drawnLine = true
						end
					end
				end

				if espShowNames and head then
					local headPoint = camera:WorldToViewportPoint(head.Position + Vector3.new(0, 2.2, 0))
					if headPoint.Z > 0 then
						local studs = math.floor((root.Position - camPos).Magnitude + 0.5)
						local teamTag = player.Team and ("[" .. player.Team.Name .. "] ") or ""
						obj.label.Text = string.format("%s%s [%dm]", teamTag, player.Name, studs)
						obj.label.Position = UDim2.fromOffset(headPoint.X, headPoint.Y)
						obj.label.TextColor3 = color
						obj.label.Visible = true
						drawnLabel = true
					end
				end
			end

			local obj = espObjects[player]
			if obj then
				if not drawnLine then obj.line.Visible = false end
				if not drawnLabel then obj.label.Visible = false end
			end
		end
	end
end

local function stopESP()
	espEnabled = false
	pcall(function()
		RunService:UnbindFromRenderStep(ESP_BIND_NAME)
	end)
	if espGui then
		espGui:Destroy()
		espGui = nil
	end
	table.clear(espObjects)
end

local function startESP()
	if espGui then
		return
	end
	espEnabled = true
	espGui = createGui("FlyHub_ESP", 50)
	RunService:BindToRenderStep(ESP_BIND_NAME, Enum.RenderPriority.Camera.Value + 1, safeLoop("esp", onEspStep))
end

local setESP

local function onEspToggle(value)
	if syncing then
		return
	end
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
			Name = "ESP",
			Description = "Show ESP lines and team names",
			CurrentValue = state,
			Callback = onEspToggle,
		}, state)
	end
end

connections[#connections + 1] = Players.PlayerRemoving:Connect(removeEspPlayer)

--// ---------------------------------------------------------------
--// Aim Lock (Camera) + Silent Aim
--// ---------------------------------------------------------------
local AimState = env.__FlyHubAim
if not AimState then
	AimState = {}
	env.__FlyHubAim = AimState
end

AimState.active = false
AimState.silentActive = false
AimState.pos = Vector3.zero
AimState.part = nil
AimState.screen = nil
AimState.camPos = nil
AimState.debug = false
AimState.log = false
AimState.logAll = false
AimState.capture = false
AimState.replaying = false
AimState.captured = AimState.captured or { hitByTool = {} }
AimState.captured.hitByTool = AimState.captured.hitByTool or {}
AimState.lastSkill = nil
AimState.hookCameraRay = false
AimState.hookRaycast = false
AimState.toolRemotes = true
AimState.allCombatRemotes = false
AimState.face = false

local function refreshWake()
	AimState.debug = (AimState.log == true) or (AimState.logAll == true) or (AimState.capture == true)
end

local HOOK_VERSION = 2
local debugLast = {}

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
		local ok, old = pcall(hookmetamethod, game, metaName, wrapped)
		if ok and type(old) == "function" then
			return old
		end
	end
	if getrawmetatable then
		local mt = getrawmetatable(game)
		if mt then
			local old = mt[metaName]
			if type(old) == "function" then
				if setreadonly then
					setreadonly(mt, false)
					mt[metaName] = wrapped
					setreadonly(mt, true)
					return old
				elseif make_writeable then
					make_writeable(mt)
					mt[metaName] = wrapped
					if make_readonly then
						make_readonly(mt)
					end
					return old
				end
			end
		end
	end
	return nil
end

local function findEnemyFolder()
	local ok, folder = pcall(function()
		return workspace:FindFirstChild(CONFIG.AimEnemyFolder)
	end)
	if ok then
		return folder
	end
	return nil
end

local function refsCombatTarget(value, folder, depth)
	local t = typeof(value)
	if t == "Instance" then
		local myChar = LocalPlayer.Character
		if myChar and value:IsDescendantOf(myChar) then
			return false
		end
		local p = value
		for _ = 1, 4 do
			if p == nil then
				return false
			end
			if (folder and p == folder) or p:FindFirstChildOfClass("Humanoid") then
				return true
			end
			p = p.Parent
		end
		return false
	elseif t == "table" and depth < 2 then
		for _, v in pairs(value) do
			if refsCombatTarget(v, folder, depth + 1) then
				return true
			end
		end
	end
	return false
end

local function setupAimImpl()
	local state = AimState
	local mouse = LocalPlayer:GetMouse()
	local isCaller = checkcaller or function()
		return false
	end

	local function getCharRootPos()
		local ch = LocalPlayer.Character
		local r = ch and ch:FindFirstChild("HumanoidRootPart")
		return r and r.Position or nil
	end

	local function isToolRemote(remote)
		local character = LocalPlayer.Character
		local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
		local p = remote.Parent
		for _ = 1, 4 do
			if p == nil then
				return false
			end
			if (character and p == character) or (backpack and p == backpack) then
				return true
			end
			p = p.Parent
		end
		return false
	end

	local function isNearOrigin(pos, rootPos, camPos, radius)
		if rootPos and (pos - rootPos).Magnitude <= radius then
			return true
		end
		if camPos and (pos - camPos).Magnitude <= radius then
			return true
		end
		return false
	end

	local function faceTarget()
		local character = LocalPlayer.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local pos = root.Position
			local look = Vector3.new(state.pos.X, pos.Y, state.pos.Z)
			if (look - pos).Magnitude > 0.05 then
				root.CFrame = CFrame.lookAt(pos, look)
			end
		end
	end

	-- คืนค่า arg ใหม่ถ้าแก้ไขได้ (หรือ nil ถ้าไม่ควรแก้)
	local function redirectValue(val, allowNearOrigin, rootPos, originHint, depth)
		local t = typeof(val)
		local camPos = state.camPos or rootPos or state.pos
		local dir = state.pos - camPos
		local safeDir = dir.Magnitude > 0.01 and dir.Unit or Vector3.new(0, 0, -1)

		if t == "Vector3" then
			local mag = val.Magnitude
			if math.abs(mag - 1) < 0.05 then
				local fromPos = originHint or camPos
				local d = state.pos - fromPos
				if d.Magnitude > 0.01 then
					return d.Unit, true
				end
				return nil, false
			end
			if not allowNearOrigin and isNearOrigin(val, rootPos, state.camPos, 15) then
				return nil, false
			end
			return state.pos, true
		elseif t == "CFrame" then
			if not allowNearOrigin and isNearOrigin(val.Position, rootPos, state.camPos, 15) then
				local d = state.pos - val.Position
				if d.Magnitude > 0.01 then
					return CFrame.lookAt(val.Position, state.pos), true
				end
				return nil, false
			end
			return CFrame.lookAt(state.pos, state.pos + safeDir), true
		elseif t == "Ray" then
			local d = state.pos - val.Origin
			if d.Magnitude > 0.01 then
				return Ray.new(val.Origin, d.Unit * val.Direction.Magnitude), true
			end
		elseif t == "table" and depth < 2 then
			local changed = false
			local copy = {}
			for k, v in pairs(val) do
				local nv, ch = redirectValue(v, allowNearOrigin, rootPos, originHint, depth + 1)
				if ch then
					copy[k] = nv
					changed = true
				else
					copy[k] = v
				end
			end
			if changed then
				return copy, true
			end
		end
		return nil, false
	end

	env.__FlyHubAimIndex = function(old, self, key)
		if self == mouse and not isCaller() then
			if key == "Hit" or key == "Origin" or key == "Target" or key == "X" or key == "Y" or key == "UnitRay" then
				if state.log then
					dbg("mouse", "game read Mouse." .. key .. " (silentActive=" .. tostring(state.silentActive) .. ")")
				end
				if state.silentActive then
					local camPos = state.camPos or state.pos
					local dir = state.pos - camPos
					local safeDir = dir.Magnitude > 0.01 and dir.Unit or Vector3.new(0, 0, -1)
					if key == "Hit" then
						return CFrame.lookAt(state.pos, state.pos + safeDir)
					elseif key == "Origin" and dir.Magnitude > 0.01 then
						return CFrame.lookAt(camPos, state.pos)
					elseif key == "Target" then
						return state.part
					elseif key == "X" and state.screen then
						return state.screen.X
					elseif key == "Y" and state.screen then
						return state.screen.Y - (state.inset or 0)
					elseif key == "UnitRay" and dir.Magnitude > 0.01 then
						return Ray.new(camPos, safeDir)
					end
				end
			end
		end
		return old(self, key)
	end

	env.__FlyHubAimNamecall = function(old, self, ...)
		local method = getnamecallmethod()

		-- 1) GetMouseLocation
		if method == "GetMouseLocation" and self == UserInputService and not isCaller() then
			if state.silentActive and state.screen then
				if state.log then
					dbg("mouseloc", "GetMouseLocation spoofed")
				end
				return state.screen
			end
			return old(self, ...)
		end

		-- 2) Camera:ViewportPointToRay / ScreenPointToRay
		if (method == "ViewportPointToRay" or method == "ScreenPointToRay") and not isCaller() then
			if state.silentActive and state.hookCameraRay and self == workspace.CurrentCamera and state.camPos then
				local d = state.pos - state.camPos
				if d.Magnitude > 0.05 then
					if state.log then
						dbg("camray", method .. " spoofed")
					end
					return Ray.new(state.camPos, d.Unit)
				end
			end
			return old(self, ...)
		end

		-- 3) workspace:Raycast / FindPartOnRay*
		if self == workspace and not isCaller() and state.silentActive and state.hookRaycast then
			if method == "Raycast" then
				local origin, dir, params = ...
				if typeof(origin) == "Vector3" and typeof(dir) == "Vector3" and dir.Magnitude >= 50 then
					local notPopper = not state.camPos or (origin + dir - state.camPos).Magnitude > 3
					local targetDir = state.pos - origin
					if notPopper and targetDir.Magnitude > 0.05 then
						if state.log then
							dbg("raycast", "workspace:Raycast redirected")
						end
						if setnamecallmethod then setnamecallmethod(method) end
						return old(self, origin, targetDir.Unit * dir.Magnitude, params)
					end
				end
			elseif method == "FindPartOnRay" or method == "FindPartOnRayWithIgnoreList" or method == "FindPartOnRayWithWhitelist" then
				local args = table.pack(...)
				local ray = args[1]
				if typeof(ray) == "Ray" and ray.Direction.Magnitude >= 50 then
					local notPopper = not state.camPos or (ray.Origin + ray.Direction - state.camPos).Magnitude > 3
					local targetDir = state.pos - ray.Origin
					if notPopper and targetDir.Magnitude > 0.05 then
						args[1] = Ray.new(ray.Origin, targetDir.Unit * ray.Direction.Magnitude)
						if state.log then
							dbg("findray", method .. " redirected")
						end
						if setnamecallmethod then setnamecallmethod(method) end
						return old(self, table.unpack(args, 1, args.n))
					end
				end
			end
		end

		-- 4) RemoteEvent / RemoteFunction (FireServer / InvokeServer)
		if (method == "FireServer" or method == "InvokeServer") and not isCaller() then
			local args = table.pack(...)
			local name = tostring(self.Name)

			-- Fast Attack: จำ "การตีปกติ" ของเกม (เช่น RE/RegisterAttack และ Util.108 / Common.61 / RE/RegisterHit)
			if state.capture and not state.replaying and method == "FireServer"
				and name ~= "RE/InputTelemetry" and name ~= "RE/OnAnalyticsActivity" then
				local kind = CONFIG.FastAttackRemotes[name]
				local auto = false
				if not kind and CONFIG.FastAttackAutoDetect then
					local named = state.captured.hit and not state.captured.hit.auto
					if not named then
						local folder = findEnemyFolder()
						if refsCombatTarget(args, folder, 0) then
							kind = "hit"
							auto = true
							if state.autoHitName ~= name then
								state.autoHitName = name
								print("[FastAttack] auto-detected hit remote: " .. name)
							end
						end
					end
				end
				if kind then
					local entry = { remote = self, args = args, auto = auto }
					state.captured[kind] = entry
					if kind == "hit" then
						local ch = LocalPlayer.Character
						local tool = ch and ch:FindFirstChildOfClass("Tool")
						if tool then
							state.captured.hitByTool[tool.Name] = entry
						end
					end
					state.lastAttack = os.clock()
				end
			end

			if state.logAll then
				local types = {}
				for i = 1, args.n do
					types[i] = typeof(args[i])
				end
				dbg("all_" .. name, string.format("%s %s(%s)", method, name, table.concat(types, ", ")))
			end

			local named = CONFIG.AimRemoteNames[name] == true
			local toolRemote = (not named) and state.toolRemotes and isToolRemote(self)
			local combatRemote = (not named) and (not toolRemote) and state.allCombatRemotes
			local skillLike = named or toolRemote or combatRemote

			local rootPos = getCharRootPos()
			local posIndices = {}
			local originHint = nil
			for i = 1, args.n do
				local t = typeof(args[i])
				if t == "Vector3" or t == "CFrame" or t == "Ray" or t == "table" then
					posIndices[#posIndices + 1] = i
					if not originHint and t == "Vector3" and isNearOrigin(args[i], rootPos, state.camPos, 15) then
						originHint = args[i]
					elseif not originHint and t == "CFrame" and isNearOrigin(args[i].Position, rootPos, state.camPos, 15) then
						originHint = args[i].Position
					end
				end
			end

			local allowNearOrigin = (#posIndices == 1) and (named or toolRemote)
			local redirected = false

			if state.silentActive and skillLike and #posIndices > 0 then
				for _, idx in ipairs(posIndices) do
					local newVal, ch = redirectValue(args[idx], allowNearOrigin, rootPos, originHint, 0)
					if ch then
						args[idx] = newVal
						redirected = true
					end
				end
			end

			if state.silentActive and skillLike then
				state.lastSkill = {
					name = name,
					pos = (#posIndices > 0),
					redirected = redirected,
					t = os.clock(),
				}
				if state.face then
					pcall(faceTarget)
				end
			end

			if state.log and #posIndices > 0 then
				local types = {}
				for i = 1, args.n do
					types[i] = typeof(args[i])
				end
				dbg("remote_" .. name, string.format("%s %s(%s) silent=%s skill=%s redir=%s",
					method, name, table.concat(types, ", "), tostring(state.silentActive), tostring(skillLike), tostring(redirected)))
			end

			if setnamecallmethod then
				setnamecallmethod(method)
			end
			if redirected then
				return old(self, table.unpack(args, 1, args.n))
			end
		end

		return old(self, ...)
	end
end

local function installAimHook()
	setupAimImpl()

	local indexOk = (env.__FlyHubIndexHooked == HOOK_VERSION)
	if not indexOk then
		local oldIndex = hookMeta("__index", function(self, key)
			local st = env.__FlyHubAim
			if st and (st.silentActive or st.debug) then
				local impl = env.__FlyHubAimIndex
				if impl then
					return impl(oldIndex, self, key)
				end
			end
			return oldIndex(self, key)
		end)
		if oldIndex then
			env.__FlyHubIndexHooked = HOOK_VERSION
			indexOk = true
		end
	end

	local ncOk = (env.__FlyHubNamecallHooked == HOOK_VERSION)
	if getnamecallmethod and not ncOk then
		local oldNamecall = hookMeta("__namecall", function(self, ...)
			local st = env.__FlyHubAim
			if st and (st.silentActive or st.debug or st.capture) then
				local impl = env.__FlyHubAimNamecall
				if impl then
					return impl(oldNamecall, self, ...)
				end
			end
			return oldNamecall(self, ...)
		end)
		if oldNamecall then
			env.__FlyHubNamecallHooked = HOOK_VERSION
			ncOk = true
		else
			warn("[Fly] hook __namecall ไม่สำเร็จ — Silent Aim จะแก้ได้เฉพาะ Mouse.Hit")
		end
	end

	return indexOk or ncOk
end

local function refreshAim()
	if fovCircle then
		fovCircle.Visible = isAnyAimOn() and aimShowFov
		fovCircle.Size = UDim2.fromOffset(aimFov * 2, aimFov * 2)
	end
	refreshFloating()
end

local function createFovCircle()
	aimGui = createGui("FlyHub_Aim", 60)

	fovCircle = Instance.new("Frame")
	fovCircle.Name = "FOV"
	fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
	fovCircle.Position = UDim2.fromScale(0.5, 0.5)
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
	aimStatus.Size = UDim2.fromOffset(420, 18)
	aimStatus.BackgroundTransparency = 1
	aimStatus.Font = Enum.Font.GothamBold
	aimStatus.TextSize = 13
	aimStatus.TextColor3 = Color3.new(1, 1, 1)
	aimStatus.TextStrokeTransparency = 0.4
	aimStatus.Text = "No target in FOV"
	aimStatus.Parent = fovCircle

	fovCircle.Parent = aimGui
	refreshAim()
end

local function isPartVisible(camera, part, targetChar)
	local origin = camera.CFrame.Position
	local dir = part.Position - origin
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { LocalPlayer.Character, targetChar }
	local result = workspace:Raycast(origin, dir, params)
	return result == nil
end

local function onAimStep(dt)
	local camera = workspace.CurrentCamera
	if not (isAnyAimOn() and camera) then
		AimState.active = false
		AimState.silentActive = false
		AimState.part = nil
		return
	end

	local center = camera.ViewportSize / 2
	local localTeam = LocalPlayer.Team
	local bestPart, bestDist, bestName = nil, aimFov, nil

	local function consider(character, label)
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local part = character:FindFirstChild(CONFIG.AimPart)
			or character:FindFirstChild("HumanoidRootPart")
			or character:FindFirstChild("Head")
			or character.PrimaryPart
		if not (humanoid and part and humanoid.Health > 0) then
			return
		end
		local point = camera:WorldToViewportPoint(part.Position)
		if point.Z <= 0 then
			return
		end
		local dist = (Vector2.new(point.X, point.Y) - center).Magnitude
		if dist <= bestDist then
			if aimWallCheck and not isPartVisible(camera, part, character) then
				return
			end
			bestDist = dist
			bestPart = part
			bestName = label
		end
	end

	if aimTargetPlayers then
		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LocalPlayer then
				local sameTeam = aimTeamCheck and (
					(localTeam ~= nil and player.Team == localTeam)
					or (localTeam == nil and not LocalPlayer.Neutral and not player.Neutral and player.TeamColor == LocalPlayer.TeamColor)
				)
				local teamName = player.Team and player.Team.Name or nil
				local teamMatch = (aimTargetTeam == "All") or (teamName == aimTargetTeam)
				if not sameTeam and teamMatch then
					local character = player.Character
					if character then
						local label = teamName and ("[" .. teamName .. "] " .. player.Name) or player.Name
						consider(character, label)
					end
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
		local vel = bestPart.AssemblyLinearVelocity
		if vel.Magnitude > 250 then
			vel = Vector3.zero
		end
		AimState.part = bestPart
		AimState.pos = bestPart.Position + vel * CONFIG.AimPrediction
		AimState.active = true
		AimState.silentActive = silentAimEnabled
		AimState.camPos = camera.CFrame.Position

		local sp = camera:WorldToViewportPoint(AimState.pos)
		AimState.screen = Vector2.new(sp.X, sp.Y)

		if not AimState.inset then
			local okI, inset = pcall(function()
				return game:GetService("GuiService"):GetGuiInset().Y
			end)
			AimState.inset = okI and inset or 0
		end

		if aimLockEnabled and (AimState.pos - AimState.camPos).Magnitude > 0.05 then
			local goal = CFrame.lookAt(AimState.camPos, AimState.pos)
			if aimSmooth <= 0 then
				camera.CFrame = goal
			else
				local speedFactor = math.max(2, 22 - aimSmooth)
				local alpha = 1 - math.exp(-speedFactor * (dt or 0.016))
				camera.CFrame = camera.CFrame:Lerp(goal, math.clamp(alpha, 0.05, 1))
			end
		end
	else
		AimState.active = false
		AimState.silentActive = false
		AimState.part = nil
	end

	if aimStatus then
		local modes = {}
		if aimLockEnabled then modes[#modes + 1] = "Lock" end
		if silentAimEnabled then modes[#modes + 1] = "Silent" end
		local modePrefix = "[" .. table.concat(modes, "+") .. "] "
		local text = modePrefix .. (bestName and ("Target: " .. bestName) or "No target in FOV")

		local skill = AimState.lastSkill
		if silentAimEnabled and skill and os.clock() - skill.t < 4 then
			if skill.redirected then
				text = text .. "  |  " .. skill.name .. ": aimed"
			elseif skill.pos then
				text = text .. "  |  " .. skill.name .. ": skipped origin"
			else
				text = text .. "  |  " .. skill.name .. ": no pos arg"
			end
		end
		if aimStatus.Text ~= text then
			aimStatus.Text = text
		end
	end
end

local setAimLock, setSilentAim, setFov

local function onAimLockToggle(value)
	if syncing then
		return
	end
	setAimLock(value == true, true)
end

local function onSilentAimToggle(value)
	if syncing then
		return
	end
	setSilentAim(value == true, true)
end

local function onFovSlider(value)
	if syncing then
		return
	end
	setFov(value, true)
end

setAimLock = function(state, fromUI)
	aimLockEnabled = (state == true)
	if not isAnyAimOn() then
		AimState.active = false
		AimState.silentActive = false
		AimState.part = nil
	end
	refreshAim()
	if not fromUI then
		syncLuna(AimLockToggle, {
			Name = "Aim Lock (Camera)",
			Description = "Lock camera onto target head inside FOV (works on all executors)",
			CurrentValue = aimLockEnabled,
			Callback = onAimLockToggle,
		}, aimLockEnabled)
	end
end

setSilentAim = function(state, fromUI)
	state = (state == true)
	if state and not installAimHook() then
		warn("[Fly] executor ไม่รองรับ hookmetamethod/getrawmetatable — Silent Aim ใช้ไม่ได้")
		notify("Silent Aim", "Executor not supported for Silent Aim (use Aim Lock instead)")
		silentAimEnabled = false
		AimState.silentActive = false
		refreshAim()
		syncLuna(SilentAimToggle, {
			Name = "Silent Aim",
			Description = "Redirect shots/skills/mouse without moving camera",
			CurrentValue = false,
			Callback = onSilentAimToggle,
		}, false)
		return false
	end
	silentAimEnabled = state
	AimState.silentActive = state and AimState.active
	if not isAnyAimOn() then
		AimState.active = false
		AimState.part = nil
	end
	refreshAim()
	if not fromUI then
		syncLuna(SilentAimToggle, {
			Name = "Silent Aim",
			Description = "Redirect shots/skills/mouse without moving camera",
			CurrentValue = silentAimEnabled,
			Callback = onSilentAimToggle,
		}, silentAimEnabled)
	end
	return true
end

local function toggleFloatAim()
	if isAnyAimOn() then
		setAimLock(false, false)
		setSilentAim(false, false)
		return
	end
	if floatAimMode == "Aim Lock" then
		setAimLock(true, false)
	elseif floatAimMode == "Silent Aim" then
		local ok = setSilentAim(true, false)
		if not ok then
			setAimLock(true, false)
		end
	else
		setAimLock(true, false)
		setSilentAim(true, false)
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
		print("[AimDebug] ON — ลองยิงหรือกดใช้สกิล แล้วดูใน /console")
	end
end

local function stopAim()
	aimLockEnabled = false
	silentAimEnabled = false
	AimState.log = false
	refreshWake()
	AimState.active = false
	AimState.silentActive = false
	AimState.part = nil
	pcall(function()
		RunService:UnbindFromRenderStep(AIM_BIND_NAME)
	end)
	if aimGui then
		aimGui:Destroy()
		aimGui = nil
		fovCircle = nil
		aimStatus = nil
	end
end

RunService:BindToRenderStep(AIM_BIND_NAME, Enum.RenderPriority.Camera.Value + 2, safeLoop("aim", onAimStep))

--// ---------------------------------------------------------------
--// Fast Attack: จำ "การตีปกติ" ของเกม (RE/RegisterAttack + remote ตีเช่น Util/Common)
--// แล้วยิงซ้ำถี่ ๆ ใส่มอน/ผู้เล่นที่อยู่ใกล้
--// ---------------------------------------------------------------
local fastConnection
local fastLast = 0
local fastLearned = false
local fastStatusText = ""

local function setFastStatus(text)
	if fastStatus and fastStatusText ~= text then
		fastStatusText = text
		fastStatus.Text = text
	end
end

local function retargetHitArg(value, enemy, part, depth)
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
			copy[k] = retargetHitArg(v, enemy, part, depth + 1)
		end
		return copy
	end
	return value
end

local function fireFastHit(template, enemy, part)
	local args = template.args
	local out = { n = args.n }
	for i = 1, args.n do
		out[i] = retargetHitArg(args[i], enemy, part, 0)
	end
	pcall(function()
		template.remote:FireServer(table.unpack(out, 1, out.n))
	end)
end

local clickMethods = {
	{
		name = "Tool:Activate",
		fn = function(tool)
			tool:Activate()
		end,
	},
	{
		name = "VirtualUser",
		fn = function()
			local vu = game:GetService("VirtualUser")
			vu:CaptureController()
			vu:Button1Down(Vector2.new(1280, 672))
			task.wait(0.03)
			vu:Button1Up(Vector2.new(1280, 672))
		end,
	},
	{
		name = "VirtualInput",
		fn = function()
			local vim = game:GetService("VirtualInputManager")
			local size = workspace.CurrentCamera.ViewportSize
			vim:SendMouseButtonEvent(size.X * 0.5, size.Y * 0.5, 0, true, game, 1)
			task.wait(0.03)
			vim:SendMouseButtonEvent(size.X * 0.5, size.Y * 0.5, 0, false, game, 1)
		end,
	},
}
local clickIndex = 1
local lockedMethod = nil
local pendingMethod = 1
local clickFails = 0
local clickWraps = 0
local clickBusy = false
local lastClickTime = 0
local pendingClickAt = nil

local function resetFastState()
	clickIndex = 1
	lockedMethod = nil
	clickFails = 0
	clickWraps = 0
	pendingClickAt = nil
end

local function autoClick(now, tool)
	if pendingClickAt then
		if (AimState.lastAttack or 0) >= pendingClickAt then
			lockedMethod = pendingMethod
			clickFails = 0
			pendingClickAt = nil
		elseif now - pendingClickAt > 0.5 then
			pendingClickAt = nil
			if lockedMethod then
				clickFails = clickFails + 1
				if clickFails >= 3 then
					clickFails = 0
					clickIndex = lockedMethod % #clickMethods + 1
					lockedMethod = nil
				end
			else
				if clickIndex == #clickMethods then
					clickWraps = clickWraps + 1
				end
				clickIndex = clickIndex % #clickMethods + 1
			end
		end
	end

	if pendingClickAt or clickBusy or now - lastClickTime < CONFIG.FastAttackClickInterval then
		return
	end

	local idx = lockedMethod or clickIndex
	lastClickTime = now
	pendingClickAt = now
	pendingMethod = idx
	clickBusy = true
	local method = clickMethods[idx]
	task.spawn(function()
		pcall(method.fn, tool)
		clickBusy = false
	end)
end

local function fastStep()
	local now = os.clock()
	if now - fastLast < CONFIG.FastAttackInterval then
		return
	end
	fastLast = now

	local character = LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local tool = character and character:FindFirstChildOfClass("Tool")
	if not (humanoid and root and humanoid.Health > 0 and tool) then
		setFastStatus("Hold a weapon")
		return
	end

	local targets = {}
	local rootPos = root.Position

	if fastTargetNpcs then
		local folder = workspace:FindFirstChild(CONFIG.AimEnemyFolder)
		if folder then
			for _, enemy in ipairs(folder:GetChildren()) do
				local enemyHumanoid = enemy:FindFirstChildOfClass("Humanoid")
				local part = enemy:FindFirstChild("HumanoidRootPart") or enemy:FindFirstChild("UpperTorso") or enemy:FindFirstChild("Head")
				if enemyHumanoid and part and enemyHumanoid.Health > 0 then
					local dist = (part.Position - rootPos).Magnitude
					if dist <= CONFIG.FastAttackRange then
						targets[#targets + 1] = { enemy = enemy, part = part, dist = dist }
					end
				end
			end
		end
	end

	if fastTargetPlayers then
		local localTeam = LocalPlayer.Team
		for _, player in ipairs(Players:GetPlayers()) do
			if player ~= LocalPlayer then
				local sameTeam = fastTeamCheck and (
					(localTeam ~= nil and player.Team == localTeam)
					or (localTeam == nil and not LocalPlayer.Neutral and not player.Neutral and player.TeamColor == LocalPlayer.TeamColor)
				)
				if not sameTeam then
					local pChar = player.Character
					local pHum = pChar and pChar:FindFirstChildOfClass("Humanoid")
					local pPart = pChar and (pChar:FindFirstChild("HumanoidRootPart") or pChar:FindFirstChild("UpperTorso") or pChar:FindFirstChild("Head"))
					if pHum and pPart and pHum.Health > 0 then
						local dist = (pPart.Position - rootPos).Magnitude
						if dist <= CONFIG.FastAttackRange then
							targets[#targets + 1] = { enemy = pChar, part = pPart, dist = dist }
						end
					end
				end
			end
		end
	end

	if #targets == 0 then
		setFastStatus("No target in range")
		return
	end

	local hitTemplate = AimState.captured.hitByTool[tool.Name] or AimState.captured.hit
	local lastAtk = AimState.lastAttack or 0
	local needLearn = (not hitTemplate) or (not fastContinuous and (now - lastAtk) >= CONFIG.FastAttackWindow)

	if fastAuto and needLearn then
		autoClick(now, tool)
	end

	if not hitTemplate then
		if not fastAuto then
			setFastStatus("Attack once to learn")
		elseif clickWraps >= 1 then
			setFastStatus("Tap attack once")
		else
			setFastStatus("Learning (" .. clickMethods[clickIndex].name .. ")")
		end
		return
	end

	if not fastLearned then
		fastLearned = true
		notify("Fast Attack", "Learned remote: " .. tostring(hitTemplate.remote.Name))
		print("[FastAttack] learned remote: " .. tostring(hitTemplate.remote.Name))
	end

	if not fastContinuous and (now - lastAtk) >= CONFIG.FastAttackWindow then
		setFastStatus(fastAuto and ("Auto-click: " .. (lockedMethod and clickMethods[lockedMethod].name or clickMethods[clickIndex].name)) or "Tap attack to boost")
		return
	end

	if now - fastLast < CONFIG.FastAttackInterval then
		return
	end

	table.sort(targets, function(a, b)
		return a.dist < b.dist
	end)

	fastLast = now
	AimState.replaying = true

	local attackTemplate = AimState.captured.attack
	if attackTemplate then
		pcall(function()
			attackTemplate.remote:FireServer(table.unpack(attackTemplate.args, 1, attackTemplate.args.n))
		end)
	end
	local count = math.min(#targets, CONFIG.FastAttackMaxTargets)
	for i = 1, count do
		fireFastHit(hitTemplate, targets[i].enemy, targets[i].part)
	end

	AimState.replaying = false
	setFastStatus("Hitting " .. tostring(count) .. " (" .. tostring(hitTemplate.remote.Name) .. ")")
end

local setFast

local function onFastToggle(value)
	if syncing then
		return
	end
	setFast(value == true, true)
end

local function fastToggleSettings(state)
	return {
		Name = "Fast Attack",
		Description = "Learns attack remote (Util/Common/RegisterHit) & hits nearby targets fast",
		CurrentValue = state,
		Callback = onFastToggle,
	}
end

setFast = function(state, fromUI)
	state = (state == true)
	local failed = false
	if state and not installAimHook() then
		warn("[Fly] executor ไม่รองรับ hook — Fast Attack ใช้ไม่ได้")
		notify("Fast Attack", "Executor not supported (needs hookmetamethod)")
		state = false
		failed = true
	end

	fastEnabled = state
	AimState.capture = state
	refreshWake()
	resetFastState()
	setFastStatus(state and "starting..." or "off")

	if state then
		if not fastConnection then
			fastLearned = AimState.captured.hit ~= nil
			fastConnection = RunService.Heartbeat:Connect(safeLoop("fastattack", fastStep))
		end
		if not fastLearned then
			notify("Fast Attack", "Hold a weapon near an enemy/player - auto-learning attack...")
		end
	elseif fastConnection then
		fastConnection:Disconnect()
		fastConnection = nil
	end

	refreshFloating()
	if failed or not fromUI then
		syncLuna(FastToggle, fastToggleSettings(state), state)
	end
end

local function setLogAll(state)
	AimState.logAll = (state == true)
	refreshWake()
	if AimState.logAll then
		if not installAimHook() then
			warn("[Fly] executor ไม่รองรับ hook — Log Remotes ใช้ไม่ได้")
			AimState.logAll = false
			refreshWake()
			return
		end
		print("[AimDebug] Log Remotes ON — ตีมอน/ใช้สกิลปกติ แล้วดูชื่อ remote ใน /console")
	end
end

local function stopFast()
	fastEnabled = false
	AimState.capture = false
	AimState.replaying = false
	AimState.logAll = false
	refreshWake()
	if fastConnection then
		fastConnection:Disconnect()
		fastConnection = nil
	end
end

--// ---------------------------------------------------------------
--// ปุ่มลอย 4 แผง (ลากย้ายได้อิสระ)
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
			return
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
	makeDraggable(panel, panel)
	return panel
end

local function addMainButton(panel, onClick)
	local button = newButton(panel, "", UDim2.fromOffset(8, 8), UDim2.fromOffset(132, 40))
	makeDraggable(button, panel, onClick)
	return button
end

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
	makeDraggable(label, panel)

	local plusButton = newButton(panel, "+", UDim2.fromOffset(108, 56), UDim2.fromOffset(32, 32))
	plusButton.Activated:Connect(onPlus)

	return label
end

local function createFloatingPanels()
	floatGui = createGui("FlyHub_Float", 1000)

	local flyPanel = createPanel("FlyPanel", 96, 0)
	flyButton = addMainButton(flyPanel, function()
		setFly(not wantFly, false)
	end)
	speedLabel = addStepper(flyPanel, function()
		changeSpeed(-CONFIG.SpeedStep)
	end, function()
		changeSpeed(CONFIG.SpeedStep)
	end)

	local espPanel = createPanel("ESPPanel", 56, 108)
	espButton = addMainButton(espPanel, function()
		setESP(not espEnabled, false)
	end)

	local aimPanel = createPanel("AimPanel", 96, 176)
	aimButton = addMainButton(aimPanel, toggleFloatAim)
	fovLabel = addStepper(aimPanel, function()
		setFov(aimFov - CONFIG.AimFovStep, false)
	end, function()
		setFov(aimFov + CONFIG.AimFovStep, false)
	end)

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

--// เกิดใหม่หลังตาย
connections[#connections + 1] = LocalPlayer.CharacterAdded:Connect(function(character)
	table.clear(noclipSaved)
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

--// ล้างตัวเองเมื่อรันซ้ำ
env.__FlyLunaCleanup = function()
	wantFly = false
	stopFly()
	stopNoclip()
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
print(string.format("[Hub] executor: hookmetamethod=%s getrawmetatable=%s setreadonly=%s getnamecallmethod=%s checkcaller=%s newcclosure=%s",
	tostring(hookmetamethod ~= nil), tostring(getrawmetatable ~= nil), tostring(setreadonly ~= nil),
	tostring(getnamecallmethod ~= nil), tostring(checkcaller ~= nil), tostring(newcclosure ~= nil)))

local okFloat, errFloat = pcall(createFloatingPanels)
if not okFloat then
	warn("[Hub] createFloatingPanels error: " .. tostring(errFloat))
	notify("Hub Error", "Float UI: " .. tostring(errFloat))
end

local okFov, errFov = pcall(createFovCircle)
if not okFov then
	warn("[Hub] createFovCircle error: " .. tostring(errFov))
end

--// โหลด Luna UI
local function fetchText(url)
	local ok, res = pcall(function()
		return game:HttpGet(url, true)
	end)
	if ok and type(res) == "string" and #res > 200 then
		return res
	end
	local req = request or http_request or (syn and syn.request) or (http and http.request)
	if req then
		local okR, resp = pcall(req, { Url = url, Method = "GET" })
		if okR and type(resp) == "table" and type(resp.Body) == "string" and #resp.Body > 200 then
			return resp.Body
		end
	end
	return nil
end

if env.HubNoLuna then
	print("[Hub] Luna skipped (HubNoLuna = true)")
else
	for _, url in ipairs(LUNA_URLS) do
		local src = fetchText(url)
		if src then
			local fn, compileErr = loadstring(src)
			if fn then
				local okLib, lib = pcall(fn)
				if okLib and type(lib) == "table" then
					Luna = lib
					break
				elseif not okLib then
					warn("[Hub] Luna init error: " .. tostring(lib))
				end
			else
				warn("[Hub] Luna compile error: " .. tostring(compileErr))
			end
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

	NoclipToggle = Tab:CreateToggle({
		Name = "Noclip",
		Description = "Pass through walls and obstacles",
		CurrentValue = false,
		Callback = onNoclipToggle,
	}, "NoclipToggle")

	Tab:CreateToggle({
		Name = "Auto Noclip on Fly",
		Description = "Turn Noclip ON/OFF automatically when Fly toggles",
		CurrentValue = false,
		Callback = function(value)
			autoNoclipWithFly = (value == true)
			if autoNoclipWithFly and wantFly then
				setNoclip(true, false)
			end
		end,
	}, "AutoNoclipFly")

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
		Text = "Move: WASD / Joystick | Up: Space / E | Down: Shift / Q | Key: " .. CONFIG.ToggleKey.Name,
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
		Name = "ESP",
		Description = "Enable ESP lines and team info",
		CurrentValue = false,
		Callback = onEspToggle,
	}, "ESPLines")

	EspTab:CreateToggle({
		Name = "ESP Lines",
		Description = "Draw a line from screen center to players",
		CurrentValue = true,
		Callback = function(value)
			espShowLines = (value == true)
		end,
	}, "ESPShowLines")

	EspTab:CreateToggle({
		Name = "ESP Name & Team",
		Description = "Show [Team] Name [Distance] above players",
		CurrentValue = true,
		Callback = function(value)
			espShowNames = (value == true)
		end,
	}, "ESPShowNames")

	EspTab:CreateToggle({
		Name = "Team Color",
		Description = "Color ESP by each player's team color",
		CurrentValue = CONFIG.ESPUseTeamColor,
		Callback = function(value)
			CONFIG.ESPUseTeamColor = (value == true)
		end,
	}, "ESPTeamColor")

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

	--// แท็บ Aim
	local AimTab = Window:CreateTab({
		Name = "Aim",
		Icon = "my_location",
		ImageSource = "Material",
		ShowTitle = true,
	})

	AimLockToggle = AimTab:CreateToggle({
		Name = "Aim Lock (Camera)",
		Description = "Lock camera onto target head inside FOV (works on all executors)",
		CurrentValue = false,
		Callback = onAimLockToggle,
	}, "AimLock")

	SilentAimToggle = AimTab:CreateToggle({
		Name = "Silent Aim",
		Description = "Redirect shots/skills/mouse without moving camera",
		CurrentValue = false,
		Callback = onSilentAimToggle,
	}, "SilentAim")

	pcall(function()
		AimTab:CreateDropdown({
			Name = "Float Aim Mode",
			Description = "What the floating Aim button turns on",
			Options = { "Both", "Aim Lock", "Silent Aim" },
			CurrentOption = { "Both" },
			MultipleOptions = false,
			SpecialType = nil,
			Callback = function(option)
				floatAimMode = extractOption(option, "Both")
			end,
		}, "FloatAimMode")
	end)

	AimTab:CreateSlider({
		Name = "Aim Smooth (0 = Instant)",
		Range = { 0, 15 },
		Increment = 1,
		CurrentValue = aimSmooth,
		Callback = function(value)
			local v = tonumber(value)
			if v then
				aimSmooth = math.clamp(v, 0, 15)
			end
		end,
	}, "AimSmooth")

	FovSlider = AimTab:CreateSlider({
		Name = "FOV Radius",
		Range = { CONFIG.AimMinFov, CONFIG.AimMaxFov },
		Increment = 5,
		CurrentValue = CONFIG.AimDefaultFov,
		Callback = onFovSlider,
	}, "AimFov")

	AimTab:CreateToggle({
		Name = "Lock Head",
		Description = "ON = Head | OFF = HumanoidRootPart",
		CurrentValue = (CONFIG.AimPart == "Head"),
		Callback = function(value)
			CONFIG.AimPart = value and "Head" or "HumanoidRootPart"
		end,
	}, "AimLockHead")

	AimTab:CreateToggle({
		Name = "Team Check",
		Description = "Ignore players on your own team",
		CurrentValue = false,
		Callback = function(value)
			aimTeamCheck = (value == true)
		end,
	}, "AimTeamCheck")

	pcall(function()
		TeamDropdown = AimTab:CreateDropdown({
			Name = "Target Team",
			Description = "Aim at a specific team only (or All)",
			Options = getTeamList(),
			CurrentOption = { "All" },
			MultipleOptions = false,
			SpecialType = nil,
			Callback = function(option)
				aimTargetTeam = extractOption(option, "All")
			end,
		}, "AimTargetTeam")
	end)

	AimTab:CreateButton({
		Name = "Refresh Teams",
		Description = "Reload team list into Target Team dropdown",
		Callback = function()
			local list = getTeamList()
			if TeamDropdown then
				pcall(function()
					TeamDropdown:Set({ Options = list, CurrentOption = { aimTargetTeam } })
				end)
			end
			notify("Teams", "Found " .. tostring(#list - 1) .. " team(s)")
		end,
	})

	AimTab:CreateToggle({
		Name = "Wall Check",
		Description = "Only lock onto visible targets (not behind walls)",
		CurrentValue = false,
		Callback = function(value)
			aimWallCheck = (value == true)
		end,
	}, "AimWallCheck")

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
		Name = "Show FOV Circle",
		Description = "Draw the FOV circle at screen center",
		CurrentValue = true,
		Callback = function(value)
			aimShowFov = (value == true)
			refreshAim()
		end,
	}, "AimShowFov")

	AimTab:CreateToggle({
		Name = "Aim Button",
		Description = "Show / hide the floating Aim button",
		CurrentValue = true,
		Callback = function(value)
			if floatPanels.aim then
				floatPanels.aim.Visible = (value == true)
			end
		end,
	}, "AimButtonVisible")

	AimTab:CreateToggle({
		Name = "Hook Camera Ray",
		Description = "Silent Aim: redirect ViewportPointToRay / ScreenPointToRay (may lag on mobile)",
		CurrentValue = false,
		Callback = function(value)
			AimState.hookCameraRay = (value == true)
		end,
	}, "AimHookCameraRay")

	AimTab:CreateToggle({
		Name = "Hook Raycast (Guns/FPS)",
		Description = "Silent Aim: redirect workspace:Raycast (may lag on mobile)",
		CurrentValue = false,
		Callback = function(value)
			AimState.hookRaycast = (value == true)
		end,
	}, "AimHookRaycast")

	AimTab:CreateToggle({
		Name = "Redirect Tool Remotes",
		Description = "Silent Aim: aim skills fired from equipped weapon remotes",
		CurrentValue = true,
		Callback = function(value)
			AimState.toolRemotes = (value == true)
		end,
	}, "AimToolRemotes")

	AimTab:CreateToggle({
		Name = "Redirect All Combat Remotes",
		Description = "Silent Aim: also redirect ReplicatedStorage remotes with target positions",
		CurrentValue = false,
		Callback = function(value)
			AimState.allCombatRemotes = (value == true)
		end,
	}, "AimAllCombatRemotes")

	AimTab:CreateToggle({
		Name = "Face Target On Skill",
		Description = "Turn character toward target when a skill fires",
		CurrentValue = false,
		Callback = function(value)
			AimState.face = (value == true)
		end,
	}, "AimFace")

	AimTab:CreateToggle({
		Name = "Debug Log",
		Description = "Print remote / mouse activity in /console",
		CurrentValue = false,
		Callback = function(value)
			setDebug(value == true)
		end,
	}, "AimDebug")

	pcall(function()
		AimTab:CreateInput({
			Name = "Extra Aim Remote Name",
			Description = "Type a remote name from Debug Log to redirect it too",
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
		Range = { 1, 8 },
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
		Name = "Auto Click (Learn)",
		Description = "Automatically swing weapon to learn the game's hit remote",
		CurrentValue = true,
		Callback = function(value)
			fastAuto = (value == true)
		end,
	}, "FastAuto")

	FastTab:CreateToggle({
		Name = "Continuous Hit (No Wait)",
		Description = "Keep firing learned hit remote continuously without waiting for swings",
		CurrentValue = true,
		Callback = function(value)
			fastContinuous = (value == true)
		end,
	}, "FastContinuous")

	FastTab:CreateToggle({
		Name = "Target NPCs (Enemies)",
		Description = "Hit enemies in workspace." .. CONFIG.AimEnemyFolder,
		CurrentValue = true,
		Callback = function(value)
			fastTargetNpcs = (value == true)
		end,
	}, "FastTargetNpcs")

	FastTab:CreateToggle({
		Name = "Target Players (PvP)",
		Description = "Hit nearby players in range",
		CurrentValue = true,
		Callback = function(value)
			fastTargetPlayers = (value == true)
		end,
	}, "FastTargetPlayers")

	FastTab:CreateToggle({
		Name = "Team Check",
		Description = "Ignore players on your team during Fast Attack",
		CurrentValue = true,
		Callback = function(value)
			fastTeamCheck = (value == true)
		end,
	}, "FastTeamCheck")

	FastTab:CreateToggle({
		Name = "Fast Button",
		Description = "Show / hide the floating Fast button",
		CurrentValue = true,
		Callback = function(value)
			if floatPanels.fast then
				floatPanels.fast.Visible = (value == true)
			end
		end,
	}, "FastButtonVisible")

	FastTab:CreateToggle({
		Name = "Log Remotes",
		Description = "Print every remote call to /console",
		CurrentValue = false,
		Callback = function(value)
			setLogAll(value == true)
		end,
	}, "FastLogRemotes")
end

if Luna then
	local okUI, errUI = pcall(buildLunaUI)
	if not okUI then
		warn("[Hub] Luna UI error: " .. tostring(errUI))
		notify("Hub", "Luna UI error (see /console) - floating buttons still work")
	else
		print("[Hub] Luna UI ready")
	end
elseif not env.HubNoLuna then
	warn("[Fly] โหลด Luna UI ไม่สำเร็จ — ใช้ปุ่มลอย หรือปุ่ม " .. CONFIG.ToggleKey.Name .. " เปิด/ปิดบินแทน")
	notify("Hub", "Luna UI failed to load - using floating buttons")
end
