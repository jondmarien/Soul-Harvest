--!strict
local storage = game:GetService("ReplicatedStorage")
local guiService = game:GetService("GuiService")
local input = game:GetService("UserInputService")
local player = game:GetService("Players").LocalPlayer
local cards = require(storage.Shared.Config.SoulCards)
local pick = storage.Remotes.PickCard
local UI = {}
local scale = UDim2.fromScale
local rgb = Color3.fromRGB
local ink, white, mint = rgb(15, 21, 39), rgb(248, 246, 237), rgb(88, 239, 197)
local accents: { [string]: Color3 } = {
	Common = mint,
	Rare = rgb(116, 185, 255),
	Heroic = rgb(255, 161, 90),
	Evolution = rgb(221, 155, 255),
}
local glyphs: { [string]: string } = {
	Haste = "»",
	SoulMagnet = "◎",
	SharpenedEdge = "✦",
	Vitality = "+",
	BloodPact = "♦",
	Overdrive = "↑",
	Starfall = "★",
}

local function round(item: GuiObject, size: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, size)
	corner.Parent = item
end

local function panel(parent: Instance, pos: UDim2, size: UDim2, color: Color3): Frame
	local box = Instance.new("Frame")
	box.Position = pos
	box.Size = size
	box.BorderSizePixel = 0
	box.BackgroundColor3 = color
	box.Parent = parent
	return box
end

local function label(parent: Instance, value: string, pos: UDim2, size: UDim2, color: Color3, max: number): TextLabel
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.BuilderSansBold
	text.Text = value
	text.Size = size
	text.Position = pos
	text.TextScaled = true
	text.TextWrapped = true
	text.TextColor3 = color
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MaxTextSize = max
	constraint.Parent = text
	text.Parent = parent
	return text
end

local function bar(parent: Frame, y: number, color: Color3): (Frame, TextLabel)
	local track = panel(parent, scale(0.22, y), scale(0.54, 0.32), rgb(47, 58, 82))
	round(track, 5)
	local fill = panel(track, scale(0, 0), scale(1, 1), color)
	round(fill, 5)
	local text = label(track, "", scale(0, 0.05), scale(1, 0.9), white, 15)
	text.TextStrokeTransparency = 0.32
	return fill, text
end

local function choice(parent: Frame, index: number)
	local button = Instance.new("TextButton")
	button.Name = "Choice" .. index
	button.Text = ""
	button.AutoButtonColor = false
	button.Selectable = true
	button.BackgroundColor3 = ink
	button.Position = scale(0.011 + (index - 1) / 3, 0.22)
	button.Size = scale(0.311, 0.66)
	button.Parent = parent
	round(button, 13)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Thickness = 2
	stroke.Parent = button
	local function highlight(on: boolean)
		stroke.Thickness = if on then 4 else 2
		button.BackgroundColor3 = if on then rgb(43, 52, 81) else ink
	end
	button.MouseEnter:Connect(function()
		highlight(true)
	end)
	button.MouseLeave:Connect(function()
		highlight(false)
	end)
	button.SelectionGained:Connect(function()
		highlight(true)
	end)
	button.SelectionLost:Connect(function()
		highlight(false)
	end)
	local rarity = label(button, "", scale(0.05, 0.07), scale(0.9, 0.1), white, 15)
	local glyph = label(button, "", scale(0.05, 0.2), scale(0.9, 0.24), white, 55)
	local title = label(button, "", scale(0.04, 0.46), scale(0.92, 0.15), white, 26)
	local description = label(button, "", scale(0.05, 0.63), scale(0.9, 0.3), rgb(202, 216, 237), 18)
	return {
		button = button,
		show = function(id: string)
			local card = cards[id]
			local color = accents[card.rarity]
			stroke.Color = color
			glyph.TextColor3 = color
			glyph.Text = glyphs[id]
			rarity.TextColor3 = color
			rarity.Text = string.upper(card.rarity)
			title.Text = card.name
			description.Text = card.description
		end,
	}
end

