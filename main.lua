local ConfirmBox = require("ui/widget/confirmbox")
local DataStorage = require("datastorage")
local Dispatcher = require("dispatcher")
local InfoMessage = require("ui/widget/infomessage")
local KeyValuePage = require("ui/widget/keyvaluepage")
local LuaSettings = require("luasettings")
local SpinWidget = require("ui/widget/spinwidget")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")

local PLUGIN_DIR = (function()
    local info = debug.getinfo(1, "S")
    local src = info and info.source or ""
    local dir = src:match("^@(.+)/[^/]+$")
    if dir and dir ~= "" then
        return dir
    end
    return "/mnt/us/koreader/plugins/batteryguard.koplugin"
end)()

local L10n = dofile(PLUGIN_DIR .. "/l10n.lua")

local BAT = "/sys/class/power_supply/bd71827_bat"
local AC = "/sys/class/power_supply/bd71827_ac"
local WPC = "/sys/class/power_supply/Wireless"

local PID_FILE = "/tmp/batteryguard.pid"
local CONF_FILE = "/tmp/batteryguard.conf"
local PAUSED_FILE = "/tmp/batteryguard.paused"
local STATE_FILE = "/tmp/batteryguard.state"
local SETTINGS_FILE = DataStorage:getSettingsDir() .. "/batteryguard.lua"
local HISTORY_CSV = DataStorage:getSettingsDir() .. "/batteryguard_history.csv"
local PLUGIN_VERSION = "1.1.0"
local POLL_INTERVAL_SEC = 30
local LOG_INTERVAL_SEC = 21600 -- 6 hours

local BatteryGuard = WidgetContainer:extend{
    name = "batteryguard",
    is_doc_only = false,
}

local function readStr(filepath, fallback)
    local f = io.open(filepath, "r")
    if not f then
        return fallback
    end
    local content = f:read("*l")
    f:close()
    if not content then
        return fallback
    end
    return (content:gsub("[\r\n]+$", ""))
end

local function readNum(filepath, fallback)
    local s = readStr(filepath, nil)
    if not s then
        return fallback or 0
    end
    local n = tonumber(s:match("(-?%d+)"))
    if n == nil then
        return fallback or 0
    end
    return n
end

local function writeNode(filepath, val)
    local v = tostring(val)
    local cur = readStr(filepath, nil)
    if cur == v then
        return true
    end
    local f = io.open(filepath, "w")
    if not f then
        return false
    end
    f:write(v .. "\n")
    f:close()
    return true
end

local function writeFile(filepath, content)
    local f = io.open(filepath, "w")
    if not f then
        return false
    end
    f:write(content)
    f:close()
    return true
end

local function isHardwareSupported()
    local f = io.open(BAT .. "/capacity", "r")
    if f then
        f:close()
        return true
    end
    return false
end

local function getDaemonPid()
    local pid = readNum(PID_FILE, 0)
    if pid > 1 then
        local ok = os.execute("kill -0 " .. tostring(pid) .. " >/dev/null 2>&1")
        if ok == 0 or ok == true then
            return pid
        end
    end
    return 0
end

function BatteryGuard:tr(key)
    return L10n.t(key, self.lang_mode or "auto")
end

function BatteryGuard:fmtState(s)
    local key = "state_" .. tostring(s or "UNKNOWN")
    local val = self:tr(key)
    if val == key then
        return tostring(s or self:tr("state_UNKNOWN"))
    end
    return val
end

function BatteryGuard:loadSettings()
    self.settings = LuaSettings:open(SETTINGS_FILE)
    self.enabled = self.settings:isTrue("enabled")
    if self.settings:hasNot("enabled") then
        self.enabled = true
        self.settings:saveSetting("enabled", true)
    end
    self.limit_high = tonumber(self.settings:readSetting("limit_high")) or 80
    self.limit_low = tonumber(self.settings:readSetting("limit_low")) or 75
    self.topup_once = self.settings:isTrue("topup_once")
    self.safe_charging = self.settings:isTrue("safe_charging")
    self.failsafe_low = tonumber(self.settings:readSetting("failsafe_low")) or 20
    -- Default OFF: user controls whether background takeover runs after exiting KOReader
    self.background_daemon = self.settings:isTrue("background_daemon")
    self.lang_mode = self.settings:readSetting("lang_mode") or "auto"
    self.last_log_ts = tonumber(self.settings:readSetting("last_log_ts")) or 0
    self.last_log_cyc = tonumber(self.settings:readSetting("last_log_cyc")) or -1
    self:clampLimits()
