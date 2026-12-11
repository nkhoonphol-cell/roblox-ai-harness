--!strict
-- CameraController: Scriptable Camera for Roblox R6 (Casual Open World + Stealth + Action).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

export type CameraMode = "Explore" | "Melee" | "Aim"

local CONFIG = {
	-- Camera Framing & Zoom (TPS)
	PIVOT_HEIGHT = 1.65,
	TPS_MIN_ZOOM = 5.5,
	TPS_MAX_ZOOM = 14.0,
	TPS_DEFAULT_ZOOM = 9.5,
	ZOOM_STEP = 1.5,
	ZOOM_SMOOTH_SPEED = 12,
	EXPLORE_SHOULDER_X = 0.0,
	AIM_SHOULDER_X = 2.15,
	AIM_ZOOM = 5.0,
	SHOULDER_ZOOM_SCALE = 0.06,
	SHIFT_LOCK_Y_OFFSET = 0.25,
	SHOULDER_SMOOTH_SPEED = 11.0,
	TPS_LEAN_EXTRA_X = 0.85,
	SHOULDER_SWAP_KEY = Enum.KeyCode.T,
	SWAP_ONLY_WHEN_LOCKED_OR_AIM = true,
	RESET_SHOULDER_ON_SPAWN = true,

	-- FOV & Pitch
	DEFAULT_FOV = 70,
	AIM_FOV = 55,
	FOV_SMOOTH_SPEED = 10,
	MIN_PITCH = math.rad(-75),
	MAX_PITCH = math.rad(75),
	MOUSE_SENSITIVITY = 0.0035,
	AIM_SENSITIVITY_MULT = 0.6,

	-- Crouch & Lean Offsets
	CROUCH_Y_OFFSET = -1.25,
	CRAWL_Y_OFFSET = -2.15,
	CROUCH_SMOOTH_SPEED = 10,
	TPS_LEAN_X = 1.6,
	FPS_LEAN_X = 1.25,
	TPS_LEAN_ROLL = math.rad(3),
	FPS_LEAN_ROLL = math.rad(8),
	LEAN_SMOOTH_SPEED = 12,

	-- Wall Collision (Anti-Clipping)
	PIVOT_SPHERE_RADIUS = 0.45,
	CAM_SPHERE_RADIUS = 0.4,
	WALL_BUFFER = 0.3,
	COLLISION_PULL_IN_SPEED = 35,
	COLLISION_PULL_OUT_SPEED = 10,

	-- Control & Character Rotation
	LOCK_MOUSE_IN_EXPLORE = false,
	CHARACTER_TURN_SPEED = 18,
	DYNAMIC_TPS_SPRINT_FACING = true,
	SPRINT_TURN_SPEED = 14.0,
	RETURN_TO_CAM_TURN_SPEED = 18.0,

	-- True First Person & Head Hiding
	HEAD_HIDE_DISTANCE = 2.2,
	FPS_FORWARD_OFFSET = 0.28,
	FPS_MIN_PITCH = math.rad(-70),
	FPS_PITCH_FADE_ENABLED = true,
	FPS_FADE_START_PITCH = math.rad(-15),
	FPS_FADE_END_PITCH = math.rad(-60),
	FPS_FADE_SMOOTH_SPEED = 16,
	FPS_FADE_INCLUDE_ARMS = true,
	FPS_FADE_INCLUDE_TOOL = false,
	FPS_TORSO_MIN_TRANSPARENCY = 0.0,
	HIDE_ARMS_ON_CRAWL_FPS = true,

	-- Shift Lock (LeftAlt) & Dynamic Sprint
	SHIFT_LOCK_KEY = Enum.KeyCode.LeftAlt,
	SHIFT_LOCK_SHOULDER_X = 2.45,
	SPRINT_FOV_BOOST = 12,
	SPRINT_BANK_ROLL = math.rad(2.2),
	SPRINT_BOB_AMP_Y = 0.14,
	SPRINT_BOB_AMP_X = 0.08,
	SPRINT_BOB_FREQ = 11.5,
}

