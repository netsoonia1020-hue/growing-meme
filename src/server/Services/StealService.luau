-- Stealing, carrying, returning and delivery. Ownership only changes here, on the server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Memes = require(ReplicatedStorage.Shared.Config.Memes)
local Stages = require(ReplicatedStorage.Shared.Config.Stages)
local Steal = require(ReplicatedStorage.Shared.Logic.Steal)
local Growth = require(ReplicatedStorage.Shared.Logic.Growth)
local Economy = require(ReplicatedStorage.Shared.Logic.Economy)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local MemeModel = require(ReplicatedStorage.Shared.Build.MemeModel)
local Net = require(ReplicatedStorage.Shared.Net)

local DataService = require("./DataService")
local WorldService = require("./WorldService")
local BaseService = require("./BaseService")
local ConveyorService = require("./ConveyorService")
local MonetizationService = require("./MonetizationService")
local Telemetry = require("./Telemetry")

local StealService = {}

StealService.STEAL_COOLDOWN = 30 -- seconds before the same thief can grab from the same base again
StealService.TOUCH_DISTANCE = 4.5
StealService.TOUCH_GRACE = 0.75
StealService.BASE_SPEED = 16

local carries: { [Player]: any } = {}
local lastSteal: { [Player]: { [any]: number } } = {}

local REASONS = {
	own = "내 밈이에요",
	protected = "보호 중인 기지예요",
	locked = "잠긴 기지예요",
	carrying = "이미 밈을 들고 있어요",
	no_slot = "내 기지에 빈 칸이 없어요",
	cooldown = "이 기지는 잠시 뒤에 다시 훔칠 수 있어요",
}

local function notice(player: Player, text: string, kind: string)
	Net.get("Notice"):FireClient(player, text, kind)
end

local function rootOf(player: Player): BasePart?
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function stageOfEntry(entry): number
	if entry.fixedStage then
		return entry.fixedStage
	end
	return (Growth.stageAt(os.time() - entry.bornAt))
end

function StealService.isCarrying(player: Player): boolean
	return carries[player] ~= nil
end

function StealService.applySpeed(player: Player)
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	local carry = carries[player]
	if carry then
		hum.WalkSpeed = Steal.carrySpeed(StealService.BASE_SPEED, carry.stage, MonetizationService.has(player, "SpeedShoes"))
	else
		hum.WalkSpeed = Steal.walkSpeed(StealService.BASE_SPEED, MonetizationService.has(player, "SpeedShoes"))
	end
end

-- Puts a meme into a player's base. If the base is full it is sold for the player instead,
-- so a meme is never duplicated and never silently lost.
local function giveTo(player: Player, memeId: string, bornAt: number): boolean
	local base = BaseService.byPlayer[player]
	if base and BaseService.freeSlots(base) > 0 then
		local entry = DataService.addMeme(player, memeId, bornAt)
		if entry then
			BaseService.place(base, entry)
			return true
		end
	elseif not base then
		-- Player is leaving (base already taken down): save it straight into their data if it fits.
		local d = DataService.get(player)
		local cap = if d then d.slots + (if MonetizationService.has(player, "VipBase") then 4 else 0) else 0
		if d and #d.memes < math.min(Economy.MAX_SLOTS, cap) then
			DataService.addMeme(player, memeId, bornAt)
			return true
		end
	end
	local stage = (Growth.stageAt(os.time() - bornAt))
	local price = Economy.sellPrice(memeId, stage)
	DataService.addCoins(player, price)
	notice(player, "기지가 가득 차서 " .. Memes.ById[memeId].name .. "을(를) " .. Format.short(price) .. "에 팔았어요", "info")
	return false
end

local function bornAtFor(entry): number
	if entry.fixedStage then
		return os.time() - Growth.ageForStage(entry.fixedStage)
	end
	return entry.bornAt
end

local function clearCarry(player: Player)
	local c = carries[player]
	if not c then
		return
	end
	carries[player] = nil
	if c.model then
		c.model:Destroy()
	end
	StealService.applySpeed(player)
end

