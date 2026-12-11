--!strict
-- R6AnimationController: Manages R6 AnimationTracks and Procedural Motor6D Pose Layer (Crouch + Lean + Aim).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contracts = require(ReplicatedStorage.Shared.Contracts)
local R6Animations = require(ReplicatedStorage.Shared.R6Animations)
local CameraController = require(script.Parent.Parent.Camera.CameraController)

local CONFIG = {
	HEAD_LOOK_ENABLED = true,
	HEAD_MAX_YAW = math.rad(65),
	HEAD_MAX_PITCH_UP = math.rad(35),
	HEAD_MAX_PITCH_DOWN = math.rad(35),
	HEAD_RETURN_WHEN_BEHIND = true,
	HEAD_BEHIND_CUTOFF = math.rad(115),
	HEAD_LOOK_SMOOTH_SPEED = 12.0,
	HEAD_LOOK_CRAWL_YAW_SCALE = 0.45,
	REPLICATE_HEAD_LOOK = true,
	HEAD_LOOK_SYNC_INTERVAL = 0.1,
	UPPER_BODY_TWIST_ENABLED = true,
	UPPER_BODY_TWIST_RATIO = 0.20,
	UPPER_BODY_MAX_YAW = math.rad(14),
	UPPER_BODY_TWIST_SMOOTH_SPEED = 10.0,
	UPPER_BODY_ALLOW_DURING_CROUCH = true,
	HIP_COUNTER_TWIST_ENABLED = true,

	-- 8-Way Directional Legs (R6 Hip Strafe / Diagonal Turn)
	EIGHT_WAY_LEGS_ENABLED = true,
	HIP_MAX_STRAFE_YAW = math.rad(46),
	HIP_BACKWARD_SCALE = 0.75,
	HIP_STRAFE_SMOOTH_SPEED = 12.0,
	HIP_STRAFE_MIN_SPEED = 0.6,
	REVERSE_WALK_ANIM_ON_BACKPEDAL = true,

	-- Upper Body Pitch (Torso + Neck pitch following camera)
	BODY_PITCH_ENABLED = true,
	BODY_PITCH_TORSO_RATIO = 0.38,
	BODY_PITCH_MAX_UP = math.rad(20),
	BODY_PITCH_MAX_DOWN = math.rad(22),
	BODY_PITCH_SMOOTH_SPEED = 11.0,
	BODY_PITCH_HIP_COMPENSATION = true,
	BODY_PITCH_ARM_FOLLOW_RATIO = 0.45,

	-- R6 Procedural Crawl Tuning
	CRAWL_SMOOTH_SPEED = 11.0,
	CRAWL_CYCLE_SPEED = 1.35,
	CRAWL_ROOT_OFFSET_Y = -2.02,
	CRAWL_ROOT_OFFSET_Z = 0.25,
	CRAWL_ROOT_PITCH_X = math.rad(-78),
	CRAWL_ROOT_SWAY_YAW = math.rad(7),
	CRAWL_ROOT_ROLL_Z = math.rad(4.5),
	CRAWL_ROOT_HIP_SHIFT_X = 0.12,
	CRAWL_NECK_PITCH_X = math.rad(68),
	CRAWL_NECK_YAW_SCALE = 0.45,
	CRAWL_ARM_BASE_PITCH_X = math.rad(118),
	CRAWL_ARM_SWING_X = math.rad(28),
	CRAWL_ARM_SWING_Z = math.rad(10),
	CRAWL_HIP_BASE_PITCH_X = math.rad(8),
	CRAWL_HIP_PUSH_SWING_X = math.rad(15),
	CRAWL_HIP_OUTWARD_SPLAY_Z = math.rad(6),
	CRAWL_HIP_MAX_YAW_Y = math.rad(7),
	CRAWL_HIP_TUCK_Y = 0.12,

	-- Hip Socket Cohesion & Auto Seam-Tuck
	HIP_SEAM_TUCK_ENABLED = true,
	HIP_SEAM_TUCK_PER_RAD = 0.14,
	HIP_SEAM_TUCK_MAX = 0.16,

	-- Crouch Hip & Root Cohesion
	CROUCH_ROOT_OFFSET_Y = -0.68,
	CROUCH_HIP_EXTRA_Y = 0.22,
	CROUCH_HIP_EXTRA_Z = -0.10,
	CROUCH_HIP_BASE_PITCH_X = math.rad(14),

	-- 1. Stride Calibration
	STAND_WALK_REF_SPEED = 18.0,
	STAND_MIN_ANIM_SPEED = 0.28,
	STAND_MAX_ANIM_SPEED = 1.48,
	STAND_WEIGHT_REF_SPEED = 14.5,
	SLOW_WALK_MAX_WEIGHT = 0.68,
	SPRINT_ANIM_REF_SPEED = 22.0,
	CROUCH_CYCLE_SPEED = 0.88,
	CROUCH_LEG_SWING_MAX = math.rad(21),

	-- 2. Idle Breathing
	BREATH_ENABLED = true,
	BREATH_SPEED = 2.1,
	BREATH_OFFSET_Y = 0.032,
	BREATH_ARM_ROLL_Z = math.rad(1.6),

	-- 3. Start / Stop Acceleration Inertia
	INERTIA_ENABLED = true,
	INERTIA_PITCH_SENS = 0.0085,
	INERTIA_ROLL_SENS = 0.0065,
	INERTIA_MAX_ANGLE = math.rad(7.5),
	INERTIA_SMOOTH_SPEED = 11.0,

	-- 4. Jump / Mid-Air / Soft Landing Squash
	AIR_LAND_ANIM_ENABLED = true,
	JUMP_TUCK_HIP_X = math.rad(18),
	FALL_LEG_SWING_X = math.rad(10),
	LAND_SQUASH_MAX_Y = -0.42,
	LAND_SQUASH_HIP_X = math.rad(22),
	LAND_SQUASH_RETURN_SPEED = 13.0,
	LAND_MIN_FALL_SPEED = 14.0,

	-- 5. Subtle Walk/Sprint Torso Counter-Twist
	LOCOMOTION_TWIST_ENABLED = true,
	WALK_TORSO_TWIST_Y = math.rad(3.5),
	SPRINT_TORSO_TWIST_Y = math.rad(6.5),

	-- 6. Stylized R6 Spring Physics
	STYLIZED_SPRINGS_ENABLED = true,
	STANCE_SPRING_FREQ = 2.6,
	STANCE_SPRING_DAMPING = 0.72,
	LAND_SPRING_FREQ = 3.2,
	LAND_SPRING_DAMPING = 0.58,
	INERTIA_SPRING_FREQ = 2.4,
	INERTIA_SPRING_DAMPING = 0.65,
	HEAD_LAG_SPRING_FREQ = 2.1,
	HEAD_LAG_SPRING_DAMPING = 0.75,
	ARM_LAG_SPRING_FREQ = 2.3,
	ARM_LAG_SPRING_DAMPING = 0.72,

	-- R6 Blocky Silhouette & Anti-Clip Guards
	ARM_MIN_OUTWARD_ROLL = math.rad(3.2),
	SHOULDER_SEAM_TUCK_PER_RAD = 0.045,
	SHOULDER_SEAM_TUCK_MAX = 0.075,

	-- Expressive R6 Character Appeal
	IDLE_SWAY_SPEED = 1.15,
	IDLE_SWAY_ROLL = math.rad(1.4),
	IDLE_SWAY_OFFSET_X = 0.025,
	WALK_BOUNCE_Y = 0.065,
	WALK_HIP_ROLL_Z = math.rad(2.8),
	SPRINT_BOUNCE_Y = 0.14,
	SPRINT_HIP_ROLL_Z = math.rad(4.8),
	CROUCH_IDLE_READY_TWIST_Y = math.rad(8),
	CROUCH_IDLE_ARM_GUARD_X = math.rad(14),

	-- 7. R6 Left / Right Strafe Animation
	STRAFE_ANIM_ENABLED = true,
	STRAFE_ACTIVATION_DOT = 0.45,
	STRAFE_FULL_DOT = 0.85,
	STRAFE_SMOOTH_SPEED = 12.0,
	STRAFE_CYCLE_SPEED = 0.72,
	STRAFE_CROUCH_CYCLE_SPEED = 0.95,
	STRAFE_LEG_SPLAY_Z = math.rad(22),
	STRAFE_LEG_CROSS_X = math.rad(10),
	STRAFE_LEG_TOE_YAW_Y = math.rad(18),
	STRAFE_CROUCH_LEG_SCALE = 0.78,
	STRAFE_TORSO_LEAN_Z = math.rad(6.5),
	STRAFE_TORSO_TWIST_Y = math.rad(10),
	STRAFE_BOUNCE_Y = 0.075,
	STRAFE_ARM_BALANCE_Z = math.rad(10),
	STRAFE_ARM_SWING_X = math.rad(12),
}

