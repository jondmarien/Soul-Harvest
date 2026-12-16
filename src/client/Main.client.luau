--!strict
local ui = require(script.Parent.UIController)
local map = require(script.Parent.NodeMapUI)
local shop = require(script.Parent.ShopUI)
local results = require(script.Parent.ResultsUI)
require(script.Parent.HordeRenderer).init()
require(script.Parent.VFXController).init()
ui.init(map.init, shop.init, results.init)
