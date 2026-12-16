--!strict
export type Ballots = { [number]: { id: number, at: number } }
local Tally = {}
function Tally.cast(ballots: Ballots, user: number, id: number, time: number)
	if not ballots[user] or ballots[user].id ~= id then
		ballots[user] = { id = id, at = time }
	end
end
function Tally.prune(ballots: Ballots, living: { [number]: boolean }): boolean
	local changed = false
	for user in ballots do
		if not living[user] then
			ballots[user] = nil
			changed = true
		end
	end
	return changed
end
function Tally.unanimous(ballots: Ballots, living: { [number]: boolean }): number?
	local id: number? = nil
	for user in living do
		local vote = ballots[user]
		if not vote or (id and id ~= vote.id) then
			return nil
		end
		id = vote.id
	end
	return id
end
function Tally.winner(options: { number }, ballots: Ballots, rng: Random): number
	local best, first = -1, math.huge
	local tied: { number } = {}
	for _, id in options do
		local count, earliest = 0, math.huge
		for _, v in ballots do
			if v.id == id then
				count += 1
				earliest = math.min(earliest, v.at)
			end
		end
		if count > best or (count == best and earliest < first) then
			table.clear(tied)
			best, first = count, earliest
		end
		if count == best and first == earliest then
			table.insert(tied, id)
		end
	end
	return tied[rng:NextInteger(1, #tied)]
end
return Tally