end

function BatteryGuard:clampLimits()
    if self.limit_high < 50 then self.limit_high = 50 end
    if self.limit_high > 95 then self.limit_high = 95 end
    if self.failsafe_low < 15 then self.failsafe_low = 15 end
    if self.limit_low < 40 then self.limit_low = 40 end
    local max_low = self.limit_high - 5
    if self.limit_low > max_low then self.limit_low = max_low end
end

function BatteryGuard:saveSettings()
    self:clampLimits()
    self.settings:saveSetting("enabled", self.enabled)
    self.settings:saveSetting("limit_high", self.limit_high)
    self.settings:saveSetting("limit_low", self.limit_low)
    self.settings:saveSetting("topup_once", self.topup_once)
    self.settings:saveSetting("safe_charging", self.safe_charging)
    self.settings:saveSetting("failsafe_low", self.failsafe_low)
    self.settings:saveSetting("background_daemon", self.background_daemon)
    self.settings:saveSetting("lang_mode", self.lang_mode)
    self.settings:saveSetting("last_log_ts", self.last_log_ts)
    self.settings:saveSetting("last_log_cyc", self.last_log_cyc)
    self.settings:flush()
    self:writeDaemonConf()
end

function BatteryGuard:writeDaemonConf()
    local conf = string.format(
        "ENABLED=%d\nLIMIT_HIGH=%d\nLIMIT_LOW=%d\nTOPUP_ONCE=%d\nSAFE_CHARGING=%d\nFAILSAFE_LOW=%d\n",
        self.enabled and 1 or 0,
        self.limit_high,
        self.limit_low,
        self.topup_once and 1 or 0,
        self.safe_charging and 1 or 0,
        self.failsafe_low
    )
    writeFile(CONF_FILE, conf)
end

function BatteryGuard:getDaemonScriptPath()
    if self.path and self.path ~= "" then
        return self.path .. "/bg_daemon.sh"
    end
    return PLUGIN_DIR .. "/bg_daemon.sh"
end

function BatteryGuard:startDaemon()
    if not self.supported then return 0 end
    self:writeDaemonConf()
    local pid = getDaemonPid()
    if pid > 0 then
        os.execute("kill -USR1 " .. tostring(pid) .. " >/dev/null 2>&1")
        return pid
    end
    local script = self:getDaemonScriptPath()
    os.execute(string.format("nohup /bin/sh %q </dev/null >/dev/null 2>&1 &", script))
    return getDaemonPid()
end

function BatteryGuard:stopDaemon()
    local pid = getDaemonPid()
    if pid > 0 then
        os.execute("kill " .. tostring(pid) .. " >/dev/null 2>&1")
    end
    os.remove(PID_FILE)
end

function BatteryGuard:readHardware()
    local ac_on = readNum(AC .. "/online", 0)
    local wpc_on = readNum(WPC .. "/online", 0)
    return {
        capacity = readNum(BAT .. "/capacity", 0),
        charge_full_uah = readNum(BAT .. "/charge_full", 0),
        charge_design_uah = readNum(BAT .. "/charge_full_design", 0),
        charge_now_uah = readNum(BAT .. "/charge_now", 0),
        cycle = readNum(BAT .. "/battery_cycle", 0),
        stressed = readNum(BAT .. "/battery_stressed", 0),
        health = readStr(BAT .. "/health", "Unknown"),
        status = readStr(BAT .. "/status", "Unknown"),
        voltage_uv = readNum(BAT .. "/voltage_now", 0),
        voltage_max_uv = readNum(BAT .. "/voltage_max", 0),
        voltage_min_uv = readNum(BAT .. "/voltage_min", 0),
        current_ua = readNum(BAT .. "/current_now", 0),
        temp_c10 = readNum(BAT .. "/temp", 0),
        charging_node = readNum(BAT .. "/charging", 1),
        safe_charging_node = readNum(BAT .. "/battery_safe_charging", 0),
        ac_online = ac_on,
        ac_type = readStr(AC .. "/type", "USB"),
        ac_voltage_uv = readNum(AC .. "/voltage_now", 0),
        wpc_online = wpc_on,
        plugged = (ac_on == 1 or wpc_on == 1),
    }
