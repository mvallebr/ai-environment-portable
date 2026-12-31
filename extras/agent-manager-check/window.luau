-- Window half for Agent Manager Check.
-- A real Tern timer asks the manager to reconcile open workers, but only when
-- the read-only helper finds new actionable state. It never sends to, answers,
-- focuses or mutates a worker; its only command is a manager reminder.
local dedupe = require("./dedupe")

local DEFAULT_INTERVAL_MS = 30 * 60 * 1000
local INITIAL_DELAY_MS = 1500
local HINT_DELAY_MS = 1200
local PROCESS_TIMEOUT_MS = 20000

local main_timer = nil
local hint_timer = nil
local checking = false

local function log(level, message)
	pcall(function()
		tern.log[level]("agent-manager-check: " .. tostring(message))
	end)
end

local function expand_home(path)
	path = tostring(path or "")
	local home = tern.getenv("HOME") or ""
	if path == "~" then
		return home
	end
	if path:sub(1, 2) == "~/" then
		return home .. path:sub(2)
	end
	return path
end

local function normalize_path(path)
	path = expand_home(path):gsub("\\", "/"):gsub("/+", "/")
	if #path > 1 and path:sub(-1) == "/" then
		path = path:sub(1, -2)
	end
	return path
end

local function manager_cwd()
	return normalize_path(tern.getenv("AGENT_MANAGER_CWD") or ((tern.getenv("HOME") or "") .. "/git/gestor"))
end

local function interval_ms()
	local raw = tern.getenv("AGENT_MANAGER_CHECK_INTERVAL_MS")
	local n = tonumber(raw)
	if not n or n < 5000 then
		n = DEFAULT_INTERVAL_MS
	end
	return n
end

local function manager_pane_hint()
	local raw = tern.getenv("AGENT_MANAGER_PANE")
	local pane = tonumber(raw)
	if pane and pane > 0 then
		return pane
	end
	return nil
end

local function find_manager(cx)
	local rows = cx.agents:list()
	local explicit = manager_pane_hint()
	if explicit then
		for _, row in ipairs(rows) do
			if tonumber(row.pane) == explicit then
				return row
			end
		end
		log("warn", "AGENT_MANAGER_PANE does not name an open agent")
		return nil
	end
	local wanted = manager_cwd()
	local candidates = {}
	for _, row in ipairs(rows) do
		if row.pane and normalize_path(row.cwd) == wanted and tostring(row.state or "") ~= "exited" then
			table.insert(candidates, row)
		end
	end
	if #candidates == 1 then
		return candidates[1]
	end
	if #candidates > 1 then
		log("warn", "multiple agents match AGENT_MANAGER_CWD; using the lowest pane (set AGENT_MANAGER_PANE to choose)")
		table.sort(candidates, function(a, b)
			return (tonumber(a.pane) or 0) < (tonumber(b.pane) or 0)
		end)
		return candidates[1]
	end
	return nil
end

local function helper_path()
	return tostring(tern.plugin.dir or "") .. "/check.py"
end

local function summary_text(report)
	local summary = report.summary or {}
	return string.format(
		"Worker check: %d actionable / %d workers (%d waiting, %d idle, %d working, %d fault)",
		tonumber(summary.actionable) or 0,
		tonumber(summary.workers) or 0,
		tonumber(summary.waiting_input) or 0,
		tonumber(summary.idle) or 0,
		tonumber(summary.working) or 0,
		tonumber(summary.fault) or 0
	)
end

local function remember(report, source, admitted)
	local summary = report.summary or {}
	local manager = report.manager or {}
	tern.kv.set("last_check", {
		at = tern.now(),
		source = source,
		manager_pane = manager.pane,
		manager_state = manager.state,
		workers = summary.workers,
		actionable = summary.actionable,
		waiting_input = summary.waiting_input,
		idle = summary.idle,
		working = summary.working,
		fault = summary.fault,
		exited = summary.exited,
		legacy = summary.legacy,
		admitted = admitted == true,
	})
end

local function decode_report(result)
	if not result or tonumber(result.status) ~= 0 then
		local detail = ""
		if result then
			detail = tostring(result.stderr or result.stdout or ""):gsub("%s+", " "):sub(1, 240)
		end
		return nil, "helper exited " .. tostring(result and result.status) .. (detail ~= "" and (": " .. detail) or "")
	end
	local ok, report = pcall(tern.json.decode, result.stdout or "")
	if not ok or type(report) ~= "table" then
		return nil, "helper JSON could not be decoded"
	end
	return report, nil
end

local function ask_manager(cx, report, manager)
	local live = find_manager(cx)
	if not live then
		log("warn", "manager pane disappeared before the reminder")
		return false, false
	end
	if tostring(live.pane) ~= tostring(manager.pane) then
		log("info", "manager pane changed during the check; deferring")
		return false, false
	end
	if not dedupe.can_ask(live) then
		log("info", "manager is waiting_input; deferring the reminder")
		return false, false
	end
	local text = tostring(report.reminder or "")
	if text == "" then
		return false, false
	end
	local ok, status = pcall(function()
		return cx.agents:try_ask(live.pane, text)
	end)
	if not ok then
		log("warn", "collecting worker state succeeded, but try_ask failed")
		return false, false
	end
	local admission = type(status) == "table" and tostring(status.status or "") or ""
	if admission == "accepted" or admission == "queued" then
		return true, admission
	end
	log("info", "manager did not admit the reminder (" .. (admission ~= "" and admission or "unknown") .. "); deferring")
	return false, false
