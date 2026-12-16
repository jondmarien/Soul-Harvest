--!strict
local storage = game:GetService("ReplicatedStorage")
local runService = game:GetService("RunService")
local VFX = {}

type Popup = { anchor: Part, label: TextLabel, age: number }
local free: { Popup } = {}
local live: { Popup } = {}

local function create(): Popup
	local anchor = Instance.new("Part")
	anchor.Name = "Hit"
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(90, 32)
	gui.AlwaysOnTop = true
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.BuilderSansExtraBold
	label.TextColor3 = Color3.fromRGB(255, 224, 133)
	label.TextSize = 20
	label.Parent = gui
	return { anchor = anchor, label = label, age = 0 }
end

function VFX.init()
	storage.Remotes.DamageNumbers.OnClientEvent:Connect(function(hits: { Vector3 })
		for _, hit in hits do
			if #live >= 60 then
				break
			end
			local popup = table.remove(free) or create()
			popup.age = 0
			popup.label.Text = tostring(hit.Y)
			popup.anchor.Position = Vector3.new(hit.X, 4, hit.Z - 1)
			popup.anchor.Parent = workspace
			table.insert(live, popup)
		end
	end)
	runService.PreRender:Connect(function(dt)
		for i = #live, 1, -1 do
			local popup = live[i]
			popup.age += dt
			if popup.age >= 0.65 then
				popup.anchor.Parent = nil
				table.remove(live, i)
				table.insert(free, popup)
			else
				popup.anchor.Position += Vector3.new(0, 4, -4) * dt
				local fade = math.clamp(popup.age * 3 - 0.95, 0, 1)
				popup.label.TextTransparency = fade
				popup.label.TextStrokeTransparency = 0.2 + 0.8 * fade
			end
		end
	end)
end

return VFX
