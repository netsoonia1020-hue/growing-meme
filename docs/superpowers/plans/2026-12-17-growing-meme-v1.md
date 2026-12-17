# 자라는 밈 v1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the first playable, publishable version of 자라는 밈: buy memes from a conveyor, place them in your base, watch them grow through 5 stages and earn coins, and steal or defend memes against players and NPC bases.

**Architecture:** Rojo project. All rules that can be computed without Roblox APIs (growth, economy, spawn odds, steal rules, number formatting) live in pure Luau modules under `src/shared/Logic` and are unit-tested in the container with Lune. Server services own all state and ownership changes; the client only renders and sends requests that the server validates. Map, bases and meme models are built procedurally from parts at runtime, so nothing needs to be placed by hand in Studio.

**Tech Stack:** Luau, Rojo 7.6.1, Lune 0.10.4 (tests), ProfileStore (session-locked saves, vendored), Roblox ProximityPrompt (buy/grab, works on touch), MarketplaceService, AnalyticsService.

**Spec:** `docs/superpowers/specs/2026-12-16-growing-meme-design.md`

## Global Constraints

- Server authoritative: coins, memes, ownership, growth timestamps are only changed on the server; every RemoteEvent payload is validated (type, range, ownership, distance).
- Max 8 players per server; 8 base plots around one central conveyor.
- Rarities and counts: 일반 5, 희귀 3, 에픽 2, 전설 1, 신화 1 (12 memes). Spawn weights 70 / 20 / 8 / 1.8 / 0.2.
- Stages: 1 아기 (size 1, income ×1, carry speed 100%), 2 보통 (1.5, ×2, 90%), 3 큰 (2.2, ×4, 75%), 4 거대 (3.2, ×8, 60%), 5 초거대 (4.5, ×16, 45%). Stage 1→2 takes 180 s; stage 4→5 about 3600 s.
- Base slots: start 6, max 16. VIP pass unlocks 4 slots instantly and never raises the max.
- Offline growth and income capped at 7200 s.
- Steal: hold 1.5 s; one meme carried at a time; requires an empty slot in the thief's base; protection 600 s on first-ever join, 60 s on every later join; base lock 60 s, free, cooldown set by builder; same rules for NPC bases.
- Speed pass: +20% walk speed, disabled while carrying.
- No paid random items in v1. No pass or product may block, prevent or win steals.
- All meme names, looks and sounds are original; no existing meme or game characters.
- Coins shown abbreviated (1.2K, 3.4M, 5B).
- Mobile first: primary buttons ≥ 64 px tall at the bottom of the screen.

## Review Focus

1. A player leaves while carrying a stolen meme → meme returns to its original owner's slot (or is lost safely if the owner also left: saved back to owner's data). Test: `Steal.resolveCarrierLeft` in Task 5.
2. Owner leaves while their meme is being carried → carrier keeps it on delivery; owner's saved data no longer contains it. Test: `Steal.resolveOwnerLeft` in Task 5.
3. Two players press buy on the same conveyor meme in the same frame → exactly one purchase. Test: `Conveyor.claim` in Task 8 (pure claim function).
4. Clock skew / negative elapsed time (server restart, `os.time()` jumps backwards) → growth and income never go negative or skip past caps. Tests in Tasks 2 and 3 with negative and huge elapsed values.
5. Thief's base fills up while carrying → delivery puts the meme back to the owner instead of deleting it. Test: `Steal.deliver` in Task 5.

---

## File Structure

```
default.project.json            Rojo mapping
tests/run.luau                  Lune test runner (discovers tests/*.spec.luau)
tests/*.spec.luau               unit tests for src/shared/Logic and src/shared/Config
src/shared/Config/Rarity.luau   rarity ids, names, colors, weights
src/shared/Config/Stages.luau   stage table (size, income mult, carry speed, grow seconds)
src/shared/Config/Memes.luau    12 meme definitions
src/shared/Config/Products.luau game pass / product ids and prices (ids filled after creating them on Roblox)
src/shared/Logic/Format.luau    number abbreviation
src/shared/Logic/Growth.luau    stage from age
src/shared/Logic/Economy.luau   income, sell price, slot cost, offline payout
src/shared/Logic/Spawner.luau   weighted rarity/meme pick
src/shared/Logic/Steal.luau     steal rule checks and resolution
src/shared/Build/MemeModel.luau procedural meme models from part recipes
src/shared/Net.luau             RemoteEvent/RemoteFunction names, created by server
src/server/init.server.luau     boots services in order
src/server/Services/DataService.luau
src/server/Services/WorldService.luau      map, plots, conveyor path
src/server/Services/ConveyorService.luau
src/server/Services/BaseService.luau
src/server/Services/StealService.luau
src/server/Services/NpcBaseService.luau
src/server/Services/MonetizationService.luau
src/server/Services/RewardService.luau     daily reward, index, leaderboard
src/server/Services/Telemetry.luau         AnalyticsService wrapper
src/server/Vendor/ProfileStore.luau
src/client/init.client.luau
src/client/UI/Theme.luau        colors, fonts, corner radius, tween helpers
src/client/UI/Hud.luau          coins, income/s, notifications
src/client/UI/Menus.luau        shop (passes/products), index, base management
src/client/UI/Tutorial.luau
```

