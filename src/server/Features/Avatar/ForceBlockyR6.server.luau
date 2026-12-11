--!strict
-- ForceBlockyR6: Forces R6 characters to use standard blocky limbs and torso.

local Players = game:GetService("Players")

local function checkRigType(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	if humanoid.RigType ~= Enum.HumanoidRigType.R6 then
		warn("[ForceBlockyR6] Character is still R15! Please set File -> Avatar Settings -> Rig Type to R6 in Roblox Studio.")
	end
end

-- Allowed R6 Blocky IDs: 0 = Classic Blocky, Roblox Woman Blocky bundle IDs
local ALLOWED_TORSO: { [number]: boolean } = { [0] = true, [86499666] = true, [48474356] = true }
local ALLOWED_LEFT_ARM: { [number]: boolean } = { [0] = true, [86499698] = true }
local ALLOWED_RIGHT_ARM: { [number]: boolean } = { [0] = true, [86499716] = true }
local ALLOWED_LEFT_LEG: { [number]: boolean } = { [0] = true, [86499753] = true }
local ALLOWED_RIGHT_LEG: { [number]: boolean } = { [0] = true, [86499793] = true }

local function applyBlockyDescription(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end

	checkRigType(character)

	local ok, description = pcall(function()
		return humanoid:GetAppliedDescription()
	end)
	if not ok or not description then
		return
	end

	-- Preserve Classic Blocky (0) and Woman Blocky; reset any other non-blocky bundle to 0
	local isBlocky = ALLOWED_TORSO[description.Torso]
		and ALLOWED_LEFT_ARM[description.LeftArm]
		and ALLOWED_RIGHT_ARM[description.RightArm]
		and ALLOWED_LEFT_LEG[description.LeftLeg]
		and ALLOWED_RIGHT_LEG[description.RightLeg]

	if isBlocky then
		return
	end

	description.Torso = 0
	description.LeftArm = 0
	description.RightArm = 0
	description.LeftLeg = 0
	description.RightLeg = 0
	-- description.Head = 0

	local applyOk, err = pcall(function()
		humanoid:ApplyDescription(description)
	end)
	if not applyOk then
		warn("[ForceBlockyR6] ApplyDescription failed:", err)
	end
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(checkRigType)
	player.CharacterAppearanceLoaded:Connect(applyBlockyDescription)
	if player.Character then
		checkRigType(player.Character)
		applyBlockyDescription(player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
