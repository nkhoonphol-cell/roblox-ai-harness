--!strict
-- Client Bootstrap: verifies Shared modules, Contracts, and Remotes folder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Contracts = require(Shared:WaitForChild("Contracts"))
local Logger = require(Shared:WaitForChild("Logger"))

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local stanceRemote = remotes:WaitForChild(Contracts.Remotes.SetStanceState)
Logger.info("Boot", string.format("Client initialized & Contracts reachable (%s).", stanceRemote.Name))