type CharacterRigState = {
	character: Model,
	humanoid: Humanoid,
	hrp: BasePart,
	torso: BasePart,
	baseC0: { [Motor6D]: CFrame },
	joints: {
		rootJoint: Motor6D?,
		neck: Motor6D?,
		leftShoulder: Motor6D?,
		rightShoulder: Motor6D?,
		leftHip: Motor6D?,
		rightHip: Motor6D?,
	},
	tracks: {
		melee: AnimationTrack?,
		lunge: AnimationTrack?,
		slowWalk: AnimationTrack?,
		sprint: AnimationTrack?,
		crouchIdle: AnimationTrack?,
		crouchWalk: AnimationTrack?,
		crawlIdle: AnimationTrack?,
		crawlMove: AnimationTrack?,
		gunAim: AnimationTrack?,
		land: AnimationTrack?,
		strafeLeft: AnimationTrack?,
		strafeRight: AnimationTrack?,
		walkBackward: AnimationTrack?,
		crouchStrafeLeft: AnimationTrack?,
		crouchStrafeRight: AnimationTrack?,
	},
	crouchAlpha: number,
	crawlAlpha: number,
	slowAlpha: number,
	leanAlpha: number,
	aimAlpha: number,
	walkCycle: number,
	sprintCycle: number,
	slowCycle: number,
	crawlCycle: number,
	currentHeadYaw: number,
	currentHeadPitch: number,
	currentTwistYaw: number,
	currentHipStrafeYaw: number,
	currentBodyPitch: number,
	lastSyncedHeadYaw: number,
	lastSyncedHeadPitch: number,
	lastHeadSyncTime: number,
	breathTime: number,
	prevFlatVel: Vector3,
	inertiaPitch: number,
	inertiaRoll: number,
	airAlpha: number,
	airPhase: number,
	peakFallSpeed: number,
	landSquashAlpha: number,
	locoCycle: number,
	crouchVel: number,
	crawlVel: number,
	landPos: number,
	landVel: number,
	inertiaPitchVel: number,
	inertiaRollVel: number,
	headLagPitch: number,
	headLagPitchVel: number,
	headLagRoll: number,
	headLagRollVel: number,
	armLagPitch: number,
	armLagPitchVel: number,
	strafeAlpha: number,
	strafeDir: number,
	strafeCycle: number,
	baseAnimateSuppressed: boolean,
	connections: { RBXScriptConnection },
}

local R6AnimationController = {}

local _initialized = false
local _localPlayer = Players.LocalPlayer
local _updateHeadLookRemote: RemoteEvent? = nil
local _rigStates: { [Model]: CharacterRigState } = {}
local _playerConnections: { [Player]: { RBXScriptConnection } } = {}

local function expAlpha(speed: number, dt: number): number
	return 1 - math.exp(-speed * dt)
end

local function stepSpring(
	x: number,
	v: number,
	target: number,
	freqHz: number,
	dampingRatio: number,
	dt: number
): (number, number)
	local steps = math.max(1, math.ceil(dt / 0.016))
	local subDt = dt / steps
	local omega = freqHz * 2 * math.pi
	local omegaSq = omega * omega
	local twoZetaOmega = 2 * dampingRatio * omega
	for _ = 1, steps do
		local accel = (target - x) * omegaSq - twoZetaOmega * v
		v += accel * subDt
		x += v * subDt
	end
	return x, v
end

local function snappyBounce(phase: number): number
	return math.pow(math.abs(math.sin(phase)), 0.72)
end

local function applyShoulderTransform(
	baseC0: CFrame,
	isRightArm: boolean,
	extraOffset: Vector3,
	rx: number,
	ry: number,
	rz: number,
	enforceOutwardClearance: boolean,
	minOutwardRoll: number,
	seamTuckPerRad: number,
	seamTuckMax: number
): CFrame
	local safeRz = rz
	if enforceOutwardClearance then
		if isRightArm then
			safeRz = math.max(safeRz, minOutwardRoll)
		else
			safeRz = math.min(safeRz, -minOutwardRoll)
		end
	end
	local tuckX = math.clamp(math.abs(rx) * seamTuckPerRad, 0, seamTuckMax)
	local inwardDir = if isRightArm then -1 else 1
	local finalOffset = extraOffset + Vector3.new(inwardDir * tuckX, 0, 0)
	return CFrame.new(baseC0.Position + finalOffset) * CFrame.Angles(rx, ry, safeRz) * baseC0.Rotation
end

local function applyPart0Transform(baseC0: CFrame, offset: Vector3, rx: number, ry: number, rz: number): CFrame
	return CFrame.new(baseC0.Position + offset) * CFrame.Angles(rx, ry, rz) * baseC0.Rotation
end

local function applyHipSocketTransform(
	baseC0: CFrame,
	isRightHip: boolean,
	extraOffset: Vector3,
	rx: number,
	ry: number,
	rz: number
): CFrame
	local socketInTorso = Vector3.new(if isRightHip then 0.5 else -0.5, -1, 0)
	local offsetFromSocket = baseC0.Position - socketInTorso
	local rot = CFrame.Angles(rx, ry, rz)
	return CFrame.new(socketInTorso + extraOffset) * rot * CFrame.new(offsetFromSocket) * baseC0.Rotation
end

local function computeHipSeamTuck(rx: number, ry: number, rz: number): number
	if not CONFIG.HIP_SEAM_TUCK_ENABLED then
		return 0
	end
	local bendMag = math.abs(rx) + math.abs(rz) * 0.85 + math.abs(ry) * 0.35
	return math.clamp(bendMag * CONFIG.HIP_SEAM_TUCK_PER_RAD, 0, CONFIG.HIP_SEAM_TUCK_MAX)
end

local function loadTrackIfValid(
	animator: Animator?,
	assetId: string?,
	priority: Enum.AnimationPriority,
	looped: boolean
): AnimationTrack?
	if not animator or not assetId or assetId == "" then
		return nil
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = assetId
	local ok, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	anim:Destroy()
	if not ok or not track then
		return nil
	end
	track.Priority = priority
	track.Looped = looped
	return track
end

local function syncDefaultAnimateIds(character: Model)
	local animate = character:FindFirstChild("Animate")
	if not animate then
		return
	end

	local walkId = if R6Animations.CustomWalk ~= "" then R6Animations.CustomWalk else R6Animations.Walk
	local mapping: { [string]: { [string]: string } } = {
		idle = { Animation1 = R6Animations.Idle1, Animation2 = R6Animations.Idle2 },
		walk = { WalkAnim = walkId },
		run = { RunAnim = walkId },
		jump = { JumpAnim = R6Animations.Jump },
		fall = { FallAnim = R6Animations.Fall },
		climb = { ClimbAnim = R6Animations.Climb },
		sit = { SitAnim = R6Animations.Sit },
		toolnone = { ToolNoneAnim = R6Animations.ToolNone },
	}

	for folderName, anims in mapping do
		local folder = animate:FindFirstChild(folderName)
		if folder then
			for animName, animId in anims do
				local animObj = folder:FindFirstChild(animName)
				if animObj and animObj:IsA("Animation") and animId ~= "" then
					animObj.AnimationId = animId
				end
			end
		end
	end
end

local function cleanupCharacter(character: Model)
	local state = _rigStates[character]
	if not state then
		return
	end

	for _, conn in state.connections do
		conn:Disconnect()
	end
	table.clear(state.connections)

	for _, track in state.tracks :: { [string]: AnimationTrack? } do
		if track then
			pcall(function()
				track:Stop(0)
			end)
		end
	end

	for motor, c0 in state.baseC0 do
		if motor.Parent then
			motor.C0 = c0
		end
	end

	table.clear(state.baseC0)
	_rigStates[character] = nil
end

local function setupCharacter(character: Model)
	cleanupCharacter(character)

	local humanoid = character:WaitForChild("Humanoid", 5) :: Humanoid?
	local hrp = character:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	local torso = character:WaitForChild("Torso", 5) :: BasePart?
	if not humanoid or not hrp or not torso then
		return
	end

	syncDefaultAnimateIds(character)

	local animator = humanoid:FindFirstChildOfClass("Animator")
	local meleeId = if R6Animations.MeleeSwing ~= "" then R6Animations.MeleeSwing else R6Animations.ToolSlash

	local rootJoint = hrp:FindFirstChild("RootJoint") :: Motor6D?
	local neck = torso:FindFirstChild("Neck") :: Motor6D?
	local leftShoulder = torso:FindFirstChild("Left Shoulder") :: Motor6D?
	local rightShoulder = torso:FindFirstChild("Right Shoulder") :: Motor6D?
	local leftHip = torso:FindFirstChild("Left Hip") :: Motor6D?
	local rightHip = torso:FindFirstChild("Right Hip") :: Motor6D?

	local baseC0: { [Motor6D]: CFrame } = {}
	for _, motor in { rootJoint, neck, leftShoulder, rightShoulder, leftHip, rightHip } do
		if motor and motor:IsA("Motor6D") then
			baseC0[motor] = motor.C0
		end
	end

	local state: CharacterRigState = {
		character = character,
		humanoid = humanoid,
		hrp = hrp,
		torso = torso,
		baseC0 = baseC0,
		joints = {
			rootJoint = rootJoint,
			neck = neck,
			leftShoulder = leftShoulder,
			rightShoulder = rightShoulder,
			leftHip = leftHip,
			rightHip = rightHip,
		},
		tracks = {
			melee = loadTrackIfValid(animator, meleeId, Enum.AnimationPriority.Action2, false),
			lunge = loadTrackIfValid(animator, R6Animations.ToolLunge, Enum.AnimationPriority.Action2, false),
			slowWalk = loadTrackIfValid(animator, R6Animations.SlowWalk, Enum.AnimationPriority.Movement, true),
			sprint = loadTrackIfValid(animator, R6Animations.Sprint, Enum.AnimationPriority.Movement, true),
			crouchIdle = loadTrackIfValid(animator, R6Animations.CrouchIdle, Enum.AnimationPriority.Movement, true),
			crouchWalk = loadTrackIfValid(animator, R6Animations.CrouchWalk, Enum.AnimationPriority.Movement, true),
			crawlIdle = loadTrackIfValid(animator, R6Animations.CrawlIdle, Enum.AnimationPriority.Movement, true),
			crawlMove = loadTrackIfValid(animator, R6Animations.CrawlMove, Enum.AnimationPriority.Movement, true),
			gunAim = loadTrackIfValid(animator, R6Animations.GunAim, Enum.AnimationPriority.Action, true),
			land = loadTrackIfValid(animator, R6Animations.Land, Enum.AnimationPriority.Action, false),
			strafeLeft = loadTrackIfValid(animator, R6Animations.StrafeLeft, Enum.AnimationPriority.Movement, true),
			strafeRight = loadTrackIfValid(animator, R6Animations.StrafeRight, Enum.AnimationPriority.Movement, true),
			walkBackward = loadTrackIfValid(animator, R6Animations.WalkBackward, Enum.AnimationPriority.Movement, true),
			crouchStrafeLeft = loadTrackIfValid(animator, R6Animations.CrouchStrafeLeft, Enum.AnimationPriority.Movement, true),
			crouchStrafeRight = loadTrackIfValid(animator, R6Animations.CrouchStrafeRight, Enum.AnimationPriority.Movement, true),
		},
		crouchAlpha = 0,
		crawlAlpha = 0,
		slowAlpha = 0,
		leanAlpha = 0,
		aimAlpha = 0,
		walkCycle = 0,
		sprintCycle = 0,
		slowCycle = 0,
		crawlCycle = 0,
		currentHeadYaw = 0,
		currentHeadPitch = 0,
		currentTwistYaw = 0,
		currentHipStrafeYaw = 0,
		currentBodyPitch = 0,
		lastSyncedHeadYaw = 0,
		lastSyncedHeadPitch = 0,
		lastHeadSyncTime = 0,
		breathTime = 0,
		prevFlatVel = Vector3.zero,
		inertiaPitch = 0,
		inertiaRoll = 0,
		airAlpha = 0,
		airPhase = 0,
		peakFallSpeed = 0,
		landSquashAlpha = 0,
		locoCycle = 0,
		crouchVel = 0,
		crawlVel = 0,
		landPos = 0,
		landVel = 0,
		inertiaPitchVel = 0,
		inertiaRollVel = 0,
		headLagPitch = 0,
		headLagPitchVel = 0,
		headLagRoll = 0,
		headLagRollVel = 0,
		armLagPitch = 0,
		armLagPitchVel = 0,
		strafeAlpha = 0,
		strafeDir = 0,
		strafeCycle = 0,
		baseAnimateSuppressed = false,
		connections = {},
	}

	_rigStates[character] = state
