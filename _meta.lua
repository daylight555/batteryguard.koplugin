local is_zh = false
pcall(function()
    if G_reader_settings then
        local lang = G_reader_settings:readSetting("language")
        if type(lang) == "string" and lang:match("^zh") then
            is_zh = true
        end
    end
end)

if is_zh then
    return {
        name = "batteryguard",
        fullname = "电池管理与寿命 (Battery Guard)",
        description = "笔记本级 80% 旁路限充、硬件慢充与电池健康/循环次数监测，默认仅在 KOReader 内生效，可选开启退出后后台接管。",
    }
end

return {
    name = "batteryguard",
    fullname = "Battery Guard",
    description = "Laptop-style 80% bypass charge limiter, hardware safe charging, and battery health/cycle monitor for BD71828 Kindles. Foreground-only by default with an optional background daemon toggle.",
}