local RENDER_CORE_NAME = "CameraCoreUpdate"
local RENDER_EFFECTS_NAME = "CameraEffectsUpdate"
local RENDER_VISIBILITY_NAME = "CameraVisibilityUpdate"
local PRIORITY_CORE = Enum.RenderPriority.Camera.Value -- 200
local PRIORITY_EFFECTS = Enum.RenderPriority.Camera.Value + 1 -- 201
local PRIORITY_VISIBILITY = Enum.RenderPriority.Camera.Value + 5 -- 205

local R6_VISIBLE_LIMBS: { [string]: boolean } = {
	["Torso"] = true,
	["Left Arm"] = true,
	["Right Arm"] = true,
	["Left Leg"] = true,
	["Right Leg"] = true,
}

local HEAD_ATTACHMENTS: { [string]: boolean } = {
	["HatAttachment"] = true,
	["HairAttachment"] = true,
	["FaceFrontAttachment"] = true,
	["FaceCenterAttachment"] = true,
	["NeckAttachment"] = true,
}

local HEAD_ACCESSORY_TYPES: { [Enum.AccessoryType]: boolean } = {
	[Enum.AccessoryType.Hat] = true,
	[Enum.AccessoryType.Hair] = true,
	[Enum.AccessoryType.Face] = true,
	[Enum.AccessoryType.Neck] = true,
	[Enum.AccessoryType.Eyebrow] = true,
	[Enum.AccessoryType.Eyelash] = true,
}

local CameraController = {}

-- State
local _initialized = false
local _mode: CameraMode = "Explore"
local _stance: "Stand" | "Crouch" | "Crawl" = "Stand"
local _isFirstPerson = false
local _isShiftLocked = false
local _isSprinting = false
local _shoulderSide = 1
local _currentHorizontalX = 0
local _currentShiftLockY = 0
local _isCrouching = false
local _aimAllowed = false
local _isRotatingExplore = false
local _leanAlpha = 0

local _sprintAlpha = 0
local _turnBank = 0
local _runBobTime = 0
local _crosshairGui: ScreenGui? = nil

local _yaw = 0
local _pitch = 0
local _savedTpsZoom = CONFIG.TPS_DEFAULT_ZOOM
local _currentZoom = CONFIG.TPS_DEFAULT_ZOOM
local _effectiveZoom = CONFIG.TPS_DEFAULT_ZOOM
local _currentShoulderX = CONFIG.EXPLORE_SHOULDER_X
local _currentCrouchY = 0
local _currentLeanX = 0
local _currentRoll = 0
local _currentFov = CONFIG.DEFAULT_FOV

local _baseCameraCFrame = CFrame.identity
local _trauma = 0
local _recoilPitch = 0
local _recoilIntensity = 0

local _localPlayer = Players.LocalPlayer
local _character: Model? = nil
local _humanoid: Humanoid? = nil
local _headPartsToHide: { BasePart } = {}
local _headDecalsToHide: { [Decal | Texture]: number } = {}
local _torsoPartsToHide: { BasePart } = {}
local _torsoDecalsToHide: { [Decal | Texture]: number } = {}
local _armParts: { BasePart } = {}
local _legParts: { BasePart } = {}
local _toolParts: { BasePart } = {}
local _currentBodyFade = 0
local _wasHeadHidden = false
local _charConnections: { RBXScriptConnection } = {}

local function expAlpha(speed: number, dt: number): number
	return 1 - math.exp(-speed * dt)
end

local function clearCharConnections()
	for _, conn in _charConnections do
		conn:Disconnect()
	end
	table.clear(_charConnections)
end

local function isHeadOrNeckAccessory(accessory: Accessory, head: BasePart?): boolean
	if HEAD_ACCESSORY_TYPES[accessory.AccessoryType] then
		return true
	end

	for _, desc in accessory:GetDescendants() do
		if desc:IsA("Attachment") and HEAD_ATTACHMENTS[desc.Name] then
			return true
		elseif head and (desc:IsA("Weld") or desc:IsA("WeldConstraint") or desc:IsA("RigidConstraint") or desc:IsA("Motor6D")) then
			if desc.Part0 == head or desc.Part1 == head then
				return true
			end
		end
	end

	return false
end

local function collectDecals(root: Instance, out: { [Decal | Texture]: number })
	for _, desc in root:GetDescendants() do
		if desc:IsA("Decal") or desc:IsA("Texture") then
			if out[desc] == nil then
				out[desc] = desc.Transparency
			end
		end
	end
