--!strict
-- Headless spec runner for the Luau modules under src/.
--
-- The specs in this folder are plain Roblox modules: they `require` through
-- `game:GetService(...)` and `script.Parent`, and they expect a tiny test object
-- with `t.test` and `t.expect`. Nothing in the repo ships a runner, so this file
-- builds just enough of the Roblox global surface on top of the Lune runtime to
-- load the real modules unmodified and run their specs outside Studio.
--
-- Usage (from the repo root):
--   lune run src/tests/run.luau            # every *.spec.luau in this folder
--   lune run src/tests/run.luau Combat     # only specs whose name matches
--
-- Only pure modules are loaded. Anything that needs a live DataModel (client
-- controllers, services that build Instances in init) is out of scope here.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local task = require("@lune/task")
local roblox = require("@lune/roblox")
local Vector3 = roblox.Vector3
local Color3 = roblox.Color3

local root = "src"
local suite: { string } = process.args or {}

--------------------------------------------------------------------------------
-- Minimal Roblox globals
--------------------------------------------------------------------------------

local function signal(): any
	local listeners: { (...any) -> () } = {}
	return {
		Connect = function(_self: any, callback: (...any) -> ())
			table.insert(listeners, callback)
			return { Disconnect = function() end }
		end,
		Once = function(_self: any, callback: (...any) -> ())
			table.insert(listeners, callback)
			return { Disconnect = function() end }
		end,
		Fire = function(_self: any, ...: any)
			for _, callback in listeners do
				callback(...)
			end
		end,
	}
end

-- Deterministic stand-in for Roblox's Random: a 32-bit LCG, so specs that pass a
-- seed see the same sequence on every run and on every machine.
local Random = {}
Random.__index = Random
function Random.new(seed: number?)
	local state = math.floor(math.abs(seed or 1)) % 2147483647
	if state == 0 then
		state = 1
	end
	return setmetatable({ state = state }, Random)
end
function Random:NextNumber(min: number?, max: number?): number
	self.state = (self.state * 1103515245 + 12345) % 2147483648
	local unit = self.state / 2147483648
	local low, high = min or 0, max or 1
	return low + unit * (high - low)
end
function Random:NextInteger(min: number, max: number): number
	return math.min(max, math.floor(self:NextNumber(min, max + 1)))
end

local Enum = setmetatable({}, {
	__index = function(_self: any, kind: string)
		return setmetatable({}, {
			__index = function(_inner: any, name: string)
				return { Name = name, Value = 0, EnumType = kind }
			end,
		})
	end,
})

-- RemoteEvents only need to accept calls; nothing asserts on the wire.
local function remote(): any
	return {
		OnServerEvent = signal(),
		OnClientEvent = signal(),
		FireClient = function() end,
		FireAllClients = function() end,
		FireServer = function() end,
		WaitForChild = function(_self: any, _name: string)
			return remote()
		end,
	}
end

local remotes: any = setmetatable({}, {
	__index = function(self: any, name: string)
		local made = remote()
		rawset(self, name, made)
		return made
	end,
})

--------------------------------------------------------------------------------
-- Module graph: `game`, `script` and `require` over the real files on disk
--------------------------------------------------------------------------------

local cache: { [string]: any } = {}
local loadModule: (string) -> any

-- Lune's filesystem calls yield, and a yield is illegal inside an `__index`
-- metamethod, so the whole tree is walked once up front. From then on member
-- lookups are plain table reads.
local dirs: { [string]: { [string]: string } } = {}

local function indexTree(path: string)
	local entries: { [string]: string } = {}
	dirs[path] = entries
	for _, name in fs.readDir(path) do
		local child = `{path}/{name}`
		if fs.isDir(child) then
			entries[name] = child
			indexTree(child)
		elseif name:match("%.luau$") then
			entries[name:gsub("%.luau$", "")] = child
		end
	end
end

local function parentOf(path: string): string?
	return path:match("^(.*)/[^/]+$")
end

