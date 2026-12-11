--!strict
-- CameraBoot: Initializes Camera, Animation, Crouch, and Lean controllers and binds remaining inputs.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Contracts = require(ReplicatedStorage.Shared.Contracts)
local CameraController = require(script.Parent.CameraController)
local R6AnimationController = require(script.Parent.Parent.Animation.R6AnimationController)
local CrouchController = require(script.Parent.Parent.Stealth.CrouchController)
local LeanController = require(script.Parent.Parent.Stealth.LeanController)
local SprintController = require(script.Parent.Parent.Movement.SprintController)
local StaminaHudController = require(script.Parent.Parent.UI.StaminaHudController)
local ActionHudController = require(script.Parent.Parent.UI.ActionHudController)

local remotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local setSprintRemote = remotesFolder:WaitForChild(Contracts.Remotes.SetSprintState) :: RemoteEvent
local setSlowWalkRemote = remotesFolder:WaitForChild(Contracts.Remotes.SetSlowWalkState) :: RemoteEvent

CameraController:Init()
R6AnimationController:Init()
CrouchController:Init({
	SprintController = SprintController,
})
LeanController:Init()
SprintController:Init({
	CameraController = CameraController,
	CrouchController = CrouchController,
	SetSprintRemote = setSprintRemote,
	SetSlowWalkRemote = setSlowWalkRemote,
})
StaminaHudController:Init()
ActionHudController:Init({
	CameraController = CameraController,
})

UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
	if gameProcessed then
		return
	end

	if input.KeyCode == Enum.KeyCode.V then
		CameraController:ToggleFirstPerson()
	elseif input.KeyCode == Enum.KeyCode.B then
		local nextAllowed = not CameraController:IsAimAllowed()
		CameraController:SetAimAllowed(nextAllowed)
		if not nextAllowed then
			R6AnimationController:SetAimPose(false)
		end
		print("[CameraBoot] aimAllowed =", nextAllowed)
	elseif input.KeyCode == Enum.KeyCode.G then
		R6AnimationController:PlayMeleeSlash(false)
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		if CameraController:IsAimAllowed() then
			CameraController:SetMode("Aim")
			R6AnimationController:SetAimPose(true)
		else
			CameraController:SetExploreRotating(true)
		end
	end
end)

UserInputService.InputEnded:Connect(function(input: InputObject, _gameProcessed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		CameraController:SetExploreRotating(false)
		if CameraController:IsAimAllowed() then
			CameraController:SetMode("Explore")
			R6AnimationController:SetAimPose(false)
		end
	end
end)

UserInputService.WindowFocusReleased:Connect(function()
	CameraController:SetExploreRotating(false)
	if CameraController:IsAimAllowed() then
		CameraController:SetMode("Explore")
		R6AnimationController:SetAimPose(false)
	end
end)
