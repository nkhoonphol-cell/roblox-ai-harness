--!strict
-- Central gameplay tunables (safe to adjust via MICRO edits).

local GameConfig = {
	RigType = "R6",

	Movement = {
		WalkSpeed = 16,
		SlowWalkSpeed = 9.0,
		SprintSpeed = 24.5,
		CrouchSpeed = 8.0,
		CrawlSpeed = 4.5,
	},

	Stamina = {
		MaxStamina = 100,
		DrainPerSec = 18,
		RegenPerSec = 24,
		RegenDelay = 1.1,
	},

	Camera = {
		DefaultFov = 70,
		AimFov = 55,
		DefaultTpsZoom = 9.5,
		MinTpsZoom = 5.5,
		MaxTpsZoom = 14.0,
	},
}

return table.freeze(GameConfig)