end

local function restoreDecalMap(decalMap: { [Decal | Texture]: number })
	for decal, origTrans in decalMap do
		if decal.Parent then
			decal.Transparency = origTrans
		end
	end
end

local function restoreHeadDecals()
	restoreDecalMap(_headDecalsToHide)
end

local function restoreTorsoDecals()
	restoreDecalMap(_torsoDecalsToHide)
end

local function rebuildVisibilityCache(character: Model)
	restoreHeadDecals()
	restoreTorsoDecals()
	table.clear(_headPartsToHide)
	table.clear(_headDecalsToHide)
	table.clear(_torsoPartsToHide)
	table.clear(_torsoDecalsToHide)
	table.clear(_armParts)
	table.clear(_legParts)
	table.clear(_toolParts)

	local headInst = character:FindFirstChild("Head")
	local head: BasePart? = if headInst and headInst:IsA("BasePart") then headInst else nil
	if head then
		table.insert(_headPartsToHide, head)
		collectDecals(head, _headDecalsToHide)
	end

	for _, child in character:GetChildren() do
		if child:IsA("BasePart") and R6_VISIBLE_LIMBS[child.Name] then
			if child.Name == "Torso" then
				table.insert(_torsoPartsToHide, child)
				collectDecals(child, _torsoDecalsToHide)
			elseif child.Name == "Left Arm" or child.Name == "Right Arm" then
				table.insert(_armParts, child)
			elseif child.Name == "Left Leg" or child.Name == "Right Leg" then
				table.insert(_legParts, child)
			end
		elseif child:IsA("Accessory") then
			if isHeadOrNeckAccessory(child, head) then
				for _, desc in child:GetDescendants() do
					if desc:IsA("BasePart") then
						table.insert(_headPartsToHide, desc)
					end
				end
				collectDecals(child, _headDecalsToHide)
			else
				for _, desc in child:GetDescendants() do
					if desc:IsA("BasePart") then
						table.insert(_torsoPartsToHide, desc)
					end
				end
				collectDecals(child, _torsoDecalsToHide)
			end
		elseif child:IsA("Tool") then
			for _, desc in child:GetDescendants() do
				if desc:IsA("BasePart") then
					table.insert(_toolParts, desc)
				end
			end
		end
	end
end

local function setPartsModifier(parts: { BasePart }, modifier: number)
	for _, part in parts do
		if part.Parent then
			part.LocalTransparencyModifier = modifier
		end
	end
end

local function applyVisibilityState(hideHead: boolean)
	if hideHead then
		setPartsModifier(_headPartsToHide, 1)
		for decal in _headDecalsToHide do
			if decal.Parent then
				decal.Transparency = 1
			end
		end
		_wasHeadHidden = true
	elseif _wasHeadHidden then
		setPartsModifier(_headPartsToHide, 0)
		restoreHeadDecals()
		_wasHeadHidden = false
	end

	if _isFirstPerson then
		local isCrawling = _character ~= nil and _character:GetAttribute("IsCrawling") == true
		local torsoAlpha = if isCrawling then 1 else math.max(CONFIG.FPS_TORSO_MIN_TRANSPARENCY, _currentBodyFade)
		setPartsModifier(_torsoPartsToHide, torsoAlpha)
		for decal, origTransparency in _torsoDecalsToHide do
			if decal.Parent then
				decal.Transparency = origTransparency + (1 - origTransparency) * torsoAlpha
			end
		end
		setPartsModifier(_legParts, _currentBodyFade)

		local armAlpha = if (isCrawling and CONFIG.HIDE_ARMS_ON_CRAWL_FPS)
			then 1
			elseif CONFIG.FPS_FADE_INCLUDE_ARMS then _currentBodyFade
			else 0
		setPartsModifier(_armParts, armAlpha)

		local toolAlpha = if CONFIG.FPS_FADE_INCLUDE_TOOL then _currentBodyFade else 0
		setPartsModifier(_toolParts, toolAlpha)
	else
		_currentBodyFade = 0
		setPartsModifier(_torsoPartsToHide, 0)
		setPartsModifier(_armParts, 0)
		setPartsModifier(_legParts, 0)
		setPartsModifier(_toolParts, 0)
		restoreTorsoDecals()
	end
