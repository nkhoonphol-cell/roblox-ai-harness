--!strict
-- ActionHudController: Minimal Action, Stance, Mini-Badges, and Stealth Noise HUD.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ActionHudController = {}

local CONFIG = {
	-- Positioned above StaminaHud (which sits at UDim2.new(1, -28, 1, -28))
	ANCHOR_POINT = Vector2.new(1, 1),
	POSITION = UDim2.new(1, -28, 1, -46),

	ICON_BOX_SIZE = 44,
	POP_SCALE = 1.14,
	POP_RETURN_SPEED = 14.0,

	-- Auto-Dim when standing idle in Explore mode
	DIM_WHEN_IDLE_STAND = true,
	IDLE_DIM_TRANSPARENCY = 0.45,
	ACTIVE_TRANSPARENCY = 0.0,
	FADE_SPEED = 10.0,

	-- Custom Image Asset IDs (leave "" to use minimal fallback symbols)
	ICONS = {
		Stand = "",
		SlowWalk = "",
		Sprint = "",
		Crouch = "",
		Crawl = "",
	},

	ACTION_META = {
		Stand = { Symbol = "I", Label = "STAND", Key = "", Color = Color3.fromRGB(235, 240, 246) },
		SlowWalk = { Symbol = "·", Label = "SLOW", Key = "CTRL", Color = Color3.fromRGB(152, 214, 255) },
		Sprint = { Symbol = "»", Label = "SPRINT", Key = "SHIFT", Color = Color3.fromRGB(255, 206, 92) },
		Crouch = { Symbol = "v", Label = "CROUCH", Key = "C", Color = Color3.fromRGB(122, 232, 178) },
		Crawl = { Symbol = "_", Label = "CRAWL", Key = "Z", Color = Color3.fromRGB(88, 196, 146) },
	},

	-- Symmetric 5-bar noise wave
	WAVE_BAR_COUNT = 5,
	WAVE_BAR_WIDTH = 3,
	WAVE_BAR_GAP = 3,
	WAVE_MIN_HEIGHT = 3,
	WAVE_MAX_HEIGHT = 15,
	WAVE_SYMMETRY_WEIGHTS = { 0.35, 0.72, 1.0, 0.72, 0.35 },
	WAVE_RESPONSE_SPEED = 10.0,
	WAVE_PULSE_SPEED = 6.5,
	WAVE_MAX_NOISE_REF = 1.8,

	WAVE_COLOR_QUIET = Color3.fromRGB(130, 218, 176),
	WAVE_COLOR_MID = Color3.fromRGB(238, 242, 246),
	WAVE_COLOR_LOUD = Color3.fromRGB(246, 178, 86),
	WAVE_COLOR_IDLE = Color3.fromRGB(145, 156, 172),
}

local COLOR_EXHAUSTED = Color3.fromRGB(232, 88, 88)
local COLOR_AIM = Color3.fromRGB(255, 180, 100)
local COLOR_BADGE_DEFAULT = Color3.fromRGB(235, 240, 246)

local localPlayer = Players.LocalPlayer
local cameraController: any = nil
local isInitialized = false

local rootContainer: CanvasGroup? = nil
local primaryStroke: UIStroke? = nil
local popScale: UIScale? = nil
local iconImage: ImageLabel? = nil
local fallbackSymbol: TextLabel? = nil
local keyHint: TextLabel? = nil
local actionLabel: TextLabel? = nil

local fpsBadge: Frame? = nil
local aimBadge: Frame? = nil
local shiftLockBadge: Frame? = nil
local shiftLockText: TextLabel? = nil
local leanBadge: Frame? = nil
local leanText: TextLabel? = nil

local waveBars: { Frame } = {}
local waveHeights: { number } = {
	CONFIG.WAVE_MIN_HEIGHT,
	CONFIG.WAVE_MIN_HEIGHT,
	CONFIG.WAVE_MIN_HEIGHT,
	CONFIG.WAVE_MIN_HEIGHT,
	CONFIG.WAVE_MIN_HEIGHT,
}
local waveColor: Color3 = CONFIG.WAVE_COLOR_IDLE
local wavePhase = 0

local lastActionKey = ""
local currentPopScale = 1.0
local currentGroupAlpha = CONFIG.IDLE_DIM_TRANSPARENCY
local currentAccentColor = CONFIG.ACTION_META.Stand.Color