## Milestones

- **M1 (first PC session goal):** Tasks 1–4, 7, 8, 9 → in Studio you can buy a meme, see it walk to your base, grow, and collect coins.
- **M2:** Tasks 5, 6, 10, 11 → saving, stealing, NPC bases.
- **M3:** Tasks 12–14 → monetization, UI polish, tutorial, rewards. Then publish privately and playtest.

---

### Task 1: Project scaffold, test runner, config data, Format

**Files:**
- Create: `default.project.json`, `.gitignore`, `README.md`, `tests/run.luau`, `src/shared/Config/{Rarity,Stages,Memes}.luau`, `src/shared/Logic/Format.luau`
- Test: `tests/config.spec.luau`, `tests/format.spec.luau`

**Interfaces:**
- Produces:
  - `Rarity.Order: {string}` = `{"Common","Rare","Epic","Legendary","Mythic"}`; `Rarity.Info[id] = {name: string, color: Color3?, weight: number}` (color omitted under Lune; store as `{r,g,b}` table `rgb`).
  - `Stages.List: {{name: string, size: number, income: number, carry: number, growSeconds: number}}` (5 entries; `growSeconds` = seconds to reach the next stage; stage 5 has `math.huge`).
  - `Memes.List: {{id: string, name: string, rarity: string, price: number, baseIncome: number, desc: string, recipe: {}}}`, `Memes.ById[id]`.
  - `Format.short(n: number): string`.
- Test runner contract: each spec file returns `function(t)` where `t.test(name, fn)` and `t.eq(a, b, msg?)`, `t.ok(cond, msg?)`; `lune run tests/run` exits non-zero on failure.

- [ ] **Step 1: Write failing tests**
  - `config.spec`: 12 memes; counts per rarity 5/3/2/1/1; unique ids; weights sum to 100 (±0.001); stage table matches Global Constraints values; `Stages.List[1].growSeconds == 180`; stage 4 growSeconds between 3000 and 4200; prices strictly increase by rarity band (max of a lower rarity < min of the next).
  - `format.spec`: `short(999)=="999"`, `short(1200)=="1.2K"`, `short(3400000)=="3.4M"`, `short(5e9)=="5B"`, `short(0)=="0"`, `short(-1500)=="-1.5K"`.
- [ ] **Step 2: Run `lune run tests/run` — expect failures (modules missing).**
- [ ] **Step 3: Implement config modules and `Format.short`.** Meme names/descriptions are original Korean+English pairs (e.g. 토스트상어 / Toast Shark); `recipe` describes parts for Task 7.
- [ ] **Step 4: Run tests — all pass. Run `rojo build -o build/game.rbxlx` — succeeds.**
- [ ] **Step 5: Commit** `scaffold project, config data and number format`.

### Task 2: Growth

**Files:** Create `src/shared/Logic/Growth.luau`; Test `tests/growth.spec.luau`

**Interfaces:**
- Produces: `Growth.stageAt(ageSeconds: number, speedMult: number?): (stage: number, progress: number)` — progress 0..1 toward the next stage (1 at stage 5). `Growth.clampElapsed(lastSeen: number, now: number, cap: number): number` returns `math.clamp(now - lastSeen, 0, cap)`.

- [ ] Tests: age 0 → stage 1; 179 → 1; 180 → 2; sum of first four growSeconds → 5; huge age → 5 with progress 1; negative age → stage 1 progress 0; speedMult 2 halves the time; `clampElapsed(100, 50, 7200) == 0`; `clampElapsed(0, 10^9, 7200) == 7200`.
- [ ] Run (fail) → implement → run (pass) → commit `growth stages`.

### Task 3: Economy

