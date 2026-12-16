--!strict
local storage = game:GetService("ReplicatedStorage")
local config = storage.Shared.Config
local hero = require(config.Heroes).Wanderer
local bolt = require(config.Weapons).SoulBolt
local cards = require(config.SoulCards)
local pick = storage.Remotes.PickCard

export type Fighter = {
	player: Player,
	body: Humanoid,
	pos: Vector3,
	level: number,
	xp: number,
	needed: number,
	boltLevel: number,
	evolved: boolean,
	damage: number,
	fireRate: number,
	pickup: number,
	nextShot: number,
	safeUntil: number,
	lastRequest: number,
	offer: { string },
	ticket: number,
	owned: { [string]: number },
}
type Gem = { pos: Vector3, value: number, target: Fighter?, render: number }

local Progression = {}
local fighters: { [Player]: Fighter } = {}
local gems: { [number]: Gem } = {}
local capacity = 200
local free: { number } = {}
local nextSlot, nextRender, nextTicket = 0, 0, 0
local rng = Random.new()
local now = 0

function Progression.track(player: Player, body: Humanoid, pos: Vector3, time: number): Fighter
	local current = fighters[player]
	if current and current.body == body then
		current.pos = pos
		return current
	end
	body.MaxHealth = hero.maxHealth
	body.Health = hero.maxHealth
	body.WalkSpeed = hero.moveSpeed
	local fighter: Fighter = {
		player = player,
		body = body,
		pos = pos,
		level = 1,
		xp = 0,
		needed = hero.firstLevelXP,
		boltLevel = 1,
		evolved = false,
		damage = 1,
		fireRate = 1,
		pickup = hero.pickupRadius,
		nextShot = time,
		safeUntil = time + 3,
		lastRequest = -1,
		offer = {},
		ticket = 0,
		owned = {},
	}
	fighters[player] = fighter
	return fighter
end

function Progression.remove(player: Player)
	fighters[player] = nil
end

function Progression.drop(pos: Vector3, value: number)
	-- A slot is reused only after it is freed by a pickup, so an uncollected gem
	-- keeps its place and its XP until someone collects it. The pool merges into
	-- the nearest existing gem only when every slot is genuinely occupied.
	local slot = if #free > 0 then table.remove(free) else nextSlot + 1
	if slot > capacity then
		local nearest, best = nil, math.huge
		for id, gem in gems do
			local dist = (gem.pos - pos).Magnitude
			if dist < best then
				nearest, best = id, dist
			end
		end
		if nearest then
			gems[nearest].value += value
		end
		return
	end
	nextSlot = math.max(nextSlot, slot)
	nextRender += 1
	-- A reused slot carries a fresh render ID so the client spawns the gem at its
	-- own position instead of sliding an unrelated sprite across the arena.
	gems[slot] = { pos = pos, value = value, target = nil, render = nextRender }
end

local function levelUp(f: Fighter)
	if f.xp < f.needed or #f.offer > 0 then
		return
	end
	f.xp -= f.needed
	f.needed += hero.xpGrowth
	f.level += 1
	f.boltLevel = math.min(f.level, #bolt.levels)
	local pool = {}
	for key, card in cards do
		if card.rarity ~= "Evolution" then
			table.insert(pool, key)
		end
	end
	local recipe = bolt.evolution
	if not f.evolved and f.boltLevel == #bolt.levels and f.owned[recipe.requiredCard] then
		table.insert(f.offer, recipe.id)
	end
	while #f.offer < 3 do
		local index = rng:NextInteger(1, #pool)
		table.insert(f.offer, pool[index])
		table.remove(pool, index)
	end
	nextTicket += 1
	f.ticket = nextTicket
	f.safeUntil = math.max(f.safeUntil, now + hero.choiceShield)
end

local function choose(player: Player, ticket: unknown, id: unknown)
	local f = fighters[player]
	if not f or now - f.lastRequest < 0.2 then
		return
	end
	f.lastRequest = now
	if
		typeof(ticket) ~= "number"
		or ticket ~= f.ticket
		or typeof(id) ~= "string"
		or #id > 32
		or not table.find(f.offer, id)
		or f.body.Health <= 0
		or f.body.Parent ~= player.Character
	then
		return
	end
	table.clear(f.offer)
	f.safeUntil = math.min(f.safeUntil, now + 0.65)
	local card = cards[id]
	f.owned[id] = (f.owned[id] or 0) + 1
	if id == bolt.evolution.id then
		f.evolved = true
	end
	f.damage *= card.damage or 1
	f.fireRate *= card.fireRate or 1
	f.pickup = math.clamp(f.pickup * (card.pickup or 1), 5, 100)
	f.body.WalkSpeed = math.max(6, f.body.WalkSpeed * (card.speed or 1))
	if card.health then
		f.body.MaxHealth += card.health
		f.body.Health += card.health
	end
end

function Progression.init()
	pick.OnServerEvent:Connect(choose)
end

function Progression.step(active: { Fighter }, time: number, dt: number)
	now = time
	for id, gem in gems do
		local target = gem.target
		if target and (fighters[target.player] ~= target or target.body.Health <= 0) then
			target = nil
			gem.target = nil
		end
		if not target then
			local best = math.huge
			for _, f in active do
				local dist = (f.pos - gem.pos).Magnitude
				if dist <= f.pickup and dist < best and f.body.Health > 0 then
					best, target = dist, f
				end
			end
			gem.target = target
		end
		if target then
			local offset = target.pos - gem.pos
			if offset.Magnitude <= 2 + hero.magnetSpeed * dt then
				target.xp += gem.value
				gems[id] = nil
				table.insert(free, id)
			else
				gem.pos += offset.Unit * hero.magnetSpeed * dt
			end
		end
	end
	for _, f in active do
		if f.body.Health > 0 then
			levelUp(f)
		end
	end
end

function Progression.sendHUD(f: Fighter, time: number)
	pick:FireClient(
		f.player,
		f.level,
		f.xp,
		f.needed,
		f.boltLevel,
		f.evolved,
		time,
		f.ticket,
		f.offer,
		math.max(0, f.safeUntil - time)
	)
end

function Progression.snapshot(): { Vector3 }
	local packed = {}
	for _, gem in gems do
		table.insert(packed, Vector3.new(gem.pos.X, gem.render, gem.pos.Z))
	end
	return packed
end

function Progression.reset()
	table.clear(fighters)
	table.clear(gems)
	table.clear(free)
	nextSlot, nextRender = 0, 0
end

return Progression
