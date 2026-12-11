--!strict
-- Single Source of Truth for Remotes & CollectionService Tags.
-- Boot.server.luau auto-creates every RemoteEvent listed here.
-- harness/gate.py validates literal Remote/Tag references against this file.

local Contracts = {
	Remotes = {
		SetStanceState = "SetStanceState",
		SetSprintState = "SetSprintState",
		SetSlowWalkState = "SetSlowWalkState",
		UpdateHeadLook = "UpdateHeadLook",
	},

	Tags = {},
}

return table.freeze(Contracts)
