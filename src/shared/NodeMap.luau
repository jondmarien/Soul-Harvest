--!strict
local types = require(script.Parent.Types)
local run = require(script.Parent.Config.Run)
type Node = types.NodeInfo
local Map = {}

local function draw(rng: Random, stage: number): types.Kind
	local w = run.weights
	local roll = rng:NextInteger(1, w.Normal + w.Shop + w.Mystery + (if stage >= 3 then w.Elite else 0))
	if roll <= w.Normal then
		return "Normal"
	end
	if roll <= w.Normal + w.Shop then
		return "Shop"
	end
	if roll <= w.Normal + w.Shop + w.Mystery then
		return "Mystery"
	end
	return "Elite"
end

local function peaceful(node: Node): boolean
	return node.kind == "Shop" or node.kind == "Mystery"
end

-- A shop is forbidden if ANY incoming path has already visited one.
local function validColumn(column: { Node }, previous: { Node }, visited: { [number]: boolean }): boolean
	local combat = false
	for _, node in column do
		local priorShop = false
		for _, parent in previous do
			if table.find(parent.next, node.id) then
				if peaceful(node) and peaceful(parent) then
					return false
				end
				priorShop = priorShop or visited[parent.id] == true
			end
		end
		if priorShop and node.kind == "Shop" then
			return false
		end
		visited[node.id] = priorShop or node.kind == "Shop"
		combat = combat or not peaceful(node)
	end
	return column[1].stage ~= run.stages - 1 or combat
end

function Map.generate(rng: Random, retries: number?): types.Map
	local columns: types.Map = {}
	local visited: { [number]: boolean } = {}
	local id = 0
	for stage = 1, run.stages do
		local prev = columns[stage - 1] or {}
		local last = stage == run.stages
		local n = if stage == 1 or last then 1 else rng:NextInteger(run.minNodes, math.min(run.maxNodes, 2 * #prev))
		local column: { Node } = {}
		columns[stage] = column
		for _ = 1, n do
			id += 1
			table.insert(column, { id = id, stage = stage, kind = if last then "Boss" else "Normal", next = {} })
		end
		-- Overlapping lane intervals cover every destination, including a 2-to-3 split.
		for i, parent in prev do
			local first = math.floor((i - 1) * n / #prev) + 1
			local final = math.ceil(i * n / #prev)
			if first == final and n > 1 and rng:NextNumber() < 0.75 then
				if first == n then
					first -= 1
				else
					final += 1
				end
			end
			for j = first, final do
				table.insert(parent.next, column[j].id)
			end
		end
		if stage > 1 and not last then
			local accepted = false
			for _ = 1, retries or run.retries do
				for _, node in column do
					node.kind = draw(rng, stage)
				end
				if validColumn(column, prev, visited) then
					accepted = true
					break
				end
			end
			if not accepted then
				for _, node in column do
					node.kind = "Normal"
				end
				assert(validColumn(column, prev, visited))
			end
		end
	end
	return columns
end

function Map.validate(columns: types.Map): boolean
	if #columns ~= run.stages or #columns[1] ~= 1 or #columns[run.stages] ~= 1 then
		return false
	end
	local visited: { [number]: boolean } = {}
	local ids: { [number]: boolean } = {}
	for stage, column in columns do
		local last = stage == run.stages
		if stage > 1 and not last and (#column < run.minNodes or #column > run.maxNodes) then
			return false
		end
		local dest: { [number]: boolean } = {}
		for _, node in columns[stage + 1] or {} do
			dest[node.id] = false
		end
		for _, node in column do
			if
				ids[node.id]
				or stage ~= node.stage
				or (stage == 1 and node.kind ~= "Normal")
				or (node.kind == "Boss") ~= last
				or (node.kind == "Elite" and stage < 3)
			then
				return false
			end
			ids[node.id] = true
			if
				(last and #node.next ~= 0)
				or (not last and (#node.next < 1 or #node.next > 2 or node.next[1] == node.next[2]))
			then
				return false
			end
			for _, child in node.next do
				if dest[child] == nil then
					return false
				end
				dest[child] = true
			end
		end
		for _, reached in dest do
			if not reached then
				return false
			end
		end
		if not validColumn(column, columns[stage - 1] or {}, visited) then
			return false
		end
	end
	return true
end
return Map
