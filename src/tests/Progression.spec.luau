--!strict
local storage = game:GetService("ReplicatedStorage")
local server = game:GetService("ServerScriptService").Server
local progression = require(server.ProgressionService)
local hero = require(storage.Shared.Config.Heroes).Wanderer

local dt = 1 / 30
local far = Vector3.new(50, 0, 0)

-- Gems carry their render ID in the snapshot's Y lane, which is how the client
-- tells a brand-new gem from one that merely moved.
local function gems(): { [number]: Vector3 }
	local packed: { [number]: Vector3 } = {}
	for _, point in progression.snapshot() do
		packed[point.Y] = point
	end
	return packed
end

local function fighterAt(pos: Vector3): any
	local player: any = {}
	local body: any = { Health = 100, MaxHealth = 100, WalkSpeed = 16 }
	local f = progression.track(player, body, pos, 0)
	f.pos = pos
	-- Keep levelling out of the way: these specs assert on collected XP, and a
	-- level-up would legitimately spend it.
	f.needed = 1e9
	return f, body
end

return function(t: any)
	t.test("an uncollected gem keeps its slot while collected gems free others", function()
		progression.reset()
		progression.drop(far, 5)
		local f = fighterAt(Vector3.zero)
		-- 200 drops that are collected straight away, so every one of them frees
		-- its slot again. The counter that used to wrap at 200 is well past its
		-- limit by the end of this loop.
		for i = 1, 200 do
			progression.drop(Vector3.new(0, 0, 0), 1)
			progression.step({ f }, i * 0.1, dt)
		end
		local live = gems()
		local count = 0
		for _ in live do
			count += 1
		end
		t.expect.equal(count, 1, "only the untouched gem remains")
		for _, gem in live do
			t.expect.equal(gem.X, far.X, "the uncollected gem stayed where it was dropped")
			t.expect.near(gem.Z, 0, 1e-6)
		end
	end)
	t.test("a new drop takes a freed slot instead of merging into a live gem", function()
		progression.reset()
		progression.drop(far, 5)
		local f = fighterAt(Vector3.zero)
		for i = 1, 200 do
			progression.drop(Vector3.zero, 1)
			progression.step({ f }, i * 0.1, dt)
		end
		local before = gems()
		progression.drop(Vector3.new(3, 0, 0), 7)
		local after = gems()
		local count, origin, found = 0, nil, nil
		for render, gem in after do
			count += 1
			if gem.X == far.X then
				found = gem
			end
			if math.abs(gem.X - 3) < 1e-6 then
				origin = render
			end
		end
		t.expect.equal(count, 2, "a new gem appeared rather than merging")
		t.expect.truthy(found, "the old gem is still at its own position")
		t.expect.truthy(origin, "the new gem is at the drop position")
		t.expect.falsy(before[origin], "the new gem carries a fresh render ID")
	end)
	t.test("a genuinely full pool merges into the nearest existing gem", function()
		progression.reset()
		for i = 1, 200 do
			progression.drop(Vector3.new(i, 0, 0), 1)
		end
		-- 200 slots are occupied, so this one cannot get a slot of its own.
		progression.drop(Vector3.new(200.2, 0, 0), 4)
		local live, count = gems(), 0
		for _ in live do
			count += 1
		end
		t.expect.equal(count, 200, "the pool stays at capacity")
		-- Collect just the merged gem to prove the overflow XP was not lost. The
		-- narrow pickup radius keeps the neighbouring gems out of range.
		local f = fighterAt(Vector3.new(200.2, 0, 0))
		f.pickup = 1
		progression.step({ f }, 0.1, dt)
		t.expect.equal(f.xp, 5, "1 from the nearest gem plus 4 from the overflow")
	end)
	t.test("collection frees the slot for the next drop", function()
		progression.reset()
		local f = fighterAt(Vector3.zero)
		progression.drop(Vector3.zero, 2)
		progression.step({ f }, 0.1, dt)
		t.expect.equal(f.xp, 2, "collected")
		t.expect.equal(#progression.snapshot(), 0, "gem removed")
		progression.drop(Vector3.zero, 3)
		t.expect.equal(#progression.snapshot(), 1, "slot was reusable")
		progression.step({ f }, 0.2, dt)
		t.expect.equal(f.xp, 5)
	end)
	t.test("a gem outside the pickup radius is not collected", function()
		progression.reset()
		local f = fighterAt(Vector3.zero)
		progression.drop(Vector3.new(hero.pickupRadius + 2, 0, 0), 4)
		progression.step({ f }, 0.1, dt)
		t.expect.equal(f.xp, 0)
		t.expect.equal(#progression.snapshot(), 1)
	end)
end