**Files:** Create `src/shared/Logic/Economy.luau`; Test `tests/economy.spec.luau`

**Interfaces:**
- Consumes: `Stages`, `Memes`.
- Produces: `Economy.incomePerSecond(memeId, stage): number` = `baseIncome * Stages.List[stage].income`; `Economy.sellPrice(memeId, stage): number` = `floor(price * stageIncomeMult * 0.5)`; `Economy.slotCost(currentSlots: number): number?` (nil at 16); `Economy.offlinePayout(placed: {{memeId, stage}}, elapsed: number): number` (elapsed already clamped by caller; negative → 0).

- [ ] Tests: values for one common meme at stages 1 and 5; `slotCost(16) == nil`; slotCost strictly increasing from 6..15; offline payout with elapsed −5 is 0; payout is sum of per-meme income × elapsed.
- [ ] Builder picks the slot-cost curve so the spec target holds (first-session player reaches a stage-3 meme within 30 min); write that target as a comment-free simulation test `economy.spec: first 30 min sim reaches stage 3` using greedy buy-cheapest policy and only common memes.
- [ ] Run → implement → run → commit `economy rules`.

### Task 4: Spawner

**Files:** Create `src/shared/Logic/Spawner.luau`; Test `tests/spawner.spec.luau`

**Interfaces:**
- Produces: `Spawner.pickRarity(roll: number, luckMult: number): string` where `roll` ∈ [0,1); luck multiplies weights of Rare and above, then renormalizes. `Spawner.pickMeme(rng: Random-like {NextNumber: () -> number}, luckMult: number): string` (meme id).

- [ ] Tests: roll 0 → Common; roll 0.9999 → Mythic; with luck 1, empirical distribution over 100k seeded rolls within ±1% of weights; luck 2 gives Rare+ share ≈ 2×30/(70+60) within ±1%.
- [ ] Run → implement → run → commit `weighted spawner`.

### Task 5: Steal rules (pure)

**Files:** Create `src/shared/Logic/Steal.luau`; Test `tests/steal.spec.luau`

**Interfaces:**
- Produces:
  - `Steal.canGrab(ctx): (boolean, string?)` where `ctx = {now, thiefId, ownerId, ownerProtectedUntil, baseLockedUntil, thiefCarrying: boolean, thiefFreeSlots: number, lastStealFromOwnerAt: number?, stealCooldown: number}`; reason strings: `"own"`, `"protected"`, `"locked"`, `"carrying"`, `"no_slot"`, `"cooldown"`.
  - `Steal.protectionUntil(now, isFirstJoin: boolean): number` → now+600 or now+60.
  - `Steal.carrySpeed(baseSpeed, stage, hasSpeedPass): number` (speed pass ignored while carrying).
  - `Steal.deliver(thiefFreeSlots: number): "to_thief" | "return_owner"`.
  - `Steal.resolveCarrierLeft(): "return_owner"`; `Steal.resolveOwnerLeft(): "carrier_keeps"`.
- [ ] Tests for each reason, both protection durations, carry speed at stages 1 and 5 with and without pass, the three resolution functions (Review Focus 1, 2, 5).
- [ ] Run → implement → run → commit `steal rules`.

### Task 6: Player data with ProfileStore

**Files:** Create `src/server/Vendor/ProfileStore.luau` (vendored from the MadStudioRoblox/ProfileStore release, MIT, license header kept), `src/server/Services/DataService.luau`

**Interfaces:**
- Produces: data template `{coins=0, slots=6, memes={ {uid, memeId, bornAt} }, firstJoinDone=false, lastSeen=0, index={}, dailyStreak=0, lastDaily=0, lockLevel=1}`; `DataService.get(player): Data?`; `DataService.onLoaded: BindableEvent-like signal (player, data)`; `DataService.addCoins(player, n)`; `DataService.addMeme(player, memeId, bornAt): uid`; `DataService.removeMeme(player, uid): MemeEntry?`.
- Meme growth is stored as `bornAt` (server time minus effective age). On load, shift every meme's `bornAt` forward by `max(0, (now - lastSeen) - 7200)` so offline time beyond 7200 s does not count toward growth; offline coins use `Economy.offlinePayout` with `Growth.clampElapsed(lastSeen, now, 7200)`.
- [ ] Verification (Studio only, no container test): with API access on, join, buy, leave, rejoin → coins and memes restored; open two Studio servers with the same account → second session waits/steals the lock (ProfileStore behavior), no duplication.
- [ ] Commit `player data`.

