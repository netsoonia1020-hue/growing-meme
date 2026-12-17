-- Client entry point: UI, remote listeners, and showing each prompt only to the right players.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local UI = script:WaitForChild("UI")
local Hud = require(UI:WaitForChild("Hud"))
local Menus = require(UI:WaitForChild("Menus"))
local Tutorial = require(UI:WaitForChild("Tutorial"))

local player = Players.LocalPlayer

Hud.build(Menus.shop, Menus.index, Menus.base)

Net.get("DataChanged").OnClientEvent:Connect(function(state)
	if type(state) ~= "table" then
		return
	end
	Menus.setState(state)
	Hud.update(state)
end)
Net.get("Notice").OnClientEvent:Connect(function(text, kind)
	if type(text) == "string" then
		Hud.notice(text, kind)
	end
end)
Net.get("StageUp").OnClientEvent:Connect(function(memeName, stageName, stage)
	Hud.stageUp(memeName, stageName, stage)
end)
Net.get("Tutorial").OnClientEvent:Connect(function(step, text, target)
	Tutorial.step(step, text, target)
end)
Net.get("Arrow").OnClientEvent:Connect(function(target, seconds)
	Tutorial.arrow(target, seconds)
end)
player.CharacterAdded:Connect(function()
	task.wait(0.5)
	Tutorial.refresh()
end)

-- Prompt visibility. The server checks everything again; this only keeps the screen tidy.
local function filterPrompt(p: ProximityPrompt)
	local function apply()
		local audience = p:GetAttribute("Audience")
		local ownerId = p:GetAttribute("OwnerId")
		local reserved = p:GetAttribute("ReservedFor")
		local show = true
		if audience == "owner" then
			show = ownerId == player.UserId
		elseif audience == "others" then
			show = ownerId ~= player.UserId
		end
		if reserved ~= nil and reserved ~= 0 and reserved ~= player.UserId then
			show = false
		end
		p.Enabled = show
	end
	apply()
	p:GetAttributeChangedSignal("OwnerId"):Connect(apply)
	p:GetAttributeChangedSignal("Audience"):Connect(apply)
end

for _, d in workspace:GetDescendants() do
	if d:IsA("ProximityPrompt") then
		filterPrompt(d)
	end
end
workspace.DescendantAdded:Connect(function(d)
	if d:IsA("ProximityPrompt") then
		filterPrompt(d)
	end
end)
