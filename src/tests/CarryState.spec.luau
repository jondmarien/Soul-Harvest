--!strict
local progression = require(game:GetService("ServerScriptService").Server.ProgressionService)
local shop = require(game:GetService("ServerScriptService").Server.ShopService)
return function(t: any)
	t.test("rebuild preserves fighter and independent card counts", function()
		local p: any = {}
		local body: any = {}
		local f = progression.build(p, body, Vector3.zero, nil)
		f.level, f.xp, f.needed, f.boltLevel, f.evolved = 8, 17, 32, 5, true
		f.owned = { Haste = 2, Starfall = 1 }
		f.damage, f.fireRate, f.pickup = 2.3, 1.5, 44
		f.gold, f.rerolls, f.rerollsBought = 23, 1, 2
		body.Health, body.MaxHealth, body.WalkSpeed = 41, 130, 12
		local carry = progression.export(f)
		local copy = progression.build(p, {} :: any, Vector3.zero, carry)
		t.expect.deepEqual(progression.export(copy), carry)
		t.expect.equal(copy.body.Health, 41)
		t.expect.equal(copy.level, 8)
		t.expect.equal(copy.xp, 17)
		t.expect.equal(copy.gold, 23)
		t.expect.truthy(copy.evolved)
		copy.owned.Haste = 4
		t.expect.equal(carry.owned.Haste, 2)
	end)
	t.test("fresh run clears carried stats", function()
		local f = progression.build({} :: any, {} :: any, Vector3.zero, nil)
		t.expect.equal(f.level, 1)
		t.expect.equal(f.gold, 0)
		t.expect.equal(f.boltLevel, 1)
		t.expect.equal(f.xp + f.rerolls + f.rerollsBought, 0)
		t.expect.falsy(f.evolved)
		t.expect.deepEqual(f.owned, {})
	end)
	t.test("reject insufficient gold and charge once per successful purchase", function()
		local f = progression.build({} :: any, {} :: any, Vector3.zero, nil)
		local counts = {}
		f.gold = 7
		f.body.Health = 10
		t.expect.falsy(shop.purchase(f, "Heal", counts))
		t.expect.equal(f.gold, 7)
		t.expect.equal(f.body.Health, 10)
		f.gold = 70
		t.expect.truthy(shop.purchase(f, "Heal", counts))
		t.expect.equal(f.gold, 62)
		t.expect.equal(f.body.Health, 50)
		t.expect.truthy(shop.purchase(f, "Heal", counts))
		t.expect.falsy(shop.purchase(f, "Heal", counts))
		t.expect.truthy(shop.purchase(f, "Bolt", counts))
		t.expect.falsy(shop.purchase(f, "Bolt", counts))
		t.expect.equal(f.gold, 34)
		t.expect.equal(f.boltLevel, 2)
	end)
	t.test("full health rejects Heal without charging gold or a purchase", function()
		local f = progression.build({} :: any, {} :: any, Vector3.zero, nil)
		local counts = {}
		f.gold = 70
		f.body.Health, f.body.MaxHealth = 100, 100
		t.expect.falsy(shop.purchase(f, "Heal", counts), "full health heal")
		t.expect.equal(f.gold, 70, "gold untouched")
		t.expect.equal(f.body.Health, 100, "health untouched")
		t.expect.equal(counts.Heal, nil, "purchase count untouched")
		-- The rejected attempt must not consume one of the visit's two heals.
		f.body.Health = 40
		t.expect.truthy(shop.purchase(f, "Heal", counts), "damaged heal")
		t.expect.equal(f.gold, 62)
		t.expect.equal(counts.Heal, 1, "only the accepted heal counted")
		-- Healing to full then trying again is rejected the same way.
		f.body.Health = f.body.MaxHealth
		t.expect.falsy(shop.purchase(f, "Heal", counts))
		t.expect.equal(f.gold, 62)
		t.expect.equal(counts.Heal, 1)
	end)
	t.test("rerolls consume a ticket, never renew the shield, and count across visits", function()
		local f = progression.build({} :: any, {} :: any, Vector3.zero, nil)
		f.gold = 40
		t.expect.truthy(shop.purchase(f, "Reroll", {}))
		progression.offer(f, true)
		local ticket, shield = f.ticket, f.safeUntil
		t.expect.truthy(progression.choose(f, ticket, "", "reroll"))
		t.expect.truthy(f.ticket ~= ticket)
		t.expect.equal(f.safeUntil, shield)
		t.expect.equal(f.rerolls, 0)
		t.expect.truthy(shop.purchase(f, "Reroll", {}))
		t.expect.falsy(progression.choose(f, ticket, "", "reroll"))
		t.expect.falsy(shop.purchase(f, "Reroll", {}))
		t.expect.equal(f.gold, 20)
	end)
end
