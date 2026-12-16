--!strict
local storage = game:GetService("ReplicatedStorage")
local run = require(storage.Shared.Config.Run)
local types = require(storage.Shared.Types)
local progression = require(script.Parent.ProgressionService)
local maxBolt = #require(storage.Shared.Config.Weapons).SoulBolt.levels
local Shop = {}
type Fighter = progression.Fighter
type Item = typeof(run.shop[1])
local items: { [string]: Item } = {}
for _, item in run.shop do
	items[item.itemId] = item
end
local visit, deadline = 0, 0
local purchases: { [Player]: { [string]: number } } = {}
local ready: { [Player]: boolean } = {}

type Counts = { [string]: number }

local function remaining(f: Fighter, item: Item, counts: Counts): number
	if item.itemId == "Reroll" then
		return item.limit - f.rerollsBought
	end
	if item.itemId == "Bolt" and f.boltLevel >= maxBolt then
		return 0
	end
	return item.limit - (counts[item.itemId] or 0)
end

local function send(f: Fighter)
	local state: types.ShopState = { visitId = visit, offers = {}, endsAt = deadline, ready = {} }
	for player in ready do
		table.insert(state.ready, player.UserId)
	end
	for _, item in run.shop do
		table.insert(
			state.offers,
			{ itemId = item.itemId, price = item.price, remaining = remaining(f, item, purchases[f.player]) }
		)
	end
	storage.Remotes.ShopState:FireClient(f.player, state)
end
function Shop.join(f: Fighter)
	purchases[f.player] = {}
	send(f)
end

function Shop.open(active: { Fighter }, endsAt: number)
	visit += 1
	deadline = endsAt
	table.clear(purchases)
	table.clear(ready)
	for _, f in active do
		Shop.join(f)
	end
end

function Shop.purchase(f: Fighter, id: string, counts: Counts): boolean
	local item = items[id]
	if not item or f.body.Health <= 0 or remaining(f, item, counts) <= 0 or f.gold < item.price then
		return false
	end
	-- Heal restores health immediately and is capped at MaxHealth, so at full
	-- health it would change nothing while still spending gold and one of the
	-- visit's heal purchases. Reject it before any of that is deducted.
	if id == "Heal" and f.body.Health >= f.body.MaxHealth then
		return false
	end
	if id == "Card" then
		if #f.offer > 0 then
			return false
		end
		progression.offer(f, false)
	elseif id == "Heal" then
		f.body.Health = math.min(f.body.MaxHealth, f.body.Health + run.heal * f.body.MaxHealth)
	elseif id == "Bolt" then
		f.boltLevel += 1
	elseif id == "Reroll" then
		f.rerolls += 1
		f.rerollsBought += 1
	end
	f.gold -= item.price
	counts[id] = (counts[id] or 0) + 1
	return true
end

function Shop.buy(f: Fighter, ticket: number, id: string, now: number): boolean
	local counts = purchases[f.player]
	if not items[id] or ticket ~= visit or now >= deadline or ready[f.player] or not counts then
		return false
	end
	if not Shop.purchase(f, id, counts) then
		return false
	end
	send(f)
	return true
end
function Shop.markReady(f: Fighter, ticket: number, now: number, active: { Fighter }): boolean
	if ticket ~= visit or now >= deadline or ready[f.player] or f.body.Health <= 0 then
		return false
	end
	ready[f.player] = true
	for _, other in active do
		send(other)
	end
	return true
end
function Shop.allReady(active: { Fighter }): boolean
	local present: { [Player]: boolean } = {}
	local all = true
	for _, f in active do
		present[f.player] = true
		if not ready[f.player] then
			all = false
		end
	end
	for player in ready do
		if not present[player] then
			ready[player] = nil
			for _, f in active do
				send(f)
			end
		end
	end
	return all and #active > 0
end
return Shop
