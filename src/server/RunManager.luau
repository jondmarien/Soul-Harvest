--!strict
local players = game:GetService("Players")
local storage = game:GetService("ReplicatedStorage")
local remotes = storage.Remotes
local config = require(storage.Shared.Config.Run)
local types = require(storage.Shared.Types)
local period = 1 / require(storage.Shared.Config.Enemies).snapshotHz
local horde = require(script.Parent.HordeService)
local combat = require(script.Parent.CombatService)
local progression = require(script.Parent.ProgressionService)
local movement = require(script.Parent.MovementGuard)
local arena = require(script.Parent.Arena)
local route = require(script.Parent.NodeMapService)
local vote = require(script.Parent.VoteService)
local shop = require(script.Parent.ShopService)
local event = require(script.Parent.EventService)
local boss = require(script.Parent.BossService)
type Fighter = progression.Fighter

local Manager = { rejections = {} :: { [string]: number } }
local phase: types.Phase? = nil -- Lobby while waiting for connected players.
local roster: { [Player]: boolean } = {}
local fighters: { [Player]: Fighter } = {}
local heldHealth: { [Player]: number } = {}
local last: { [Player]: { [string]: number } } = {}
local deadline, started, elapsed, stageStart, nextHUD, nextSync = 0, 0, 0, 0, 0, 0
local cleared, eliteIndex = 0, 1
local eventName = ""
local restart = false
local function now(): number
	return workspace:GetServerTimeNow()
end
local function alive(f: Fighter): boolean
	return f.body.Health > 0
		and f.body.Parent ~= nil
		and f.body.Parent == f.player.Character
		and f.player.Parent == players
end
local function living(): ({ Fighter }, { [number]: boolean })
	local list, ids = {}, {}
	for player, f in fighters do
		if alive(f) then
			table.insert(list, f)
			ids[player.UserId] = true
		end
	end
	return list, ids
end

local function clearCombat()
	horde.reset()
	combat.reset()
	remotes.SyncEnemies:FireAllClients(elapsed, {}, progression.snapshot(), {}, {})
end
local function reset()
	phase = nil
	restart = false
	table.clear(roster)
	table.clear(fighters)
	table.clear(heldHealth)
	progression.reset()
	vote.cancel()
	route.reset()
	deadline, started, elapsed, cleared = 0, 0, 0, 0
	movement.reset()
	clearCombat()
end

local function finish(victory: boolean, t: number)
	if victory then
		cleared = config.stages
		-- The final kill has no following interlude. Settle the boss reward before results.
		progression.expire(elapsed)
		progression.step(living(), elapsed, 0, false)
	end
	phase = "Results"
	deadline = t + config.resultsTime
	vote.cancel()
	clearCombat()
	for _, player in players:GetPlayers() do
		local f = fighters[player]
		local result: types.Results = {
			victory = victory,
			stagesCleared = cleared,
			time = elapsed,
			level = if f then f.level else 1,
			gold = if f then f.gold else 0,
			seed = route.seed(),
			-- Fighter membership, not survival: a squad member who died still owns a
			-- fighter record and can restart, but a spectator who joined after the run
			-- started never has one and would only be denied by ResultsReturn.
			canReturn = f ~= nil,
		}
		remotes.RunResults:FireClient(player, result)
	end
end

local function startStage(t: number)
	table.clear(heldHealth)
	local node = route.current()
	stageStart, eliteIndex, eventName = t, 1, ""
	for player, f in fighters do
		if alive(f) then
			fighters[player] = progression.track(player, f.body, f.pos, progression.export(f))
		end
	end
	local active = living()
	if node.kind == "Shop" then
		phase, deadline = "Shop", t + config.shopTime
		shop.open(active, deadline)
	elseif node.kind == "Mystery" then
		phase, deadline = "Event", t + config.eventTime
		eventName = event.resolve(route.seed() + node.id, active)
	elseif node.kind == "Boss" then
		phase, deadline = "Boss", t + config.boss.timeout
		boss.start(active, t)
	else
		phase, deadline = "Stage", t + config.stageTime
	end
end

