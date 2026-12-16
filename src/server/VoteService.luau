--!strict
local storage = game:GetService("ReplicatedStorage")
local types = require(storage.Shared.Types)
local run = require(storage.Shared.Config.Run)
local tally = require(storage.Shared.VoteTally)
local route = require(script.Parent.NodeMapService)
local remote = storage.Remotes.VoteNode
local Vote = {}
local ballots: tally.Ballots = {}
local serial = 0
local state: types.VoteState? = nil
local agreed: number? = nil
local closeAt = 0

local function send(s: types.VoteState)
	-- Dense arrays preserve numeric node keys over Roblox remote serialization.
	local votes: { { number } } = {}
	for _, node in s.options do
		while #votes < node.id do
			table.insert(votes, {})
		end
	end
	for user, v in ballots do
		table.insert(votes[v.id], user)
	end
	s.votes = votes
	remote:FireAllClients(s)
end

function Vote.open(now: number): number
	serial += 1
	table.clear(ballots)
	agreed = nil
	local options = route.options()
	local duration = if #options == 1 then run.preview else run.voteTime
	local node = route.current()
	local s: types.VoteState = {
		voteId = serial,
		stage = node.stage,
		current = node.id,
		options = options,
		votes = {},
		endsAt = now + duration,
	}
	state = s
	send(s)
	return s.endsAt
end
function Vote.cancel()
	state = nil
	table.clear(ballots)
end

function Vote.sync(player: Player)
	if state then
		remote:FireClient(player, state)
	end
end
function Vote.cast(user: number, ticket: number, id: number, living: { [number]: boolean }, now: number): boolean
	local s = state
	if
		not s
		or ticket ~= s.voteId
		or not table.find(route.current().next, id)
		or s.result
		or #s.options == 1
		or now >= s.endsAt
		or not living[user]
	then
		return false
	end
	tally.cast(ballots, user, id, now)
	tally.prune(ballots, living)
	if tally.unanimous(ballots, living) ~= agreed then
		agreed = nil
	end
	send(s)
	return true
end

function Vote.step(now: number, living: { [number]: boolean }): number?
	local s = state
	if not s then
		return nil
	end
	if tally.prune(ballots, living) then
		send(s)
	end
	local consensus = tally.unanimous(ballots, living)
	if consensus and consensus ~= agreed then
		closeAt = now + run.unanimous
	end
	agreed = consensus
	local first = next(living)
	local solo = first ~= nil and next(living, first) == nil
	if now < s.endsAt and not (consensus and (solo or now >= closeAt)) then
		return nil
	end
	local winner = tally.winner(route.current().next, ballots, Random.new(route.seed() + s.stage))
	s.result = winner
	send(s)
	Vote.cancel()
	return winner
end
return Vote