end

function BatteryGuard:logHealth(force, hw, state)
    if not self.supported then return end
    hw = hw or self:readHardware()
    local now = os.time()
    if not force then
        if (now - self.last_log_ts) < LOG_INTERVAL_SEC and hw.cycle == self.last_log_cyc then
            return
        end
    end

    local exists = io.open(HISTORY_CSV, "r")
    local need_header = (exists == nil)
    if exists then exists:close() end

    local f = io.open(HISTORY_CSV, "a")
    if not f then return end
    if need_header then
        f:write("timestamp,date,capacity,charge_full_uah,charge_design_uah,cycle,voltage_uv,current_ua,temp_c10,state\n")
    end
    local dt = os.date("%Y-%m-%d %H:%M", now)
    f:write(string.format(
        "%d,%s,%d,%d,%d,%d,%d,%d,%d,%s\n",
        now, dt, hw.capacity, hw.charge_full_uah, hw.charge_design_uah,
        hw.cycle, hw.voltage_uv, hw.current_ua, hw.temp_c10, tostring(state or "UNKNOWN")
    ))
    f:close()

    self.last_log_ts = now
    self.last_log_cyc = hw.cycle
    self:saveSettings()

    local rf = io.open(HISTORY_CSV, "r")
    if rf then
        local header = rf:read("*l")
        local rows = {}
        for line in rf:lines() do
            if line ~= "" then
                table.insert(rows, line)
            end
        end
        rf:close()
        if #rows > 520 and header then
            local wf = io.open(HISTORY_CSV, "w")
            if wf then
                wf:write(header .. "\n")
                for i = #rows - 499, #rows do
                    wf:write(rows[i] .. "\n")
                end
                wf:close()
            end
        end
    end
end

function BatteryGuard:applyRules()
    if not self.supported then
        return "UNSUPPORTED", -1, self:readHardware()
    end
    local hw = self:readHardware()
    writeNode(BAT .. "/battery_safe_charging", self.safe_charging and 1 or 0)

    local paused = (readNum(PAUSED_FILE, 0) == 1)
    local target = 1
    local state = "UNPLUGGED"

    if not self.enabled then
        target = 1
        paused = false
        state = "DISABLED"
    elseif not hw.plugged then
        if self.topup_once then
            self.topup_once = false
            self:saveSettings()
        end
        target = 1
        paused = false
        state = "UNPLUGGED"
    elseif hw.capacity < self.failsafe_low then
        target = 1
        paused = false
        state = "FAILSAFE_CHARGE"
    elseif self.topup_once then
        target = 1
        paused = false
        state = "TOPUP_100"
    elseif hw.capacity >= self.limit_high then
        target = 0
        paused = true
        state = "LIMIT_PAUSED"
    elseif hw.capacity <= self.limit_low then
        target = 1
        paused = false
        state = "CHARGING"
    else
        if paused then
            target = 0
            state = "LIMIT_PAUSED"
        else
            target = 1
            state = "CHARGING"
        end
    end

    writeNode(BAT .. "/charging", target)
    writeFile(PAUSED_FILE, paused and "1\n" or "0\n")
    writeFile(STATE_FILE, state .. "\n")
    self:logHealth(false, hw, state)

    if self.background_daemon then
        self:writeDaemonConf()
        local pid = getDaemonPid()
        if pid > 0 then
            os.execute("kill -USR1 " .. tostring(pid) .. " >/dev/null 2>&1")
        end
    end
    return state, target, hw
