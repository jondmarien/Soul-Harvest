--!strict
-- Server bootstrap: starts every server service in dependency order.

local RunManager = require(script.Parent.RunManager)
local HordeService = require(script.Parent.HordeService)
local CombatService = require(script.Parent.CombatService)
local ProgressionService = require(script.Parent.ProgressionService)
local DataService = require(script.Parent.DataService)

DataService.init()
ProgressionService.init()
CombatService.init()
HordeService.init()
RunManager.init()

-- TODO: start the first run / hub flow once services are implemented.
print("[Server] RobloxVS bootstrap complete")
