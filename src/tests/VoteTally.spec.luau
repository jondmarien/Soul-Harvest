--!strict
local votes = require(game:GetService("ReplicatedStorage").Shared.VoteTally)
local options = { 2, 3 }
return function(t: any)
	t.test("majority defeats earliest minority", function()
		local b = {}
		votes.cast(b, 1, 3, 0)
		votes.cast(b, 2, 2, 1)
		votes.cast(b, 3, 2, 2)
		t.expect.equal(votes.winner(options, b, Random.new(4)), 2)
	end)
	t.test("oldest remaining ballot wins tie after changes", function()
		local b = {}
		votes.cast(b, 1, 3, 1)
		votes.cast(b, 2, 2, 2)
		votes.cast(b, 1, 3, 3)
		t.expect.equal(votes.winner(options, b, Random.new(8)), 3)
		votes.cast(b, 1, 2, 4)
		votes.cast(b, 1, 3, 5)
		t.expect.equal(votes.winner(options, b, Random.new(8)), 2)
	end)
	t.test("equal timestamps or empty use seed plus stage", function()
		local b = {}
		votes.cast(b, 1, 2, 1)
		votes.cast(b, 2, 3, 1)
		for seed = 1, 50 do
			local expected = options[Random.new(seed + 3):NextInteger(1, 2)]
			t.expect.equal(votes.winner(options, b, Random.new(seed + 3)), expected)
			t.expect.equal(votes.winner(options, {}, Random.new(seed + 3)), expected)
		end
	end)
	t.test("departed and dead voters removed, unanimity requires every survivor", function()
		local b = {}
		local living = { [2] = true, [4] = true }
		for i = 1, 3 do
			votes.cast(b, i, i % 2 + 2, i)
		end
		t.expect.truthy(votes.prune(b, living))
		t.expect.falsy(b[1])
		t.expect.falsy(b[3])
		t.expect.falsy(votes.unanimous(b, living))
		votes.cast(b, 4, 2, 8)
		t.expect.equal(votes.unanimous(b, living), 2)
		votes.cast(b, 4, 3, 9)
		t.expect.falsy(votes.unanimous(b, living))
		living[4] = nil
		votes.prune(b, living)
		t.expect.equal(votes.unanimous(b, living), 2)
	end)
end
