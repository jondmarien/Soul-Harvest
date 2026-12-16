--!strict
-- Renders enemies from server snapshots using pooled MeshParts (client-side only, no authority).

local HordeRenderer = {}

function HordeRenderer.init()
	-- TODO: listen to Remotes.SyncEnemies and interpolate pooled enemy parts.
end

return HordeRenderer
