--!strict
local storage = game:GetService("ReplicatedStorage")
local types = require(storage.Shared.Types)
local ui = require(script.Parent.UIController)
local scale = UDim2.fromScale
local Results = {}
function Results.init(screen: ScreenGui)
	local root = ui.overlay(screen, "Results")
	local title = ui.label(root, "", scale(0.08, 0.11), scale(0.84, 0.17), Color3.fromRGB(255, 204, 121), 44)
	local details = ui.label(root, "", scale(0.07, 0.33), scale(0.86, 0.31), Color3.fromRGB(245, 248, 255), 24)
	local button = ui.button(root, "Return", scale(0.25, 0.73), scale(0.5, 0.14))
	-- Spectators who joined after the run began have no fighter record, so the
	-- server's ResultsReturn handler will always reject them. The result payload
	-- carries canReturn so the button can be withheld instead of offered.
	local canReturn = false
	button.Activated:Connect(function()
		if canReturn then
			storage.Remotes.ResultsReturn:FireServer()
		end
	end)
	storage.Remotes.RunResults.OnClientEvent:Connect(function(r: types.Results)
		title.Text = if r.victory then "Victory" else "Defeat"
		canReturn = r.canReturn
		details.Text = string.format(
			"%d stages cleared    /    %02d:%02d\nLevel %d    /    %d gold\nSeed %d%s",
			r.stagesCleared,
			math.floor(r.time / 60),
			math.floor(r.time % 60),
			r.level,
			r.gold,
			r.seed,
			if canReturn then "" else "\nWatching this run"
		)
		button.Visible = canReturn
		button.Active = canReturn
		root.Visible = true
		ui.focus(if canReturn then button else nil)
	end)
	return function(state: types.RunState)
		if state.phase ~= "Results" then
			root.Visible = false
		end
		button.Text = "Return  •  " .. math.ceil(state.timeLeft) .. "s"
	end
end
return Results