-- Sends the carried meme back to the base it came from; if that base is gone, the carrier keeps it.
local function returnToOwner(thief: Player, why: string)
	local c = carries[thief]
	if not c then
		return
	end
	clearCarry(thief)
	local base = c.base
	local entry = c.entry
	if not base.removed then
		if base.kind == "player" then
			-- giveTo sells it for the owner if they filled the slot meanwhile, so nothing is lost.
			local owner = base.player
			if giveTo(owner, entry.memeId, entry.bornAt) then
				notice(owner, Memes.ById[entry.memeId].name .. "을(를) 되찾았어요!", "good")
			end
		else
			table.insert(base.memes, entry)
			BaseService.place(base, entry)
		end
		if thief.Parent then
			notice(thief, if why == "touch" then "들켰어요! 밈이 돌아갔어요" else "밈이 원래 기지로 돌아갔어요", "bad")
			local home = BaseService.byPlayer[thief]
			if home and thief.Character and why == "touch" then
				thief.Character:PivotTo(home.plot.spawn)
			end
		end
	else
		-- Owner left (or NPC base went away): Steal.resolveOwnerLeft -> carrier keeps.
		assert(Steal.resolveOwnerLeft() == "carrier_keeps")
		if DataService.get(thief) then
			giveTo(thief, entry.memeId, bornAtFor(entry))
			if thief.Parent then
				notice(thief, "주인이 떠나서 " .. Memes.ById[entry.memeId].name .. "은(는) 네 거예요!", "good")
			end
		end
	end
end

local function deliver(thief: Player)
	local c = carries[thief]
	if not c then
		return
	end
	local base = BaseService.byPlayer[thief]
	local free = if base then BaseService.freeSlots(base) else 0
	if Steal.deliver(free) == "to_thief" then
		clearCarry(thief)
		local entry = DataService.addMeme(thief, c.entry.memeId, bornAtFor(c.entry))
		if entry and base then
			BaseService.place(base, entry)
		end
		notice(thief, Memes.ById[c.entry.memeId].name .. " 훔치기 성공!", "good")
		Telemetry.event(thief, "steal_ok", c.stage)
		if StealService.onStolen then
			StealService.onStolen(thief, c)
		end
	else
		returnToOwner(thief, "full")
	end
end
StealService.onStolen = nil :: ((Player, any) -> ())?

local function grab(thief: Player, base, uid: string)
	local thiefBase = BaseService.byPlayer[thief]
	local root = rootOf(thief)
	if not thiefBase or not root or base.removed then
		return
	end
	local entry = BaseService.findEntry(base, uid)
	if not entry then
		return
	end
	local model = base.models[uid]
	if model and model.PrimaryPart and (model.PrimaryPart.Position - root.Position).Magnitude > 30 then
		return -- too far: ignore spoofed triggers
	end
	Telemetry.event(thief, "steal_try")
	local key = if base.kind == "player" then base.player.UserId else base.name
	local ok, reason = Steal.canGrab({
		now = os.time(),
		thiefId = thief.UserId,
		ownerId = if base.kind == "player" then base.player.UserId else -1,
		ownerProtectedUntil = base.protectedUntil,
		baseLockedUntil = base.lockedUntil,
		thiefCarrying = carries[thief] ~= nil,
		thiefFreeSlots = BaseService.freeSlots(thiefBase),
		lastStealFromOwnerAt = lastSteal[thief] and lastSteal[thief][key],
		stealCooldown = StealService.STEAL_COOLDOWN,
	})
	if not ok then
		notice(thief, REASONS[reason] or "지금은 훔칠 수 없어요", "bad")
		return
	end
	-- Take it out of the owner's base first, so it can never exist twice.
	if base.kind == "player" then
		if not DataService.removeMeme(base.player, uid) then
			return
		end
	else
		local i = table.find(base.memes, entry)
		if not i then
			return
		end
		table.remove(base.memes, i)
	end
	BaseService.removeModel(base, uid)
	lastSteal[thief] = lastSteal[thief] or {}
	lastSteal[thief][key] = os.time()

	local stage = stageOfEntry(entry)
	local carried = MemeModel.build(entry.memeId, stage)
	carried.Name = "Carried"
	local body = carried.PrimaryPart :: BasePart
	local _, size = carried:GetBoundingBox()
	carried:PivotTo(root.CFrame * CFrame.new(0, 3 + size.Y / 2, 0))
	for _, p in carried:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.Massless = true
			if p ~= body then
				local w = Instance.new("WeldConstraint")
				w.Part0 = body
				w.Part1 = p
				w.Parent = body
			end
		end
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = body
	weld.Parent = body
	carried.Parent = thief.Character
	carries[thief] = { base = base, entry = entry, model = carried, stage = stage, startedAt = os.clock() }
	StealService.applySpeed(thief)

	local memeName = Memes.ById[entry.memeId].name
	notice(thief, memeName .. "을(를) 들었어요! 내 기지로 달려가요!", "good")
	if base.kind == "player" then
		notice(base.player, thief.DisplayName .. "이(가) " .. memeName .. "을(를) 훔쳐가요! 터치해서 되찾아요!", "bad")
		Net.get("Arrow"):FireClient(base.player, root, 15)
	end
	if stage >= Stages.Max then
		Net.get("Notice"):FireAllClients(
			thief.DisplayName .. "이(가) 초거대 " .. memeName .. "을(를) 훔쳐가요!", "server")
	end