local function moduleHandle(path: string): any
	return { __spec = "module", path = path, __label = "@" .. path }
end

local function folderHandle(path: string): any
	local handle: any = { __spec = "folder", path = path, __label = "@" .. path }
	return setmetatable(handle, {
		__index = function(_self: any, key: string): any
			if key == "Parent" then
				local parent = parentOf(path)
				return if parent then folderHandle(parent) else nil
			end
			local entries = dirs[path]
			local child = entries and entries[key]
			if not child then
				error(`{path} has no member "{key}"`, 2)
			end
			return if dirs[child] then folderHandle(child) else moduleHandle(child)
		end,
		__tostring = function(): string
			return "@" .. path
		end,
	})
end

local function makeFolder(path: string): any
	return folderHandle(path)
end

indexTree(root)

-- `game` is a single shared object so every module sees the same services.
local players = {
	GetPlayers = function(): { any }
		return {}
	end,
	PlayerRemoving = signal(),
	PlayerAdded = signal(),
}
local runService = { Heartbeat = signal(), PreRender = signal(), PostSimulation = signal() }
local workspaceStub = {
	GetServerTimeNow = function(): number
		return os.clock()
	end,
	FindFirstChild = function(): any
		return nil
	end,
	FindFirstChildOfClass = function(): any
		return nil
	end,
}
local services: any = {
	ReplicatedStorage = setmetatable({}, {
		__index = function(_self: any, key: string): any
			if key == "Shared" then
				return makeFolder(root .. "/shared")
			elseif key == "Remotes" then
				return remotes
			end
			local entries = dirs[root .. "/shared"]
			local child = entries and entries[key]
			return if child and not dirs[child] then moduleHandle(child) else nil
		end,
	}),
	ServerScriptService = setmetatable({}, {
		__index = function(_self: any, key: string): any
			if key == "Server" then
				return makeFolder(root .. "/server")
			end
			return nil
		end,
	}),
	Players = players,
	RunService = runService,
	Workspace = workspaceStub,
}
local game = {
	GetService = function(_self: any, name: string): any
		local service = services[name]
		if not service then
			service = {}
			services[name] = service
		end
		return service
	end,
	Players = players,
	Workspace = workspaceStub,
	FindFirstChild = function(): any
		return nil
	end,
}

-- The standard library a Roblox module expects to reach through its globals.
-- Listed explicitly rather than spread from `_G`, which is a proxy in Lune.
local base: any = {
	assert = assert,
	error = error,
	getmetatable = getmetatable,
	ipairs = ipairs,
	math = math,
	next = next,
	os = os,
	pairs = pairs,
	pcall = pcall,
	print = print,
	rawequal = rawequal,
	rawget = rawget,
	rawset = rawset,
	select = select,
	setmetatable = setmetatable,
	string = string,
	table = table,
	tostring = tostring,
	tonumber = tonumber,
	type = type,
	typeof = typeof,
	unpack = unpack,
	utf8 = utf8,
	coroutine = coroutine,
	debug = debug,
	xpcall = xpcall,
}

local function environment(path: string): any
	local env: any = setmetatable({}, { __index = base })
	env.game = game
	env.workspace = workspaceStub
	env.Vector3 = Vector3
	env.Color3 = Color3
	env.Random = Random
	env.Enum = Enum
	env.task = task
	env.script = {
		Name = path:match("([^/]+)%.%a+%.luau$") or path:match("([^/]+)%.luau$") or path,
		Parent = makeFolder(path:match("^(.*)/[^/]+$") or "."),
	}
	env.require = function(target: any): any
		if type(target) == "table" and target.__spec == "module" then
			return loadModule(target.path)
		end
		if type(target) == "table" and target.__spec == "folder" then
			error(`{tostring(target)} is a folder, not a module`, 2)
		end
		return require(target)
	end
	return env
end