end

local function spherecastSolid(origin: Vector3, radius: number, direction: Vector3, character: Model): RaycastResult?
	if direction.Magnitude < 0.001 then
		return nil
	end

	local filterList: { Instance } = { character }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.FilterDescendantsInstances = filterList

	for _ = 1, 6 do
		local result = workspace:Spherecast(origin, radius, direction, params)
		if not result then
			return nil
		end
		local hitPart = result.Instance
		if hitPart and (not hitPart.CanCollide or hitPart.Transparency >= 1) then
			table.insert(filterList, hitPart)
			params.FilterDescendantsInstances = filterList
		else
			return result
		end
	end

	return nil
end

local function onCharacterRemoving(character: Model)
	_currentBodyFade = 0
	_isSprinting = false
	applyVisibilityState(false)
	for _, desc in character:GetDescendants() do
		if desc:IsA("BasePart") then
			desc.LocalTransparencyModifier = 0
		end
	end
	clearCharConnections()
	table.clear(_headPartsToHide)
	table.clear(_headDecalsToHide)
	table.clear(_torsoPartsToHide)
	table.clear(_torsoDecalsToHide)
	table.clear(_armParts)
	table.clear(_legParts)
	table.clear(_toolParts)
	_wasHeadHidden = false

	if _humanoid then
		_humanoid.AutoRotate = true
	end
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true

	local camera = workspace.CurrentCamera
	if camera then
		camera.FieldOfView = CONFIG.DEFAULT_FOV
	end

	_character = nil
	_humanoid = nil
end

local function onCharacterAdded(character: Model)
	clearCharConnections()
	_character = character
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	_humanoid = humanoid
	humanoid.AutoRotate = not (_isFirstPerson or _mode == "Aim")

	_currentBodyFade = 0
	_isSprinting = false
	rebuildVisibilityCache(character)
	applyVisibilityState(_isFirstPerson)

	table.insert(
		_charConnections,
		character.ChildAdded:Connect(function()
			_currentBodyFade = 0
	_isSprinting = false
	rebuildVisibilityCache(character)
		end)
	)
	table.insert(
		_charConnections,
		character.ChildRemoved:Connect(function()
			_currentBodyFade = 0
	_isSprinting = false
	rebuildVisibilityCache(character)
		end)
	)

	local hrp = character:WaitForChild("HumanoidRootPart") :: BasePart
	local _, ry, _ = hrp.CFrame:ToEulerAnglesYXZ()
	_yaw = ry
	_pitch = 0

	local camera = workspace.CurrentCamera
	if camera then
		camera.FieldOfView = CONFIG.DEFAULT_FOV
		camera.CameraType = Enum.CameraType.Scriptable
	end
	if CONFIG.RESET_SHOULDER_ON_SPAWN then
		_shoulderSide = 1
		_currentHorizontalX = 0
	end
	_currentFov = CONFIG.DEFAULT_FOV
	_trauma = 0
	_recoilPitch = 0
	_recoilIntensity = 0
end

local function updateMouseBehavior(): boolean
	if _isFirstPerson or _mode == "Aim" or _isShiftLocked then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
		return true
	end

	if CONFIG.LOCK_MOUSE_IN_EXPLORE then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
		return true
	end

	if _isRotatingExplore then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		UserInputService.MouseIconEnabled = true
		return true
	end

	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
	return false
end

