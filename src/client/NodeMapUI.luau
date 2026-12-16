--!strict
local storage = game:GetService("ReplicatedStorage")
local players = game:GetService("Players")
local shared = storage.Shared
local nodes = require(shared.Config.Nodes)
local run = require(shared.Config.Run)
local map = require(shared.NodeMap)
local types = require(shared.Types)
local ui = require(script.Parent.UIController)
local remote = storage.Remotes.VoteNode
local scale = UDim2.fromScale
local rgb = Color3.fromRGB
local gold, mint, white = rgb(255, 198, 103), rgb(94, 239, 204), rgb(241, 246, 255)
local MapUI = {}

function MapUI.init(screen: ScreenGui)
	local root = ui.overlay(screen, "Route")
	local title = ui.label(root, "", scale(0.14, 0.035), scale(0.72, 0.1), white, 32)
	local timer = ui.label(root, "", scale(0.76, 0.035), scale(0.2, 0.1), gold, 27)
	local track = ui.panel(root, scale(0.04, 0.155), scale(0.92, 0.012), rgb(49, 60, 86))
	local bar = ui.panel(track, scale(0, 0), scale(1, 1), mint)
	local grid = ui.panel(root, scale(0.025, 0.21), scale(0.95, 0.60), white)
	grid.Name = "Columns"
	grid.BackgroundTransparency = 1
	local footer = ui.label(root, "", scale(0.205, 0.82), scale(0.59, 0.14), white, 19)
	local vote: types.VoteState? = nil
	local seed = 0
	local living = false
	local buttons: { [number]: TextButton } = {}
	local links: { { line: Frame, a: Vector2, b: Vector2 } } = {}
	local function layout()
		local size = grid.AbsoluteSize
		for _, edge in links do
			local delta = (edge.b - edge.a) * size
			edge.line.Rotation = math.deg(math.atan2(delta.Y, delta.X))
			edge.line.Size = UDim2.fromOffset(delta.Magnitude, 3)
		end
	end
	grid:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
	local function draw(s: types.VoteState)
		for _, item in grid:GetChildren() do
			item:Destroy()
		end
		table.clear(links)
		table.clear(buttons)
		local columns = map.generate(Random.new(seed))
		local points: { [number]: Vector2 } = {}
		for stage, column in columns do
			for i, node in column do
				points[node.id] = Vector2.new((stage - 0.5) / #columns, 0.5 + (i - (#column + 1) / 2) * 0.34)
			end
		end
		for _, column in columns do
			for _, node in column do
				for _, id in node.next do
					local a, b = points[node.id], points[id]
					local mid = (a + b) * 0.5
					local line = ui.panel(
						grid,
						scale(mid.X, mid.Y),
						scale(0, 0),
						if node.id == s.current then mint else rgb(59, 74, 105)
					)
					line.AnchorPoint = Vector2.new(0.5, 0.5)
					table.insert(links, { line = line, a = a, b = b })
				end
			end
		end
		layout()
		for _, column in columns do
			for _, node in column do
				local pt = points[node.id]
				local info = nodes[node.kind]
				local button =
					ui.button(grid, info.icon .. "  " .. info.label, scale(pt.X, pt.Y), scale(0.79 / #columns, 0.28))
				button.Name = "Node" .. node.id
				button.AnchorPoint = Vector2.new(0.5, 0.5)
				button.BackgroundColor3 = if node.id == s.current then gold else rgb(43, 54, 80)
				button.TextColor3 = if node.id == s.current then rgb(25, 25, 45) else rgb(190, 205, 226)
				button.Selectable = false
				button.Active = false
				button.AutoButtonColor = false
				buttons[node.id] = button
				button.Activated:Connect(function()
					if vote and vote.voteId == s.voteId and button.Active then
						remote:FireServer(s.voteId, node.id)
					end
				end)
			end
		end
	end
	local function render(s: types.VoteState)
		local preview = #s.options == 1
		local enabled = living and not preview and not s.result
		title.Text = if s.result
			then "Route chosen"
			elseif preview then "Next stage"
			else "Choose stage " .. (s.stage + 1)
		local names = {}
		for i, node in s.options do
			local button = buttons[node.id]
			if not button then
				continue
			end
			local ids = s.votes[node.id] or {}
			local info = nodes[node.kind]
			local chosen = table.find(ids, players.LocalPlayer.UserId) ~= nil or s.result == node.id
			button.Active = enabled
			button.Selectable = enabled
			button.AutoButtonColor = enabled
			button.BackgroundColor3 = if chosen then mint else rgb(24, 108, 108)
			button.TextColor3 = if chosen then rgb(14, 32, 40) else white
			button.Text = info.icon
				.. "  "
				.. info.label
				.. (if preview then "" else "\n" .. #ids .. (if #ids == 1 then " vote" else " votes"))
			local up = buttons[s.options[(i - 2) % #s.options + 1].id]
			local down = buttons[s.options[i % #s.options + 1].id]
			button.NextSelectionUp, button.NextSelectionLeft = up, up
			button.NextSelectionDown, button.NextSelectionRight = down, down
			for _, user in ids do
				local voter = players:GetPlayerByUserId(user)
				table.insert(
					names,
					(if voter then voter.DisplayName else tostring(user)) .. " → " .. info.label .. " " .. i
				)
			end
		end
		footer.Text = if #names > 0
			then table.concat(names, "     ")
			elseif preview then "One route ahead"
			else "Gold marks your position. Choose a teal node."
	end
	remote.OnClientEvent:Connect(function(s: types.VoteState)
		local fresh = not vote or vote.voteId ~= s.voteId
		vote = s
		if fresh then
			draw(s)
		end
		render(s)
	end)
	game:GetService("RunService").PreRender:Connect(function()
		local s = vote
		if not root.Visible or not s then
			return
		end
		local left = math.max(0, s.endsAt - workspace:GetServerTimeNow())
		timer.Text = math.ceil(left) .. "s"
		bar.Size = scale(math.clamp(left / (if #s.options == 1 then run.preview else run.voteTime), 0, 1), 1)
	end)
	return function(state: types.RunState)
		local s = vote
		if state.seed ~= seed then
			seed = state.seed
			if s and state.phase == "Vote" then
				draw(s)
			end
		end
		local show = state.phase == "Vote" and s ~= nil
		local changed = show ~= root.Visible or living ~= state.alive
		root.Visible = show
		living = state.alive
		if show and s and changed then
			render(s)
			if living and #s.options > 1 then
				ui.focus(buttons[s.options[1].id])
			end
		end
	end
end
return MapUI
