--!strict
local storage = game:GetService("ReplicatedStorage")
local types = require(storage.Shared.Types)
local catalog = require(storage.Shared.Config.Run).shop
local ui = require(script.Parent.UIController)
local scale = UDim2.fromScale
local Shop = {}
function Shop.init(screen: ScreenGui)
	local root = ui.overlay(screen, "Shop")
	local heading = ui.label(root, "", scale(0.04, 0.04), scale(0.92, 0.11), Color3.fromRGB(255, 201, 110), 30)
	local ready = ui.button(root, "Ready", scale(0.3, 0.79), scale(0.4, 0.14))
	local buttons: { TextButton } = {}
	local state: types.ShopState? = nil
	local done = false
	for i, item in catalog do
		local button = ui.button(
			root,
			item.label,
			scale(0.07 + ((i - 1) % 2) * 0.44, 0.2 + math.floor((i - 1) / 2) * 0.27),
			scale(0.42, 0.24)
		)
		button.Activated:Connect(function()
			local s = state
			if s and not done and s.offers[i].remaining > 0 then
				storage.Remotes.ShopBuy:FireServer(s.visitId, item.itemId)
			end
		end)
		table.insert(buttons, button)
	end
	for i, button in buttons do
		local other = buttons[if i % 2 == 0 then i - 1 else i + 1]
		button.NextSelectionLeft, button.NextSelectionRight = other, other
		button.NextSelectionDown = buttons[i + 2] or ready
		button.NextSelectionUp = buttons[i - 2] or ready
	end
	ready.NextSelectionUp = buttons[3]
	ready.NextSelectionDown = buttons[1]
	ready.Activated:Connect(function()
		local s = state
		if s and not done then
			storage.Remotes.ShopReady:FireServer(s.visitId)
		end
	end)
	storage.Remotes.ShopState.OnClientEvent:Connect(function(s: types.ShopState)
		state = s
		done = table.find(s.ready, game:GetService("Players").LocalPlayer.UserId) ~= nil
		ready.Text = if done then "Waiting for squad" else "Ready  •  " .. #s.ready
	end)
	return function(run: types.RunState, modal: boolean)
		local s = state
		local show = run.phase == "Shop" and s ~= nil and run.alive and not modal
		local fresh = not root.Visible
		root.Visible = show
		if show and s then
			heading.Text = string.format("Shop    /    %d gold    /    %ds", run.gold, math.ceil(run.timeLeft))
			for i, offer in s.offers do
				local btn = buttons[i]
				-- Heal restores health immediately, so at full health it would only
				-- cost gold and use up one of the visit's purchases. The server
				-- rejects it there; the button is disabled to match.
				local wounded = run.health < run.maxHealth
				local healing = offer.itemId == "Heal"
				local can = not done and offer.remaining > 0 and run.gold >= offer.price and (not healing or wounded)
				btn.Text = string.format(
					"%s\n%d gold  •  %s",
					catalog[i].label,
					offer.price,
					if healing and not wounded then "full health" else `{offer.remaining} left`
				)
				btn.Active = can
				btn.BackgroundColor3 = if can then Color3.fromRGB(22, 116, 107) else Color3.fromRGB(61, 70, 94)
			end
			if fresh then
				-- Focus the first offer the squad can actually buy, so gamepad focus
				-- does not land on a disabled Heal button at full health.
				local first: TextButton = ready
				for _, btn in buttons do
					if btn.Active then
						first = btn
						break
					end
				end
				ui.focus(first)
			end
		end
	end
end
return Shop
