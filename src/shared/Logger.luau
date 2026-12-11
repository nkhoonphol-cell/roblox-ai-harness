--!strict
-- Structured Logger: outputs [SERVER/CLIENT][System][LEVEL] message
-- Set DEBUG_ENABLED = false before public release.

local RunService = game:GetService("RunService")

local Logger = {}
Logger.DEBUG_ENABLED = true

local SIDE = if RunService:IsServer() then "SERVER" else "CLIENT"

local function formatMsg(system: string, level: string, msg: string): string
	return string.format("[%s][%s][%s] %s", SIDE, system, level, msg)
end

function Logger.debug(system: string, msg: string)
	if not Logger.DEBUG_ENABLED then
		return
	end
	print(formatMsg(system, "DEBUG", msg))
end

function Logger.info(system: string, msg: string)
	print(formatMsg(system, "INFO", msg))
end

function Logger.warn(system: string, msg: string)
	warn(formatMsg(system, "WARN", msg))
end

function Logger.error(system: string, msg: string)
	warn(formatMsg(system, "ERROR", msg))
end

return Logger
