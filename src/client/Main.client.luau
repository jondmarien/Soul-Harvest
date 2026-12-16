--!strict
-- Client bootstrap: starts every client controller.

local HordeRenderer = require(script.Parent.HordeRenderer)
local VFXController = require(script.Parent.VFXController)
local UIController = require(script.Parent.UIController)

HordeRenderer.init()
VFXController.init()
UIController.init()

-- TODO: hook up input for PC, mobile and console.
print("[Client] RobloxVS bootstrap complete")
