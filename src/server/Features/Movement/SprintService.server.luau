--!strict
-- SprintService: Disables Roblox default Shift Lock and validates Sprint, SlowWalk, and NoiseLevel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Contracts = require(ReplicatedStorage.Shared.Contracts)

StarterPlayer.EnableMouseLockOption = false

local MAX_ALLOWED_SPRINT_SPEED = 24.5
local SPRINT_NOISE_LEVEL = 1.8
local SLOW_WALK_NOISE_LEVEL = 0.45
local WALK_NOISE_LEVEL = 1.0
local MIN_EVENT_INTERVAL = 0.08

local remotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local setSprintRemote = remotesFolder:WaitForChild(Contracts.Remotes.SetSprintState) :: RemoteEvent
local setSlowWalkRemote = remotesFolder:WaitForChild(Contracts.Remotes.SetSlowWalkState) :: RemoteEvent

local lastSprintRequest: { [Player]: number } = {}
local lastSlowWalkRequest: { [Player]: number } = {}

local function updateStandNoise(character: Model)
	local stance = (character:GetAttribute("Stance") :: string?) or "Stand"
	if stance ~= "Stand" then
		return
	end
	if character:GetAttribute("IsSprinting") == true then
		character:SetAttribute("NoiseLevel", SPRINT_NOISE_LEVEL)
	elseif character:GetAttribute("IsSlowWalking") == true then
		character:SetAttribute("NoiseLevel", SLOW_WALK_NOISE_LEVEL)
	else
		character:SetAttribute("NoiseLevel", WALK_NOISE_LEVEL)
	end
end

setSprintRemote.OnServerEvent:Connect(function(player: Player, isSprinting: unknown)
	if typeof(isSprinting) ~= "boolean" then
		return
	end

	local now = os.clock()
	if lastSprintRequest[player] and (now - lastSprintRequest[player]) < MIN_EVENT_INTERVAL then
		return
	end
	lastSprintRequest[player] = now

	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	local stance = (character:GetAttribute("Stance") :: string?) or "Stand"
	if stance ~= "Stand" then
		character:SetAttribute("IsSprinting", false)
		humanoid.WalkSpeed = if stance == "Crouch" then 8 else 4.5
		return
	end

	local approved = isSprinting

	character:SetAttribute("IsSprinting", approved)
	character:SetAttribute("MaxAllowedSpeed", if approved then MAX_ALLOWED_SPRINT_SPEED else 16)
	if approved then
		character:SetAttribute("IsSlowWalking", false)
	end
	updateStandNoise(character)
end)

setSlowWalkRemote.OnServerEvent:Connect(function(player: Player, isSlowWalking: unknown)
	if typeof(isSlowWalking) ~= "boolean" then
		return
	end

	local now = os.clock()
	if lastSlowWalkRequest[player] and (now - lastSlowWalkRequest[player]) < MIN_EVENT_INTERVAL then
		return
	end
	lastSlowWalkRequest[player] = now

	local character = player.Character
	if not character then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	local stance = (character:GetAttribute("Stance") :: string?) or "Stand"
	if stance ~= "Stand" then
		character:SetAttribute("IsSlowWalking", false)
		humanoid.WalkSpeed = if stance == "Crouch" then 8 else 4.5
		return
	end

	local isSprinting = character:GetAttribute("IsSprinting") == true
	local approved = isSlowWalking and (not isSprinting)

	character:SetAttribute("IsSlowWalking", approved)
	updateStandNoise(character)
end)

local function onPlayerAdded(player: Player)
	player.DevEnableMouseLock = false
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player: Player)
	lastSprintRequest[player] = nil
	lastSlowWalkRequest[player] = nil
end)

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