end

local function onPlayerAdded(player: Player)
	local conns: { RBXScriptConnection } = {}
	table.insert(
		conns,
		player.CharacterAdded:Connect(function(char: Model)
			task.spawn(setupCharacter, char)
		end)
	)
	table.insert(
		conns,
		player.CharacterRemoving:Connect(function(char: Model)
			cleanupCharacter(char)
		end)
	)
	_playerConnections[player] = conns

	if player.Character then
		task.spawn(setupCharacter, player.Character)
	end
end

local function onPlayerRemoving(player: Player)
	local conns = _playerConnections[player]
	if conns then
		for _, conn in conns do
			conn:Disconnect()
		end
		_playerConnections[player] = nil
	end
	if player.Character then
		cleanupCharacter(player.Character)
	end
end

local function setActiveLocomotionTrack(state: CharacterRigState, targetTrack: AnimationTrack?, fadeTime: number?)
	local fade = fadeTime or 0.16
	local locomotionTracks: { AnimationTrack? } = {
		state.tracks.slowWalk,
		state.tracks.sprint,
		state.tracks.crouchIdle,
		state.tracks.crouchWalk,
		state.tracks.crawlIdle,
		state.tracks.crawlMove,
		state.tracks.strafeLeft,
		state.tracks.strafeRight,
		state.tracks.walkBackward,
		state.tracks.crouchStrafeLeft,
		state.tracks.crouchStrafeRight,
	}
	for _, track in locomotionTracks do
		if track and track ~= targetTrack and track.IsPlaying then
			track:Stop(fade)
		end
	end
	if targetTrack and not targetTrack.IsPlaying then
		targetTrack:Play(fade)
	end
end

local function setBaseAnimateTracksWeight(state: CharacterRigState, weight: number, fadeTime: number)
	local animator = state.humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local owned: { [AnimationTrack]: boolean } = {}
	for _, t in state.tracks :: { [string]: AnimationTrack? } do
		if t then
			owned[t] = true
		end
	end
	for _, track in animator:GetPlayingAnimationTracks() do
		if not owned[track] then
			track:AdjustWeight(weight, fadeTime)
		end
	end
end

local function adjustDefaultWalkTrack(state: CharacterRigState, speedRatio: number?, weight: number?, fadeTime: number?)
	local animator = state.humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return
	end
	local walkId = if R6Animations.CustomWalk ~= "" then R6Animations.CustomWalk else R6Animations.Walk
	for _, track in animator:GetPlayingAnimationTracks() do
		local anim = track.Animation
		if anim and (anim.Name == "WalkAnim" or anim.Name == "RunAnim" or anim.AnimationId == walkId or string.find(track.Name, "Walk") or string.find(track.Name, "Run")) then
			if speedRatio then
				track:AdjustSpeed(speedRatio)
			end
			if weight then
				track:AdjustWeight(weight, fadeTime or 0.12)
			end
		end
	end
end

