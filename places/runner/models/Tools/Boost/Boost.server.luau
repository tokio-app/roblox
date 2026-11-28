--!strict
-- A speed boost: use it for 5 seconds of the kit's speed effect, then it's gone.

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local Tokio = require(ServerScriptService:WaitForChild("Tokio")) :: any
local tool = script.Parent :: Tool

tool.Activated:Connect(function()
	local player = Players:GetPlayerFromCharacter(tool.Parent)
	if player and Tokio.effect(player, "speed", 5) then
		tool:Destroy()
	end
end)
