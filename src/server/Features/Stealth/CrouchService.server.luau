--!strict
-- CrouchService: Server-authoritative 3-level Stance ("Stand" | "Crouch" | "Crawl"), WalkSpeed, and NoiseLevel.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Contracts = require(ReplicatedStorage.Shared.Contracts)

export type Stance = "Stand" | "Crouch" | "Crawl"

local VALID_STANCES: { [string]: boolean } = {
	Stand = true,
	Crouch = true,
	Crawl = true,
}

local STANCE_SPEED: { [Stance]: number } = {
	Stand = 16,
	Crouch = 8,
	Crawl = 4.5,
}

local STANCE_NOISE: { [Stance]: number } = {
	Stand = 1.0,
	Crouch = 0.2,
	Crawl = 0.05,
}

local RATE_LIMIT_SEC = 0.08
local _lastRequestTime: { [Player]: number } = {}
local _playerStances: { [Player]: Stance } = {}

local remotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local stanceRemote = remotesFolder:WaitForChild(Contracts.Remotes.SetStanceState) :: RemoteEvent

local function applyStanceToCharacter(player: Player, character: Model, stance: Stance)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end

	local stanceSpeed = STANCE_SPEED[stance]
	_playerStances[player] = stance
	character:SetAttribute("Stance", stance)
	character:SetAttribute("IsCrouching", stance == "Crouch")
	character:SetAttribute("IsCrawling", stance == "Crawl")
	if stance ~= "Stand" then
		character:SetAttribute("IsSprinting", false)
		character:SetAttribute("IsSlowWalking", false)
		character:SetAttribute("MaxAllowedSpeed", stanceSpeed)
		character:SetAttribute("NoiseLevel", STANCE_NOISE[stance])
	end
	humanoid.WalkSpeed = stanceSpeed
end

stanceRemote.OnServerEvent:Connect(function(player: Player, stance: unknown)
	if typeof(stance) ~= "string" or not VALID_STANCES[stance] then
		return
	end

	local now = os.clock()
	if _lastRequestTime[player] and (now - _lastRequestTime[player]) < RATE_LIMIT_SEC then
		return
	end
	_lastRequestTime[player] = now

	local character = player.Character
	if not character then
		return
	end

	applyStanceToCharacter(player, character, stance :: Stance)
end)

local function onPlayerAdded(player: Player)
	_playerStances[player] = "Stand"
	player.CharacterAdded:Connect(function(character: Model)
		_playerStances[player] = "Stand"
		character:WaitForChild("Humanoid")
		applyStanceToCharacter(player, character, "Stand")
	end)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(function(player: Player)
	_lastRequestTime[player] = nil
	_playerStances[player] = nil
end)

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end

-- Update NoiseLevel based on movement and stance
RunService.Heartbeat:Connect(function()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then
			continue
		end
		local hrp = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if not hrp or not hrp:IsA("BasePart") or not humanoid then
			continue
		end

		local stance: Stance = _playerStances[player] or "Stand"
		local vel = hrp.AssemblyLinearVelocity
		local horizSpeed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		local noise = if horizSpeed > 0.5 then STANCE_NOISE[stance] else 0.0
		character:SetAttribute("NoiseLevel", noise)
	end
end)