local function lobby(t: number)
	local list = players:GetPlayers()
	if #list == 0 then
		deadline = 0
		return
	end
	if deadline == 0 then
		deadline = t + config.loadGrace
	end
	local ready = true
	for _, player in list do
		local character = player.Character
		local body = character and character:FindFirstChildOfClass("Humanoid")
		if not body or not body.RootPart or body.Health <= 0 or player.Presence ~= Enum.PlayerPresence.Connected then
			ready = false
		end
	end
	if not ready and t < deadline then
		return
	end
	for _, player in list do
		roster[player] = true
	end
	started = t
	phase = "Stage"
	stageStart, deadline = t, t + config.stageTime
	eventName = ""
end

local function updateRoster(dt: number)
	for player in roster do
		local f = fighters[player]
		if f and not alive(f) then
			roster[player] = nil
			progression.remove(player)
			movement.forget(player)
			continue
		end
		local character = player.Character
		local body = character and character:FindFirstChildOfClass("Humanoid")
		local root = body and body.RootPart
		if body and root and body.Health > 0 and player.Presence == Enum.PlayerPresence.Connected then
			-- The character is unanchored and client-owned, so the position it reports
			-- is only a claim. Everything downstream (gem pickups, enemy contact, the
			-- HUD) reads the server-accepted position instead of the raw one.
			local p = root.Position
			local pos = movement.accept(player, body, Vector3.new(p.X, 0, p.Z), dt, body.WalkSpeed)
			if not f then
				f = progression.track(player, body, pos, nil)
				fighters[player] = f
				if phase == "Shop" then
					shop.join(f)
				end
				if phase == "Vote" then
					vote.sync(player)
				end
			end
			f.pos = pos
			-- Roblox's default character regeneration also runs during voting.
			local cap = heldHealth[player]
			if cap and body.Health > cap then
				body.Health = cap
			end
		end
	end
end

local function broadcast(t: number)
	local current = phase
	if not current or t < nextHUD then
		return
	end
	nextHUD = t + 0.2
	local node = route.current()
	for _, player in players:GetPlayers() do
		local f = fighters[player]
		local state: types.RunState = {
			phase = current,
			stage = node.stage,
			totalStages = config.stages,
			nodeKind = node.kind,
			timeLeft = math.max(0, deadline - t),
			seed = route.seed(),
			gold = if f then f.gold else 0,
			rerolls = if f then f.rerolls else 0,
			alive = f ~= nil and alive(f),
			-- Health is server state; the client needs it to decide whether a heal
			-- would do anything, and must never read it off its own Humanoid.
			health = if f then math.max(0, f.body.Health) else 0,
			maxHealth = if f then f.body.MaxHealth else 0,
			event = eventName,
			canReroll = f ~= nil and f.levelOffer and #f.offer > 0 and f.rerolls > 0,
			bossHP = boss.health(),
			burstIn = boss.countdown(t),
		}
		remotes.RunState:FireClient(player, state)
		if f and state.alive and current ~= "Results" then
			progression.sendHUD(f, elapsed)
		end
	end
end

