--!strict
-- Server Bootstrap:
-- Auto-creates ReplicatedStorage/Remotes from Contracts.luau.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Contracts = require(Shared:WaitForChild("Contracts"))
local Logger = require(Shared:WaitForChild("Logger"))

local function ensureRemotesFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
	return folder
end

local remotes = ensureRemotesFolder()
for _, remoteName in pairs(Contracts.Remotes) do
	if not remotes:FindFirstChild(remoteName) then
		local ev = Instance.new("RemoteEvent")
		ev.Name = remoteName
		ev.Parent = remotes
	end
end

Logger.info("Boot", "Server initialized & Remotes synced from Contracts.")