local function cameraCoreUpdate(rawDt: number)
	local character = _character
	local humanoid = _humanoid
	if not character or not humanoid or humanoid.Health <= 0 then
		return
	end
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return
	end

	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable

	local dt = math.min(rawDt, 0.1)
	local canRotate = updateMouseBehavior()

	if canRotate then
		local delta = UserInputService:GetMouseDelta()
		local sens = CONFIG.MOUSE_SENSITIVITY * (if _mode == "Aim" then CONFIG.AIM_SENSITIVITY_MULT else 1)
		local minPitch = if _isFirstPerson then CONFIG.FPS_MIN_PITCH else CONFIG.MIN_PITCH
		_yaw = _yaw - delta.X * sens
		_pitch = math.clamp(_pitch - delta.Y * sens, minPitch, CONFIG.MAX_PITCH)
	end

	-- Target values
	local targetZoom = if _isFirstPerson then 0 elseif _mode == "Aim" then CONFIG.AIM_ZOOM else _savedTpsZoom
	local isAiming = (_mode == "Aim")
	local zoomExtra = math.max(0, _currentZoom - CONFIG.TPS_MIN_ZOOM) * CONFIG.SHOULDER_ZOOM_SCALE
	local baseShoulderMag = 0
	if not _isFirstPerson then
		if isAiming then
			baseShoulderMag = CONFIG.AIM_SHOULDER_X
		elseif _isShiftLocked then
			baseShoulderMag = CONFIG.SHIFT_LOCK_SHOULDER_X + zoomExtra
		end
	end

	local targetHorizontalX = 0
	if _isFirstPerson then
		targetHorizontalX = _leanAlpha * CONFIG.FPS_LEAN_X
	else
		if baseShoulderMag == 0 then
			targetHorizontalX = _leanAlpha * CONFIG.TPS_LEAN_X
		else
			local baseShoulderX = _shoulderSide * baseShoulderMag
			if math.abs(_leanAlpha) <= 0.01 then
				targetHorizontalX = baseShoulderX
			elseif (_leanAlpha * _shoulderSide) > 0 then
				targetHorizontalX = baseShoulderX + _leanAlpha * CONFIG.TPS_LEAN_EXTRA_X
			else
				local oppositeTarget = -_shoulderSide * (baseShoulderMag + CONFIG.TPS_LEAN_EXTRA_X)
				targetHorizontalX = baseShoulderX + (oppositeTarget - baseShoulderX) * math.abs(_leanAlpha)
			end
		end
	end

	local targetShiftLockY = if (not _isFirstPerson and (_isShiftLocked or isAiming)) then CONFIG.SHIFT_LOCK_Y_OFFSET else 0
	local targetCrouchY = if _stance == "Crawl"
		then CONFIG.CRAWL_Y_OFFSET
		elseif _stance == "Crouch" or _isCrouching then CONFIG.CROUCH_Y_OFFSET
		else 0
	local targetRoll = -_leanAlpha * (if _isFirstPerson then CONFIG.FPS_LEAN_ROLL else CONFIG.TPS_LEAN_ROLL)
	local targetFov = if isAiming then CONFIG.AIM_FOV else CONFIG.DEFAULT_FOV + _sprintAlpha * CONFIG.SPRINT_FOV_BOOST

	-- Frame-rate independent exponential smoothing
	_currentZoom = _currentZoom + (targetZoom - _currentZoom) * expAlpha(CONFIG.ZOOM_SMOOTH_SPEED, dt)
	_currentHorizontalX = _currentHorizontalX + (targetHorizontalX - _currentHorizontalX) * expAlpha(CONFIG.SHOULDER_SMOOTH_SPEED, dt)
	_currentShiftLockY = _currentShiftLockY + (targetShiftLockY - _currentShiftLockY) * expAlpha(CONFIG.SHOULDER_SMOOTH_SPEED, dt)
	_currentCrouchY = _currentCrouchY + (targetCrouchY - _currentCrouchY) * expAlpha(CONFIG.CROUCH_SMOOTH_SPEED, dt)
	_currentRoll = _currentRoll + (targetRoll - _currentRoll) * expAlpha(CONFIG.LEAN_SMOOTH_SPEED, dt)
	_currentFov = _currentFov + (targetFov - _currentFov) * expAlpha(CONFIG.FOV_SMOOTH_SPEED, dt)

	local camRot = CFrame.fromEulerAnglesYXZ(_pitch, _yaw, 0)

	-- Pivot on HumanoidRootPart
	local basePivot = hrp.Position + Vector3.new(0, CONFIG.PIVOT_HEIGHT + _currentCrouchY + _currentShiftLockY, 0)
	local flatRight = Vector3.new(camRot.RightVector.X, 0, camRot.RightVector.Z)
	flatRight = if flatRight.Magnitude > 0.001 then flatRight.Unit else Vector3.xAxis
	local desiredPivot = basePivot + flatRight * _currentHorizontalX

	-- Pass 1: Pivot Spherecast
	local safePivot = desiredPivot
	local pivotDir = desiredPivot - basePivot
	local pivotHit = spherecastSolid(basePivot, CONFIG.PIVOT_SPHERE_RADIUS, pivotDir, character)
	if pivotHit then
		local safePivotDist = math.max(0, pivotHit.Distance - 0.25)
		safePivot = basePivot + pivotDir.Unit * safePivotDist
	end

	-- Pass 2: TPS Boom Spherecast
	local finalPos: Vector3
	if not _isFirstPerson then
		local boomDir = -camRot.LookVector * _currentZoom
		local boomHit = spherecastSolid(safePivot, CONFIG.CAM_SPHERE_RADIUS, boomDir, character)
		if boomHit then
			local hitZoom = math.max(0.5, boomHit.Distance - CONFIG.WALL_BUFFER)
			_effectiveZoom = _effectiveZoom + (hitZoom - _effectiveZoom) * expAlpha(CONFIG.COLLISION_PULL_IN_SPEED, dt)
		else
			_effectiveZoom = _effectiveZoom + (_currentZoom - _effectiveZoom) * expAlpha(CONFIG.COLLISION_PULL_OUT_SPEED, dt)
		end
		finalPos = safePivot - camRot.LookVector * _effectiveZoom
	else
		local flatLook = Vector3.new(camRot.LookVector.X, 0, camRot.LookVector.Z)
		flatLook = if flatLook.Magnitude > 0.001 then flatLook.Unit else -Vector3.zAxis
		local desiredFpsPos = basePivot + flatRight * _currentHorizontalX + flatLook * CONFIG.FPS_FORWARD_OFFSET
		local fpsHit = spherecastSolid(basePivot, 0.35, desiredFpsPos - basePivot, character)
		if fpsHit then
			local safeDist = math.max(0, fpsHit.Distance - 0.1)
			finalPos = basePivot + (desiredFpsPos - basePivot).Unit * safeDist
		else
			finalPos = desiredFpsPos
		end
		-- Keep FPS camera at least 0.35 studs above ground when crawling
		if _stance == "Crawl" then
			local groundHit = spherecastSolid(finalPos + Vector3.new(0, 0.5, 0), 0.25, Vector3.new(0, -1.2, 0), character)
			if groundHit then
				local minY = groundHit.Position.Y + 0.35
				if finalPos.Y < minY then
					finalPos = Vector3.new(finalPos.X, minY, finalPos.Z)
				end
			end
		end
	end

	_baseCameraCFrame = CFrame.new(finalPos) * camRot
	camera.Focus = CFrame.new(safePivot)
	camera.FieldOfView = _currentFov

	-- R6 Character Rotation Rule (Priority: FirstPerson/Aim > ShiftLock > Explore)
	if _isFirstPerson or _mode == "Aim" then
		humanoid.AutoRotate = false
		hrp.CFrame = hrp.CFrame:Lerp(
			CFrame.new(hrp.Position) * CFrame.Angles(0, _yaw, 0),
			expAlpha(CONFIG.CHARACTER_TURN_SPEED, dt)
		)
	elseif _isShiftLocked then
		humanoid.AutoRotate = false
		local moveDir = humanoid.MoveDirection
		local flatMove = Vector3.new(moveDir.X, 0, moveDir.Z)
		local useSprintFacing = CONFIG.DYNAMIC_TPS_SPRINT_FACING and _isSprinting and (flatMove.Magnitude > 0.05)
		if useSprintFacing then
			local moveUnit = flatMove.Unit
			local targetYaw = math.atan2(-moveUnit.X, -moveUnit.Z)
			hrp.CFrame = hrp.CFrame:Lerp(
				CFrame.new(hrp.Position) * CFrame.Angles(0, targetYaw, 0),
				expAlpha(CONFIG.SPRINT_TURN_SPEED, dt)
			)
		else
			hrp.CFrame = hrp.CFrame:Lerp(
				CFrame.new(hrp.Position) * CFrame.Angles(0, _yaw, 0),
				expAlpha(CONFIG.RETURN_TO_CAM_TURN_SPEED, dt)
			)
		end
	else
		humanoid.AutoRotate = true
	end

	if _crosshairGui then
		_crosshairGui.Enabled = _isShiftLocked or (_mode == "Aim") or _isFirstPerson
	end