end

function BatteryGuard:ensureSupported()
    if not self.supported then
        UIManager:show(InfoMessage:new{
            text = self:tr("toast_unsupported"),
            timeout = 5,
        })
        return false
    end
    return true
end

function BatteryGuard:startForegroundPoll()
    self:stopForegroundPoll()
    if not self.supported or not self.enabled then
        return
    end
    local hw = self:readHardware()
    if hw.plugged then
        UIManager:scheduleIn(POLL_INTERVAL_SEC, self._poll_cb)
    end
end

function BatteryGuard:stopForegroundPoll()
    if self._poll_cb then
        UIManager:unschedule(self._poll_cb)
    end
end

local function ensureMenuOrder()
    local order_modules = {
        "ui/elements/filemanager_menu_order",
        "ui/elements/reader_menu_order",
    }
    for _, mod_name in ipairs(order_modules) do
        pcall(function()
            local order = require(mod_name)
            if type(order) ~= "table" or type(order.tools) ~= "table" then
                return
            end
            for _, id in ipairs(order.tools) do
                if id == "batteryguard" then
                    return
                end
            end
            local insert_idx = #order.tools + 1
            for i, id in ipairs(order.tools) do
                if id == "more_tools" then
                    insert_idx = i
                    break
                end
            end
            table.insert(order.tools, insert_idx, "batteryguard")
        end)
    end
end

function BatteryGuard:init()
    self:loadSettings()
    self.supported = isHardwareSupported()
    self._poll_cb = function()
        if not self.supported then return end
        local _state, _target, hw = self:applyRules()
        if self.enabled and hw.plugged then
            UIManager:scheduleIn(POLL_INTERVAL_SEC, self._poll_cb)
        end
    end

    ensureMenuOrder()
    self.ui.menu:registerToMainMenu(self)
    self:onDispatcherRegisterActions()

    if self.supported then
        if self.background_daemon then
            self:startDaemon()
        else
            self:stopDaemon()
        end
        self:applyRules()
        self:startForegroundPoll()
    end
end

function BatteryGuard:onDispatcherRegisterActions()
    Dispatcher:registerAction("batteryguard_show_status", {
        category = "none",
        event = "BatteryGuardShowStatus",
        title = self:tr("action_status"),
        general = true,
    })
    Dispatcher:registerAction("batteryguard_toggle_topup", {
        category = "none",
        event = "BatteryGuardToggleTopUp",
        title = self:tr("action_toggle_topup"),
        general = true,
    })
    Dispatcher:registerAction("batteryguard_apply_now", {
        category = "none",
        event = "BatteryGuardApplyNow",
        title = self:tr("action_apply_now"),
        general = true,
    })
end

function BatteryGuard:onBatteryGuardShowStatus()
    self:showStatusPage()
end

function BatteryGuard:onBatteryGuardToggleTopUp()
    if not self:ensureSupported() then return end
    self.topup_once = not self.topup_once
    self:saveSettings()
    self:applyRules()
    self:startForegroundPoll()
    UIManager:show(InfoMessage:new{
        text = self:tr(self.topup_once and "toast_topup_on" or "toast_topup_off"),
        timeout = 3,
    })
end

function BatteryGuard:onBatteryGuardApplyNow()
    self:applyAndNotify()
end

function BatteryGuard:onCharging()
    if not self.supported then return end
    self:applyRules()
    self:startForegroundPoll()
end

function BatteryGuard:onNotCharging()
    self:stopForegroundPoll()
    if not self.supported then return end
    self:applyRules()
end

function BatteryGuard:onResume()
    if not self.supported then return end
    self:applyRules()
    self:startForegroundPoll()
end

function BatteryGuard:onSuspend()
    self:stopForegroundPoll()
    if not self.supported then return end
    self:applyRules()
end

function BatteryGuard:onCloseWidget()
    self:stopForegroundPoll()
end

function BatteryGuard:onExit()
    self:stopForegroundPoll()
    if not self.supported then return end
    if self.background_daemon then
        self:startDaemon()
    else
        writeNode(BAT .. "/charging", 1)
        writeFile(PAUSED_FILE, "0\n")
        writeFile(STATE_FILE, "RESTORED\n")
    end