end

local function handle_report(cx, manager, report, source, notify)
	remember(report, source, false)
	local seen = tern.kv.get("seen")
	if type(seen) ~= "table" then
		seen = {}
	end
	seen = dedupe.prune(seen, report.actionable)
	local fresh = dedupe.new_actions(report.actionable, seen)
	if #fresh == 0 or not notify then
		tern.kv.set("seen", seen)
		return
	end
	local admitted, admission = ask_manager(cx, report, manager)
	if admission then
		seen = dedupe.mark(seen, fresh)
		tern.kv.set("seen", seen)
		tern.kv.set("last_admission", {
			at = tern.now(),
			manager_pane = manager.pane,
			conditions = #fresh,
			status = admission,
		})
		remember(report, source, admitted)
	else
		-- Keep the conditions unseen; retry at the next tick or after the
		-- manager returns to idle. Persist resolved keys even while deferred.
		tern.kv.set("seen", seen)
	end
end

local function run_check(cx, source, notify, done)
	if checking then
		return false
	end
	local manager = find_manager(cx)
	if not manager then
		log("info", "no manager pane at " .. manager_cwd() .. "; skipping")
		if done then
			done()
		end
		return true
	end
	checking = true
	local finished = false
	local function finish(report, error, callback_cx)
		if finished then
			return
		end
		finished = true
		checking = false
		if report and not error then
			if callback_cx then
				handle_report(callback_cx, manager, report, source, notify)
			else
				log("warn", "helper result lost its window context")
			end
		elseif error then
			log("warn", error)
		end
		if done then
			done()
		end
	end
	local function fail(err)
		finish(nil, "helper could not start: " .. tostring(err), cx)
	end
	local argv = {
		"python3",
		helper_path(),
		"--json",
		"--manager-pane",
		tostring(manager.pane),
		"--manager-cwd",
		manager_cwd(),
	}
	local ok, spawn_error = pcall(function()
		tern.process.run(argv, { timeout_ms = PROCESS_TIMEOUT_MS }, function(result, callback_cx)
			local report, decode_error = decode_report(result)
			if not callback_cx then
				finish(nil, decode_error or "helper callback had no window context")
				return
			end
			finish(report, decode_error, callback_cx)
		end)
	end)
	if not ok then
		fail(spawn_error)
	end
	return true
end

local function schedule_main(delay)
	if main_timer then
		main_timer:cancel()
	end
	main_timer = tern.timer(delay, function(cx)
		main_timer = nil
		local started = run_check(cx, "timer", true, function()
			schedule_main(interval_ms())
		end)
		if not started then
			schedule_main(5000)
		end
	end)
end

local function schedule_hint()
	if hint_timer or checking then
		return
	end
	hint_timer = tern.timer(HINT_DELAY_MS, function(cx)
		hint_timer = nil
		if not checking then
			run_check(cx, "event", true, nil)
		end
	end)
end

local function manual_check(cx)
	if checking then
		cx:toast("info", "Worker check is already running")
		return
	end
	local manager = find_manager(cx)
	if not manager then
		cx:toast("warning", "No manager pane found", "Set AGENT_MANAGER_CWD or AGENT_MANAGER_PANE")
		return
	end
	checking = true
	local finished = false
	local function finish(report, error, callback_cx)
		if finished then
			return
		end
		finished = true
		checking = false
		local target = callback_cx or cx
		if report and not error then
			if target then
				target:toast("info", summary_text(report), "Read-only; no worker was changed")
			end
			remember(report, "manual", false)
		elseif target then
			target:toast("error", "Worker check failed", error or "helper failed")
		else
			log("warn", error or "manual worker check failed")
		end
	end
	local argv = {
		"python3",
		helper_path(),
		"--json",
		"--manager-pane",
		tostring(manager.pane),
		"--manager-cwd",
		manager_cwd(),
	}
	local ok, spawn_error = pcall(function()
		tern.process.run(argv, { timeout_ms = PROCESS_TIMEOUT_MS }, function(result, callback_cx)
			local report, decode_error = decode_report(result)
			finish(report, decode_error, callback_cx)
		end)
	end)
	if not ok then
		finish(nil, "helper could not start: " .. tostring(spawn_error), cx)
	end
end

tern.command({
	id = "check",
	title = "Check workers now",
	description = "Read-only periodic agent-manager inventory (no worker is changed)",
	group = "Agent Manager",
	icon = "list",
	run = manual_check,
})

tern.on("window_start", function(_cx)
	if not main_timer then
		schedule_main(INITIAL_DELAY_MS)
	end
end)

-- An early hint complements the timer; the timer remains the 30-minute
-- guarantee. Only states that can need the manager trigger it.
tern.on("agent_state", function(event, _cx)
	local old = tostring((event and event.old) or "")
	local new = tostring((event and event.new) or "")
	if new == "waiting_input" or new == "idle" or (old == "waiting_input" and new == "working") then
		schedule_hint()
	end
end)

-- Timer arms on load and again after every check, so a plugin reload, Tern
-- restart or manager restart starts a fresh immediate sweep.
schedule_main(INITIAL_DELAY_MS)
