--!strict
local Arena = { halfSize = 100 }
local rgb = Color3.fromRGB
local stone = rgb(43, 51, 73)
local brass = rgb(180, 139, 79)
local light = rgb(80, 232, 218)

local function block(parent: Instance, cf: CFrame, size: Vector3, color: Color3, solid: boolean?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = solid == true
	part.CanTouch = false
	part.CastShadow = solid == true
	part.Material = if color == light then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = color
	part.Size = size
	part.CFrame = cf
	part.Parent = parent
	return part
end

local function clearDecals(part: BasePart)
	for _, child in part:GetChildren() do
		if child:IsA("Decal") then
			child:Destroy()
		end
	end
end

function Arena.build()
	local floor = workspace:FindFirstChild("Baseplate")
	assert(floor and floor:IsA("Part"), "Rojo Baseplate missing")
	clearDecals(floor)
	floor.Size = Vector3.new(200, 4, 200)
	floor.Position = Vector3.new(0, -2, 0)
	floor.Material = Enum.Material.Slate
	floor.Color = stone

	local pad = workspace:FindFirstChildOfClass("SpawnLocation") or Instance.new("SpawnLocation")
	clearDecals(pad)
	pad.Anchored = true
	pad.Neutral = true
	pad.Duration = 0
	pad.Transparency = 1
	pad.CanCollide = false
	pad.Size = Vector3.new(6, 0.2, 6)
	pad.Position = Vector3.new(0, 0.1, 0)
	pad.Parent = workspace

	local trim = Instance.new("Folder")
	trim.Name = "Sanctum"
	trim.Parent = workspace
	for side = 0, 3 do
		local axis = CFrame.Angles(0, side * math.pi / 2, 0)
		block(trim, axis * CFrame.new(0, 1, 101), Vector3.new(202, 2, 2), stone, true)
		block(trim, axis * CFrame.new(0, 2, 100.3), Vector3.new(200, 0.14, 0.22), light)
		local wall = block(trim, axis * CFrame.new(0, 8, 101), Vector3.new(202, 16, 1), stone, true)
		wall.Transparency = 1
		for x = -100, 99, 20 do
			local post = axis * CFrame.new(x, 0, 101)
			block(trim, post * CFrame.new(0, 3, 0), Vector3.new(3, 6, 3), stone, true)
			block(trim, post * CFrame.new(0, 6, 0), Vector3.new(3.2, 0.5, 3.2), brass)
			block(
				trim,
				post * CFrame.new(0, 7.6, 0) * CFrame.Angles(0, 0, math.pi / 4),
				Vector3.new(1.3, 1.3, 1.3),
				light
			)
		end
		if side < 2 then
			for x = -90, 90, 10 do
				block(trim, axis * CFrame.new(x, 0, 0), Vector3.new(0.08, 0.04, 200), rgb(68, 81, 101))
			end
		end
	end

	-- Inlaid compass rose and concentric ward lines.
	for _, radius in { 10, 11, 38, 72 } do
		for i = 1, 64 do
			local angle = CFrame.Angles(0, i * math.pi / 32, 0)
			local mark = angle * CFrame.new(0, 0.03, radius)
			block(trim, mark, Vector3.new(radius * 0.0984, 0.04, 0.14), brass)
			if i % 8 == 0 then
				block(trim, mark * CFrame.Angles(0, math.pi / 4, 0), Vector3.new(1, 0.08, 1), brass)
			end
		end
	end
end

return Arena
