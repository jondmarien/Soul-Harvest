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
	gold: number,
	rerolls: number,
	rerollsBought: number,
	pending: number,
	levelOffer: boolean,
	offer: { string },
	ticket: number,
	owned: { [string]: number },
}
-- Gems carry XP and gold, may expire, and each live one gets a monotonic render
-- ID. The slot key is a pool index and is reused freely; the render ID is not.
type Gem = { gold: number, expires: number?, pos: Vector3, value: number, target: Fighter?, render: number }

local Progression = {}
local fighters: { [Player]: Fighter } = {}
local gems: { [number]: Gem } = {}
local capacity = 200
local free: { number } = {}
local nextSlot, nextRender, nextTicket = 0, 0, 0
local rng = Random.new()
local now = 0

function Progression.export(f: Fighter)
	return {
		level = f.level,
		xp = f.xp,
		needed = f.needed,
		boltLevel = f.boltLevel,
		evolved = f.evolved,
		damage = f.damage,
		fireRate = f.fireRate,
		pickup = f.pickup,
		owned = table.clone(f.owned),
		health = f.body.Health,
		maxHealth = f.body.MaxHealth,
		speed = f.body.WalkSpeed,
		gold = f.gold,
		rerolls = f.rerolls,
		rerollsBought = f.rerollsBought,
		pending = f.pending,
		offer = table.clone(f.offer),
		levelOffer = f.levelOffer,
		ticket = f.ticket,
		safeUntil = f.safeUntil,
	}
end
export type Carry = typeof(Progression.export({} :: Fighter))
function Progression.build(player: Player, body: Humanoid, pos: Vector3, c: Carry?): Fighter
	body.MaxHealth = if c then c.maxHealth else hero.maxHealth
	body.Health = if c then c.health else hero.maxHealth
	body.WalkSpeed = if c then c.speed else hero.moveSpeed
	local f: Fighter = {
		player = player,
		body = body,
		pos = pos,
		level = if c then c.level else 1,
		xp = if c then c.xp else 0,
		needed = if c then c.needed else hero.firstLevelXP,
		boltLevel = if c then c.boltLevel else 1,
		evolved = if c then c.evolved else false,
		damage = if c then c.damage else 1,
		fireRate = if c then c.fireRate else 1,
		pickup = if c then c.pickup else hero.pickupRadius,
		nextShot = 0,
		safeUntil = if c then c.safeUntil else 3,
		offer = if c then table.clone(c.offer) else {},
		ticket = if c then c.ticket else 0,
		owned = if c then table.clone(c.owned) else {},
		gold = if c then c.gold else 0,
		rerolls = if c then c.rerolls else 0,
		rerollsBought = if c then c.rerollsBought else 0,
		pending = if c then c.pending else 0,
		levelOffer = if c then c.levelOffer else false,
	}
	return f
end
function Progression.track(player: Player, body: Humanoid, pos: Vector3, carry: Carry?): Fighter
	local f = Progression.build(player, body, pos, carry)
	fighters[player] = f
	return f
end
function Progression.remove(player: Player)
	fighters[player] = nil
end

function Progression.drop(pos: Vector3, value: number, gold: number)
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
			local gem = gems[nearest]
			gem.value += value
			gem.gold += gold
		end
		return
	end
	nextSlot = math.max(nextSlot, slot)
	nextRender += 1
	-- A reused slot carries a fresh render ID so the client spawns the gem at its
	-- own position instead of sliding an unrelated sprite across the arena.
	gems[slot] = { pos = pos, value = value, gold = gold, target = nil, expires = nil, render = nextRender }
end
function Progression.expire(at: number)
	for _, gem in gems do
		gem.expires = gem.expires or at
	end
end

function Progression.offer(f: Fighter, levelOffer: boolean, reroll: boolean?)
	f.levelOffer = levelOffer
	table.clear(f.offer)
	local pool: { string } = {}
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
	if not reroll then
		f.safeUntil = math.max(f.safeUntil, now + hero.choiceShield)
	end
end

function Progression.choose(f: Fighter, ticket: number, id: string, action: string?): boolean
	if ticket ~= f.ticket or #f.offer == 0 or f.body.Health <= 0 or f.body.Parent ~= f.player.Character then
		return false
	end
	if action == "reroll" then
		if not f.levelOffer or f.rerolls <= 0 then
			return false
		end
		f.rerolls -= 1
		Progression.offer(f, true, true)
		return true
	end
	if (action ~= nil and action ~= "pick") or not table.find(f.offer, id) then
		return false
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
	return true
end

function Progression.step(active: { Fighter }, time: number, dt: number, allowOffers: boolean)
	now = time
	for id, gem in gems do
		local forced = gem.expires ~= nil and time >= gem.expires
		local target = if forced then nil else gem.target
		if target and (fighters[target.player] ~= target or target.body.Health <= 0) then
			target = nil
			gem.target = nil
		end
		if not target then
			local best = math.huge
			for _, f in active do
				local dist = (f.pos - gem.pos).Magnitude
				if (forced or dist <= f.pickup) and dist < best and f.body.Health > 0 then
					best, target = dist, f
				end
			end
			gem.target = target
		end
		if target then
			local offset = target.pos - gem.pos
			if forced or offset.Magnitude <= 2 + hero.magnetSpeed * dt then
				target.xp += gem.value
				target.gold += gem.gold
				gems[id] = nil
				table.insert(free, id)
			else
				gem.pos += offset.Unit * hero.magnetSpeed * dt
			end
		end
	end
	for _, f in active do
		if allowOffers and f.body.Health > 0 and #f.offer == 0 then
			if f.pending > 0 then
				f.pending -= 1
				Progression.offer(f, false)
			elseif f.xp >= f.needed then
				f.xp -= f.needed
				f.needed += hero.xpGrowth
				f.level += 1
				f.boltLevel = math.min(f.boltLevel + 1, #bolt.levels)
				Progression.offer(f, true)
			end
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
		-- The client picks its sprite pool from the sign of Y (coins render below
		-- zero, gems above) and keys the sprite by the signed value inside that
		-- pool. The magnitude is therefore the gem's stable render ID, and it is
		-- drawn from its own counter rather than from the reusable slot index.
		local render = if gem.gold > 0 then -gem.render else gem.render
		table.insert(packed, Vector3.new(gem.pos.X, render, gem.pos.Z))
	end
	return packed
end

function Progression.reset()
	now = 0
	table.clear(fighters)
	table.clear(gems)
	table.clear(free)
	nextSlot, nextRender = 0, 0
end

return Progression