end

local function cameraEffectsUpdate(rawDt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	local dt = math.min(rawDt, 0.1)

	-- Trauma & Recoil Shake
	local shakeOffset = Vector3.zero
	local shakeRot = CFrame.identity

	if _trauma > 0.001 then
		local mag = _trauma * _trauma * 0.4
		shakeOffset = Vector3.new(
			(math.random() - 0.5) * 2 * mag,
			(math.random() - 0.5) * 2 * mag,
			0
		)
		_trauma = math.max(0, _trauma - dt * 2.2)
	else
		_trauma = 0
	end

	if _recoilPitch > 0.0005 or _recoilIntensity > 0.0005 then
		local rx = _recoilPitch
		local ry = (math.random() - 0.5) * 2 * _recoilIntensity
		shakeRot = CFrame.Angles(rx, ry, 0)
		local decay = math.exp(-14 * dt)
		_recoilPitch *= decay
		_recoilIntensity *= decay
	else
		_recoilPitch = 0
		_recoilIntensity = 0
	end

	-- RunBob during Sprint (50% in TPS, 100% in FPS)
	if _sprintAlpha > 0.01 then
		_runBobTime += dt * CONFIG.SPRINT_BOB_FREQ
		local bobScale = if _isFirstPerson then 1.0 else 0.5
		local bobY = math.sin(_runBobTime * 2) * CONFIG.SPRINT_BOB_AMP_Y * _sprintAlpha * bobScale
		local bobX = math.cos(_runBobTime) * CONFIG.SPRINT_BOB_AMP_X * _sprintAlpha * bobScale
		shakeOffset += Vector3.new(bobX, bobY, 0)
	else
		_runBobTime = 0
	end

	local shakeOffsetCFrame = CFrame.new(shakeOffset) * shakeRot
	local totalRoll = _currentRoll + _turnBank * CONFIG.SPRINT_BANK_ROLL
	camera.CFrame = _baseCameraCFrame * CFrame.Angles(0, 0, totalRoll) * shakeOffsetCFrame
end

local function cameraVisibilityUpdate(rawDt: number)
	local dt = math.min(rawDt, 0.1)
	if _isFirstPerson and CONFIG.FPS_PITCH_FADE_ENABLED then
		local targetBodyFade = 0
		local span = CONFIG.FPS_FADE_START_PITCH - CONFIG.FPS_FADE_END_PITCH
		if span > 0.0001 then
			local t = math.clamp((CONFIG.FPS_FADE_START_PITCH - _pitch) / span, 0, 1)
			targetBodyFade = t * t * (3 - 2 * t)
		end
		_currentBodyFade += (targetBodyFade - _currentBodyFade) * expAlpha(CONFIG.FPS_FADE_SMOOTH_SPEED, dt)
		if _currentBodyFade < 0.002 then
			_currentBodyFade = 0
		elseif _currentBodyFade > 0.998 then
			_currentBodyFade = 1
		end
	else
		_currentBodyFade = 0
	end

	local shouldHideHead = _isFirstPerson or (_effectiveZoom < CONFIG.HEAD_HIDE_DISTANCE)
	applyVisibilityState(shouldHideHead)
end

-- Public API Contract
function CameraController:Init()
	if _initialized then
		return
	end
	_initialized = true

	if _localPlayer.Character then
		onCharacterAdded(_localPlayer.Character)
	end
	_localPlayer.CharacterAdded:Connect(onCharacterAdded)
	_localPlayer.CharacterAppearanceLoaded:Connect(function(character: Model)
		if character == _character then
			_currentBodyFade = 0
	_isSprinting = false
	rebuildVisibilityCache(character)
		end
	end)
	_localPlayer.CharacterRemoving:Connect(onCharacterRemoving)

	UserInputService.InputChanged:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseWheel then
			if not _isFirstPerson and _mode ~= "Aim" then
				_savedTpsZoom = math.clamp(
					_savedTpsZoom - input.Position.Z * CONFIG.ZOOM_STEP,
					CONFIG.TPS_MIN_ZOOM,
					CONFIG.TPS_MAX_ZOOM
				)
			end
		end
	end)

	-- Lightweight ShiftLockCrosshair ScreenGui
	local playerGui = _localPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "ShiftLockCrosshair"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.Enabled = false
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(6, 6)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.fromScale(0.5, 0.5)
	dot.BackgroundColor3 = Color3.new(1, 1, 1)
	dot.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = dot
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(0, 0, 0)
	stroke.Thickness = 1
	stroke.Parent = dot
	dot.Parent = gui
	gui.Parent = playerGui
	_crosshairGui = gui

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == CONFIG.SHIFT_LOCK_KEY then
			self:ToggleShiftLock()
		elseif input.KeyCode == CONFIG.SHOULDER_SWAP_KEY then
			if _isFirstPerson then
				return
			end
			if CONFIG.SWAP_ONLY_WHEN_LOCKED_OR_AIM and not (_isShiftLocked or _mode == "Aim") then
				return
			end
			self:ToggleShoulderSide()
		end
	end)

	RunService:BindToRenderStep(RENDER_CORE_NAME, PRIORITY_CORE, cameraCoreUpdate)
	RunService:BindToRenderStep(RENDER_EFFECTS_NAME, PRIORITY_EFFECTS, cameraEffectsUpdate)
	RunService:BindToRenderStep(RENDER_VISIBILITY_NAME, PRIORITY_VISIBILITY, cameraVisibilityUpdate)