### Task 7: World and meme models

**Files:** Create `src/server/Services/WorldService.luau`, `src/shared/Build/MemeModel.luau`, `src/shared/Net.luau`

**Interfaces:**
- Produces: `WorldService.plots: {{index, origin: CFrame, slotCFrames: {CFrame}, entrance: BasePart, lockButton: BasePart, collectPads: {BasePart}}}`; `WorldService.conveyorPath: {Vector3}`; `MemeModel.build(memeId: string, stage: number): Model` (PrimaryPart set, scaled by `Stages.List[stage].size`, BillboardGui with name/rarity color); `MemeModel.setStage(model, stage)` tweens scale.
- Plots arranged in a ring of 8 around the conveyor; each plot has 16 slot positions (only `slots` of them visible/active), an entrance with laser door parts, a lock button and collect pads in front of slots.
- [ ] Verification: `rojo build` succeeds; in Studio Play, 8 plots and the conveyor appear; a test command in the command bar `require(game.ReplicatedStorage.Shared.Build.MemeModel).build("toast_shark",5).Parent=workspace` shows a 4.5× model.
- [ ] Commit `procedural world and meme models`.

### Task 8: Conveyor and buying

**Files:** Create `src/server/Services/ConveyorService.luau`; Test `tests/conveyor.spec.luau` for the pure claim helper in `src/shared/Logic/Claim.luau`

**Interfaces:**
- Produces: `Claim.new() -> {try: (key, playerId) -> boolean}` (first caller per key wins). ConveyorService spawns a meme every 3 s (builder may tune 2–5 s) via `Spawner.pickMeme`, moves it along `conveyorPath`, attaches a ProximityPrompt "Buy {price}"; on trigger: claim → check coins ≥ price and free slot → deduct, `DataService.addMeme`, `BaseService.place`. Mythic spawn → server notice. Luck multiplier read from `MonetizationService.serverLuck()` (returns 1 until Task 12).
- [ ] Test: two `try` calls with the same key → true then false (Review Focus 3).
- [ ] Verification (Studio): memes walk by; buying deducts coins; without a free slot the prompt shows "기지가 가득 찼어요" notice.
- [ ] Commit `conveyor and buying`.

### Task 9: Base: placement, growth, income, selling, slots

**Files:** Create `src/server/Services/BaseService.luau`

**Interfaces:**
- Consumes: `DataService`, `WorldService`, `Growth`, `Economy`, `MemeModel`.
- Produces: `BaseService.assign(player) -> plot`; `BaseService.place(player, uid)`; `BaseService.removeModel(player, uid)`; `BaseService.freeSlots(player): number`; `BaseService.memeAt(plotIndex, slotIndex) -> (ownerUserId, uid)`.
- A 1 s heartbeat: for each placed meme compute stage via `Growth.stageAt(now - bornAt, growthMult)`, update model on stage change (pop effect + sound placeholder), accrue `Economy.incomePerSecond` into the slot's collect pad; touching your own pad (or auto-collect pass) moves it to coins. Offline payout granted once on join with a summary notice.
- Sell: ProximityPrompt on own memes "Sell {price}". Expand: base sign button "Expand {cost}".
- [ ] Verification (Studio): place → grows to stage 2 after 180 s (temporarily set a `GROW_SPEED` debug attribute on workspace to 60 to check all 5 stages quickly), pad accumulates, touching collects, sell refunds, expand adds a slot up to 16.
- [ ] Commit `base placement, growth and income`.

### Task 10: Stealing, returning, locking

**Files:** Create `src/server/Services/StealService.luau`

**Interfaces:**
- Consumes: `Steal` rules, `BaseService`, `DataService`.
- Produces: grab prompt (HoldDuration 1.5) on other players' memes; carry state `{thief, ownerUserId, uid, memeId, bornAt}` welded above thief's head; WalkSpeed from `Steal.carrySpeed`; touching any other player (owner or bystander) while carried → `return_owner`; reaching own entrance → `Steal.deliver`; lock button sets `lockedUntil = now+60` with cooldown, laser door CanCollide on, other players blocked; protection from `Steal.protectionUntil` on join; notices to victim (and server-wide for stage 5); PlayerRemoving handlers implement Review Focus 1 and 2.
- [ ] Verification (Studio, Test → Clients and Servers, 2 players): steal succeeds and keeps the stage; owner touch returns it; locked base blocks entry; protection blocks grab with "보호 중" message; leaving while carrying returns the meme.
- [ ] Commit `stealing and defense`.

