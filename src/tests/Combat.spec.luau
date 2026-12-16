--!strict
local storage = game:GetService("ReplicatedStorage")
local combat = require(game:GetService("ServerScriptService").Server.CombatService)
local weapons = require(storage.Shared.Config.Weapons)
local souls = require(storage.Shared.Config.Enemies)
local bolt = weapons.SoulBolt
local reach = souls.LostSoul.radius + bolt.radius

local function fighter(pos: Vector3, evolved: boolean): any
	return {
		player = {},
		body = { Health = 100, MaxHealth = 100, WalkSpeed = 16 },
		pos = pos,
		level = 1,
		xp = 0,
		needed = 4,
		boltLevel = 1,
		evolved = evolved,
		damage = 1,
		fireRate = 1,
		pickup = 18,
		nextShot = 0,
		safeUntil = 0,
		lastRequest = 0,
		offer = {},
		ticket = 0,
		owned = {},
	}
end

local function enemy(id: number, pos: Vector3): any
	return {
		id = id,
		pos = pos,
		hp = 100000,
		speed = 7,
		radius = souls.LostSoul.radius,
		damage = souls.LostSoul.contactDamage,
		kind = "Soul",
		bladeReady = {},
	}
end

-- One simulation step at the shipped bolt speed, the 30 Hz step RunManager uses.
local sweep = bolt.speed / 30

return function(t: any)
	t.test("bolt enters the earlier enemy first instead of the closer-approach one", function()
		combat.reset()
		local origin = Vector3.zero
		local travel = Vector3.new(sweep, 0, 0)
		local ahead = combat.entryTime(origin, travel, Vector3.new(2.7, 0, 0), reach)
		local aside = combat.entryTime(origin, travel, Vector3.new(1.5, 0, 2.29), reach)
		t.expect.near(sweep, 2.27, 0.01, "bolt sweep")
		t.expect.near(reach, 2.3, 1e-6, "combined radius")
		t.expect.truthy(ahead, "on-axis enemy should be reachable")
		t.expect.truthy(aside, "off-axis enemy should be reachable")
		-- The on-axis enemy's centre projects past the end of the step, so the old
		-- closest-approach ranking preferred the off-axis enemy. Entry time must not.
		t.expect.truthy(ahead < aside, "on-axis enemy must be entered first")
		local enemies: any = { [1] = enemy(1, Vector3.new(2.7, 0, 0)), [2] = enemy(2, Vector3.new(1.5, 0, 2.29)) }
		combat.step({ fighter(origin, false) }, enemies, 0, 1 / 30)
		t.expect.equal(enemies[1].hp, 100000 - 12, "nearest enemy to the bolt path takes the hit")
		t.expect.equal(enemies[2].hp, 100000, "enemy behind it stays untouched")
	end)
	t.test("a bolt that starts inside a hitbox enters at zero", function()
		local entry = combat.entryTime(Vector3.zero, Vector3.new(1, 0, 0), Vector3.new(0.2, 0, 0), 2.3)
		t.expect.equal(entry, 0)
	end)
	t.test("intersections past the end of the step are discarded", function()
		local far = combat.entryTime(Vector3.zero, Vector3.new(2.27, 0, 0), Vector3.new(9, 0, 0), 1)
		t.expect.falsy(far)
		local ahead = combat.entryTime(Vector3.zero, Vector3.new(2.27, 0, 0), Vector3.new(3, 0, 0), 1)
		t.expect.truthy(ahead)
		t.expect.truthy(ahead > 0 and ahead < 1)
	end)
	t.test("a segment that never reaches the hitbox has no entry", function()
		t.expect.falsy(combat.entryTime(Vector3.zero, Vector3.new(2.27, 0, 0), Vector3.new(0, 0, 5), 1))
		t.expect.falsy(combat.entryTime(Vector3.zero, Vector3.zero, Vector3.new(5, 0, 0), 1))
	end)
	t.test("a grazing segment still produces an entry inside the step", function()
		-- Centre offset by just under the radius: the bolt clips the edge of the box.
		local entry = combat.entryTime(Vector3.zero, Vector3.new(4, 0, 0), Vector3.new(2, 0, 0.99), 1)
		t.expect.truthy(entry)
		t.expect.truthy(entry > 0.2 and entry < 0.8)
	end)

	local function volley(targets: number): number
		combat.reset()
		local f = fighter(Vector3.zero, true)
		local enemies: any = {}
		-- Spread the targets far enough apart that orbit blades never reach them.
		for i = 1, targets do
			enemies[i] = enemy(i, Vector3.new(0, 0, 0) + Vector3.new(math.cos(i), 0, math.sin(i)) * 10)
		end
		combat.step({ f }, enemies, 0, 1 / 30)
		return #combat.snapshot()
	end

	t.test("Starfall keeps all four shots against one, two and four targets", function()
		t.expect.equal(volley(1), 4, "one target")
		t.expect.equal(volley(2), 4, "two targets")
		t.expect.equal(volley(4), 4, "four targets")
	end)
	t.test("multi-shot bolt ranks keep their second shot against a lone enemy", function()
		combat.reset()
		local f = fighter(Vector3.zero, false)
		f.boltLevel = 3
		local enemies: any = { [1] = enemy(1, Vector3.new(10, 0, 0)) }
		combat.step({ f }, enemies, 0, 1 / 30)
		t.expect.equal(#combat.snapshot(), 2)
	end)
	t.test("a volley with no targets in range fires nothing", function()
		combat.reset()
		local f = fighter(Vector3.zero, true)
		local enemies: any = { [1] = enemy(1, Vector3.new(0, 0, bolt.range + 20)) }
		combat.step({ f }, enemies, 0, 1 / 30)
		t.expect.equal(#combat.snapshot(), 0)
	end)
	t.test("the first pass picks distinct targets before cycling", function()
		combat.reset()
		local f = fighter(Vector3.zero, false)
		f.boltLevel = 5
		local enemies: any = { [1] = enemy(1, Vector3.new(6, 0, 0)), [2] = enemy(2, Vector3.new(0, 0, 9)) }
		combat.step({ f }, enemies, 0, 1 / 30)
		local fired = combat.snapshot()
		t.expect.equal(#fired, 2, "one shot per target")
		-- Shots have advanced one sweep step from the origin, so each one's offset
		-- from the origin reveals which enemy it was aimed at.
		local aimedX, aimedZ = false, false
		for _, shot in fired do
			if math.abs(shot.X - sweep) < 0.01 and math.abs(shot.Z) < 0.01 then
				aimedX = true
			elseif math.abs(shot.Z - sweep) < 0.01 and math.abs(shot.X) < 0.01 then
				aimedZ = true
			end
		end
		t.expect.truthy(aimedX, "one shot aimed at the +X enemy")
		t.expect.truthy(aimedZ, "one shot aimed at the +Z enemy")
	end)
end