end

function CameraController:SetMode(mode: CameraMode)
	_mode = mode
end

function CameraController:SetFirstPerson(enabled: boolean)
	if _isFirstPerson == enabled then
		return
	end
	_isFirstPerson = enabled
	if enabled then
		_currentZoom = 0
		_effectiveZoom = 0
		applyVisibilityState(true)
	end
end

function CameraController:ToggleFirstPerson()
	self:SetFirstPerson(not _isFirstPerson)
end

function CameraController:SetStance(stance: "Stand" | "Crouch" | "Crawl")
	_stance = stance
	_isCrouching = (stance == "Crouch")
end

function CameraController:SetCrouching(isCrouching: boolean)
	_isCrouching = isCrouching
	_stance = if isCrouching then "Crouch" else "Stand"
end

function CameraController:SetLean(leanAlpha: number)
	_leanAlpha = math.clamp(leanAlpha, -1, 1)
end

function CameraController:SetShoulderSide(side: number)
	_shoulderSide = if side < 0 then -1 else 1
end

function CameraController:ToggleShoulderSide()
	_shoulderSide = -_shoulderSide
end

function CameraController:GetShoulderSide(): number
	return _shoulderSide
end

function CameraController:SetAimAllowed(allowed: boolean)
	_aimAllowed = allowed
	if not allowed and _mode == "Aim" then
		_mode = "Explore"
	end