end

function BatteryGuard:applyAndNotify()
    if not self:ensureSupported() then return end
    local state, target = self:applyRules()
    local hw = self:readHardware()
    local cur_ma = hw.current_ua / 1000
    local v_now = hw.voltage_uv / 1000000
    local sign = cur_ma >= 0 and "+" or ""
    UIManager:show(InfoMessage:new{
        text = string.format(
            self:tr("toast_apply"),
            self:fmtState(state),
            hw.capacity,
            target,
            sign,
            cur_ma,
            v_now
        ),
        timeout = 4,
    })
end

function BatteryGuard:showStatusPage()
    if not self:ensureSupported() then return end
    local hw = self:readHardware()
    local state = readStr(STATE_FILE, "UNKNOWN")
    local cf = hw.charge_full_uah / 1000
    local cd = hw.charge_design_uah / 1000
    local cn = hw.charge_now_uah / 1000
    local health_pct = (cd > 0) and (cf * 100 / cd) or 0
    local v_now = hw.voltage_uv / 1000000
    local v_max = hw.voltage_max_uv / 1000000
    local v_min = hw.voltage_min_uv / 1000000
    local cur_ma = hw.current_ua / 1000
    local power_w = v_now * cur_ma / 1000
    local temp_c = hw.temp_c10 / 10
    local ac_v = hw.ac_voltage_uv / 1000000

    local src_str = self:tr("src_battery")
    if hw.wpc_online == 1 then
        src_str = self:tr("src_wireless")
    elseif hw.ac_online == 1 then
        src_str = string.format(self:tr("src_wired"), hw.ac_type, ac_v)
    end

    local stressed_str = (hw.stressed == 1) and self:tr("stress_warn") or self:tr("stress_ok")
    local pid = getDaemonPid()
    local bg_str
    if self.background_daemon then
        if pid > 0 then
            bg_str = string.format(self:tr("bg_on_running"), pid)
        else
            bg_str = self:tr("bg_on_standby")
        end
    else
        bg_str = self:tr("bg_off")
    end

    local sign = cur_ma >= 0 and "+" or ""
    local kv_pairs = {
        { self:tr("kv_health"), string.format("%.2f%%  (%.0f / %.0f mAh)", health_pct, cf, cd) },
        { self:tr("kv_cycle"), string.format(self:tr("kv_cycle_val"), hw.cycle) },
        { self:tr("kv_health_stress"), string.format("%s / %s", hw.health, stressed_str) },
        { self:tr("kv_capacity"), string.format("%d%%  (%.0f mAh)", hw.capacity, cn) },
        { self:tr("kv_status"), hw.status },
        { self:tr("kv_voltage"), string.format("%.3f V  (%.2f - %.2f V)", v_now, v_min, v_max) },
        { self:tr("kv_current_power"), string.format("%s%.1f mA  (%s%.2f W)", sign, cur_ma, sign, power_w) },
        { self:tr("kv_temp"), string.format("%.1f °C", temp_c) },
        { self:tr("kv_source"), src_str },
        "----------------------------",
        { self:tr("kv_guard_state"), self:fmtState(state) },
        { self:tr("kv_range"), string.format(self:tr("kv_range_val"), self.limit_high, self.limit_low) },
        { self:tr("kv_charging_node"), tostring(hw.charging_node) },
        { self:tr("kv_safe_node"), (hw.safe_charging_node == 1) and self:tr("node_on") or self:tr("node_off") },
        { self:tr("kv_bg_mode"), bg_str },
        { self:tr("kv_version"), "v" .. PLUGIN_VERSION },
        "----------------------------",
        {
            self:tr("kv_refresh"),
            self:tr("kv_refresh_hint"),
            callback = function()
                UIManager:close(self._status_page)
                self:showStatusPage()
            end,
        },
    }

    self._status_page = KeyValuePage:new{
        title = self:tr("menu_status"),
        kv_pairs = kv_pairs,
    }
    UIManager:show(self._status_page)
