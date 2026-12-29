local L10n = {}

L10n.strings = {
    zh = {
        menu_title = "电池管理与寿命",
        menu_status = "电池健康与实时状态",
        menu_enable = "启用充电上限养护",
        menu_limit_high = "停充上限 (%d%%)",
        menu_limit_low = "复充下限 / 迟滞 (%d%%)",
        menu_topup = "本次临时充满至 100%",
        menu_safe_charging = "硬件安全慢充模式",
        menu_bg_daemon = "退出 KOReader 后后台继续管充电",
        menu_apply_now = "立即执行检测并查看电流",
        menu_history = "电池健康历史记录",
        menu_language = "界面语言 (Language)",
        menu_lang_auto = "跟随 KOReader 系统语言 (Auto)",
        menu_lang_zh = "简体中文",
        menu_lang_en = "English",
        menu_restore = "一键恢复正常充电",

        action_status = "Battery Guard：电池健康与实时状态",
        action_toggle_topup = "Battery Guard：切换临时充满 100%",
        action_apply_now = "Battery Guard：立即检测电池限充",

        state_LIMIT_PAUSED = "养护限充中（已停充旁路）",
        state_CHARGING = "正常充电中",
        state_TOPUP_100 = "临时充满至 100%",
        state_FAILSAFE_CHARGE = "低电安全强制充电",
        state_UNPLUGGED = "未插电（电池供电）",
        state_DISABLED = "限充已关闭",
        state_RESTORED = "已恢复默认充电",
        state_UNSUPPORTED = "当前设备不支持 BD71828 节点",
        state_UNKNOWN = "未知",

        src_battery = "电池供电",
        src_wireless = "无线充电 (Qi)",
        src_wired = "有线充电 (%s, %.2f V)",

        stress_warn = "高压力警告",
        stress_ok = "正常",
        node_on = "开启 (1)",
        node_off = "关闭 (0)",

        bg_on_running = "已开启（后台运行中, PID %d）",
        bg_on_standby = "已开启（退出后自动接管）",
        bg_off = "已关闭（仅 KOReader 内生效）",

        kv_health = "电池健康度",
        kv_cycle = "硬件循环次数",
        kv_cycle_val = "%d 次",
        kv_health_stress = "电池状态 / 压力",
        kv_capacity = "当前电量",
        kv_status = "充放电状态",
        kv_voltage = "实时电压",
        kv_current_power = "实时电流 / 功率",
        kv_temp = "电池温度",
        kv_source = "供电来源",
        kv_guard_state = "限充控制状态",
        kv_range = "养护区间",
        kv_range_val = "上限 %d%% / 复充 %d%%",
        kv_charging_node = "硬件 charging 节点",
        kv_safe_node = "安全慢充节点",
        kv_bg_mode = "退出后后台接管",
        kv_version = "插件版本",
        kv_refresh = "刷新实时数据",
        kv_refresh_hint = "点击刷新",

        history_empty_k = "暂无记录",
        history_empty_v = "请点击「立即记录一条健康快照」",
        history_row_fmt = "%.1f%% 健康 | %s次 | %s%% | %.1f°C",
        history_snap = "立即记录一条健康快照",
        history_snap_hint = "点击记录",

        spin_high_title = "设置停充上限",
        spin_low_title = "设置复充下限（迟滞）",

        toast_unsupported = "未检测到 BD71828 电量控制节点：\n/sys/class/power_supply/bd71827_bat\n\n本插件目前仅支持基于 ROHM BD71828 的 Kindle 设备（如 Paperwhite 11/12 代及 Signature Edition）。",
        toast_enabled = "已启用充电上限养护",
        toast_disabled = "已关闭限充并恢复正常充电",
        toast_limit_high = "停充上限已设为 %d%%（复充下限 %d%%）",
        toast_limit_low = "复充下限已设为 %d%%",
        toast_topup_on = "已开启「本次临时充满至 100%」。\n拔掉充电器后将自动恢复上限养护。",
        toast_topup_off = "已关闭临时充满，恢复上限养护模式。",
        toast_safe_on = "已开启硬件安全慢充",
        toast_safe_off = "已关闭硬件安全慢充",
        toast_bg_on = "已开启后台接管：\n即使退出 KOReader，也会在后台继续执行充电上限。",
        toast_bg_off = "已关闭后台接管：\n仅在 KOReader 运行时管理充电，退出后恢复默认充电。",
        toast_apply = "已执行限充检测\n状态：%s\n电量：%d%%（硬件 charging=%d）\n实时电流：%s%.1f mA\n实时电压：%.3f V",
        toast_lang_changed = "界面语言已切换，重新打开菜单即可生效。",
        toast_restored = "已恢复正常 100% 充电，后台接管已关闭。",

        confirm_restore = "确认关闭充电上限养护并立即恢复默认 100% 充电吗？",
    },

    en = {
        menu_title = "Battery Guard",
        menu_status = "Battery Health & Live Status",
        menu_enable = "Enable Charge Limit",
        menu_limit_high = "Stop Charging At (%d%%)",
        menu_limit_low = "Resume Charging At (%d%%)",
        menu_topup = "Top Up to 100% Once",
        menu_safe_charging = "Hardware Safe Charging",
        menu_bg_daemon = "Keep Managing in Background on Exit",
        menu_apply_now = "Check & Apply Now (Live Current)",
        menu_history = "Battery Health History",
        menu_language = "Language (界面语言)",
        menu_lang_auto = "Follow KOReader Language (Auto)",
        menu_lang_zh = "简体中文",
        menu_lang_en = "English",
        menu_restore = "Restore Normal 100% Charging",

        action_status = "Battery Guard: Health & Live Status",
        action_toggle_topup = "Battery Guard: Toggle 100% Top-Up Once",
        action_apply_now = "Battery Guard: Check & Apply Charge Limit",

        state_LIMIT_PAUSED = "Limit Active (Bypass / Paused)",
        state_CHARGING = "Charging Normally",
        state_TOPUP_100 = "Topping Up to 100% Once",
        state_FAILSAFE_CHARGE = "Failsafe Low-Battery Charge",
        state_UNPLUGGED = "Unplugged (On Battery)",
        state_DISABLED = "Charge Limit Disabled",
        state_RESTORED = "Default Charging Restored",
        state_UNSUPPORTED = "Unsupported Hardware (No BD71828)",
        state_UNKNOWN = "Unknown",

        src_battery = "Battery",
        src_wireless = "Wireless (Qi)",
        src_wired = "Wired (%s, %.2f V)",

        stress_warn = "Stressed",
        stress_ok = "Normal",
        node_on = "On (1)",
        node_off = "Off (0)",

        bg_on_running = "Enabled (Daemon PID %d)",
        bg_on_standby = "Enabled (Takes Over on Exit)",
        bg_off = "Disabled (KOReader Only)",

        kv_health = "Battery Health",
        kv_cycle = "Hardware Cycle Count",
        kv_cycle_val = "%d cycles",
        kv_health_stress = "Condition / Stress",
        kv_capacity = "Level / Charge",
        kv_status = "Driver Status",
        kv_voltage = "Live Voltage",
        kv_current_power = "Live Current / Power",
        kv_temp = "Temperature",
        kv_source = "Power Source",
        kv_guard_state = "Limiter State",
        kv_range = "Target Range",
        kv_range_val = "Stop %d%% / Resume %d%%",
        kv_charging_node = "Sysfs charging Node",
        kv_safe_node = "Safe Charging Node",
        kv_bg_mode = "Background on Exit",
        kv_version = "Plugin Version",
        kv_refresh = "Refresh Live Metrics",
        kv_refresh_hint = "Tap to refresh",

        history_empty_k = "No snapshots yet",
        history_empty_v = "Tap 'Record Health Snapshot Now'",
        history_row_fmt = "%.1f%% health | %s cyc | %s%% | %.1f°C",
        history_snap = "Record Health Snapshot Now",
        history_snap_hint = "Tap to record",

        spin_high_title = "Stop Charging Limit",
        spin_low_title = "Resume Charging Threshold",

        toast_unsupported = "BD71828 battery node not found:\n/sys/class/power_supply/bd71827_bat\n\nThis plugin currently supports ROHM BD71828 Kindles (e.g., Paperwhite 11th/12th Gen & Signature Edition).",
        toast_enabled = "Charge limit enabled.",
        toast_disabled = "Charge limit disabled; normal charging restored.",
        toast_limit_high = "Stop limit set to %d%% (resume at %d%%).",
        toast_limit_low = "Resume threshold set to %d%%.",
        toast_topup_on = "Top Up to 100% Once enabled.\nConservation mode resumes automatically after unplugging.",
        toast_topup_off = "Top-up cancelled; returning to conservation mode.",
        toast_safe_on = "Hardware safe charging enabled.",
        toast_safe_off = "Hardware safe charging disabled.",
        toast_bg_on = "Background takeover enabled:\nCharge limit continues even after exiting KOReader.",
        toast_bg_off = "Background takeover disabled:\nActive only while KOReader is open; default charging restored on exit.",
        toast_apply = "Charge limit check complete\nState: %s\nLevel: %d%% (charging=%d)\nCurrent: %s%.1f mA\nVoltage: %.3f V",
        toast_lang_changed = "Language updated. Reopen the menu to see changes.",
        toast_restored = "Normal 100% charging restored and background takeover disabled.",

        confirm_restore = "Disable charge limiting and immediately restore default 100% charging?",
    },
}

function L10n.resolveLang(mode)
    if mode == "zh" or mode == "en" then
        return mode
    end
    local sys_lang = nil
    pcall(function()
        if G_reader_settings then
            sys_lang = G_reader_settings:readSetting("language")
        end
    end)
    if type(sys_lang) == "string" and sys_lang:match("^zh") then
        return "zh"
    end
    return "en"
end

function L10n.t(key, mode)
    local lang = L10n.resolveLang(mode)
    local tbl = L10n.strings[lang] or L10n.strings.en
    return tbl[key] or L10n.strings.en[key] or key
end

return L10n