local types = require(storage.Shared.Types)
local nodes = require(storage.Shared.Config.Nodes)
UI.panel = panel
UI.label = label
local focusTarget: TextButton? = nil
function UI.focus(button: TextButton?)
	focusTarget = button
	task.defer(function()
		if focusTarget ~= button then
			return
		end
		if
			button
			and button.Selectable
			and (input.GamepadEnabled or input.PreferredInput == Enum.PreferredInput.Gamepad)
		then
			local parent = button.Parent
			while parent and parent:IsA("GuiObject") do
				if not parent.Visible then
					return
				end
				parent = parent.Parent
			end
			if not parent or not parent:IsA("ScreenGui") then
				return
			end
			guiService.SelectedObject = button
		else
			guiService.SelectedObject = nil
		end
	end)
end
function UI.overlay(screen: ScreenGui, name: string): Frame
	local root = panel(screen, scale(0, 0), scale(1, 1), ink)
	root.Name = name
	root.BackgroundTransparency = 0.06
	root.Visible = false
	return root
end
function UI.button(parent: Instance, text: string, pos: UDim2, size: UDim2): TextButton
	local b = Instance.new("TextButton")
	b.Position = pos
	b.Size = size
	b.Font = Enum.Font.BuilderSansBold
	b.TextScaled = true
	b.TextWrapped = true
	b.Text = text
	b.TextColor3 = white
	b.BackgroundColor3 = rgb(23, 115, 112)
	b.Selectable = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 21
	cap.Parent = b
	local bounds = Instance.new("UISizeConstraint")
	bounds.MinSize = Vector2.new(0, 44)
	bounds.MaxSize = Vector2.new(2000, 110)
	bounds.Parent = b
	round(b, 10)
	b.Parent = parent
	return b
end