end

function BatteryGuard:showHistoryPage()
    if not self:ensureSupported() then return end
    local f = io.open(HISTORY_CSV, "r")
    local rows = {}
    if f then
        for line in f:lines() do
            if not line:match("^timestamp,") and line ~= "" then
                table.insert(rows, line)
            end
        end
        f:close()
    end

    local kv_pairs = {}
    if #rows == 0 then
        table.insert(kv_pairs, { self:tr("history_empty_k"), self:tr("history_empty_v") })
    else
        for i = #rows, math.max(1, #rows - 39), -1 do
            local parts = {}
            for p in (rows[i] .. ","):gmatch("([^,]*),") do
                table.insert(parts, p)
            end
            if #parts >= 10 then
                local dt = parts[2]
                local cap = parts[3]
                local cf = (tonumber(parts[4]) or 0) / 1000
                local cd = (tonumber(parts[5]) or 0) / 1000
                local cyc = parts[6]
                local temp_c = (tonumber(parts[9]) or 0) / 10
                local h_pct = (cd > 0) and (cf * 100 / cd) or 0
                table.insert(kv_pairs, {
                    dt,
                    string.format(self:tr("history_row_fmt"), h_pct, cyc, cap, temp_c),
                })
            end
        end
    end

    table.insert(kv_pairs, "----------------------------")
    table.insert(kv_pairs, {
        self:tr("history_snap"),
        self:tr("history_snap_hint"),
        callback = function()
            local hw = self:readHardware()
            self:logHealth(true, hw, readStr(STATE_FILE, "MANUAL"))
            UIManager:close(self._history_page)
            self:showHistoryPage()
        end,
    })

    self._history_page = KeyValuePage:new{
        title = self:tr("menu_history"),
        kv_pairs = kv_pairs,
    }
    UIManager:show(self._history_page)
end

function BatteryGuard:pickLimitHigh()
    if not self:ensureSupported() then return end
    local spin = SpinWidget:new{
        value = self.limit_high,
        value_min = 50,
        value_max = 95,
        value_step = 5,
        value_hold_step = 10,
        unit = "%",
        title_text = self:tr("spin_high_title"),
        callback = function(w)
            self.limit_high = w.value
            self:saveSettings()
            self:applyRules()
            self:startForegroundPoll()
            UIManager:show(InfoMessage:new{
                text = string.format(self:tr("toast_limit_high"), self.limit_high, self.limit_low),
                timeout = 2,
            })
        end,
    }
    UIManager:show(spin)
end

function BatteryGuard:pickLimitLow()
    if not self:ensureSupported() then return end
    local max_low = math.max(40, self.limit_high - 5)
    local cur = math.min(self.limit_low, max_low)
    local spin = SpinWidget:new{
        value = cur,
        value_min = 40,
        value_max = max_low,
        value_step = 5,
        value_hold_step = 10,
        unit = "%",
        title_text = self:tr("spin_low_title"),
        callback = function(w)
            self.limit_low = w.value
            self:saveSettings()
            self:applyRules()
            self:startForegroundPoll()
            UIManager:show(InfoMessage:new{
                text = string.format(self:tr("toast_limit_low"), self.limit_low),
                timeout = 2,
            })
        end,
    }
    UIManager:show(spin)
end

function BatteryGuard:setLanguageMode(mode)
    self.lang_mode = mode
    self:saveSettings()
    UIManager:show(InfoMessage:new{
        text = self:tr("toast_lang_changed"),
        timeout = 2,
    })
end

