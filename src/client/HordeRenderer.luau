--!strict
local players = game:GetService("Players")
local storage = game:GetService("ReplicatedStorage")
local runService = game:GetService("RunService")
local blades = require(storage.Shared.Config.Weapons).OrbitingBlades
local period = 1 / require(storage.Shared.Config.Enemies).snapshotHz
local HordeRenderer = {}
local rgb = Color3.fromRGB
local vec = Vector3.new
local cf = CFrame.new
local turn = CFrame.Angles
local world = Instance.new("Folder")
world.Name = "SoulVisuals"

type Piece = { part: Part, offset: CFrame }
type Sprite = { pieces: { Piece }, from: Vector3, goal: Vector3, seen: number }
type Pool = { active: { [number]: Sprite }, spare: { Sprite }, kind: string }

local function layer(kind: string): Pool
	return { active = {}, spare = {}, kind = kind }
end

local souls, gems, bolts, stars, knives = layer("Soul"), layer("Gem"), layer("Bolt"), layer("Star"), layer("Blade")
local elites, bosses, coins = layer("Elite"), layer("Boss"), layer("Gold")
local layers = { elites, bosses, coins, souls, gems, bolts, stars, knives }
local frame, age, clock = 0, 0, 0

local function create(kind: string): Sprite
	local pieces: { Piece } = {}
	local function piece(size: Vector3, color: Color3, offset: CFrame, glow: boolean?, round: boolean?)
		local p = Instance.new("Part")
		p.Name = kind
		p.Anchored = true
		p.CanCollide = false
		p.CanTouch = false
		p.CanQuery = false
		p.CastShadow = false
		p.Material = if glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		if round then
			p.Shape = Enum.PartType.Ball
		end
		p.Size = size
		p.Color = color
		table.insert(pieces, { part = p, offset = offset })
	end
	if kind == "Elite" or kind == "Boss" then
		local size = if kind == "Elite" then 5.28 else 8
		local color = if kind == "Elite" then rgb(248, 127, 29) else rgb(167, 65, 247)
		piece(vec(size, size, size), color, cf(0, size * 0.51, 0), false, true)
		piece(vec(0.82, 0.36, 0.66) * size, rgb(40, 19, 52), cf(0, 0.84, 0.15) + vec(0, 0.63, 0.18) * size, false, true)
		for _, sign in { -1, 1 } do
			piece(vec(0.15, 0.16, 0.28) * size, rgb(255, 198, 82), cf(vec(sign * 0.16, 0.93, 0.29) * size), true)
			piece(
				vec(0.18, 0.24, 0.56) * size,
				color,
				cf(vec(sign * 0.34, 0.78, -0.34) * size) * turn(0, -sign * 0.45, 0)
			)
		end
	elseif kind == "Gold" then
		piece(vec(1.6, 1.6, 1.6), rgb(255, 180, 24), cf(0, 1.2, 0), true, true)
	elseif kind == "Soul" then
		-- A hood, obsidian mask and two luminous slits, facing the camera.
		piece(vec(3.4, 3.4, 3.4), rgb(197, 44, 83), cf(0, 1.9, 0), false, true)
		piece(vec(2.7, 1.4, 2.5), rgb(42, 19, 50), cf(0, 2.8, 0.64), false, true)
		for _, sign in { -1, 1 } do
			piece(vec(0.42, 0.33, 0.85), rgb(255, 173, 94), cf(0.54 * sign, 3.38, 0.9) * turn(0, 0.27 * sign, 0), true)
			piece(vec(0.65, 0.86, 1.55), rgb(255, 85, 104), cf(1.05 * sign, 2.6, -1.05) * turn(0, -sign * 0.46, 0))
		end
	elseif kind == "Gem" then
		piece(vec(1.28, 0.9, 1.28), rgb(32, 247, 175), cf(0, 1.1, 0) * turn(0, math.pi / 4, 0), true)
		piece(vec(0.62, 0.24, 0.62), rgb(216, 255, 245), cf(0, 1.64, 0) * turn(0, math.pi / 4, 0), true)
	elseif kind == "Blade" then
		piece(vec(0.56, 0.45, 3.9), rgb(114, 234, 255), cf(0, 2.3, 0), true)
		piece(vec(1.42, 0.64, 0.38), rgb(255, 186, 66), cf(0, 2.3, -1.25))
		piece(vec(0.35, 0.35, 1.15), rgb(37, 27, 64), cf(0, 2.3, -1.9))
	else
		local tint = if kind == "Star" then rgb(255, 184, 59) else rgb(106, 216, 255)
		piece(vec(1.28, 1.28, 1.28), tint, cf(0, 2, 0), true, true)
		piece(vec(0.4, 0.4, 3), tint, cf(0, 2, 1.4), true)
	end
	return { pieces = pieces, from = Vector3.zero, goal = Vector3.zero, seen = 0 }