type Mount = (ScreenGui) -> (types.RunState) -> ()
function UI.init(mapInit: Mount, shopInit: (ScreenGui) -> (types.RunState, boolean) -> (), resultsInit: Mount)
	local screen = Instance.new("ScreenGui")
	screen.Name = "SoulHUD"
	screen.ResetOnSpawn = false
	screen.Parent = player:WaitForChild("PlayerGui")
	local hud = panel(screen, UDim2.new(0.5, 0, 0, 5), scale(0.85, 0.11), ink)
	hud.AnchorPoint = Vector2.new(0.5, 0)
	hud.BackgroundTransparency = 0.07
	round(hud, 12)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(545, 62)
	limit.MinSize = Vector2.new(0, 45)
	limit.Parent = hud
	local lv = label(hud, "", scale(0, 0.1), scale(0.22, 0.45), mint, 21)
	local weapon = label(hud, "", scale(0, 0.56), scale(0.22, 0.28), white, 13)
	local timer = label(hud, "00:00", scale(0.77, 0.13), scale(0.21, 0.7), white, 25)
	timer.Font = Enum.Font.RobotoMono
	local hp, hpText = bar(hud, 0.12, rgb(229, 69, 98))
	local xp, xpText = bar(hud, 0.56, rgb(32, 174, 157))

	local strip = panel(hud, UDim2.new(0.5, 0, 1, 5), UDim2.new(1, 0, 0, 28), ink)
	strip.AnchorPoint = Vector2.new(0.5, 0)
	local stripSize = Instance.new("UISizeConstraint")
	stripSize.MaxSize = Vector2.new(530, 32)
	stripSize.Parent = strip
	round(strip, 9)
	local status = label(strip, "", scale(0.015, 0.06), scale(0.97, 0.88), mint, 17)
	local updateMap = mapInit(screen)
	local updateShop = shopInit(screen)
	local updateResults = resultsInit(screen)
	local blocked = false
	local shade = panel(screen, scale(0, 0), scale(1, 1), rgb(6, 9, 22))
	shade.Visible = false
	shade.BackgroundTransparency = 0.34
	local modal = panel(shade, scale(0.5, 0.54), scale(0.94, 0.82), ink)
	modal.BackgroundTransparency = 1
	modal.AnchorPoint = Vector2.new(0.5, 0.5)
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(810, 410)
	cap.Parent = modal
	local heading = label(modal, "", scale(0, 0), scale(1, 0.16), white, 32)
	local shield = label(modal, "", scale(0, 0.92), scale(1, 0.08), mint, 17)
	local options = { choice(modal, 1), choice(modal, 2), choice(modal, 3) }
	local ticket = 0
	local current: { string } = {}
	local reroll = UI.button(modal, "Reroll", scale(0.54, 0.89), scale(0.38, 0.11))
	reroll.Visible = false
	reroll.NextSelectionUp = options[2].button
	reroll.Activated:Connect(function()
		pick:FireServer(ticket, "", "reroll")
	end)
	for i, option in options do
		option.button.NextSelectionDown = reroll
		option.button.NextSelectionLeft = options[(i + 1) % 3 + 1].button
		option.button.NextSelectionRight = options[i % 3 + 1].button
		option.button.Activated:Connect(function()
			if shade.Visible and current[i] then
				pick:FireServer(ticket, current[i])
			end
		end)
	end

	input:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		UI.focus(focusTarget)
	end)
	local function close()
		if shade.Visible then
			shade.Visible = false
			if focusTarget and focusTarget:IsDescendantOf(shade) then
				UI.focus(nil)
			end
		end
	end
	player.CharacterRemoving:Connect(close)
	storage.Remotes.RunState.OnClientEvent:Connect(function(state: types.RunState)
		local phase = state.phase
		blocked = not state.alive or phase == "Results" or phase == "Vote" or phase == "Interlude"
		if blocked then
			close()
		end
		reroll.Visible = state.canReroll
		shield.Size = scale(if state.canReroll then 0.53 else 1, 0.08)
		local caption = nodes[state.nodeKind].label
		if not state.alive then
			caption = "Spectating"
		elseif phase == "Interlude" then
			caption = "Stage cleared"
		elseif phase == "Event" then
			caption = state.event
		elseif phase == "Boss" then
			caption = string.format("Boss %d HP  /  Burst %ds", state.bossHP, math.ceil(state.burstIn))
		end
		status.Text = string.format(
			"%d/%d   •   %s   •   %ds   •   %d gold",
			state.stage,
			state.totalStages,
			caption,
			math.ceil(state.timeLeft),
			state.gold
		)
		updateMap(state)
		updateShop(state, shade.Visible)
		updateResults(state)
	end)
	local trackedBody: Humanoid? = nil
	pick.OnClientEvent:Connect(
		function(
			level: number,
			points: number,
			needed: number,
			rank: number,
			evolved: boolean,
			time: number,
			serial: number,
			offer: { string },
			remaining: number
		)
			local character = player.Character
			local body = character and character:FindFirstChildOfClass("Humanoid")
			if not body or body.Health <= 0 then
				close()
				return
			end
			if body ~= trackedBody then
				trackedBody = body
				body.Died:Connect(function()
					if trackedBody == body then
						close()
						hp.Size = scale(0, 1)
						hpText.Text = "Respawning"
					end
				end)
			end
			hp.Size = scale(math.clamp(body.Health / body.MaxHealth, 0, 1), 1)
			hpText.Text = string.format("%d / %d HP", math.ceil(body.Health), body.MaxHealth)
			xp.Size = scale(math.min(1, points / needed), 1)
			xpText.Text = string.format("%d / %d XP", points, needed)
			lv.Text = "LV " .. level
			weapon.Text = if evolved then "STARFALL" else "BOLT  " .. rank
			timer.Text = string.format("%02d:%02d", math.floor(time / 60), math.floor(time % 60))
			if blocked or #offer == 0 then
				close()
				return
			end
			shield.Text = if remaining > 0 then "Protected for " .. math.ceil(remaining) .. "s" else "Protection ended"
			if serial ~= ticket or not shade.Visible then
				ticket, current = serial, offer
				heading.Text = "LEVEL " .. level .. "    /    Choose a Soul Card"
				for i, option in options do
					option.show(offer[i])
				end
				shade.Visible = true
				UI.focus(options[1].button)
			end
		end
	)
end

return UI