local function updateRigPose(state: CharacterRigState, dt: number)
	local character = state.character
	if not character.Parent or state.humanoid.Health <= 0 then
		return
	end

	local humState = state.humanoid:GetState()
	if humState == Enum.HumanoidStateType.Seated or humState == Enum.HumanoidStateType.Climbing then
		setActiveLocomotionTrack(state, nil, 0.15)
		if state.baseAnimateSuppressed then
			setBaseAnimateTracksWeight(state, 1.0, 0.12)
			state.baseAnimateSuppressed = false
		end
		for motor, c0 in state.baseC0 do
			motor.C0 = c0
		end
		return
	end

	local stance = (character:GetAttribute("Stance") :: string?) or "Stand"
	local isCrouching = stance == "Crouch" or character:GetAttribute("IsCrouching") == true
	local isCrawling = stance == "Crawl" or character:GetAttribute("IsCrawling") == true
	local isSlowWalking = character:GetAttribute("IsSlowWalking") == true
	local isSprinting = character:GetAttribute("IsSprinting") == true
	local leanDir = math.clamp(tonumber(character:GetAttribute("LeanDirection")) or 0, -1, 1)
	local isAiming = character:GetAttribute("IsAiming") == true
	local sprintAlpha = math.clamp(tonumber(character:GetAttribute("SprintAlpha")) or 0, 0, 1)
	local turnBank = math.clamp(tonumber(character:GetAttribute("TurnBank")) or 0, -1, 1)
	local hasTool = character:FindFirstChildOfClass("Tool") ~= nil

	local targetCrouch = if isCrouching then 1 else 0
	local targetCrawl = if isCrawling then 1 else 0
	if CONFIG.STYLIZED_SPRINGS_ENABLED then
		state.crouchAlpha, state.crouchVel = stepSpring(
			state.crouchAlpha,
			state.crouchVel,
			targetCrouch,
			CONFIG.STANCE_SPRING_FREQ,
			CONFIG.STANCE_SPRING_DAMPING,
			dt
		)
		state.crawlAlpha, state.crawlVel = stepSpring(
			state.crawlAlpha,
			state.crawlVel,
			targetCrawl,
			CONFIG.STANCE_SPRING_FREQ,
			CONFIG.STANCE_SPRING_DAMPING,
			dt
		)
		state.crouchAlpha = math.clamp(state.crouchAlpha, -0.08, 1.12)
		state.crawlAlpha = math.clamp(state.crawlAlpha, -0.05, 1.08)
	else
		state.crouchAlpha += (targetCrouch - state.crouchAlpha) * expAlpha(10, dt)
		state.crawlAlpha += (targetCrawl - state.crawlAlpha) * expAlpha(CONFIG.CRAWL_SMOOTH_SPEED, dt)
	end
	state.slowAlpha += ((if isSlowWalking and stance == "Stand" and not isSprinting then 1 else 0) - state.slowAlpha) * expAlpha(10, dt)
	state.leanAlpha += (leanDir - state.leanAlpha) * expAlpha(12, dt)
	state.aimAlpha += ((if isAiming then 1 else 0) - state.aimAlpha) * expAlpha(12, dt)

	local effectiveSprintAlpha = if stance == "Stand" then sprintAlpha else 0
	local effectiveTurnBank = if stance == "Stand" then turnBank else 0
	local effectiveSlowAlpha = if stance == "Stand" then state.slowAlpha else 0

	local vel = state.hrp.AssemblyLinearVelocity
	local flatVel = Vector3.new(vel.X, 0, vel.Z)
	local horizontalSpeed = flatVel.Magnitude
	local isMoving = horizontalSpeed > 0.45

	local isFirstPerson = if character == _localPlayer.Character then CameraController:IsFirstPerson() else false
	local isShiftLocked = if character == _localPlayer.Character then CameraController:IsShiftLocked() else false

	-- 8-Way Directional Legs & Left/Right Strafe
	local isLockedFacing = isFirstPerson or isAiming or (isShiftLocked and not isSprinting)

	local targetStrafeAlpha = 0
	local targetStrafeDir = 0
	if
		CONFIG.STRAFE_ANIM_ENABLED
		and isLockedFacing
		and stance ~= "Crawl"
		and state.crawlAlpha < 0.05
		and state.airAlpha < 0.15
		and horizontalSpeed >= CONFIG.HIP_STRAFE_MIN_SPEED
		and flatVel.Magnitude > 0.001
	then
		local localVel = state.hrp.CFrame:VectorToObjectSpace(flatVel.Unit)
		local absRight = math.abs(localVel.X)
		local span = math.max(0.01, CONFIG.STRAFE_FULL_DOT - CONFIG.STRAFE_ACTIVATION_DOT)
		local rawStrafe = math.clamp((absRight - CONFIG.STRAFE_ACTIVATION_DOT) / span, 0, 1)
		targetStrafeAlpha = rawStrafe * rawStrafe * (3 - 2 * rawStrafe)
		if absRight > 0.1 then
			targetStrafeDir = if localVel.X >= 0 then 1 else -1
		end
	end
	state.strafeAlpha += (targetStrafeAlpha - state.strafeAlpha) * expAlpha(CONFIG.STRAFE_SMOOTH_SPEED, dt)
	state.strafeDir += (targetStrafeDir - state.strafeDir) * expAlpha(CONFIG.STRAFE_SMOOTH_SPEED, dt)
	if state.strafeAlpha < 0.002 then
		state.strafeAlpha = 0
	end

	local canUse8WayLegs = CONFIG.EIGHT_WAY_LEGS_ENABLED
		and isLockedFacing
		and (stance == "Stand")
		and (state.crouchAlpha < 0.05)
		and (state.crawlAlpha < 0.05)
		and (horizontalSpeed >= CONFIG.HIP_STRAFE_MIN_SPEED)

	local targetHipStrafeYaw = 0
	local backpedalFactor = 1
	if canUse8WayLegs and flatVel.Magnitude > 0.001 then
		local localVel = state.hrp.CFrame:VectorToObjectSpace(flatVel.Unit)
		local forwardAmount = -localVel.Z
		local rightAmount = localVel.X
		local rawStrafeYaw = math.asin(math.clamp(-rightAmount, -1, 1))
		local clampedYaw = math.clamp(rawStrafeYaw, -CONFIG.HIP_MAX_STRAFE_YAW, CONFIG.HIP_MAX_STRAFE_YAW)
		if forwardAmount < -0.25 then
			targetHipStrafeYaw = -clampedYaw * CONFIG.HIP_BACKWARD_SCALE
			if CONFIG.REVERSE_WALK_ANIM_ON_BACKPEDAL then
				backpedalFactor = -1
			end
		else
			targetHipStrafeYaw = clampedYaw
		end
		targetHipStrafeYaw *= (1 - state.strafeAlpha)
	end
	state.currentHipStrafeYaw += (targetHipStrafeYaw - state.currentHipStrafeYaw) * expAlpha(CONFIG.HIP_STRAFE_SMOOTH_SPEED, dt)
	if math.abs(state.currentHipStrafeYaw) < 0.0005 then
		state.currentHipStrafeYaw = 0
	end

	-- Aim track handling
	local gunAimTrack = state.tracks.gunAim
	if gunAimTrack then
		if isAiming and not gunAimTrack.IsPlaying then
			gunAimTrack:Play(0.15)
		elseif not isAiming and gunAimTrack.IsPlaying then
			gunAimTrack:Stop(0.15)
		end
	end

	local crouchA = state.crouchAlpha
	local crawlA = state.crawlAlpha
	local leanA = state.leanAlpha
	local aimA = state.aimAlpha

	local hasCustomCrawl = (state.tracks.crawlIdle ~= nil) or (state.tracks.crawlMove ~= nil)
	local hasCustomCrouch = (state.tracks.crouchIdle ~= nil) or (state.tracks.crouchWalk ~= nil)

	local customStrafeTrack: AnimationTrack? = nil
	if state.strafeAlpha > 0.25 then
		if stance == "Crouch" then
			customStrafeTrack = if state.strafeDir < 0 then state.tracks.crouchStrafeLeft else state.tracks.crouchStrafeRight
		elseif stance == "Stand" then
			customStrafeTrack = if state.strafeDir < 0 then state.tracks.strafeLeft else state.tracks.strafeRight
		end
	end
	local hasCustomStrafe = customStrafeTrack ~= nil

	-- Locomotion track & default Animate weight/speed selection
	local suppressBaseAnimate = (isCrawling and not hasCustomCrawl and crawlA > 0.05)
		or (isCrouching and not hasCustomCrouch and not customStrafeTrack and crouchA > 0.05)

	if suppressBaseAnimate then
		setBaseAnimateTracksWeight(state, 0.02, 0.12)
		state.baseAnimateSuppressed = true
	elseif state.baseAnimateSuppressed then
		setBaseAnimateTracksWeight(state, 1.0, 0.15)
		state.baseAnimateSuppressed = false
	end

	if isCrawling then
		if hasCustomCrawl then
			if horizontalSpeed > 0.3 and state.tracks.crawlMove then
				setActiveLocomotionTrack(state, state.tracks.crawlMove, 0.15)
			else
				setActiveLocomotionTrack(state, state.tracks.crawlIdle, 0.15)
			end
		else
			setActiveLocomotionTrack(state, nil, 0.15)
		end
	elseif customStrafeTrack then
		setActiveLocomotionTrack(state, customStrafeTrack, 0.12)
		local refStrafeSpeed = if stance == "Crouch" then 8.0 else 13.5
		customStrafeTrack:AdjustSpeed(math.clamp(horizontalSpeed / refStrafeSpeed, 0.4, 1.35))
		adjustDefaultWalkTrack(state, nil, math.max(0.02, 1 - state.strafeAlpha), 0.08)
	elseif isCrouching then
		if hasCustomCrouch then
			if isMoving and state.tracks.crouchWalk then
				setActiveLocomotionTrack(state, state.tracks.crouchWalk, 0.15)
				state.tracks.crouchWalk:AdjustSpeed(math.clamp(horizontalSpeed / 8.0, 0.55, 1.35))
			else
				setActiveLocomotionTrack(state, state.tracks.crouchIdle, 0.15)
			end
		else
			setActiveLocomotionTrack(state, nil, 0.15)
		end
	elseif stance == "Stand" and backpedalFactor == -1 and state.tracks.walkBackward and isMoving then
		setActiveLocomotionTrack(state, state.tracks.walkBackward, 0.14)
		state.tracks.walkBackward:AdjustSpeed(math.clamp(horizontalSpeed / CONFIG.STAND_WALK_REF_SPEED, 0.4, 1.25))
		adjustDefaultWalkTrack(state, nil, 0.05, 0.08)
	elseif stance == "Stand" and (isSprinting or effectiveSprintAlpha > 0.12) and isMoving then
		if state.tracks.sprint then
			setActiveLocomotionTrack(state, state.tracks.sprint, 0.15)
			state.tracks.sprint:AdjustSpeed(math.clamp(horizontalSpeed / 24.5, 0.6, 1.35))
		else
			setActiveLocomotionTrack(state, nil, 0.15)
			local targetWalkSpeed = math.clamp(horizontalSpeed / CONFIG.SPRINT_ANIM_REF_SPEED, 0.85, CONFIG.STAND_MAX_ANIM_SPEED)
			local targetWalkWeight = math.clamp(horizontalSpeed / CONFIG.STAND_WEIGHT_REF_SPEED, 0.35, 1.0)
			adjustDefaultWalkTrack(state, targetWalkSpeed * backpedalFactor, targetWalkWeight, 0.08)
		end
	elseif stance == "Stand" and isSlowWalking and not isSprinting and isMoving then
		if state.tracks.slowWalk then
			setActiveLocomotionTrack(state, state.tracks.slowWalk, 0.20)
			state.tracks.slowWalk:AdjustSpeed(math.clamp(horizontalSpeed / 9.0, 0.3, 1.2))
		else
			setActiveLocomotionTrack(state, nil, 0.18)
			local targetWalkSpeed = math.clamp(horizontalSpeed / CONFIG.STAND_WALK_REF_SPEED, CONFIG.STAND_MIN_ANIM_SPEED, 0.62)
			local targetWalkWeight = math.clamp(horizontalSpeed / CONFIG.STAND_WEIGHT_REF_SPEED, 0.18, CONFIG.SLOW_WALK_MAX_WEIGHT) * (1 - state.strafeAlpha * 0.92)
			adjustDefaultWalkTrack(state, targetWalkSpeed * backpedalFactor, targetWalkWeight, 0.08)
		end
	else
		setActiveLocomotionTrack(state, nil, 0.18)
		if horizontalSpeed > 0.25 then
			local targetWalkSpeed = math.clamp(horizontalSpeed / CONFIG.STAND_WALK_REF_SPEED, CONFIG.STAND_MIN_ANIM_SPEED, 1.05)
			local targetWalkWeight = math.clamp(horizontalSpeed / CONFIG.STAND_WEIGHT_REF_SPEED, 0.15, 1.0) * (1 - state.strafeAlpha * 0.92)
			adjustDefaultWalkTrack(state, targetWalkSpeed * backpedalFactor, targetWalkWeight, 0.08)
		else
			adjustDefaultWalkTrack(state, 1.0, 1.0, 0.12)
		end
	end

	-- Procedural Head Look-At & Upper Body Pitch
	local targetHeadYaw = 0
	local targetHeadPitch = 0
	local camPitchForBody = 0
	if character == _localPlayer.Character then
		local camPitch, camYaw = CameraController:GetLookAngles()
		camPitchForBody = camPitch
		if CONFIG.HEAD_LOOK_ENABLED and not isFirstPerson then
			local camLookDir = CFrame.fromEulerAnglesYXZ(camPitch, camYaw, 0).LookVector
			local refCFrame = state.torso.CFrame
			local localDir = refCFrame:VectorToObjectSpace(camLookDir)
			local rawRelYaw = math.atan2(-localDir.X, -localDir.Z)
			local horizontalDist = math.sqrt(localDir.X * localDir.X + localDir.Z * localDir.Z)
			local rawRelPitch = math.atan2(localDir.Y, math.max(0.001, horizontalDist))

			if CONFIG.HEAD_RETURN_WHEN_BEHIND and math.abs(rawRelYaw) > CONFIG.HEAD_BEHIND_CUTOFF then
				targetHeadYaw = 0
				targetHeadPitch = 0
			else
				local yawScale = if isCrawling then CONFIG.HEAD_LOOK_CRAWL_YAW_SCALE else 1.0
				targetHeadYaw = math.clamp(rawRelYaw, -CONFIG.HEAD_MAX_YAW, CONFIG.HEAD_MAX_YAW) * yawScale
				targetHeadPitch = math.clamp(rawRelPitch, -CONFIG.HEAD_MAX_PITCH_DOWN, CONFIG.HEAD_MAX_PITCH_UP)
			end
		end

		if CONFIG.HEAD_LOOK_ENABLED and CONFIG.REPLICATE_HEAD_LOOK and _updateHeadLookRemote then
			local now = os.clock()
			if (now - state.lastHeadSyncTime) >= CONFIG.HEAD_LOOK_SYNC_INTERVAL then
				if
					math.abs(targetHeadYaw - state.lastSyncedHeadYaw) > 0.03
					or math.abs(camPitchForBody - state.lastSyncedHeadPitch) > 0.03
				then
					state.lastHeadSyncTime = now
					state.lastSyncedHeadYaw = targetHeadYaw
					state.lastSyncedHeadPitch = camPitchForBody
					_updateHeadLookRemote:FireServer(camPitchForBody, targetHeadYaw)
				end
			end
		end
	else
		local repPitch = tonumber(character:GetAttribute("HeadLookPitch")) or 0
		camPitchForBody = repPitch
		if CONFIG.HEAD_LOOK_ENABLED then
			targetHeadPitch = math.clamp(repPitch, -CONFIG.HEAD_MAX_PITCH_DOWN, CONFIG.HEAD_MAX_PITCH_UP)
			targetHeadYaw = tonumber(character:GetAttribute("HeadLookYaw")) or 0
		end
	end

	state.currentHeadYaw += (targetHeadYaw - state.currentHeadYaw) * expAlpha(CONFIG.HEAD_LOOK_SMOOTH_SPEED, dt)
	state.currentHeadPitch += (targetHeadPitch - state.currentHeadPitch) * expAlpha(CONFIG.HEAD_LOOK_SMOOTH_SPEED, dt)

	local canPitchBody = CONFIG.BODY_PITCH_ENABLED and (stance ~= "Crawl") and (crawlA < 0.05)
	local targetBodyPitch = 0
	if canPitchBody then
		local rawBodyPitch = camPitchForBody * CONFIG.BODY_PITCH_TORSO_RATIO
		targetBodyPitch = math.clamp(rawBodyPitch, -CONFIG.BODY_PITCH_MAX_DOWN, CONFIG.BODY_PITCH_MAX_UP)
	end
	state.currentBodyPitch += (targetBodyPitch - state.currentBodyPitch) * expAlpha(CONFIG.BODY_PITCH_SMOOTH_SPEED, dt)
	if math.abs(state.currentBodyPitch) < 0.0005 then
		state.currentBodyPitch = 0
	end

	-- Upper Body Twist (only in Explore mode, not FirstPerson/Aim/ShiftLock/Crawl)
	local canTwistBody = CONFIG.UPPER_BODY_TWIST_ENABLED
		and (not isFirstPerson)
		and (not isAiming)
		and (not isShiftLocked)
		and (stance ~= "Crawl")
		and (stance == "Stand" or (stance == "Crouch" and CONFIG.UPPER_BODY_ALLOW_DURING_CROUCH))

	local targetTwistYaw = 0
	if canTwistBody then
		local rawTwist = state.currentHeadYaw * CONFIG.UPPER_BODY_TWIST_RATIO
		targetTwistYaw = math.clamp(rawTwist, -CONFIG.UPPER_BODY_MAX_YAW, CONFIG.UPPER_BODY_MAX_YAW)
	end
	state.currentTwistYaw += (targetTwistYaw - state.currentTwistYaw) * expAlpha(CONFIG.UPPER_BODY_TWIST_SMOOTH_SPEED, dt)
	if math.abs(state.currentTwistYaw) < 0.0005 then
		state.currentTwistYaw = 0
	end

	-- 4 Procedural Layers: Breathing, Inertia, Air/Land Squash, Locomotion Counter-Twist
	if CONFIG.BREATH_ENABLED and horizontalSpeed < 0.5 then
		state.breathTime += dt * CONFIG.BREATH_SPEED
	end
	local idleFactor = if CONFIG.BREATH_ENABLED
		then math.clamp(1 - horizontalSpeed / 0.8, 0, 1) * (1 - state.airAlpha)
		else 0
	local breathWave = math.sin(state.breathTime)

	if CONFIG.INERTIA_ENABLED and stance == "Stand" and state.airAlpha < 0.1 then
		local flatAccel = (flatVel - state.prevFlatVel) / math.max(dt, 0.016)
		local localAccel = state.hrp.CFrame:VectorToObjectSpace(flatAccel)
		local forwardAccel = -localAccel.Z
		local rightAccel = localAccel.X
		local targetInertiaPitch = math.clamp(-forwardAccel * CONFIG.INERTIA_PITCH_SENS, -CONFIG.INERTIA_MAX_ANGLE, CONFIG.INERTIA_MAX_ANGLE)
		local targetInertiaRoll = math.clamp(-rightAccel * CONFIG.INERTIA_ROLL_SENS, -CONFIG.INERTIA_MAX_ANGLE, CONFIG.INERTIA_MAX_ANGLE)
		if CONFIG.STYLIZED_SPRINGS_ENABLED then
			state.inertiaPitch, state.inertiaPitchVel = stepSpring(
				state.inertiaPitch,
				state.inertiaPitchVel,
				targetInertiaPitch,
				CONFIG.INERTIA_SPRING_FREQ,
				CONFIG.INERTIA_SPRING_DAMPING,
				dt
			)
			state.inertiaRoll, state.inertiaRollVel = stepSpring(
				state.inertiaRoll,
				state.inertiaRollVel,
				targetInertiaRoll,
				CONFIG.INERTIA_SPRING_FREQ,
				CONFIG.INERTIA_SPRING_DAMPING,
				dt
			)
		else
			state.inertiaPitch += (targetInertiaPitch - state.inertiaPitch) * expAlpha(CONFIG.INERTIA_SMOOTH_SPEED, dt)
			state.inertiaRoll += (targetInertiaRoll - state.inertiaRoll) * expAlpha(CONFIG.INERTIA_SMOOTH_SPEED, dt)
		end
	else
		if CONFIG.STYLIZED_SPRINGS_ENABLED then
			state.inertiaPitch, state.inertiaPitchVel = stepSpring(
				state.inertiaPitch,
				state.inertiaPitchVel,
				0,
				CONFIG.INERTIA_SPRING_FREQ,
				CONFIG.INERTIA_SPRING_DAMPING,
				dt
			)
			state.inertiaRoll, state.inertiaRollVel = stepSpring(
				state.inertiaRoll,
				state.inertiaRollVel,
				0,
				CONFIG.INERTIA_SPRING_FREQ,
				CONFIG.INERTIA_SPRING_DAMPING,
				dt
			)
		else
			state.inertiaPitch += (0 - state.inertiaPitch) * expAlpha(CONFIG.INERTIA_SMOOTH_SPEED, dt)
			state.inertiaRoll += (0 - state.inertiaRoll) * expAlpha(CONFIG.INERTIA_SMOOTH_SPEED, dt)
		end
	end
	state.prevFlatVel = flatVel

	if CONFIG.AIR_LAND_ANIM_ENABLED then
		local humState = state.humanoid:GetState()
		local isAirborne = (humState == Enum.HumanoidStateType.Jumping) or (humState == Enum.HumanoidStateType.Freefall)
		if isAirborne then
			state.peakFallSpeed = math.max(state.peakFallSpeed, -state.hrp.AssemblyLinearVelocity.Y)
			state.airAlpha += (1 - state.airAlpha) * expAlpha(12, dt)
			state.airPhase += dt * 4.5
		else
			if state.peakFallSpeed >= CONFIG.LAND_MIN_FALL_SPEED then
				local impact = math.clamp((state.peakFallSpeed - CONFIG.LAND_MIN_FALL_SPEED) / 38, 0.25, 1.0)
				if CONFIG.STYLIZED_SPRINGS_ENABLED then
					state.landVel += impact * 12.0
				else
					state.landSquashAlpha = math.max(state.landSquashAlpha, impact)
				end
				if state.tracks.land then
					state.tracks.land:Play(0.05)
				end
			end
			state.peakFallSpeed = 0
			state.airAlpha += (0 - state.airAlpha) * expAlpha(16, dt)
		end
		if CONFIG.STYLIZED_SPRINGS_ENABLED then
			state.landPos, state.landVel = stepSpring(
				state.landPos,
				state.landVel,
				0,
				CONFIG.LAND_SPRING_FREQ,
				CONFIG.LAND_SPRING_DAMPING,
				dt
			)
			state.landPos = math.clamp(state.landPos, -0.25, 1.15)
			state.landSquashAlpha = state.landPos
		else
			state.landSquashAlpha += (0 - state.landSquashAlpha) * expAlpha(CONFIG.LAND_SQUASH_RETURN_SPEED, dt)
			if state.landSquashAlpha < 0.002 then
				state.landSquashAlpha = 0
			end
		end
		if state.airAlpha < 0.002 then
			state.airAlpha = 0
		end
	else
		state.airAlpha = 0
		state.landSquashAlpha = 0
		state.landPos = 0
		state.landVel = 0
	end

	-- Overlapping Action (Follow-Through) for Head and Arms
	if CONFIG.STYLIZED_SPRINGS_ENABLED then
		local targetHeadLagPitch = -(state.inertiaPitch * 0.45 + state.landSquashAlpha * math.rad(10))
		local targetHeadLagRoll = -(state.inertiaRoll * 0.55 + effectiveTurnBank * math.rad(4))
		local targetArmLagPitch = -(state.inertiaPitch * 0.75 + state.landSquashAlpha * math.rad(14))
		state.headLagPitch, state.headLagPitchVel = stepSpring(
			state.headLagPitch,
			state.headLagPitchVel,
			targetHeadLagPitch,
			CONFIG.HEAD_LAG_SPRING_FREQ,
			CONFIG.HEAD_LAG_SPRING_DAMPING,
			dt
		)
		state.headLagRoll, state.headLagRollVel = stepSpring(
			state.headLagRoll,
			state.headLagRollVel,
			targetHeadLagRoll,
			CONFIG.HEAD_LAG_SPRING_FREQ,
			CONFIG.HEAD_LAG_SPRING_DAMPING,
			dt
		)
		state.armLagPitch, state.armLagPitchVel = stepSpring(
			state.armLagPitch,
			state.armLagPitchVel,
			targetArmLagPitch,
			CONFIG.ARM_LAG_SPRING_FREQ,
			CONFIG.ARM_LAG_SPRING_DAMPING,
			dt
		)
	else
		state.headLagPitch = 0
		state.headLagRoll = 0
		state.armLagPitch = 0
	end

	local locoTwistY = 0
	if CONFIG.LOCOMOTION_TWIST_ENABLED and stance == "Stand" and state.airAlpha < 0.1 and horizontalSpeed > 1.0 then
		state.locoCycle += dt * horizontalSpeed * 0.58
		local twistAmp = if effectiveSprintAlpha > 0.1
			then CONFIG.SPRINT_TORSO_TWIST_Y * effectiveSprintAlpha
			else CONFIG.WALK_TORSO_TWIST_Y * math.clamp(horizontalSpeed / 16.0, 0, 1)
		locoTwistY = math.sin(state.locoCycle) * twistAmp
	end

	-- Restore base C0 when all procedural alphas are near zero
	if
		crouchA < 0.001
		and crawlA < 0.001
		and effectiveSlowAlpha < 0.001
		and math.abs(leanA) < 0.001
		and aimA < 0.001
		and effectiveSprintAlpha < 0.01
		and math.abs(state.currentHeadYaw) < 0.001
		and math.abs(state.currentHeadPitch) < 0.001
		and math.abs(state.currentTwistYaw) < 0.0005
		and math.abs(state.currentHipStrafeYaw) < 0.0005
		and math.abs(state.currentBodyPitch) < 0.0005
		and idleFactor < 0.001
		and math.abs(state.inertiaPitch) < 0.0005
		and math.abs(state.inertiaRoll) < 0.0005
		and state.airAlpha < 0.002
		and state.landSquashAlpha < 0.002
		and math.abs(locoTwistY) < 0.0005
		and state.strafeAlpha < 0.002
	then
		for motor, c0 in state.baseC0 do
			motor.C0 = c0
		end
		state.walkCycle = 0
		state.sprintCycle = 0
		state.slowCycle = 0
		state.crawlCycle = 0
		state.strafeCycle = 0
		return
	end

	local joints = state.joints
	local baseC0 = state.baseC0

	local isMeleePlaying = (state.tracks.melee ~= nil and state.tracks.melee.IsPlaying)
		or (state.tracks.lunge ~= nil and state.tracks.lunge.IsPlaying)

	-- Procedural R6 Crawl Fallback
	if (isCrawling or crawlA > 0.015) and not hasCustomCrawl then
		local safeCrawlA = math.max(0, crawlA)
		local isCrawlingMoving = horizontalSpeed > 0.35
		local moveFactor = math.clamp(horizontalSpeed / 4.5, 0, 1)
		local activeMove = 0
		if isCrawlingMoving then
			state.crawlCycle += dt * math.max(horizontalSpeed, 2.0) * CONFIG.CRAWL_CYCLE_SPEED
			activeMove = moveFactor * safeCrawlA
		else
			state.crawlCycle += dt * 0.4 * safeCrawlA
		end

		local cCycle = state.crawlCycle
		local waveA = math.sin(cCycle)
		local waveB = math.sin(cCycle + math.pi)
		local bobY = math.abs(waveA) * 0.08 * activeMove
		local rootRz = math.cos(cCycle) * CONFIG.CRAWL_ROOT_ROLL_Z * safeCrawlA * (0.35 + 0.65 * moveFactor)

		if joints.rootJoint and baseC0[joints.rootJoint] then
			local offsetX = waveA * CONFIG.CRAWL_ROOT_HIP_SHIFT_X * activeMove * safeCrawlA
			local offset = Vector3.new(offsetX, CONFIG.CRAWL_ROOT_OFFSET_Y * safeCrawlA + bobY, CONFIG.CRAWL_ROOT_OFFSET_Z * safeCrawlA)
			local rx = CONFIG.CRAWL_ROOT_PITCH_X * safeCrawlA
			local ry = waveA * CONFIG.CRAWL_ROOT_SWAY_YAW * activeMove
			joints.rootJoint.C0 = applyPart0Transform(baseC0[joints.rootJoint], offset, rx, ry, rootRz)
		end
		if joints.neck and baseC0[joints.neck] then
			local lookYaw = math.clamp(state.currentHeadYaw, -CONFIG.HEAD_MAX_YAW, CONFIG.HEAD_MAX_YAW) * CONFIG.CRAWL_NECK_YAW_SCALE
			local lookPitch = math.clamp(state.currentHeadPitch * 0.5, -math.rad(20), math.rad(20))
			local totalNeckRx = math.clamp(CONFIG.CRAWL_NECK_PITCH_X * safeCrawlA + lookPitch, math.rad(-20), math.rad(85))
			joints.neck.C0 = applyPart0Transform(baseC0[joints.neck], Vector3.zero, totalNeckRx, lookYaw, -rootRz * 0.4)
		end
		if joints.leftShoulder and baseC0[joints.leftShoulder] then
			if not isAiming and not hasTool then
				local rx = (CONFIG.CRAWL_ARM_BASE_PITCH_X + waveA * CONFIG.CRAWL_ARM_SWING_X * activeMove) * safeCrawlA
				local ry = waveA * math.rad(10) * activeMove
				local rz = (-CONFIG.CRAWL_ARM_SWING_Z - math.max(0, waveA) * math.rad(8) * activeMove) * safeCrawlA
				joints.leftShoulder.C0 = applyPart0Transform(baseC0[joints.leftShoulder], Vector3.zero, rx, ry, rz)
			else
				joints.leftShoulder.C0 = baseC0[joints.leftShoulder]
			end
		end
		if joints.rightShoulder and baseC0[joints.rightShoulder] then
			if aimA > 0.01 and not gunAimTrack then
				joints.rightShoulder.C0 = applyPart0Transform(baseC0[joints.rightShoulder], Vector3.zero, math.rad(85) * aimA, 0, 0)
			elseif isAiming or hasTool or isMeleePlaying then
				joints.rightShoulder.C0 = baseC0[joints.rightShoulder]
			else
				local rx = (CONFIG.CRAWL_ARM_BASE_PITCH_X + waveB * CONFIG.CRAWL_ARM_SWING_X * activeMove) * safeCrawlA
				local ry = waveB * math.rad(10) * activeMove
				local rz = (CONFIG.CRAWL_ARM_SWING_Z + math.max(0, waveB) * math.rad(8) * activeMove) * safeCrawlA
				joints.rightShoulder.C0 = applyPart0Transform(baseC0[joints.rightShoulder], Vector3.zero, rx, ry, rz)
			end
		end
		local leftPull = math.max(0, waveB)
		local rightPull = math.max(0, waveA)
		if joints.leftHip and baseC0[joints.leftHip] then
			local leftHipRx = (CONFIG.CRAWL_HIP_BASE_PITCH_X + waveB * CONFIG.CRAWL_HIP_PUSH_SWING_X * activeMove) * safeCrawlA
			local leftHipRy = (waveB * CONFIG.CRAWL_HIP_MAX_YAW_Y * activeMove) * safeCrawlA
			local leftHipRz = (-math.rad(4) - leftPull * CONFIG.CRAWL_HIP_OUTWARD_SPLAY_Z * activeMove - rootRz * 0.25) * safeCrawlA
			local leftTuckY = math.max(CONFIG.CRAWL_HIP_TUCK_Y * safeCrawlA, computeHipSeamTuck(leftHipRx, leftHipRy, leftHipRz))
			joints.leftHip.C0 = applyHipSocketTransform(
				baseC0[joints.leftHip],
				false,
				Vector3.new(0, leftTuckY, 0),
				leftHipRx,
				leftHipRy,
				leftHipRz
			)
		end
		if joints.rightHip and baseC0[joints.rightHip] then
			local rightHipRx = (CONFIG.CRAWL_HIP_BASE_PITCH_X + waveA * CONFIG.CRAWL_HIP_PUSH_SWING_X * activeMove) * safeCrawlA
			local rightHipRy = (waveA * CONFIG.CRAWL_HIP_MAX_YAW_Y * activeMove) * safeCrawlA
			local rightHipRz = (math.rad(4) + rightPull * CONFIG.CRAWL_HIP_OUTWARD_SPLAY_Z * activeMove - rootRz * 0.25) * safeCrawlA
			local rightTuckY = math.max(CONFIG.CRAWL_HIP_TUCK_Y * safeCrawlA, computeHipSeamTuck(rightHipRx, rightHipRy, rightHipRz))
			joints.rightHip.C0 = applyHipSocketTransform(
				baseC0[joints.rightHip],
				true,
				Vector3.new(0, rightTuckY, 0),
				rightHipRx,
				rightHipRy,
				rightHipRz
			)
		end
		return
	end

	-- Procedural R6 Crouch / Sprint / SlowWalk / Lean / Aim
	if crouchA > 0.01 and isMoving and not hasCustomCrouch then
		state.walkCycle += dt * horizontalSpeed * CONFIG.CROUCH_CYCLE_SPEED
	end
	if effectiveSprintAlpha > 0.05 and isMoving and not state.tracks.sprint then
		state.sprintCycle += dt * horizontalSpeed * 0.72
	end
	if effectiveSlowAlpha > 0.05 and isMoving and not state.tracks.slowWalk then
		state.slowCycle += dt * horizontalSpeed * 0.85
	end

	local crouchStride = math.clamp(horizontalSpeed / 8.0, 0, 1) * math.max(0, crouchA)
	local cCycle = state.walkCycle
	local sCycle = state.sprintCycle
	local slCycle = state.slowCycle

	local sway = if stance == "Stand" and horizontalSpeed < 0.4 and not isAiming
		then math.sin(state.breathTime * (CONFIG.IDLE_SWAY_SPEED / CONFIG.BREATH_SPEED)) * idleFactor
		else 0
	local locoBounceY = 0
	local locoHipRollZ = 0
	if stance == "Stand" and horizontalSpeed >= 0.4 and state.airAlpha < 0.1 then
		local b = snappyBounce(state.locoCycle)
		if effectiveSprintAlpha > 0.1 then
			locoBounceY = b * CONFIG.SPRINT_BOUNCE_Y * effectiveSprintAlpha
			locoHipRollZ = math.cos(state.locoCycle) * CONFIG.SPRINT_HIP_ROLL_Z * effectiveSprintAlpha
		else
			local walkRatio = math.clamp(horizontalSpeed / 16.0, 0, 1)
			locoBounceY = b * CONFIG.WALK_BOUNCE_Y * walkRatio
			locoHipRollZ = math.cos(state.locoCycle) * CONFIG.WALK_HIP_ROLL_Z * walkRatio
		end
	end

	local crouchReadyAlpha = if stance == "Crouch" and horizontalSpeed < 0.4 and not isAiming and math.abs(leanA) < 0.05
		then math.max(0, crouchA)
		else 0
	local crouchReadyTwistY = crouchReadyAlpha * CONFIG.CROUCH_IDLE_READY_TWIST_Y

	-- Procedural R6 Side-Step Strafe
	local sAlpha = 0
	local sDir = 0
	local sStepSin = 0
	local sStepCos = 0
	local sBounce = 0
	local sCrouchScale = 1.0
	if state.strafeAlpha > 0.002 and not hasCustomStrafe then
		local cycleRate = if stance == "Crouch" then CONFIG.STRAFE_CROUCH_CYCLE_SPEED else CONFIG.STRAFE_CYCLE_SPEED
		state.strafeCycle += dt * horizontalSpeed * cycleRate
		sStepSin = math.sin(state.strafeCycle)
		sStepCos = math.cos(state.strafeCycle)
		sBounce = snappyBounce(state.strafeCycle)
		local speedScale = math.clamp(horizontalSpeed / (if stance == "Crouch" then 8.0 else 13.5), 0.35, 1.15)
		sAlpha = state.strafeAlpha * speedScale
		sDir = state.strafeDir
		sCrouchScale = if stance == "Crouch" then CONFIG.STRAFE_CROUCH_LEG_SCALE else 1.0
	end

	if joints.rootJoint and baseC0[joints.rootJoint] then
		local offsetY = 0
		if not hasCustomCrouch then
			offsetY += CONFIG.CROUCH_ROOT_OFFSET_Y * crouchA + snappyBounce(cCycle) * 0.06 * crouchStride
		end
		if not state.tracks.sprint and effectiveSprintAlpha > 0.01 and isMoving then
			offsetY += snappyBounce(sCycle) * 0.10 * effectiveSprintAlpha
		end
		if not state.tracks.slowWalk and effectiveSlowAlpha > 0.01 and isMoving then
			offsetY += snappyBounce(slCycle) * 0.035 * effectiveSlowAlpha
		end

		local offsetX = 0.45 * leanA + sway * CONFIG.IDLE_SWAY_OFFSET_X
		local rx = (if hasCustomCrouch then 0 else math.rad(-18) * crouchA)
			+ (if state.tracks.sprint then 0 else math.rad(-15) * effectiveSprintAlpha)
			+ (if state.tracks.slowWalk then 0 else math.rad(2) * effectiveSlowAlpha)
		local rz = math.rad(-18) * leanA
			+ math.rad(-10) * effectiveTurnBank
			+ (if hasCustomCrouch then 0 else math.cos(cCycle) * math.rad(3) * crouchStride)
			+ (if state.tracks.slowWalk or not isMoving then 0 else math.sin(slCycle) * math.rad(2.2) * effectiveSlowAlpha)
			+ sway * CONFIG.IDLE_SWAY_ROLL
			+ locoHipRollZ

		local totalRootRx = math.clamp(
			rx + state.currentBodyPitch + state.inertiaPitch + math.rad(-10) * state.landSquashAlpha,
			math.rad(-85),
			math.rad(30)
		)
		local totalRootOffsetY = offsetY
			+ breathWave * CONFIG.BREATH_OFFSET_Y * idleFactor
			+ locoBounceY
			+ sBounce * CONFIG.STRAFE_BOUNCE_Y * sAlpha * sCrouchScale
			+ CONFIG.LAND_SQUASH_MAX_Y * state.landSquashAlpha
		local strafeRootRy = (-sDir * CONFIG.STRAFE_TORSO_TWIST_Y + sStepSin * math.rad(3.0)) * sAlpha
		local strafeRootRz = (-sDir * CONFIG.STRAFE_TORSO_LEAN_Z + sStepCos * math.rad(2.2)) * sAlpha
		joints.rootJoint.C0 = applyPart0Transform(
			baseC0[joints.rootJoint],
			Vector3.new(offsetX, totalRootOffsetY, 0),
			totalRootRx,
			state.currentTwistYaw + locoTwistY + crouchReadyTwistY + strafeRootRy,
			rz + state.inertiaRoll + strafeRootRz
		)
	end

	if joints.neck and baseC0[joints.neck] then
		local postureNeckRx = (if hasCustomCrouch then 0 else math.rad(16) * crouchA)
			+ (if state.tracks.sprint then 0 else math.rad(13) * effectiveSprintAlpha)
		local residualHeadPitch = state.currentHeadPitch - state.currentBodyPitch - state.inertiaPitch * 0.5 + state.headLagPitch
		local totalNeckRx = math.clamp(postureNeckRx + residualHeadPitch, math.rad(-55), math.rad(75))
		local totalNeckRy = state.currentHeadYaw - state.currentTwistYaw - locoTwistY * 0.6 - crouchReadyTwistY + sDir * CONFIG.STRAFE_TORSO_TWIST_Y * 0.75 * sAlpha
		local totalNeckRz = math.rad(8) * leanA + math.rad(6) * effectiveTurnBank - state.inertiaRoll * 0.5 - sway * CONFIG.IDLE_SWAY_ROLL * 0.5 + state.headLagRoll + sDir * CONFIG.STRAFE_TORSO_LEAN_Z * 0.6 * sAlpha
		joints.neck.C0 = applyPart0Transform(baseC0[joints.neck], Vector3.zero, totalNeckRx, totalNeckRy, totalNeckRz)
	end

	local hipCompRx = if CONFIG.BODY_PITCH_HIP_COMPENSATION then -state.currentBodyPitch else 0
	local hipCompRy = (if CONFIG.HIP_COUNTER_TWIST_ENABLED and math.abs(state.currentTwistYaw) > 0.0005
		then -state.currentTwistYaw
		else 0) - locoTwistY - crouchReadyTwistY
	local totalHipRy = state.currentHipStrafeYaw + hipCompRy
	local airLeftHipRx = (CONFIG.JUMP_TUCK_HIP_X + math.sin(state.airPhase) * CONFIG.FALL_LEG_SWING_X) * state.airAlpha
	local airRightHipRx = (-CONFIG.JUMP_TUCK_HIP_X * 0.45 - math.sin(state.airPhase) * CONFIG.FALL_LEG_SWING_X) * state.airAlpha
	local landHipRx = CONFIG.LAND_SQUASH_HIP_X * state.landSquashAlpha
	local landHipY = 0.22 * state.landSquashAlpha

	local strafeLeftHipRx = (sStepSin * CONFIG.STRAFE_LEG_CROSS_X) * sAlpha * sCrouchScale
	local strafeRightHipRx = (-sStepSin * CONFIG.STRAFE_LEG_CROSS_X) * sAlpha * sCrouchScale
	local strafeHipRy = (sDir * CONFIG.STRAFE_LEG_TOE_YAW_Y) * sAlpha
	local strafeLeftHipRz = (-math.abs(sStepSin) * CONFIG.STRAFE_LEG_SPLAY_Z - math.max(0, -sStepSin * sDir) * math.rad(6)) * sAlpha * sCrouchScale
	local strafeRightHipRz = (math.abs(sStepSin) * CONFIG.STRAFE_LEG_SPLAY_Z + math.max(0, sStepSin * sDir) * math.rad(6)) * sAlpha * sCrouchScale

	if not hasCustomCrouch and (isCrouching or crouchA > 0.015) then
		local safeCrouchA = math.max(0, crouchA)
		local swing = if safeCrouchA > 0.01 and isMoving then math.sin(cCycle) * CONFIG.CROUCH_LEG_SWING_MAX * crouchStride * (1 - state.strafeAlpha) else 0
		local leftRx = CONFIG.CROUCH_HIP_BASE_PITCH_X * safeCrouchA + swing + hipCompRx + airLeftHipRx + landHipRx + strafeLeftHipRx
		local rightRx = CONFIG.CROUCH_HIP_BASE_PITCH_X * safeCrouchA - swing + hipCompRx + airRightHipRx + landHipRx + strafeRightHipRx
		local leftTuckY = computeHipSeamTuck(leftRx, totalHipRy + strafeHipRy, strafeLeftHipRz)
		local rightTuckY = computeHipSeamTuck(rightRx, totalHipRy + strafeHipRy, strafeRightHipRz)

		if joints.leftHip and baseC0[joints.leftHip] then
			local leftOffset = Vector3.new(0, CONFIG.CROUCH_HIP_EXTRA_Y * safeCrouchA + leftTuckY + landHipY, CONFIG.CROUCH_HIP_EXTRA_Z * safeCrouchA)
			joints.leftHip.C0 = applyHipSocketTransform(baseC0[joints.leftHip], false, leftOffset, leftRx, totalHipRy + strafeHipRy, strafeLeftHipRz)
		end
		if joints.rightHip and baseC0[joints.rightHip] then
			local rightOffset = Vector3.new(0, CONFIG.CROUCH_HIP_EXTRA_Y * safeCrouchA + rightTuckY + landHipY, CONFIG.CROUCH_HIP_EXTRA_Z * safeCrouchA)
			joints.rightHip.C0 = applyHipSocketTransform(baseC0[joints.rightHip], true, rightOffset, rightRx, totalHipRy + strafeHipRy, strafeRightHipRz)
		end
	elseif hipCompRx ~= 0 or totalHipRy ~= 0 or airLeftHipRx ~= 0 or landHipRx ~= 0 or sAlpha > 0.001 then
		local leftRx = hipCompRx + airLeftHipRx + landHipRx + strafeLeftHipRx
		local rightRx = hipCompRx + airRightHipRx + landHipRx + strafeRightHipRx
		local leftTuckY = computeHipSeamTuck(leftRx, totalHipRy + strafeHipRy, strafeLeftHipRz)
		local rightTuckY = computeHipSeamTuck(rightRx, totalHipRy + strafeHipRy, strafeRightHipRz)
		if joints.leftHip and baseC0[joints.leftHip] then
			joints.leftHip.C0 = applyHipSocketTransform(baseC0[joints.leftHip], false, Vector3.new(0, leftTuckY + landHipY, 0), leftRx, totalHipRy + strafeHipRy, strafeLeftHipRz)
		end
		if joints.rightHip and baseC0[joints.rightHip] then
			joints.rightHip.C0 = applyHipSocketTransform(baseC0[joints.rightHip], true, Vector3.new(0, rightTuckY + landHipY, 0), rightRx, totalHipRy + strafeHipRy, strafeRightHipRz)
		end
	elseif joints.leftHip and baseC0[joints.leftHip] and joints.rightHip and baseC0[joints.rightHip] then
		joints.leftHip.C0 = baseC0[joints.leftHip]
		joints.rightHip.C0 = baseC0[joints.rightHip]
	end

	local enforceArmClearance = (not hasTool) and (aimA < 0.05) and (crawlA < 0.05)

	if joints.leftShoulder and baseC0[joints.leftShoulder] then
		if not isAiming and not hasTool then
			local rx = state.armLagPitch + crouchReadyAlpha * CONFIG.CROUCH_IDLE_ARM_GUARD_X + (-sStepSin * CONFIG.STRAFE_ARM_SWING_X) * sAlpha
			local rz = -breathWave * CONFIG.BREATH_ARM_ROLL_Z * idleFactor - math.rad(14) * state.airAlpha + (-CONFIG.STRAFE_ARM_BALANCE_Z - sStepSin * math.rad(4)) * sAlpha
			if not hasCustomCrouch and crouchA > 0.01 then
				rx += (math.rad(18) - math.sin(cCycle) * math.rad(20) * crouchStride) * crouchA
			end
			if not state.tracks.sprint and effectiveSprintAlpha > 0.01 then
				rx += math.rad(20) * effectiveSprintAlpha
				rz += math.rad(-6) * effectiveSprintAlpha
			end
			if not state.tracks.slowWalk and effectiveSlowAlpha > 0.01 then
				rx += math.rad(-5) * effectiveSlowAlpha
			end
			if aimA < 0.05 then
				rx += state.currentBodyPitch * CONFIG.BODY_PITCH_ARM_FOLLOW_RATIO
			end
			joints.leftShoulder.C0 = applyShoulderTransform(
				baseC0[joints.leftShoulder],
				false,
				Vector3.zero,
				rx,
				0,
				rz,
				enforceArmClearance,
				CONFIG.ARM_MIN_OUTWARD_ROLL,
				CONFIG.SHOULDER_SEAM_TUCK_PER_RAD,
				CONFIG.SHOULDER_SEAM_TUCK_MAX
			)
		else
			joints.leftShoulder.C0 = baseC0[joints.leftShoulder]
		end
	end

	if joints.rightShoulder and baseC0[joints.rightShoulder] then
		if aimA > 0.01 and not gunAimTrack then
			joints.rightShoulder.C0 = applyPart0Transform(baseC0[joints.rightShoulder], Vector3.zero, math.rad(85) * aimA, 0, 0)
		elseif not isAiming and not hasTool and not isMeleePlaying then
			local rx = state.armLagPitch + crouchReadyAlpha * CONFIG.CROUCH_IDLE_ARM_GUARD_X + (sStepSin * CONFIG.STRAFE_ARM_SWING_X) * sAlpha
			local rz = breathWave * CONFIG.BREATH_ARM_ROLL_Z * idleFactor + math.rad(14) * state.airAlpha + (CONFIG.STRAFE_ARM_BALANCE_Z + sStepSin * math.rad(4)) * sAlpha
			if not hasCustomCrouch and crouchA > 0.01 then
				rx += (math.rad(18) + math.sin(cCycle) * math.rad(20) * crouchStride) * crouchA
			end
			if not state.tracks.sprint and effectiveSprintAlpha > 0.01 then
				rx += math.rad(20) * effectiveSprintAlpha
				rz += math.rad(6) * effectiveSprintAlpha
			end
			if not state.tracks.slowWalk and effectiveSlowAlpha > 0.01 then
				rx += math.rad(-5) * effectiveSlowAlpha
			end
			if aimA < 0.05 then
				rx += state.currentBodyPitch * CONFIG.BODY_PITCH_ARM_FOLLOW_RATIO
			end
			joints.rightShoulder.C0 = applyShoulderTransform(
				baseC0[joints.rightShoulder],
				true,
				Vector3.zero,
				rx,
				0,
				rz,
				enforceArmClearance,
				CONFIG.ARM_MIN_OUTWARD_ROLL,
				CONFIG.SHOULDER_SEAM_TUCK_PER_RAD,
				CONFIG.SHOULDER_SEAM_TUCK_MAX
			)
		else
			joints.rightShoulder.C0 = baseC0[joints.rightShoulder]
		end
	end
