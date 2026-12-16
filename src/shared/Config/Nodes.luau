--!strict
local types = require(script.Parent.Parent.Types)
type Definition = { label: string, icon: string }
local nodes: { [types.Kind]: Definition } = {
	Normal = { label = "Horde", icon = "◆" },
	Elite = { label = "Elite", icon = "▲" },
	Shop = { label = "Shop", icon = "$" },
	Mystery = { label = "Mystery", icon = "?" },
	Boss = { label = "Boss", icon = "★" },
}
for _, node in nodes do
	table.freeze(node)
end
return table.freeze(nodes)