function BatteryGuard:addToMainMenu(menu_items)
    menu_items.batteryguard = {
        text_func = function()
            return self:tr("menu_title")
        end,
        sorting_hint = "tools",
        sub_item_table = {
            {
                text_func = function() return self:tr("menu_status") end,
                keep_menu_open = true,
                callback = function()
                    self:showStatusPage()
                end,
            },
            {
                text_func = function() return self:tr("menu_enable") end,
                checked_func = function()
                    return self.enabled
                end,
                callback = function()
                    if not self:ensureSupported() then return end
                    self.enabled = not self.enabled
                    self:saveSettings()
                    self:applyRules()
                    if self.enabled then
                        self:startForegroundPoll()
                    else
                        self:stopForegroundPoll()
                    end
                    UIManager:show(InfoMessage:new{
                        text = self:tr(self.enabled and "toast_enabled" or "toast_disabled"),
                        timeout = 2,
                    })
                end,
            },
            {
                text_func = function()
                    return string.format(self:tr("menu_limit_high"), self.limit_high)
                end,
                keep_menu_open = true,
                callback = function()
                    self:pickLimitHigh()
                end,
            },
            {
                text_func = function()
                    return string.format(self:tr("menu_limit_low"), self.limit_low)
                end,
                keep_menu_open = true,
                callback = function()
                    self:pickLimitLow()
                end,
            },
            {
                text_func = function() return self:tr("menu_topup") end,
                checked_func = function()
                    return self.topup_once
                end,
                callback = function()
                    self:onBatteryGuardToggleTopUp()
                end,
            },
            {
                text_func = function() return self:tr("menu_safe_charging") end,
                checked_func = function()
                    return self.safe_charging
                end,
                callback = function()
                    if not self:ensureSupported() then return end
                    self.safe_charging = not self.safe_charging
                    self:saveSettings()
                    self:applyRules()
                    UIManager:show(InfoMessage:new{
                        text = self:tr(self.safe_charging and "toast_safe_on" or "toast_safe_off"),
                        timeout = 2,
                    })
                end,
            },
            {
                text_func = function() return self:tr("menu_bg_daemon") end,
                checked_func = function()
                    return self.background_daemon
                end,
                callback = function()
                    if not self:ensureSupported() then return end
                    self.background_daemon = not self.background_daemon
                    self:saveSettings()
                    if self.background_daemon then
                        self:startDaemon()
                        UIManager:show(InfoMessage:new{
                            text = self:tr("toast_bg_on"),
                            timeout = 3,
                        })
                    else
                        self:stopDaemon()
                        self:applyRules()
                        UIManager:show(InfoMessage:new{
                            text = self:tr("toast_bg_off"),
                            timeout = 3,
                        })
                    end
                end,
            },
            {
                text_func = function() return self:tr("menu_apply_now") end,
                keep_menu_open = true,
                callback = function()
                    self:applyAndNotify()
                end,
            },
            {
                text_func = function() return self:tr("menu_history") end,
                keep_menu_open = true,
                callback = function()
                    self:showHistoryPage()
                end,
            },
            {
                text_func = function() return self:tr("menu_language") end,
                sub_item_table = {
                    {
                        text_func = function() return self:tr("menu_lang_auto") end,
                        checked_func = function() return self.lang_mode == "auto" end,
                        callback = function() self:setLanguageMode("auto") end,
                    },
                    {
                        text_func = function() return self:tr("menu_lang_zh") end,
                        checked_func = function() return self.lang_mode == "zh" end,
                        callback = function() self:setLanguageMode("zh") end,
                    },
                    {
                        text_func = function() return self:tr("menu_lang_en") end,
                        checked_func = function() return self.lang_mode == "en" end,
                        callback = function() self:setLanguageMode("en") end,
                    },
                },
            },
            {
                text_func = function() return self:tr("menu_restore") end,
                callback = function()
                    if not self:ensureSupported() then return end
                    UIManager:show(ConfirmBox:new{
                        text = self:tr("confirm_restore"),
                        ok_callback = function()
                            self.enabled = false
                            self.background_daemon = false
                            self:saveSettings()
                            self:stopDaemon()
                            self:stopForegroundPoll()
                            writeNode(BAT .. "/charging", 1)
                            writeFile(PAUSED_FILE, "0\n")
                            writeFile(STATE_FILE, "RESTORED\n")
                            UIManager:show(InfoMessage:new{
                                text = self:tr("toast_restored"),
                                timeout = 3,
                            })
                        end,
                    })
                end,
            },
        },
    }
end

return BatteryGuard
