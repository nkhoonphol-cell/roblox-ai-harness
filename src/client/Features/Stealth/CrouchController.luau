--!strict
-- CrouchController: Client-side 3-level Stance ("Stand" | "Crouch" | "Crawl") with 2-level Overhead Clearance Check.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Contracts = require(ReplicatedStorage.Shared.Contracts)
local CameraController = require(script.Parent.Parent.Camera.CameraController)

export type Stance = "Stand" | "Crouch" | "Crawl"

local CLEARANCE_RADIUS = 0.9
local CROUCH_CLEARANCE_HEIGHT = 2.4
local STAND_CLEARANCE_HEIGHT = 3.6

local CrouchController = {}

local _initialized = false
local _stance: Stance = "Stand"
local _localPlayer = Players.LocalPlayer
local _stanceRemote: RemoteEvent? = nil
local _sprintController: any = nil
local _charConnections: { RBXScriptConnection } = {}
local _origFootstepVol: number? = nil

local function clearCharConnections()
	for _, conn in _charConnections do
		conn:Disconnect()
	end
	table.clear(_charConnections)
end

local function hasOverheadClearance(character: Model, requiredHeight: number): boolean
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp or not hrp:IsA("BasePart") then
		return true
	end

	local filterList: { Instance } = { character }
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	params.FilterDescendantsInstances = filterList

	local origin = hrp.Position
	local direction = Vector3.new(0, requiredHeight, 0)

	for _ = 1, 6 do
		local result = workspace:Spherecast(origin, CLEARANCE_RADIUS, direction, params)
		if not result then
			return true
		end
		local hitPart = result.Instance
		if hitPart and not hitPart.CanCollide then
			table.insert(filterList, hitPart)
			params.FilterDescendantsInstances = filterList
		else
			return false
		end
	end

	return true
end

local function setStance(newStance: Stance)
	local character = _localPlayer.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	-- Overhead clearance checks when rising
	if newStance == "Stand" then
		if not hasOverheadClearance(character, STAND_CLEARANCE_HEIGHT) then
			if _stance == "Crawl" and hasOverheadClearance(character, CROUCH_CLEARANCE_HEIGHT) then
				newStance = "Crouch"
			else
				return
			end
		end
	elseif newStance == "Crouch" and _stance == "Crawl" then
		if not hasOverheadClearance(character, CROUCH_CLEARANCE_HEIGHT) then
			return
		end
	end

	_stance = newStance
	character:SetAttribute("Stance", newStance)
	character:SetAttribute("IsCrouching", newStance == "Crouch")
	character:SetAttribute("IsCrawling", newStance == "Crawl")

	if newStance == "Crouch" or newStance == "Crawl" then
		if _sprintController and _sprintController.ForceStopSprint then
			_sprintController:ForceStopSprint(true)
		end
		character:SetAttribute("IsSprinting", false)
		character:SetAttribute("IsSlowWalking", false)
		humanoid.WalkSpeed = if newStance == "Crouch" then 8 else 4.5
	end

	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, newStance ~= "Crawl")
	CameraController:SetStance(newStance)

	if _stanceRemote then
		_stanceRemote:FireServer(newStance)
	end
end

local function updateFootstepAudio(character: Model)
	local hrp = character:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	local runningSound = hrp:FindFirstChild("Running")
	if not runningSound or not runningSound:IsA("Sound") then
		return
	end

	if _origFootstepVol == nil then
		_origFootstepVol = runningSound.Volume
	end

	local baseVol = _origFootstepVol or 0.65
	if _stance == "Crawl" then
		runningSound.Volume = baseVol * 0.1
		runningSound.PlaybackSpeed = 0.55
	elseif _stance == "Crouch" then
		runningSound.Volume = baseVol * 0.35
		runningSound.PlaybackSpeed = 0.8
	elseif character:GetAttribute("IsSprinting") == true then
		runningSound.Volume = baseVol * 1.35
		runningSound.PlaybackSpeed = 1.35
	elseif character:GetAttribute("IsSlowWalking") == true then
		runningSound.Volume = baseVol * 0.50
		runningSound.PlaybackSpeed = 0.78
	else
		runningSound.Volume = baseVol
		runningSound.PlaybackSpeed = 1.0
	end
end

local function onCharacterRemoving(_character: Model)
	clearCharConnections()
	_stance = "Stand"
	_origFootstepVol = nil
	CameraController:SetStance("Stand")
end

local function onCharacterAdded(character: Model)
	clearCharConnections()
	_stance = "Stand"
	_origFootstepVol = nil
	CameraController:SetStance("Stand")

	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	character:SetAttribute("Stance", "Stand")
	character:SetAttribute("IsCrouching", false)
	character:SetAttribute("IsCrawling", false)
end

function CrouchController:GetStance(): Stance
	return _stance
end

function CrouchController:GetLocalStance(): Stance
	return _stance
end

function CrouchController:SetSprintController(sprintCtrl: any)
	_sprintController = sprintCtrl
end

function CrouchController:TryStandUp(): boolean
	if _stance == "Stand" then
		return true
	end
	local character = _localPlayer.Character
	if not character then
		return false
	end
	if not hasOverheadClearance(character, STAND_CLEARANCE_HEIGHT) then
		return false
	end
	setStance("Stand")
	return true
end

function CrouchController:Init(deps: { SprintController: any? }?)
	if deps and deps.SprintController then
		_sprintController = deps.SprintController
	end
	if _initialized then
		return
	end
	_initialized = true

	local remotesFolder = ReplicatedStorage:WaitForChild("Remotes")
	_stanceRemote = remotesFolder:WaitForChild(Contracts.Remotes.SetStanceState) :: RemoteEvent

	if _localPlayer.Character then
		onCharacterAdded(_localPlayer.Character)
	end
	_localPlayer.CharacterAdded:Connect(onCharacterAdded)
	_localPlayer.CharacterRemoving:Connect(onCharacterRemoving)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.C then
			if _stance == "Crouch" then
				setStance("Stand")
			else
				setStance("Crouch")
			end
		elseif input.KeyCode == Enum.KeyCode.Z then
			if _stance == "Crawl" then
				setStance("Stand")
			else
				setStance("Crawl")
			end
		end
	end)

	RunService.Heartbeat:Connect(function()
		if _localPlayer.Character then
			updateFootstepAudio(_localPlayer.Character)
		end
	end)
end

return CrouchController
