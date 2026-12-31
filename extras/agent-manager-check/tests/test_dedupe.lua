-- Run with: lua extras/agent-manager-check/tests/test_dedupe.lua
local here = debug.getinfo(1, "S").source:match("@(.*)/") or "."
local dedupe = dofile(here .. "/../dedupe.lua")

local function eq(name, got, want)
	if got ~= want then
		error(name .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2)
	end
end

eq("manager missing", dedupe.can_ask(nil), false)
eq("manager waiting", dedupe.can_ask({ state = "waiting_input" }), false)
eq("manager working", dedupe.can_ask({ state = "working" }), false)
eq("manager exited", dedupe.can_ask({ state = "exited" }), false)
eq("manager idle", dedupe.can_ask({ state = "idle" }), true)

local actionable = {
	{ condition_key = "wait-a", actionable = true },
	{ condition_key = "idle-a", actionable = true },
	{ condition_key = "healthy", actionable = false },
}
local current = dedupe.current_keys(actionable)
assert(current["wait-a"] and current["idle-a"] and not current["healthy"])

local seen = { ["wait-a"] = true, ["old"] = true }
local fresh = dedupe.new_actions(actionable, seen)
eq("fresh count", #fresh, 1)
eq("fresh key", fresh[1].condition_key, "idle-a")

local pruned = dedupe.prune(seen, actionable)
assert(pruned["wait-a"])
assert(not pruned["old"])

local marked = dedupe.mark(pruned, fresh)
assert(marked["wait-a"] and marked["idle-a"])

print("dedupe tests: ok")
