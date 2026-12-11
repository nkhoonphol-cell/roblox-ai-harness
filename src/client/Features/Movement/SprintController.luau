--!strict
-- SprintController: Dynamic Sprint (LeftShift) with acceleration, directional multiplier, stamina, and turn banking.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local SprintController = {}

local CONFIG = {
	SPRINT_KEY = Enum.KeyCode.LeftShift,
	HOLD_TO_SPRINT = true, -- false = Toggle
	SLOW_WALK_KEY = Enum.KeyCode.LeftControl,
	HOLD_TO_SLOW_WALK = false, -- false = Toggle
	SLOW_WALK_SPEED = 9.0,
	CANCEL_SLOW_WALK_ON_SPRINT = true,

	WALK_SPEED = 16,
	SPRINT_SPEED = 24.5,
	ACCEL_SPEED = 7.5,
	DECEL_SPEED = 11.0,

	-- Directional multiplier (noticeable when Shift Lock is active)
	ALLOW_OMNIDIRECTIONAL_SHIFT_LOCK_SPRINT = true,
	FORWARD_DOT_THRESHOLD = 0.35,
	STRAFE_SPEED_MULT = 0.85,
	BACKWARD_SPEED_MULT = 0.72,

	-- Stamina (set false for unlimited sprint)
	ENABLE_STAMINA = true,
	MAX_STAMINA = 100,
	STAMINA_DRAIN_PER_SEC = 18,
	STAMINA_REGEN_PER_SEC = 24,
	STAMINA_REGEN_DELAY = 1.1,
	EXHAUSTED_RECOVERY_THRESHOLD = 20,

	-- Turn banking for R6AnimationController & CameraController
	TURN_BANK_SENSITIVITY = 0.35,
	TURN_BANK_SMOOTH = 10,
}

local localPlayer = Players.LocalPlayer
local setSprintRemote: RemoteEvent? = nil
local setSlowWalkRemote: RemoteEvent? = nil
local cameraController: any = nil
local crouchController: any = nil

local isInitialized = false
local wantsSprint = false
local wantsSlowWalk = false
local sprintBlockedUntilRelease = false
local serverSprintState = false
local serverSlowWalkState = false
local stamina = CONFIG.MAX_STAMINA
local lastSentStamina = CONFIG.MAX_STAMINA
local isExhausted = false
local lastSentExhausted = false
local lastSprintStopTime = 0

local currentSprintAlpha = 0
local currentTurnBank = 0
local currentSpeed = CONFIG.WALK_SPEED
local prevFlatLook: Vector3? = nil

local character: Model? = nil
local humanoid: Humanoid? = nil
local hrp: BasePart? = nil

local function expAlpha(speed: number, dt: number): number
	return 1 - math.exp(-speed * dt)
end

local function syncServerSprint(active: boolean)
	if serverSprintState == active then
		return
	end
	serverSprintState = active
	if setSprintRemote then
		setSprintRemote:FireServer(active)
	end
end

local function syncServerSlowWalk(active: boolean)
	if serverSlowWalkState == active then
		return
	end
	serverSlowWalkState = active
	if setSlowWalkRemote then
		setSlowWalkRemote:FireServer(active)
	end
end

local function cleanupCharacter()
	wantsSprint = false
	wantsSlowWalk = false
	sprintBlockedUntilRelease = false
	syncServerSprint(false)
	syncServerSlowWalk(false)
	stamina = CONFIG.MAX_STAMINA
	lastSentStamina = CONFIG.MAX_STAMINA
	isExhausted = false
	lastSentExhausted = false
	currentSprintAlpha = 0
	currentTurnBank = 0
	currentSpeed = CONFIG.WALK_SPEED
	prevFlatLook = nil
	character = nil
	humanoid = nil
	hrp = nil

	if cameraController and cameraController.SetSprintAlpha then
		cameraController:SetSprintAlpha(0, 0)
	end
end

local function bindCharacter(newChar: Model)
	cleanupCharacter()
	character = newChar
	humanoid = newChar:WaitForChild("Humanoid", 10) :: Humanoid?
	hrp = newChar:WaitForChild("HumanoidRootPart", 10) :: BasePart?

	if character then
		character:SetAttribute("Stamina", stamina)
		character:SetAttribute("MaxStamina", CONFIG.MAX_STAMINA)
		character:SetAttribute("IsExhausted", false)
		character:SetAttribute("IsSlowWalking", false)
		character:SetAttribute("SprintAlpha", 0)
		character:SetAttribute("TurnBank", 0)
	end