end

local function mark(pool: Pool, id: number, pos: Vector3)
	local sprite = pool.active[id]
	if not sprite then
		sprite = table.remove(pool.spare) or create(pool.kind)
		sprite.goal = pos
		pool.active[id] = sprite
		for _, item in sprite.pieces do
			item.part.Parent = world
		end
	end
	sprite.from = sprite.goal
	sprite.goal = pos
	sprite.seen = frame
end

local function snapshot(
	time: number,
	enemies: { Vector3 },
	drops: { Vector3 },
	shots: { Vector3 },
	centers: { Vector3 }
)
	frame += 1
	clock, age = time, 0
	for _, v in enemies do
		mark(if v.Y == 0 then bosses elseif v.Y < 0 then elites else souls, v.Y, vec(v.X, 0, v.Z))
	end
	for _, v in drops do
		mark(if v.Y < 0 then coins else gems, v.Y, vec(v.X, 0, v.Z))
	end
	for _, v in shots do
		mark(if v.Y < 0 then stars else bolts, v.Y, vec(v.X, 0, v.Z))
	end
	for index, pos in centers do
		for i = 1, blades.amount do
			mark(knives, (index - 1) * blades.amount + i, pos)
		end
	end
	for _, pool in layers do
		for id, sprite in pool.active do
			if sprite.seen ~= frame then
				pool.active[id] = nil
				for _, item in sprite.pieces do
					item.part.Parent = nil
				end
				table.insert(pool.spare, sprite)
			end
		end
	end
end

local function render(dt: number)
	age += dt
	local alpha = math.min(1, age / period)
	local time = clock - period + math.min(age, period)
	local camera = workspace.CurrentCamera
	local character = players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if camera and root and root:IsA("BasePart") then
		local p = root.Position
		local focus = vec(p.X, 0, p.Z)
		local distance = 78 * math.max(1, camera.ViewportSize.Y / math.max(camera.ViewportSize.X, 1) * 0.77)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 52
		camera.Focus = cf(focus)
		camera.CFrame = CFrame.lookAt(focus + vec(0, distance, distance * 0.4), focus)
	end
	for _, pool in layers do
		for id, sprite in pool.active do
			local p = sprite.from:Lerp(sprite.goal, alpha)
			local pose = cf(p)
			if pool == knives then
				local angle = time * blades.angularSpeed + id * math.pi * 2 / blades.amount
				pose *= turn(0, -angle, 0) * cf(blades.radius, 0, 0)
			elseif pool ~= bolts and pool ~= stars then
				pose *= cf(0, math.sin(time * 4 + id) * 0.24, 0)
			elseif sprite.goal ~= sprite.from then
				pose = CFrame.lookAt(p, p + (sprite.goal - sprite.from))
			end
			for _, item in sprite.pieces do
				item.part.CFrame = pose * item.offset
			end
		end
	end
end

function HordeRenderer.init()
	world.Parent = workspace
	storage.Remotes.SyncEnemies.OnClientEvent:Connect(snapshot)
	runService.PreRender:Connect(render)
end

return HordeRenderer