local function expAlpha(speed: number, dt: number): number
	return 1 - math.exp(-speed * dt)
end

local function createBadge(name: string, parent: Instance, layoutOrder: number, textColor: Color3): (Frame, TextLabel)
	local badge = Instance.new("Frame")
	badge.Name = name
	badge.AutomaticSize = Enum.AutomaticSize.XY
	badge.BackgroundColor3 = Color3.fromRGB(16, 20, 26)
	badge.BackgroundTransparency = 0.3
	badge.BorderSizePixel = 0
	badge.LayoutOrder = layoutOrder
	badge.Visible = false
	badge.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 5)
	corner.Parent = badge

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Transparency = 0.78
	stroke.Parent = badge

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.PaddingTop = UDim.new(0, 2)
	pad.PaddingBottom = UDim.new(0, 2)
	pad.Parent = badge

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.AutomaticSize = Enum.AutomaticSize.XY
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 10
	label.TextColor3 = textColor
	label.Text = ""
	label.Parent = badge

	return badge, label
end

local function createWaveBar(name: string, parent: Instance, layoutOrder: number): Frame
	local bar = Instance.new("Frame")
	bar.Name = name
	bar.Size = UDim2.fromOffset(CONFIG.WAVE_BAR_WIDTH, CONFIG.WAVE_MIN_HEIGHT)
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.BackgroundColor3 = CONFIG.WAVE_COLOR_IDLE
	bar.BackgroundTransparency = 0.55
	bar.BorderSizePixel = 0
	bar.LayoutOrder = layoutOrder
	bar.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = bar

	return bar
end