loadModule = function(path: string): any
	local cached = cache[path]
	if cached ~= nil then
		return cached
	end
	local source = fs.readFile(path)
	local chunk = luau.load(source, { debugName = path, environment = environment(path) })
	cache[path] = true
	local result = chunk()
	cache[path] = result
	return result
end

--------------------------------------------------------------------------------
-- Test object handed to each spec
--------------------------------------------------------------------------------

type Case = { name: string, passed: boolean, detail: string? }
local cases: { Case } = {}

local function fail(message: string)
	error({ __spec = "assertion", message = message }, 2)
end

local function render(value: any): string
	if type(value) == "table" and getmetatable(value) ~= nil and value.X ~= nil then
		return tostring(value)
	end
	if type(value) == "table" then
		local parts: { string } = {}
		for key, inner in value do
			if type(key) == "number" then
				table.insert(parts, render(inner))
			else
				table.insert(parts, `{key}={render(inner)}`)
			end
		end
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return tostring(value)
end

local function deepEqual(a: any, b: any): boolean
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

local expect = {
	equal = function(actual: any, wanted: any, label: string?)
		if actual ~= wanted then
			fail(`{label or "expected"} {render(actual)} to equal {render(wanted)}`)
		end
	end,
	near = function(actual: number, wanted: number, epsilon: number?, label: string?)
		local slack = epsilon or 1e-6
		if math.abs(actual - wanted) > slack then
			fail(`{label or "expected"} {actual} to be within {slack} of {wanted}`)
		end
	end,
	truthy = function(value: any, label: string?)
		if not value then
			fail(`{label or "expected"} a truthy value, got {render(value)}`)
		end
	end,
	falsy = function(value: any, label: string?)
		if value then
			fail(`{label or "expected"} a falsy value, got {render(value)}`)
		end
	end,
	deepEqual = function(actual: any, wanted: any, label: string?)
		if not deepEqual(actual, wanted) then
			fail(`{label or "expected"} {render(actual)} to deep equal {render(wanted)}`)
		end
	end,
}

local function runner(name: string): any
	return function(label: string, body: () -> ())
		local ok, err = pcall(body)
		if ok then
			table.insert(cases, { name = `{name} :: {label}`, passed = true })
			return
		end
		local message = if type(err) == "table" and err.__spec == "assertion" then err.message else tostring(err)
		table.insert(cases, { name = `{name} :: {label}`, passed = false, detail = message })
	end
end

--------------------------------------------------------------------------------
-- Run
--------------------------------------------------------------------------------

local specs: { string } = {}
for _, entry in fs.readDir(root .. "/tests") do
	if entry:match("%.spec%.luau$") then
		table.insert(specs, entry)
	end
end
table.sort(specs)

local selected = 0
for _, entry in specs do
	if #suite > 0 then
		local wanted = false
		for _, filter in suite do
			if entry:find(filter, 1, true) then
				wanted = true
			end
		end
		if not wanted then
			continue
		end
	end
	selected += 1
	local name = entry:gsub("%.spec%.luau$", "")
	local path = `{root}/tests/{entry}`
	local ok, spec = xpcall(loadModule, debug.traceback, path)
	if not ok then
		table.insert(cases, { name = `{name} :: load`, passed = false, detail = tostring(spec) })
		continue
	end
	if type(spec) ~= "function" then
		table.insert(cases, { name = `{name} :: load`, passed = false, detail = "spec did not return a function" })
		continue
	end
	local ran, err = pcall(spec, { test = runner(name), expect = expect })
	if not ran then
		table.insert(cases, { name = `{name} :: run`, passed = false, detail = tostring(err) })
	end
end

local failed = 0
for _, case in cases do
	if case.passed then
		print(`  ok    {case.name}`)
	else
		failed += 1
		print(`  FAIL  {case.name}`)
		print(`        {case.detail}`)
	end
end

print("")
if selected == 0 then
	print("No specs matched.")
	process.exit(2)
end
print(`{#cases - failed} passed, {failed} failed, {selected} spec file(s)`)
if failed > 0 then
	process.exit(1)
end
