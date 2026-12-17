-- Server entry point: boots services in dependency order.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
Net.setup()

local Services = script:WaitForChild("Services")
local order = {
	"WorldService",
	"DataService",
	"MonetizationService",
	"BaseService",
	"ConveyorService",
	"StealService",
	"NpcBaseService",
	"RewardService",
}

-- Require everything first so hooks are registered before any player data loads.
local loaded = {}
for _, name in order do
	loaded[name] = require(Services:WaitForChild(name))
end
-- DataService starts last: it fires onLoaded for players, and every listener must be in place.
for _, name in order do
	if name ~= "DataService" then
		loaded[name].start()
	end
end
loaded.DataService.start()
print("[자라는 밈] server ready")