local function buildHud()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("ActionHud")
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "ActionHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	local root = Instance.new("CanvasGroup")
	root.Name = "RootContainer"
	root.AnchorPoint = CONFIG.ANCHOR_POINT
	root.Position = CONFIG.POSITION
	root.AutomaticSize = Enum.AutomaticSize.XY
	root.BackgroundTransparency = 1
	root.GroupTransparency = CONFIG.IDLE_DIM_TRANSPARENCY
	root.Parent = gui
	rootContainer = root

	local rootLayout = Instance.new("UIListLayout")
	rootLayout.FillDirection = Enum.FillDirection.Horizontal
	rootLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	rootLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	rootLayout.Padding = UDim.new(0, 8)
	rootLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rootLayout.Parent = root

	-- Group 1: BadgesColumn (left of PrimaryIconBox)
	local badgesCol = Instance.new("Frame")
	badgesCol.Name = "BadgesColumn"
	badgesCol.AutomaticSize = Enum.AutomaticSize.XY
	badgesCol.BackgroundTransparency = 1
	badgesCol.LayoutOrder = 1
	badgesCol.Parent = root

	local colLayout = Instance.new("UIListLayout")
	colLayout.FillDirection = Enum.FillDirection.Vertical
	colLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	colLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	colLayout.Padding = UDim.new(0, 4)
	colLayout.SortOrder = Enum.SortOrder.LayoutOrder
	colLayout.Parent = badgesCol

	local badgesRow = Instance.new("Frame")
	badgesRow.Name = "TacticalBadgesRow"
	badgesRow.AutomaticSize = Enum.AutomaticSize.XY
	badgesRow.BackgroundTransparency = 1
	badgesRow.LayoutOrder = 1
	badgesRow.Parent = badgesCol

	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	rowLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	rowLayout.Padding = UDim.new(0, 4)
	rowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowLayout.Parent = badgesRow

	local fBadge, fLabel = createBadge("FpsBadge", badgesRow, 1, COLOR_BADGE_DEFAULT)
	fLabel.Text = "FPS"
	fpsBadge = fBadge

	local aBadge, aLabel = createBadge("AimBadge", badgesRow, 2, COLOR_AIM)
	aLabel.Text = "AIM"
	aimBadge = aBadge

	local sBadge, sLabel = createBadge("ShiftLockBadge", badgesRow, 3, COLOR_BADGE_DEFAULT)
	shiftLockBadge = sBadge
	shiftLockText = sLabel

	local lBadge, lLabel = createBadge("LeanBadge", badgesRow, 4, COLOR_BADGE_DEFAULT)
	leanBadge = lBadge
	leanText = lLabel

	-- Bottom row: NoiseRow (3 bars + ActionLabel)
	local noiseRow = Instance.new("Frame")
	noiseRow.Name = "NoiseRow"
	noiseRow.AutomaticSize = Enum.AutomaticSize.XY
	noiseRow.BackgroundTransparency = 1
	noiseRow.LayoutOrder = 2
	noiseRow.Parent = badgesCol

	local noiseLayout = Instance.new("UIListLayout")
	noiseLayout.FillDirection = Enum.FillDirection.Horizontal
	noiseLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	noiseLayout.VerticalAlignment = Enum.VerticalAlignment.Bottom
	noiseLayout.Padding = UDim.new(0, 6)
	noiseLayout.SortOrder = Enum.SortOrder.LayoutOrder
	noiseLayout.Parent = noiseRow

	local waveContainer = Instance.new("Frame")
	waveContainer.Name = "WaveContainer"
	waveContainer.Size = UDim2.fromOffset(
		CONFIG.WAVE_BAR_COUNT * CONFIG.WAVE_BAR_WIDTH + (CONFIG.WAVE_BAR_COUNT - 1) * CONFIG.WAVE_BAR_GAP,
		CONFIG.WAVE_MAX_HEIGHT
	)
	waveContainer.BackgroundTransparency = 1
	waveContainer.LayoutOrder = 1
	waveContainer.Parent = noiseRow

	local waveLayout = Instance.new("UIListLayout")
	waveLayout.FillDirection = Enum.FillDirection.Horizontal
	waveLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	waveLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	waveLayout.Padding = UDim.new(0, CONFIG.WAVE_BAR_GAP)
	waveLayout.SortOrder = Enum.SortOrder.LayoutOrder
	waveLayout.Parent = waveContainer

	table.clear(waveBars)
	for i = 1, CONFIG.WAVE_BAR_COUNT do
		table.insert(waveBars, createWaveBar("Bar" .. tostring(i), waveContainer, i))
	end

	local aLbl = Instance.new("TextLabel")
	aLbl.Name = "ActionLabel"
	aLbl.AutomaticSize = Enum.AutomaticSize.XY
	aLbl.BackgroundTransparency = 1
	aLbl.Font = Enum.Font.GothamBold
	aLbl.TextSize = 11
	aLbl.TextXAlignment = Enum.TextXAlignment.Right
	aLbl.TextColor3 = CONFIG.ACTION_META.Stand.Color
	aLbl.Text = "STAND"
	aLbl.LayoutOrder = 2
	aLbl.Parent = noiseRow
	actionLabel = aLbl

	-- Group 2: PrimaryIconBox
	local box = Instance.new("Frame")
	box.Name = "PrimaryIconBox"
	box.Size = UDim2.fromOffset(CONFIG.ICON_BOX_SIZE, CONFIG.ICON_BOX_SIZE)
	box.BackgroundColor3 = Color3.fromRGB(16, 20, 26)
	box.BackgroundTransparency = 0.28
	box.BorderSizePixel = 0
	box.LayoutOrder = 2
	box.Parent = root

	local boxCorner = Instance.new("UICorner")
	boxCorner.CornerRadius = UDim.new(0, 10)
	boxCorner.Parent = box

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.5
	stroke.Color = CONFIG.ACTION_META.Stand.Color
	stroke.Parent = box
	primaryStroke = stroke

	local scale = Instance.new("UIScale")
	scale.Name = "PopScale"
	scale.Scale = 1.0
	scale.Parent = box
	popScale = scale

	local img = Instance.new("ImageLabel")
	img.Name = "IconImage"
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.Size = UDim2.fromScale(0.62, 0.62)
	img.ScaleType = Enum.ScaleType.Fit
	img.BackgroundTransparency = 1
	img.Visible = false
	img.Parent = box
	iconImage = img

	local sym = Instance.new("TextLabel")
	sym.Name = "FallbackSymbol"
	sym.AnchorPoint = Vector2.new(0.5, 0.5)
	sym.Position = UDim2.fromScale(0.5, 0.5)
	sym.Size = UDim2.fromScale(0.7, 0.7)
	sym.BackgroundTransparency = 1
	sym.Font = Enum.Font.GothamBold
	sym.TextSize = 20
	sym.TextColor3 = CONFIG.ACTION_META.Stand.Color
	sym.Text = "I"
	sym.Parent = box
	fallbackSymbol = sym

	local hint = Instance.new("TextLabel")
	hint.Name = "KeyHint"
	hint.AnchorPoint = Vector2.new(1, 1)
	hint.Position = UDim2.new(1, -4, 1, -2)
	hint.AutomaticSize = Enum.AutomaticSize.XY
	hint.BackgroundTransparency = 1
	hint.Font = Enum.Font.GothamMedium
	hint.TextSize = 9
	hint.TextColor3 = Color3.fromRGB(185, 195, 208)
	hint.Text = ""
	hint.Visible = false
	hint.Parent = box
	keyHint = hint
