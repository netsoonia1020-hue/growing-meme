-- Thin AnalyticsService wrapper. Never throws.
local AnalyticsService = game:GetService("AnalyticsService")

local Telemetry = {}

local FUNNEL = "Onboarding"
local sent: { [number]: { [string]: boolean } } = {}

function Telemetry.funnel(player: Player, step: number, name: string)
	pcall(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, step, name)
	end)
end

function Telemetry.event(player: Player, name: string, value: number?)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, name, value or 1)
	end)
end

-- Logs an event only the first time per player per server session.
function Telemetry.once(player: Player, name: string)
	local s = sent[player.UserId]
	if not s then
		s = {}
		sent[player.UserId] = s
	end
	if not s[name] then
		s[name] = true
		Telemetry.event(player, name)
	end
end

function Telemetry.forget(player: Player)
	sent[player.UserId] = nil
end

Telemetry.FUNNEL = FUNNEL
return Telemetry
