--!strict
-- StaminaHudController: Minimal CanvasGroup Stamina bar with trail, color states, and auto fade-out.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local StaminaHudController = {}

local CONFIG = {
	-- Bottom-right corner (swap comments for bottom-left or bottom-center)
	ANCHOR_POINT = Vector2.new(1, 1),
	POSITION = UDim2.new(1, -28, 1, -28),
	-- Bottom-left:   ANCHOR_POINT = Vector2.new(0, 1), POSITION = UDim2.new(0, 28, 1, -28)
	-- Bottom-center: ANCHOR_POINT = Vector2.new(0.5, 1), POSITION = UDim2.new(0.5, 0, 1, -34)

	BAR_WIDTH = 184,
	BAR_HEIGHT = 7,
	TRAIL_SPEED = 4.5,
	FILL_SPEED = 18.0,

	FULL_THRESHOLD = 0.995,
	FULL_HIDE_DELAY = 1.2,
	FADE_IN_SPEED = 14.0,
	FADE_OUT_SPEED = 4.5,

	LOW_THRESHOLD = 0.30,
	COLOR_NORMAL = Color3.fromRGB(242, 246, 250),
	COLOR_LOW = Color3.fromRGB(245, 194, 84),
	COLOR_EXHAUSTED = Color3.fromRGB(232, 88, 88),
	COLOR_EXHAUSTED_PULSE = Color3.fromRGB(255, 140, 140),
	COLOR_TRAIL = Color3.fromRGB(255, 255, 255),
	COLOR_TRACK = Color3.fromRGB(16, 20, 26),
	PULSE_SPEED = 8.0,
}

local _initialized = false
local _localPlayer = Players.LocalPlayer
local _container: CanvasGroup? = nil
local _trackStroke: UIStroke? = nil
local _trailFill: Frame? = nil
local _mainFill: Frame? = nil

local _displayRatio = 1
local _trailRatio = 1
local _currentColor = CONFIG.COLOR_NORMAL
local _currentTransparency = 1
local _fullHoldElapsed = 0

local function expAlpha(speed: number, dt: number): number
	return 1 - math.exp(-speed * dt)
end

local function createHud()
	local playerGui = _localPlayer:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("StaminaHud")
	if existing then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "StaminaHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 5
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

	local container = Instance.new("CanvasGroup")
	container.Name = "Container"
	container.AnchorPoint = CONFIG.ANCHOR_POINT
	container.Position = CONFIG.POSITION
	container.Size = UDim2.fromOffset(CONFIG.BAR_WIDTH + 8, CONFIG.BAR_HEIGHT + 8)
	container.BackgroundTransparency = 1
	container.GroupTransparency = 1
	container.Visible = false
	container.Parent = gui

	local track = Instance.new("Frame")
	track.Name = "Track"
	track.AnchorPoint = Vector2.new(0.5, 0.5)
	track.Position = UDim2.fromScale(0.5, 0.5)
	track.Size = UDim2.fromOffset(CONFIG.BAR_WIDTH, CONFIG.BAR_HEIGHT)
	track.BackgroundColor3 = CONFIG.COLOR_TRACK
	track.BackgroundTransparency = 0.35
	track.BorderSizePixel = 0
	track.ClipsDescendants = true
	track.Parent = container

	local trackCorner = Instance.new("UICorner")
	trackCorner.CornerRadius = UDim.new(1, 0)
	trackCorner.Parent = track

	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Transparency = 0.80
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = track

	local trailFill = Instance.new("Frame")
	trailFill.Name = "TrailFill"
	trailFill.ZIndex = 1
	trailFill.Size = UDim2.fromScale(1, 1)
	trailFill.BackgroundColor3 = CONFIG.COLOR_TRAIL
	trailFill.BackgroundTransparency = 0.65
	trailFill.BorderSizePixel = 0
	trailFill.Parent = track

	local trailCorner = Instance.new("UICorner")
	trailCorner.CornerRadius = UDim.new(1, 0)
	trailCorner.Parent = trailFill

	local mainFill = Instance.new("Frame")
	mainFill.Name = "MainFill"
	mainFill.ZIndex = 2
	mainFill.Size = UDim2.fromScale(1, 1)
	mainFill.BackgroundColor3 = CONFIG.COLOR_NORMAL
	mainFill.BackgroundTransparency = 0
	mainFill.BorderSizePixel = 0
	mainFill.Parent = track

	local mainCorner = Instance.new("UICorner")
	mainCorner.CornerRadius = UDim.new(1, 0)
	mainCorner.Parent = mainFill

	gui.Parent = playerGui

	_container = container
	_trackStroke = stroke
	_trailFill = trailFill
	_mainFill = mainFill