end

local function updateNoiseWave(effectiveNoise: number, dt: number)
	local noiseRatio = math.clamp(effectiveNoise / CONFIG.WAVE_MAX_NOISE_REF, 0, 1)

	local targetWaveColor = CONFIG.WAVE_COLOR_IDLE
	if effectiveNoise > 0.01 then
		if noiseRatio <= 0.20 then
			targetWaveColor = CONFIG.WAVE_COLOR_QUIET
		elseif noiseRatio <= 0.65 then
			targetWaveColor = CONFIG.WAVE_COLOR_MID
		else
			targetWaveColor = CONFIG.WAVE_COLOR_LOUD
		end
	end
	waveColor = waveColor:Lerp(targetWaveColor, expAlpha(10, dt))

	if effectiveNoise > 0.01 then
		wavePhase += dt * (CONFIG.WAVE_PULSE_SPEED + noiseRatio * 4.5)
	end

	local usableHeight = CONFIG.WAVE_MAX_HEIGHT - CONFIG.WAVE_MIN_HEIGHT
	for i = 1, CONFIG.WAVE_BAR_COUNT do
		local bar = waveBars[i]
		if not bar then
			continue
		end
		local symWeight = CONFIG.WAVE_SYMMETRY_WEIGHTS[i] or 0.5
		local mirrorIndex = if i <= 3 then i else (6 - i)
		local ripple = if effectiveNoise > 0.01 then (0.86 + 0.14 * math.sin(wavePhase - mirrorIndex * 0.65)) else 1.0
		local targetHeight = CONFIG.WAVE_MIN_HEIGHT + usableHeight * noiseRatio * symWeight * ripple
		waveHeights[i] += (targetHeight - waveHeights[i]) * expAlpha(CONFIG.WAVE_RESPONSE_SPEED, dt)

		bar.Size = UDim2.fromOffset(
			CONFIG.WAVE_BAR_WIDTH,
			math.clamp(waveHeights[i], CONFIG.WAVE_MIN_HEIGHT, CONFIG.WAVE_MAX_HEIGHT)
		)
		bar.BackgroundColor3 = waveColor
		bar.BackgroundTransparency = if effectiveNoise > 0.01
			then (0.35 - 0.30 * math.clamp(noiseRatio * symWeight, 0, 1))
			else 0.60
	end
end