end

function CameraController:IsAimAllowed(): boolean
	return _aimAllowed
end

function CameraController:SetExploreRotating(rotating: boolean)
	_isRotatingExplore = rotating
end

function CameraController:IsCrouching(): boolean
	return _isCrouching
end

function CameraController:TriggerHitShake(intensity: number?)
	_trauma = math.clamp(_trauma + (intensity or 0.45), 0, 1)
end

function CameraController:TriggerRecoilShake(pitchKick: number?, intensity: number?)
	_recoilPitch = math.min(_recoilPitch + (pitchKick or 0.04), 0.25)
	_recoilIntensity = math.min(_recoilIntensity + (intensity or 0.015), 0.1)
end

function CameraController:SetShiftLock(enabled: boolean)
	_isShiftLocked = enabled
end

function CameraController:ToggleShiftLock()
	_isShiftLocked = not _isShiftLocked
end

function CameraController:IsFirstPerson(): boolean
	return _isFirstPerson
end

function CameraController:GetLookAngles(): (number, number)
	return _pitch, _yaw
end

function CameraController:IsShiftLocked(): boolean
	return _isShiftLocked
end

function CameraController:SetSprinting(active: boolean)
	_isSprinting = active
end

function CameraController:SetSprintAlpha(sprintAlpha: number, turnBank: number)
	_sprintAlpha = math.clamp(sprintAlpha, 0, 1)
	_turnBank = math.clamp(turnBank, -1, 1)
end

return CameraController