### Task 11: NPC bases

**Files:** Create `src/server/Services/NpcBaseService.luau`

**Interfaces:**
- Consumes: `WorldService.plots`, `MemeModel`, `Steal`.
- Produces: when real players < 4, fill free plots with NPC bases holding 3–6 memes (Common–Epic, stages 1–3); one patrol guard NPC per NPC base walking the entrance area at 10 studs/s that returns the meme on touch; NPC bases lock every 90 s for 30 s; when a real player joins and needs a plot, the newest NPC base despawns once no meme of it is being carried. Stealing from NPC uses the same grab prompt and rules (no protection).
- [ ] Verification (Studio solo): 3+ NPC bases appear; you can steal from one; guard touch returns; a second client joining takes over a plot.
- [ ] Commit `npc bases`.

### Task 12: Monetization and telemetry

**Files:** Create `src/shared/Config/Products.luau`, `src/server/Services/MonetizationService.luau`, `src/server/Services/Telemetry.luau`

**Interfaces:**
- Products (ids are 0 until the user creates them on Roblox; code must no-op gracefully on 0): passes `AutoCollect 149`, `SpeedShoes 99`, `VipBase 249`, `RemoteShop 199`; products `ServerLuck15 99`, `GrowthBoost30 79`, `CoinsS 49`, `CoinsM 149`, `CoinsL 399`.
- `MonetizationService.has(player, passName): boolean`; `serverLuck(): number` (2 while active else 1); `growthMult(player): number`; ProcessReceipt with idempotent grant keyed by PurchaseId stored in profile.
- Coin pack amounts scale with the player's current income: `max(base, incomePerSecond * k)`; builder picks base and k.
- Telemetry: `Telemetry.funnel(player, step: number, name: string)` for tutorial steps; `Telemetry.event(player, name, value?)` for `first_buy`, `first_grow`, `steal_try`, `steal_ok`, `pass_view`, `pass_buy`.
- [ ] Verification: Studio test purchases (free in Studio) grant each pass/product; repeated ProcessReceipt with same PurchaseId grants once.
- [ ] Commit `monetization and telemetry`.

### Task 13: UI, tutorial

**Files:** Create `src/client/init.client.luau`, `src/client/UI/{Theme,Hud,Menus,Tutorial}.luau`

**Interfaces:**
- Consumes remotes from `Net`: `DataChanged(coins, incomePerSec, slots, maxSlots)`, `Notice(text, kind)`, `PromptPurchase(kind, name)`.
- Theme: rarity colors 일반 회색, 희귀 파랑, 에픽 보라, 전설 노랑, 신화 무지개 gradient; UICorner 16 px; UIStroke 3 px on text; built-in font `FredokaOne` (or closest built-in rounded font); coin counter pops (scale tween 1→1.15→1) on change.
- HUD: top center coins + income/s; bottom bar buttons Shop, Index, Base (≥ 64 px); notice banner.
- Tutorial: 5 steps from spec 5-8 with arrow Beams to targets; first join spawns a free common meme on the conveyor reserved for that player (same reservation mechanism as Claim).
- [ ] Verification (Studio device emulator, iPhone SE and a tablet): buttons reachable with thumbs, text readable, tutorial completes and Telemetry funnel steps 1–5 fire.
- [ ] Commit `ui and tutorial`.

### Task 14: Rewards, index, leaderboard (cuttable in spec order)

**Files:** Create `src/server/Services/RewardService.luau`; Test `tests/reward.spec.luau` for pure `src/shared/Logic/Daily.luau`

**Interfaces:**
- `Daily.next(streak, lastClaimDay, todayDay) -> (canClaim: boolean, newStreak: number)` (missed day resets to 1; day 7 reward = one guaranteed Rare-or-better meme granted directly to base).
- Index: first time owning a meme id → coins reward and index entry; rarity set complete → title stored in data.
- Leaderboard: leaderstats `Income/s` and `Biggest` (largest stage owned).
- [ ] Tests for `Daily.next`: same day → false; next day → streak+1; gap of 2 days → 1; after 7 → wraps to 1.
- [ ] Commit `daily reward, index and leaderboard`.

---

## Per-session user checklist (PC)

Each time the user sits at the PC: GitHub Desktop → Pull; open the place in Studio; in a terminal in the repo folder run `rojo serve`; Studio Plugins → Rojo → Connect; run the verification steps of the tasks finished since last time; report results (screenshots welcome).