local function simulate(t: number, dt: number)
	if #players:GetPlayers() == 0 then
		if phase then
			reset()
		end
		deadline = 0
		return
	end
	if not phase then
		lobby(t)
	end
	if not phase then
		return
	end
	if phase == "Results" then
		if restart or t >= deadline then
			reset()
		else
			broadcast(t)
		end
		return
	end
	elapsed = t - started
	updateRoster(dt)
	local active, ids = living()
	if #active == 0 then
		if next(roster) == nil then
			finish(false, t)
		end
		return
	end
	local fighting = phase == "Stage" or phase == "Boss"
	if fighting then
		local moment = config.elite.times[eliteIndex]
		if route.current().kind == "Elite" and moment and t - stageStart >= moment then
			horde.elite(active[1].pos, elapsed)
			eliteIndex += 1
		end
		local enemies = horde.step(active, elapsed, dt, phase == "Boss")
		if phase == "Boss" then
			boss.step(active, t, elapsed)
		end
		combat.step(active, enemies, elapsed, dt)
	end
	progression.step(active, elapsed, dt, phase ~= "Vote" and phase ~= "Interlude")
	if #living() == 0 then
		finish(false, t)
		return
	end
	if phase == "Boss" then
		if boss.health() <= 0 or t >= deadline then
			finish(boss.health() <= 0 and t <= deadline, t)
			return
		end
	elseif phase == "Vote" then
		local winner = vote.step(t, ids)
		if winner then
			route.advance(winner)
			startStage(t)
		end
	elseif phase == "Interlude" then
		if t >= deadline then
			phase = "Vote"
			deadline = vote.open(t)
		end
	elseif t >= deadline or (phase == "Shop" and shop.allReady(active)) then
		cleared = route.current().stage
		for _, f in active do
			heldHealth[f.player] = f.body.Health
		end
		phase = "Interlude"
		deadline = t + config.interlude
		progression.expire(elapsed + config.collectAfter)
		clearCombat()
	end
	if t >= nextSync then
		nextSync = t + period - 0.0001
		local centers = {}
		if phase == "Stage" or phase == "Boss" then
			for _, f in active do
				table.insert(centers, f.pos)
			end
		end
		remotes.SyncEnemies:FireAllClients(
			elapsed,
			horde.snapshot(),
			progression.snapshot(),
			combat.snapshot(),
			centers
		)
	end
	broadcast(t)
end

local function integer(value: any): boolean
	return typeof(value) == "number" and value > 0 and value <= 9007199254740991 and value % 1 == 0
end
local function handle(player: Player, name: string, ...: any): boolean
	local stamp = os.clock()
	local times = last[player] or {}
	last[player] = times
	if stamp - (times[name] or -math.huge) < (config.limits :: { [string]: number })[name] then
		return false
	end
	times[name] = stamp
	local count = select("#", ...)
	local ticket, id, action = ...
	if name == "ResultsReturn" then
		if count ~= 0 or phase ~= "Results" or not fighters[player] then
			return false
		end
		restart = true
		return true
	end
	if not integer(ticket) then
		return false
	end
	if name == "VoteNode" then
		if count ~= 2 or not integer(id) then
			return false
		end
	elseif name == "ShopReady" then
		if count ~= 1 then
			return false
		end
	elseif typeof(id) ~= "string" or #id > 24 then
		return false
	elseif name == "PickCard" then
		if count < 2 or count > 3 or (action ~= nil and action ~= "pick" and action ~= "reroll") then
			return false
		end
	elseif count ~= 2 then
		return false
	end
	local f = fighters[player]
	if not f or not alive(f) or not phase or phase == "Results" then
		return false
	end
	local t = now()
	if name == "VoteNode" then
		if phase ~= "Vote" then
			return false
		end
		local _, ids = living()
		return vote.cast(player.UserId, ticket, id, ids, t)
	elseif name == "PickCard" then
		return phase ~= "Vote" and phase ~= "Interlude" and progression.choose(f, ticket, id, action)
	elseif phase == "Shop" then
		if name == "ShopBuy" then
			return shop.buy(f, ticket, id, t)
		end
		if name == "ShopReady" then
			return shop.markReady(f, ticket, t, living())
		end
	end
	return false
end
function Manager.init()
	arena.build()
	for name in config.limits do
		local remote = remotes:WaitForChild(name) :: RemoteEvent
		remote.OnServerEvent:Connect(function(player, ...)
			if not handle(player, name, ...) then
				Manager.rejections[name] = (Manager.rejections[name] or 0) + 1
			end
		end)
	end
	players.PlayerRemoving:Connect(function(player)
		heldHealth[player] = nil
		roster[player], fighters[player], last[player] = nil, nil, nil
		progression.remove(player)
		movement.forget(player)
	end)
	local accumulated = 0
	local step = 1 / 30
	game:GetService("RunService").Heartbeat:Connect(function(dt)
		accumulated += math.min(dt, 0.25)
		local t = now()
		while accumulated >= step do
			accumulated -= step
			simulate(t - accumulated, step)
		end
	end)
end
return Manager