end

local function guardNear(base, pos: Vector3): boolean
	local guard = base.guard
	if not guard or not guard.Parent then
		return false
	end
	return (guard:GetPivot().Position - pos).Magnitude < 5.5
end

local function signText(base, t: number): string
	local line = base.name
	if t < base.lockedUntil then
		line ..= "\n잠김 " .. (base.lockedUntil - t) .. "초"
	elseif t < base.protectedUntil then
		local left = base.protectedUntil - t
		line ..= string.format("\n보호 중 %d:%02d", left // 60, left % 60)
	end
	return line
end

local signTimer = 0
local function step(dt: number)
	for thief, c in carries do
		local root = rootOf(thief)
		local hum = thief.Character and thief.Character:FindFirstChildOfClass("Humanoid")
		if not root or not hum or hum.Health <= 0 then
			returnToOwner(thief, "died")
			continue
		end
		local home = BaseService.byPlayer[thief]
		if home and WorldService.inZone(home.plot, root.Position) then
			deliver(thief)
			continue
		end
		if os.clock() - c.startedAt > StealService.TOUCH_GRACE then
			local touched = false
			for _, other in Players:GetPlayers() do
				if other ~= thief then
					local r = rootOf(other)
					if r and (r.Position - root.Position).Magnitude < StealService.TOUCH_DISTANCE then
						touched = true
						break
					end
				end
			end
			if touched or guardNear(c.base, root.Position) then
				returnToOwner(thief, "touch")
			end
		end
	end
	signTimer += dt
	if signTimer >= 1 then
		signTimer = 0
		local t = os.time()
		for _, base in BaseService.bases do
			base.plot.signText.Text = signText(base, t)
		end
	end
end

function StealService.start()
	BaseService.grabHandler = grab
	ConveyorService.isCarrying = StealService.isCarrying
	BaseService.onAssigned(function(player, base, data)
		base.protectedUntil = Steal.protectionUntil(os.time(), not data.firstJoinDone)
		data.firstJoinDone = true
		StealService.applySpeed(player)
	end)
	MonetizationService.onPassChanged(function(player, passName)
		if passName == "SpeedShoes" then
			StealService.applySpeed(player)
		end
	end)
	local function hookCharacter(player: Player)
		player.CharacterAdded:Connect(function(character)
			character:WaitForChild("Humanoid", 5)
			StealService.applySpeed(player)
		end)
	end
	for _, p in Players:GetPlayers() do
		hookCharacter(p)
	end
	Players.PlayerAdded:Connect(hookCharacter)
	-- Review Focus 1: a carrier who leaves gives the meme back to its owner (or keeps it if the owner is gone).
	DataService.beforeRelease(function(player)
		if carries[player] then
			assert(Steal.resolveCarrierLeft() == "return_owner")
			returnToOwner(player, "left")
		end
		lastSteal[player] = nil
	end)
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		local ok, err = pcall(step, dt)
		if not ok then
			warn("StealService step:", err)
		end
	end)
end

return StealService