end

function R6AnimationController:Init()
	if _initialized then
		return
	end
	_initialized = true

	local remotesFolder = ReplicatedStorage:WaitForChild("Remotes")
	_updateHeadLookRemote = remotesFolder:WaitForChild(Contracts.Remotes.UpdateHeadLook) :: RemoteEvent

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end

	RunService:BindToRenderStep("R6AnimationPoseUpdate", Enum.RenderPriority.Camera.Value - 10, function(rawDt: number)
		local dt = math.min(rawDt, 0.1)
		for _, state in _rigStates do
			updateRigPose(state, dt)
		end
	end)
end

function R6AnimationController:PlayMeleeSlash(useLunge: boolean?)
	local character = _localPlayer.Character
	if not character then
		return
	end
	local state = _rigStates[character]
	if not state then
		return
	end
	local track = if useLunge then state.tracks.lunge else state.tracks.melee
	local other = if useLunge then state.tracks.melee else state.tracks.lunge
	if other and other.IsPlaying then
		other:Stop(0.05)
	end
	if track then
		track:Play(0.08)
	end
	CameraController:TriggerHitShake(0.25)
end

function R6AnimationController:SetAimPose(enabled: boolean)
	local character = _localPlayer.Character
	if character then
		character:SetAttribute("IsAiming", enabled)
	end
end

return R6AnimationController
