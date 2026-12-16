--!strict
local shared = game:GetService("ReplicatedStorage").Shared
local map = require(shared.NodeMap)
local types = require(shared.Types)

local function check(columns: types.Map)
	assert(#columns == 6 and #columns[1] == 1 and #columns[6] == 1, "Invalid stage count or endpoints")
	local nodes: { [number]: types.NodeInfo } = {}
	local reached: { [number]: boolean } = {}
	for i, column in columns do
		if i > 1 and i < 6 then
			assert(#column >= 2 and #column <= 3, "Invalid branch width")
		end
		local combat = false
		for _, node in column do
			assert(node.stage == i and not nodes[node.id], "Duplicate or misplaced node")
			assert((node.kind == "Boss") == (i == 6), "Unexpected boss placement")
			assert(node.kind ~= "Elite" or i >= 3, "Elite too early")
			nodes[node.id] = node
			if node.kind == "Normal" or node.kind == "Elite" then
				combat = true
			end
		end
		if i == 5 then
			assert(combat, "No combat before boss")
		end
	end
	local function walk(node: types.NodeInfo, depth: number, shop: boolean, peace: boolean)
		assert(node and node.stage == depth, "Path skipped a stage")
		reached[node.id] = true
		local quiet = node.kind == "Shop" or node.kind == "Mystery"
		assert(not (shop and node.kind == "Shop") and not (peace and quiet), "Invalid shop or event sequence")
		if depth == 6 then
			assert(node.kind == "Boss" and #node.next == 0, "Invalid terminal node")
			return
		end
		assert(#node.next >= 1 and #node.next <= 2 and node.next[1] ~= node.next[2], "Invalid outgoing edges")
		for _, id in node.next do
			walk(nodes[id], depth + 1, shop or node.kind == "Shop", quiet)
		end
	end
	assert(columns[1][1].kind == "Normal", "Expected Normal start")
	walk(columns[1][1], 1, false, false)
	for id in nodes do
		assert(reached[id], "Unreachable node")
	end
	assert(map.validate(columns), "Map failed validation")
end

return function(t: any)
	t.test("10,000 seeds: topology, placement and deterministic replay", function()
		for seed = 1, 10000 do
			local a = map.generate(Random.new(seed))
			check(a)
			t.expect.deepEqual(a, map.generate(Random.new(seed)))
			if seed % 250 == 0 then
				task.wait()
			end
		end
	end)
	t.test("exhausted retries give all Normal until Boss", function()
		local columns = map.generate(Random.new(47), 0)
		check(columns)
		for i = 1, 5 do
			for _, node in columns[i] do
				t.expect.equal(node.kind, "Normal")
			end
		end
	end)
	t.test("reject disconnected map", function()
		local columns = map.generate(Random.new(4))
		table.clear(columns[1][1].next)
		t.expect.falsy(map.validate(columns))
	end)
end
