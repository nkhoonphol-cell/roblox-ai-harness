--!strict
-- HeadLookService: Validates and replicates R6 HeadLookPitch / HeadLookYaw attributes across clients.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Contracts = require(ReplicatedStorage.Shared.Contracts)

local MIN_INTERVAL = 0.06
local MAX_ANGLE_RAD = 1.5

local remotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local updateHeadLookRemote = remotesFolder:WaitForChild(Contracts.Remotes.UpdateHeadLook) :: RemoteEvent

local lastRequestTime: { [Player]: number } = {}

local function isValidFiniteNumber(val: unknown): boolean
	return typeof(val) == "number" and val == val and math.abs(val) < math.huge
end

updateHeadLookRemote.OnServerEvent:Connect(function(player: Player, lookPitch: unknown, lookYaw: unknown)
	if not isValidFiniteNumber(lookPitch) or not isValidFiniteNumber(lookYaw) then
		return
	end

	local now = os.clock()
	if lastRequestTime[player] and (now - lastRequestTime[player]) < MIN_INTERVAL then
		return
	end
	lastRequestTime[player] = now

	local character = player.Character
	if not character then
		return
	end

	local clampedPitch = math.clamp(lookPitch :: number, -MAX_ANGLE_RAD, MAX_ANGLE_RAD)
	local clampedYaw = math.clamp(lookYaw :: number, -MAX_ANGLE_RAD, MAX_ANGLE_RAD)

	character:SetAttribute("HeadLookPitch", clampedPitch)
	character:SetAttribute("HeadLookYaw", clampedYaw)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	lastRequestTime[player] = nil
end)
