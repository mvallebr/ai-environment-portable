-- Pure dedupe and manager-admission rules for agent-manager-check.
-- Plain Lua (also loaded by Luau) so the rules can be tested without Tern.
local M = {}

function M.can_ask(manager)
	if type(manager) ~= "table" then
		return false
	end
	local state = tostring(manager.state or "")
	-- Only idle is safe: working/starting managers must finish their turn.
	-- An open owner form (waiting_input) must not be disturbed either.
	return state == "idle"
end

function M.current_keys(actionable)
	local keys = {}
	for _, row in ipairs(actionable or {}) do
		local key = row and (row.condition_key or row.key)
		if type(key) == "string" and key ~= "" and row.actionable ~= false then
			keys[key] = true
		end
	end
	return keys
end

function M.new_actions(actionable, seen)
	local result = {}
	seen = type(seen) == "table" and seen or {}
	for _, row in ipairs(actionable or {}) do
		if type(row) == "table" and row.actionable ~= false then
			local key = row.condition_key or row.key
			if type(key) == "string" and key ~= "" and not seen[key] then
				table.insert(result, row)
			end
		end
	end
	return result
end

-- Drop records for conditions no longer active; returns the pruned map.
function M.prune(seen, actionable)
	local current = M.current_keys(actionable)
	local kept = {}
	for key, value in pairs(type(seen) == "table" and seen or {}) do
		if current[key] then
			kept[key] = value
		end
	end
	return kept
end

function M.mark(seen, actions)
	seen = type(seen) == "table" and seen or {}
	for _, row in ipairs(actions or {}) do
		local key = row and (row.condition_key or row.key)
		if type(key) == "string" and key ~= "" then
			seen[key] = true
		end
	end
	return seen
end

return M
