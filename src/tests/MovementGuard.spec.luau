--!strict
local guard = require(game:GetService("ServerScriptService").Server.MovementGuard)
local hero = require(game:GetService("ReplicatedStorage").Shared.Config.Heroes).Wanderer

local dt = 1 / 30
local speed = hero.moveSpeed

-- A fresh track at the origin with a full allowance, matching what a player's
-- first accepted position leaves behind.
local function fresh(): any
	return { pos = Vector3.zero, bank = guard.burst, body = nil }
end

return function(t: any)
	t.test("an ordinary step is accepted exactly", function()
		local gate = fresh()
		local step = speed * dt
		t.expect.near(guard.advance(gate, Vector3.new(step, 0, 0), dt, speed).X, step, 1e-6)
	end)
	t.test("a teleport is clamped to one legal step", function()
		local gate = fresh()
		local accepted = guard.advance(gate, Vector3.new(90, 0, 0), dt, speed)
		t.expect.near(accepted.X, speed * dt + guard.tolerance, 1e-6, "clamped distance")
		t.expect.near(accepted.Z, 0, 1e-6)
	end)
	t.test("a teleport does not become a speed hack over repeated steps", function()
		-- 60 steps of claiming 90 studs away. A legal sprint covers
		-- 16 stud/s x 2s = 32 studs, plus the small burst allowance.
		local gate = fresh()
		local pos = Vector3.zero
		for _ = 1, 60 do
			pos = guard.advance(gate, Vector3.new(90, 0, 0), dt, speed)
		end
		t.expect.truthy(pos.X <= 32 + guard.burst + 1, `travelled {pos.X} studs in two seconds`)
		t.expect.truthy(pos.X > 20, "but the claim still made progress")
	end)
	t.test("walking at exactly walk speed is never throttled", function()
		local gate = fresh()
		local pos = Vector3.zero
		for i = 1, 120 do
			pos = guard.advance(gate, Vector3.new(speed * dt * i, 0, 0), dt, speed)
		end
		t.expect.near(pos.X, speed * dt * 120, 0.5, "kept pace with a legal walk")
	end)
	t.test("banking stops at the burst cap", function()
		local gate = fresh()
		for _ = 1, 600 do
			guard.advance(gate, Vector3.zero, dt, speed)
		end
		t.expect.truthy(gate.bank <= guard.burst + 1e-9)
		local burst = guard.advance(gate, Vector3.new(50, 0, 0), dt, speed)
		-- Vector3 is float32, so compare against a float32-scale epsilon.
		t.expect.truthy(burst.X <= speed * dt + guard.tolerance + 1e-6, `one step granted {burst.X}`)
	end)
	t.test("claims outside the arena are clamped", function()
		local gate = fresh()
		local accepted = guard.advance(gate, Vector3.new(400, 0, -400), dt, speed)
		t.expect.truthy(math.abs(accepted.X) <= guard.halfSize)
		t.expect.truthy(math.abs(accepted.Z) <= guard.halfSize)
		t.expect.equal(accepted.Y, 0, "simulation runs on the ground plane")
	end)
	t.test("vertical drift is dropped from the tracked position", function()
		local gate = fresh()
		local accepted = guard.advance(gate, Vector3.new(0, 40, 0), dt, speed)
		t.expect.equal(accepted.Y, 0)
		t.expect.near(accepted.X, 0, 1e-6)
	end)
	t.test("a slowed character cannot keep claiming full speed", function()
		local gate = fresh()
		local pos = Vector3.zero
		for i = 1, 60 do
			pos = guard.advance(gate, Vector3.new(speed * dt * i, 0, 0), dt, speed / 4)
		end
		t.expect.truthy(pos.X < speed * dt * 60 * 0.5, `moved {pos.X} while slowed`)
	end)
	t.test("a step far below the fixed step grants almost nothing", function()
		local gate = fresh()
		local accepted = guard.advance(gate, Vector3.new(50, 0, 0), 0.0001, speed)
		-- A nearly zero dt may only spend its own stride plus the jitter absorber.
		t.expect.truthy(accepted.X <= guard.tolerance + speed * 0.0001 + 1e-9, `granted {accepted.X}`)
	end)
	t.test("a sustained teleport converges on real walk speed", function()
		-- The burst above is a one-off; the rate after it cannot exceed WalkSpeed,
		-- so two seconds of lying cannot buy more than two seconds of walking.
		local stride = speed * dt
		local gate = fresh()
		local pos = Vector3.zero
		for _ = 1, 60 do
			pos = guard.advance(gate, Vector3.new(90, 0, 0), dt, speed)
		end
		t.expect.truthy(pos.X <= 60 * stride + guard.burst, `travelled {pos.X} in two seconds`)
	end)
end
