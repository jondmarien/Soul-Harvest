--!strict
local shared = game:GetService("ReplicatedStorage").Shared
local map = require(shared.NodeMap)
local types = require(shared.Types)
local rng = Random.new()

local function create(seed: number)
	local columns = map.generate(Random.new(seed))
	assert(map.validate(columns))
	return { seed = seed, columns = columns, current = columns[1][1] }
end
local route = create(rng:NextInteger(1, 2147483640))
local Service = {}
function Service.reset()
	route = create(rng:NextInteger(1, 2147483640))
end
function Service.current(): types.NodeInfo
	return route.current
end
function Service.seed(): number
	return route.seed
end
function Service.options(): { types.NodeInfo }
	local options = {}
	for _, node in route.columns[route.current.stage + 1] do
		if table.find(route.current.next, node.id) then
			table.insert(options, node)
		end
	end
	return options
end
function Service.advance(id: number)
	for _, node in Service.options() do
		if node.id == id then
			route.current = node
			return
		end
	end
	error("Unreachable node")
end
return Service
