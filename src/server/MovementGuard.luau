--!strict
-- Server-side position gate for client-owned characters.
--
-- A player's character parts are unanchored, so the engine assigns network
-- ownership of the character assembly to the owning client, and that client is
-- then the one simulating and reporting its position. Roblox cannot verify those
-- physics results, and the documentation is explicit that a client with ownership
-- can "send bad data to the server, such as teleporting the BasePart, making it go
-- through walls or fly around" (create.roblox.com/docs/physics/network-ownership,
-- "Security concerns"). The security guidance draws the same conclusion: every
-- value that arrives from a client is a claim, not a fact, so gameplay decisions
-- have to be made from server-held state
-- (create.roblox.com/docs/scripting/security/security-tactics).
--
-- So this module keeps its own last accepted position per player and never lets
-- it move further than the character could legally walk. Two limits apply at
-- once, which is the pair the movement-validation guidance recommends:
--
--   * a per-step cap of WalkSpeed * dt + tolerance, which stops a teleport from
--     being accepted in a single step;
--   * a bank of surplus allowance that refills at exactly WalkSpeed * dt and
--     caps at a couple of studs, which stops a run of accepted steps from adding
--     up to more than a real walk. This is the load-bearing limit: the tolerance
--     above is only spendable out of the bank, so it absorbs a laggy client's
--     jitter once but can never compound into sustained extra speed.
--
-- A refused claim is not punished. The server keeps its last accepted position
-- and moves it by whatever allowance remains, so nothing downstream (gem pickups,
-- enemy contact, HUD) ever reads a position the server does not believe, and an
-- honest player with a stalled connection simply resyncs on the next step. The
-- docs prefer quietly neutralising a suspect position over rubber-banding players
-- who might only be lagging.
local Players = game:GetService("Players")

export type Track = { pos: Vector3, bank: number, body: Humanoid? }

local Movement = {}

-- Per-step jitter absorber, in studs. Roughly half of one legal step at the
-- hero's 16 stud/s walk, which covers the difference between the client's physics
-- step and this server's fixed step. It may only be spent from the bank below.
Movement.tolerance = 0.25
-- Cap on the banked surplus, in studs. This bounds the total distance a client can
-- ever be credited above WalkSpeed * time, so a run of "rejected" claims cannot
-- compound: 2 studs is about an eighth of a second of walking.
Movement.burst = 2
-- Arena bounds, kept in step with Arena.halfSize. A claim outside these is
-- clamped, never accepted as-is. Duplicated rather than imported so this module
-- has no dependency on the arena and can be reused for enemy attacks.
Movement.halfSize = 100

local tracks: { [Player]: Track } = {}

local function bounded(pos: Vector3): Vector3
	local limit = Movement.halfSize
	return Vector3.new(math.clamp(pos.X, -limit, limit), 0, math.clamp(pos.Z, -limit, limit))
end

-- Advances one track by a single claim and returns the position the server now
-- accepts, which also becomes the new last accepted position. `speed` is the
-- character's WalkSpeed in studs per second and `dt` the fixed simulation step the
-- caller is running, so budgets stay in lockstep with the simulation instead of
-- with wall-clock jitter. Pure: only the tuning table is read, so tests drive it
-- directly.
function Movement.advance(track: Track, claim: Vector3, dt: number, speed: number): Vector3
	local step = math.max(0, dt)
	local stride = math.max(0, speed) * step
	track.bank = math.min(Movement.burst, track.bank + stride)
	local offset = bounded(claim) - track.pos
	local distance = offset.Magnitude
	if distance <= 0 then
		return track.pos
	end
	-- The tolerance is deliberately inside the min against the bank: it can cover
	-- one surprising step, but only as far as the bank has actually accrued.
	local allowed = math.min(distance, stride + Movement.tolerance, track.bank)
	track.pos += offset.Unit * allowed
	track.bank -= allowed
	return track.pos
end

-- Returns the accepted position for a player, creating the track on first use. A
-- new track is seeded from the claim, which on the first frame is where the engine
-- spawned the character. A fresh Humanoid (respawn, or a character swap) reseeds
-- too, because the old body's position says nothing about the new one and
-- respawning legitimately moves the character.
function Movement.accept(player: Player, body: Humanoid?, claim: Vector3, dt: number, speed: number): Vector3
	local track = tracks[player]
	if not track or track.body ~= body then
		track = { pos = bounded(claim), bank = Movement.burst, body = body }
		tracks[player] = track
		return track.pos
	end
	return Movement.advance(track, claim, dt, speed)
end

function Movement.track(player: Player): Track?
	return tracks[player]
end

function Movement.forget(player: Player)
	tracks[player] = nil
end

function Movement.reset()
	table.clear(tracks)
end

Players.PlayerRemoving:Connect(Movement.forget)

return Movement