end

local function updateDynamicSprint(rawDt: number)
	local dt = math.min(rawDt, 0.1)
	if not character or not humanoid or not hrp or humanoid.Health <= 0 then
		return
	end

	local localStance = if crouchController and crouchController.GetLocalStance
		then crouchController:GetLocalStance()
		else ((character:GetAttribute("Stance") :: string?) or "Stand")
	local serverStance = (character:GetAttribute("Stance") :: string?) or "Stand"
	local isTrulyStanding = (localStance == "Stand") and (serverStance == "Stand")
	local isAiming = character:GetAttribute("IsAiming") == true

	if not isTrulyStanding then
		syncServerSprint(false)
		syncServerSlowWalk(false)
		character:SetAttribute("IsSlowWalking", false)

		currentSprintAlpha += (0 - currentSprintAlpha) * expAlpha(18, dt)
		currentTurnBank += (0 - currentTurnBank) * expAlpha(18, dt)
		character:SetAttribute("SprintAlpha", currentSprintAlpha)
		character:SetAttribute("TurnBank", currentTurnBank)
		if cameraController and cameraController.SetSprintAlpha then
			cameraController:SetSprintAlpha(currentSprintAlpha, currentTurnBank)
		end
		if cameraController and cameraController.SetSprinting then
			cameraController:SetSprinting(false)
		end

		if localStance == "Crouch" and humanoid.WalkSpeed > 8.1 then
			humanoid.WalkSpeed = 8
		elseif localStance == "Crawl" and humanoid.WalkSpeed > 4.6 then
			humanoid.WalkSpeed = 4.5
		end
		currentSpeed = humanoid.WalkSpeed

		if CONFIG.ENABLE_STAMINA then
			if os.clock() - lastSprintStopTime >= CONFIG.STAMINA_REGEN_DELAY then
				stamina = math.min(CONFIG.MAX_STAMINA, stamina + CONFIG.STAMINA_REGEN_PER_SEC * dt)
				if isExhausted and stamina >= CONFIG.EXHAUSTED_RECOVERY_THRESHOLD then
					isExhausted = false
				end
			end
			if isExhausted ~= lastSentExhausted then
				lastSentExhausted = isExhausted
				character:SetAttribute("IsExhausted", isExhausted)
			end
			if
				math.abs(stamina - lastSentStamina) >= 0.05
				or (stamina >= CONFIG.MAX_STAMINA and lastSentStamina < CONFIG.MAX_STAMINA)
			then
				lastSentStamina = stamina
				character:SetAttribute("Stamina", stamina)
			end
		end
		return
	end

	local stance = "Stand"

	local moveDir = humanoid.MoveDirection
	local flatMove = Vector3.new(moveDir.X, 0, moveDir.Z)
	local isMoving = flatMove.Magnitude > 0.05

	local look = hrp.CFrame.LookVector
	local flatLook = Vector3.new(look.X, 0, look.Z)
	flatLook = if flatLook.Magnitude > 0.001 then flatLook.Unit else -Vector3.zAxis

	local forwardDot = 1
	if isMoving then
		forwardDot = flatMove.Unit:Dot(flatLook)
	end

	local isFirstPerson = if cameraController and cameraController.IsFirstPerson then cameraController:IsFirstPerson() else false
	local isShiftLocked = if cameraController and cameraController.IsShiftLocked then cameraController:IsShiftLocked() else false

	local canSprintByStance = (stance == "Stand") and (not isAiming)
	local canSprintByDirection = if CONFIG.ALLOW_OMNIDIRECTIONAL_SHIFT_LOCK_SPRINT
		and isShiftLocked
		and not isFirstPerson
		and not isAiming
		then isMoving
		else (isMoving and (forwardDot >= CONFIG.FORWARD_DOT_THRESHOLD))
	local canSprintByStamina = (not CONFIG.ENABLE_STAMINA) or (not isExhausted and stamina > 0)

	local isActivelySprinting = wantsSprint and canSprintByStance and canSprintByDirection and canSprintByStamina
	syncServerSprint(isActivelySprinting)
	if cameraController and cameraController.SetSprinting then
		cameraController:SetSprinting(isActivelySprinting)
	end

	if CONFIG.ENABLE_STAMINA then
		if isActivelySprinting then
			stamina = math.max(0, stamina - CONFIG.STAMINA_DRAIN_PER_SEC * dt)
			lastSprintStopTime = os.clock()
			if stamina <= 0 then
				isExhausted = true
			end
		else
			if os.clock() - lastSprintStopTime >= CONFIG.STAMINA_REGEN_DELAY then
				stamina = math.min(CONFIG.MAX_STAMINA, stamina + CONFIG.STAMINA_REGEN_PER_SEC * dt)
				if isExhausted and stamina >= CONFIG.EXHAUSTED_RECOVERY_THRESHOLD then
					isExhausted = false
				end
			end
		end
		if isExhausted ~= lastSentExhausted then
			lastSentExhausted = isExhausted
			character:SetAttribute("IsExhausted", isExhausted)
		end
		if
			math.abs(stamina - lastSentStamina) >= 0.05
			or (stamina <= 0 and lastSentStamina > 0)
			or (stamina >= CONFIG.MAX_STAMINA and lastSentStamina < CONFIG.MAX_STAMINA)
		then
			lastSentStamina = stamina
			character:SetAttribute("Stamina", stamina)
		end
	end

	if stance == "Stand" then
		local isSlowWalking = false
		local targetSpeed = CONFIG.WALK_SPEED

		if isActivelySprinting then
			if CONFIG.CANCEL_SLOW_WALK_ON_SPRINT then
				wantsSlowWalk = false
			end
			targetSpeed = CONFIG.SPRINT_SPEED
		elseif wantsSlowWalk and not isAiming then
			isSlowWalking = true
			targetSpeed = CONFIG.SLOW_WALK_SPEED
			if isMoving then
				if forwardDot < -0.2 then
					targetSpeed *= CONFIG.BACKWARD_SPEED_MULT
				elseif forwardDot < 0.35 then
					targetSpeed *= CONFIG.STRAFE_SPEED_MULT
				end
			end
		elseif isMoving then
			if forwardDot < -0.2 then
				targetSpeed = CONFIG.WALK_SPEED * CONFIG.BACKWARD_SPEED_MULT
			elseif forwardDot < 0.35 then
				targetSpeed = CONFIG.WALK_SPEED * CONFIG.STRAFE_SPEED_MULT
			end
		end

		syncServerSlowWalk(isSlowWalking)
		character:SetAttribute("IsSlowWalking", isSlowWalking)

		local rate = if targetSpeed > currentSpeed then CONFIG.ACCEL_SPEED else CONFIG.DECEL_SPEED
		currentSpeed += (targetSpeed - currentSpeed) * expAlpha(rate, dt)
		humanoid.WalkSpeed = currentSpeed
	else
		syncServerSlowWalk(false)
		character:SetAttribute("IsSlowWalking", false)
		currentSpeed = humanoid.WalkSpeed
	end

	-- Velocity-driven SprintAlpha
	local vel = hrp.AssemblyLinearVelocity
	local actualSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local speedRange = math.max(0.1, CONFIG.SPRINT_SPEED - CONFIG.WALK_SPEED)
	local targetSprintAlpha = math.clamp((actualSpeed - CONFIG.WALK_SPEED) / speedRange, 0, 1)
	currentSprintAlpha += (targetSprintAlpha - currentSprintAlpha) * expAlpha(10, dt)

	-- Turn banking
	local targetBank = 0
	if prevFlatLook and currentSprintAlpha > 0.05 then
		local crossY = prevFlatLook:Cross(flatLook).Y
		local angularVel = math.asin(math.clamp(crossY, -1, 1)) / math.max(dt, 0.001)
		targetBank = math.clamp(-angularVel * CONFIG.TURN_BANK_SENSITIVITY, -1, 1) * currentSprintAlpha
	end
	prevFlatLook = flatLook
	currentTurnBank += (targetBank - currentTurnBank) * expAlpha(CONFIG.TURN_BANK_SMOOTH, dt)

	character:SetAttribute("SprintAlpha", currentSprintAlpha)
	character:SetAttribute("TurnBank", currentTurnBank)

	if cameraController and cameraController.SetSprintAlpha then
		cameraController:SetSprintAlpha(currentSprintAlpha, currentTurnBank)
	end