local function updateActionHud(rawDt: number)
	local dt = math.min(rawDt, 0.1)
	local character = localPlayer.Character
	if not character or not rootContainer then
		return
	end

	local stance = (character:GetAttribute("Stance") :: string?) or "Stand"
	local isSprinting = character:GetAttribute("IsSprinting") == true
	local isSlowWalking = character:GetAttribute("IsSlowWalking") == true
	local isExhausted = character:GetAttribute("IsExhausted") == true
	local leanDir = tonumber(character:GetAttribute("LeanDirection")) or 0
	local noiseLevel = tonumber(character:GetAttribute("NoiseLevel")) or 0
	local isAiming = character:GetAttribute("IsAiming") == true

	local isFirstPerson = if cameraController and cameraController.IsFirstPerson then cameraController:IsFirstPerson() else false
	local isShiftLocked = if cameraController and cameraController.IsShiftLocked then cameraController:IsShiftLocked() else false
	local shoulderSide = if cameraController and cameraController.GetShoulderSide then cameraController:GetShoulderSide() else 1

	local actionKey = "Stand"
	if stance == "Crawl" then
		actionKey = "Crawl"
	elseif stance == "Crouch" then
		actionKey = "Crouch"
	elseif isSprinting then
		actionKey = "Sprint"
	elseif isSlowWalking then
		actionKey = "SlowWalk"
	end

	local meta = CONFIG.ACTION_META[actionKey] or CONFIG.ACTION_META.Stand
	if actionKey ~= lastActionKey then
		lastActionKey = actionKey
		currentPopScale = CONFIG.POP_SCALE

		local customIcon = CONFIG.ICONS[actionKey] or ""
		if iconImage and fallbackSymbol then
			if customIcon ~= "" then
				iconImage.Image = customIcon
				iconImage.Visible = true
				fallbackSymbol.Visible = false
			else
				iconImage.Visible = false
				fallbackSymbol.Text = meta.Symbol
				fallbackSymbol.Visible = true
			end
		end
		if actionLabel then
			actionLabel.Text = meta.Label
		end
		if keyHint then
			keyHint.Text = meta.Key
			keyHint.Visible = meta.Key ~= ""
		end
	end

	currentPopScale += (1.0 - currentPopScale) * expAlpha(CONFIG.POP_RETURN_SPEED, dt)
	if popScale then
		popScale.Scale = currentPopScale
	end

	local targetColor = if isExhausted then COLOR_EXHAUSTED else meta.Color
	currentAccentColor = currentAccentColor:Lerp(targetColor, expAlpha(12, dt))
	if primaryStroke then
		primaryStroke.Color = currentAccentColor
	end
	if iconImage then
		iconImage.ImageColor3 = currentAccentColor
	end
	if fallbackSymbol then
		fallbackSymbol.TextColor3 = currentAccentColor
	end
	if actionLabel then
		actionLabel.TextColor3 = currentAccentColor
	end

	-- Mini-Badges
	if fpsBadge then
		fpsBadge.Visible = isFirstPerson
	end
	if aimBadge then
		aimBadge.Visible = isAiming
	end
	if shiftLockBadge and shiftLockText then
		local showLock = isShiftLocked and not isFirstPerson
		shiftLockBadge.Visible = showLock
		if showLock then
			shiftLockText.Text = if shoulderSide < 0 then "LOCK L" else "LOCK R"
		end
	end
	if leanBadge and leanText then
		if leanDir < -0.1 then
			leanBadge.Visible = true
			leanText.Text = "PEEK L"
		elseif leanDir > 0.1 then
			leanBadge.Visible = true
			leanText.Text = "PEEK R"
		else
			leanBadge.Visible = false
		end
	end

	-- Stealth Noise Bars
	local hrp = character:FindFirstChild("HumanoidRootPart")
	local actualSpeed = 0
	if hrp and hrp:IsA("BasePart") then
		local vel = hrp.AssemblyLinearVelocity
		actualSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	end
	local effectiveNoise = if actualSpeed < 0.35 then 0 else math.max(0, noiseLevel)
	updateNoiseWave(effectiveNoise, dt)

	-- Auto-Dim when idle Stand
	local hasActiveBadge = isFirstPerson or isShiftLocked or isAiming or (math.abs(leanDir) >= 0.1) or isExhausted
	local shouldDim = CONFIG.DIM_WHEN_IDLE_STAND and (actionKey == "Stand") and not hasActiveBadge
	local targetAlpha = if shouldDim then CONFIG.IDLE_DIM_TRANSPARENCY else CONFIG.ACTIVE_TRANSPARENCY
	currentGroupAlpha += (targetAlpha - currentGroupAlpha) * expAlpha(CONFIG.FADE_SPEED, dt)
	rootContainer.GroupTransparency = currentGroupAlpha
end

local function resetHudState()
	lastActionKey = ""
	currentPopScale = 1.0
	waveColor = CONFIG.WAVE_COLOR_IDLE
	wavePhase = 0
	for i = 1, CONFIG.WAVE_BAR_COUNT do
		waveHeights[i] = CONFIG.WAVE_MIN_HEIGHT
	end
end

function ActionHudController:Init(deps: { CameraController: any? }?)
	if isInitialized then
		return
	end
	isInitialized = true

	if deps and deps.CameraController then
		cameraController = deps.CameraController
	end

	buildHud()

	localPlayer.CharacterAdded:Connect(resetHudState)
	localPlayer.CharacterRemoving:Connect(resetHudState)

	RunService:BindToRenderStep("ActionHudUpdate", Enum.RenderPriority.Last.Value + 1, updateActionHud)
end

return ActionHudController
