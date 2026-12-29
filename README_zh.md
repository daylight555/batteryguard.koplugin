# 电池管理与寿命 (`batteryguard.koplugin`)

[English](README.md) | **简体中文**

一个纯自包含的 **KOReader** 插件，为搭载 **ROHM BD71828** 电源管理芯片（`bd71827_bat`）的已越狱 Kindle 提供**笔记本级 80% 旁路限充养护**与**硬件电池健康度 / 循环次数监测**。

## 主要特性

- **笔记本级充电上限养护**：电量达到上限（默认 **80%**）时直接写 `/sys/class/power_supply/bd71827_bat/charging = 0` 暂停充电（外接电源旁路供电），电量跌至迟滞下限（默认 **75%**）后再恢复充电。
- **有线与无线充双支持**：同时识别 USB-C 有线（`bd71827_ac/online`）与 Qi 无线充电底座（`Wireless/online`）。
- **本次临时充满 100%**：出门前一键临时放开上限，拔掉充电器后自动恢复养护模式。
- **硬件安全慢充开关**：直写 PMIC 原生 `battery_safe_charging` 节点。
- **默认无后台进程**：仅在 KOReader 打开且插电时每 30 秒检查一次（未插电零轮询、零额外耗电）；退出 KOReader 自动恢复 `charging=1`。
- **可选后台接管开关**：菜单内提供 **「退出 KOReader 后后台继续管充电」**（**默认关闭**），开启后才会启动基于 `lipc-wait-event` 事件驱动的轻量后台脚本 `bg_daemon.sh`。
- **真实硬件寿命与电气监测**：显示健康度（`charge_full / charge_full_design`，单位 mAh）、硬件 `battery_cycle` 循环次数、电池压力状态、实时电压（V）、电流（mA）、功率（W）、温度（°C），并自动记录健康历史快照。
- **工具栏一级菜单**：使用 `sorting_hint = "tools"`，直接与「更多工具」平级显示，无需翻进二级菜单。
- **中英双语合一**：自动跟随 KOReader 系统语言，也支持在菜单内手动切换 `跟随系统 / 简体中文 / English`。

## 支持设备

已实机测试：
- **Kindle Paperwhite 12 代 Signature Edition**（`MT8113 Bellatrix`，固件 `5.17.1.0.4`，内核 `5.15.41-lab126`）

理论上兼容所有暴露 `/sys/class/power_supply/bd71827_bat/charging` 的已越狱 Kindle（如 Paperwhite 11 代）。在不支持的机型上不会崩溃，会弹出明确的中英文提示。

## 安装方法

### 方式一：下载 Release 压缩包（推荐）
1. 前往 [最新发布页](https://github.com/daylight555/batteryguard.koplugin/releases/latest) 下载 `batteryguard.koplugin-v1.1.0.zip`。
2. 解压出 `batteryguard.koplugin` 文件夹，放到 Kindle 的：
   ```text
   /Internal Storage/koreader/plugins/batteryguard.koplugin/
   ```
3. 重启 **KOReader** 即可。

### 方式二：Git Clone
```sh
cd /mnt/us/koreader/plugins
git clone https://github.com/daylight555/batteryguard.koplugin.git
```

## 菜单说明

打开 **KOReader → 顶部工具（扳手图标）→ 电池管理与寿命**：

| 菜单项 | 说明 |
| :--- | :--- |
| **电池健康与实时状态** | 查看健康度 `% / mAh`、循环次数、压力警告、电压、实时电流与功率、温度、供电来源、限充状态、节点值及后台状态；点底部行可刷新。 |
| **启用充电上限养护** | 总开关（默认 **开启**）。 |
| **停充上限 (80%)** | 可调范围 `50%–95%`（步长 `5%`）。 |
| **复充下限 / 迟滞 (75%)** | 可调范围 `40%` 至 `上限 - 5%`（步长 `5%`）。 |
| **本次临时充满至 100%** | 临时取消上限，拔线后自动重置回养护模式。 |
| **硬件安全慢充模式** | 控制硬件 `battery_safe_charging` 开关。 |
| **退出 KOReader 后后台继续管充电** | **默认关闭**；开启后退出 KOReader 也会在后台继续执行限充。 |
| **立即执行检测并查看电流** | 立即应用规则并弹窗显示实时电流与电压（用于实测停充后电流是否降至 `~0 mA`）。 |
| **电池健康历史记录** | 查看历史快照（保存在 `koreader/settings/batteryguard_history.csv`），支持手动记录。 |
| **界面语言 (Language)** | 切换 `跟随系统 / 简体中文 / English`。 |
| **一键恢复正常充电** | 关闭限充与后台接管，立即恢复默认 100% 充电。 |

## 安全兜底机制

- **低电保护**：电量低于 **20%** 时强制恢复充电（`charging=1`）。
- **退出恢复**：未开启后台接管时，退出 KOReader 自动恢复 `charging=1`。
- **信号捕获**：停止 `bg_daemon.sh` 时捕获 `INT`/`TERM`/`HUP` 自动恢复 `charging=1`。
- **拔线复位**：拔掉充电器后自动恢复 `charging=1` 并清除「临时充满 100%」标记。

## 免责声明

本插件直接读写越狱设备的 Linux 电源驱动 `sysfs` 节点（`charging`、`battery_safe_charging`），请自行评估并承担使用风险。

## 开源协议

[MIT](LICENSE)