end

function SprintController:ForceStopSprint(requireKeyRelease: boolean?)
	wantsSprint = false
	wantsSlowWalk = false
	if requireKeyRelease == true and UserInputService:IsKeyDown(CONFIG.SPRINT_KEY) then
		sprintBlockedUntilRelease = true
	end
	syncServerSprint(false)
	syncServerSlowWalk(false)
	currentSprintAlpha = 0
	currentTurnBank = 0
	currentSpeed = math.min(currentSpeed, CONFIG.WALK_SPEED)
	if character then
		character:SetAttribute("SprintAlpha", 0)
		character:SetAttribute("TurnBank", 0)
		character:SetAttribute("IsSlowWalking", false)
	end
	if cameraController and cameraController.SetSprintAlpha then
		cameraController:SetSprintAlpha(0, 0)
	end
	if cameraController and cameraController.SetSprinting then
		cameraController:SetSprinting(false)
	end
end

function SprintController:Init(deps: {
	CameraController: any?,
	CrouchController: any?,
	SetSprintRemote: RemoteEvent?,
	SetSlowWalkRemote: RemoteEvent?,
}?)
	if isInitialized then
		return
	end
	isInitialized = true

	if deps then
		cameraController = deps.CameraController
		crouchController = deps.CrouchController
		setSprintRemote = deps.SetSprintRemote
		setSlowWalkRemote = deps.SetSlowWalkRemote
	end

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == CONFIG.SPRINT_KEY then
			if sprintBlockedUntilRelease then
				return
			end
			local currentStance = if crouchController and crouchController.GetLocalStance
				then crouchController:GetLocalStance()
				else ((if character then character:GetAttribute("Stance") :: string? else nil) or "Stand")
			if currentStance ~= "Stand" then
				if crouchController and crouchController.TryStandUp then
					local stoodUp = crouchController:TryStandUp()
					if not stoodUp then
						return
					end
				else
					return
				end
			end
			if CONFIG.HOLD_TO_SPRINT then
				wantsSprint = true
			else
				wantsSprint = not wantsSprint
			end
		elseif input.KeyCode == CONFIG.SLOW_WALK_KEY then
			local currentStance = if crouchController and crouchController.GetLocalStance
				then crouchController:GetLocalStance()
				else ((if character then character:GetAttribute("Stance") :: string? else nil) or "Stand")
			if currentStance ~= "Stand" then
				return
			end
			if CONFIG.HOLD_TO_SPRINT and UserInputService:IsKeyDown(CONFIG.SPRINT_KEY) then
				return
			end
			if not CONFIG.HOLD_TO_SPRINT and wantsSprint then
				wantsSprint = false
			end
			if CONFIG.HOLD_TO_SLOW_WALK then
				wantsSlowWalk = true
			else
				wantsSlowWalk = not wantsSlowWalk
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.KeyCode == CONFIG.SPRINT_KEY then
			sprintBlockedUntilRelease = false
			if CONFIG.HOLD_TO_SPRINT then
				wantsSprint = false
			end
		elseif CONFIG.HOLD_TO_SLOW_WALK and input.KeyCode == CONFIG.SLOW_WALK_KEY then
			wantsSlowWalk = false
		end
	end)

	UserInputService.WindowFocusReleased:Connect(function()
		sprintBlockedUntilRelease = false
		if CONFIG.HOLD_TO_SPRINT then
			wantsSprint = false
		end
		if CONFIG.HOLD_TO_SLOW_WALK then
			wantsSlowWalk = false
		end
	end)

	localPlayer.CharacterAdded:Connect(bindCharacter)
	localPlayer.CharacterRemoving:Connect(cleanupCharacter)
	if localPlayer.Character then
		bindCharacter(localPlayer.Character)
	end

	RunService:BindToRenderStep("DynamicSprintUpdate", Enum.RenderPriority.Character.Value, updateDynamicSprint)
end

return SprintController
