--!strict
-- LeanController: Client-side Q/E Lean state via LeanDirection attribute (disabled while crawling).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CameraController = require(script.Parent.Parent.Camera.CameraController)

local LeanController = {}

local _initialized = false
local _localPlayer = Players.LocalPlayer
local _leanLeft = false
local _leanRight = false
local _crawlAttrConn: RBXScriptConnection? = nil

local function clearInputs()
	_leanLeft = false
	_leanRight = false
end

local function applyLean()
	local character = _localPlayer.Character
	local isCrawling = character ~= nil and character:GetAttribute("IsCrawling") == true

	local dir = 0
	if not isCrawling then
		if _leanLeft then
			dir -= 1
		end
		if _leanRight then
			dir += 1
		end
	end

	CameraController:SetLean(dir)
	if character then
		character:SetAttribute("LeanDirection", dir)
	end
end

local function bindCharacter(character: Model)
	if _crawlAttrConn then
		_crawlAttrConn:Disconnect()
		_crawlAttrConn = nil
	end
	clearInputs()
	applyLean()
	_crawlAttrConn = character:GetAttributeChangedSignal("IsCrawling"):Connect(function()
		applyLean()
	end)
end

function LeanController:Init()
	if _initialized then
		return
	end
	_initialized = true

	if _localPlayer.Character then
		bindCharacter(_localPlayer.Character)
	end
	_localPlayer.CharacterAdded:Connect(bindCharacter)
	_localPlayer.CharacterRemoving:Connect(function()
		if _crawlAttrConn then
			_crawlAttrConn:Disconnect()
			_crawlAttrConn = nil
		end
		clearInputs()
		CameraController:SetLean(0)
	end)

	UserInputService.WindowFocusReleased:Connect(function()
		clearInputs()
		applyLean()
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		if gameProcessed then
			return
		end
		if input.KeyCode == Enum.KeyCode.Q then
			_leanLeft = true
			applyLean()
		elseif input.KeyCode == Enum.KeyCode.E then
			_leanRight = true
			applyLean()
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject, _gameProcessed: boolean)
		if input.KeyCode == Enum.KeyCode.Q then
			_leanLeft = false
			applyLean()
		elseif input.KeyCode == Enum.KeyCode.E then
			_leanRight = false
			applyLean()
		end
	end)

	RunService.Heartbeat:Connect(function()
		local character = _localPlayer.Character
		if character and character:GetAttribute("IsCrawling") == true then
			if (character:GetAttribute("LeanDirection") or 0) ~= 0 then
				applyLean()
			end
		end
	end)
end

return LeanController