end

local function resetHudState()
	_displayRatio = 1
	_trailRatio = 1
	_currentColor = CONFIG.COLOR_NORMAL
	_currentTransparency = 1
	_fullHoldElapsed = 0
	if _container then
		_container.GroupTransparency = 1
		_container.Visible = false
	end
end

local function updateHud(rawDt: number)
	local container = _container
	local mainFill = _mainFill
	local trailFill = _trailFill
	local stroke = _trackStroke
	if not container or not mainFill or not trailFill or not stroke then
		return
	end

	local character = _localPlayer.Character
	if not character then
		container.Visible = false
		return
	end

	local maxStamina = tonumber(character:GetAttribute("MaxStamina")) or 0
	if maxStamina <= 0 then
		container.Visible = false
		return
	end

	local dt = math.min(rawDt, 0.1)
	local stamina = math.clamp(tonumber(character:GetAttribute("Stamina")) or maxStamina, 0, maxStamina)
	local isExhausted = character:GetAttribute("IsExhausted") == true
	local targetRatio = math.clamp(stamina / maxStamina, 0, 1)

	-- Bar width
	_displayRatio += (targetRatio - _displayRatio) * expAlpha(CONFIG.FILL_SPEED, dt)
	if targetRatio < _trailRatio then
		_trailRatio += (targetRatio - _trailRatio) * expAlpha(CONFIG.TRAIL_SPEED, dt)
	else
		_trailRatio = _displayRatio
	end

	mainFill.Size = UDim2.fromScale(_displayRatio, 1)
	trailFill.Size = UDim2.fromScale(_trailRatio, 1)
	mainFill.Visible = _displayRatio > 0.002
	trailFill.Visible = _trailRatio > 0.002

	-- Color state
	local targetColor: Color3
	if isExhausted then
		local pulse = (math.sin(os.clock() * CONFIG.PULSE_SPEED) + 1) * 0.5
		targetColor = CONFIG.COLOR_EXHAUSTED:Lerp(CONFIG.COLOR_EXHAUSTED_PULSE, pulse)
		stroke.Color = CONFIG.COLOR_EXHAUSTED
		stroke.Transparency = 0.35
	elseif targetRatio <= CONFIG.LOW_THRESHOLD then
		targetColor = CONFIG.COLOR_LOW
		stroke.Color = Color3.fromRGB(255, 255, 255)
		stroke.Transparency = 0.80
	else
		targetColor = CONFIG.COLOR_NORMAL
		stroke.Color = Color3.fromRGB(255, 255, 255)
		stroke.Transparency = 0.80
	end

	_currentColor = _currentColor:Lerp(targetColor, expAlpha(12, dt))
	mainFill.BackgroundColor3 = _currentColor

	-- Fade-in / Auto Fade-out
	local targetTransparency: number
	if targetRatio < CONFIG.FULL_THRESHOLD or isExhausted then
		_fullHoldElapsed = 0
		targetTransparency = 0
	else
		_fullHoldElapsed += dt
		targetTransparency = if _fullHoldElapsed >= CONFIG.FULL_HIDE_DELAY then 1 else 0
	end

	local fadeSpeed = if targetTransparency < _currentTransparency then CONFIG.FADE_IN_SPEED else CONFIG.FADE_OUT_SPEED
	_currentTransparency += (targetTransparency - _currentTransparency) * expAlpha(fadeSpeed, dt)
	container.GroupTransparency = _currentTransparency
	container.Visible = _currentTransparency < 0.995
end

function StaminaHudController:Init()
	if _initialized then
		return
	end
	_initialized = true

	createHud()
	_localPlayer.CharacterAdded:Connect(resetHudState)
	_localPlayer.CharacterRemoving:Connect(resetHudState)

	RunService:BindToRenderStep("StaminaHudUpdate", Enum.RenderPriority.Last.Value, updateHud)
end

return StaminaHudController
