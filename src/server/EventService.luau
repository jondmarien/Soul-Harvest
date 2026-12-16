--!strict
local progression = require(script.Parent.ProgressionService)
local Event = {}
function Event.resolve(seed: number, active: { progression.Fighter }): string
	local roll = Random.new(seed):NextInteger(1, 3)
	for _, f in active do
		if roll == 1 then
			if #f.offer > 0 then
				f.pending += 1
			else
				progression.offer(f, false)
			end
		elseif roll == 2 then
			f.damage *= 1.3
			f.body.MaxHealth *= 0.9
			f.body.Health = math.min(f.body.Health, f.body.MaxHealth)
		else
			f.body.Health = math.min(f.body.MaxHealth, f.body.Health + f.body.MaxHealth * 0.25)
		end
	end
	return ({
		"Shrine  •  Free Soul Card",
		"Cursed Chest  •  +30% damage / -10% max HP",
		"Rest  •  Heal 25% of max HP",
	})[roll]
end
return Event
