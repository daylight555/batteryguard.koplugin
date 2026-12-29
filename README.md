# Battery Guard (`batteryguard.koplugin`)

**English** | [简体中文](README_zh.md)

A self-contained **KOReader** plugin that brings **laptop-style battery conservation (80% bypass charge limit)** and **hardware battery health / cycle monitoring** to jailbroken Kindles powered by the **ROHM BD71828** PMIC (`bd71827_bat`).

## Features

- **Laptop-Style Charge Limiter**: Stops charging at your configured upper limit (default **80%**) by toggling `/sys/class/power_supply/bd71827_bat/charging` to `0` (external power bypass), and resumes below the hysteresis threshold (default **75%**).
- **Wired & Wireless Support**: Detects both USB-C (`bd71827_ac/online`) and Qi wireless charging (`Wireless/online`).
- **One-Time 100% Top-Up**: Charge fully before a trip; automatically resets back to conservation mode once unplugged.
- **Hardware Safe Charging Toggle**: Controls the PMIC's native `battery_safe_charging` attribute directly.
- **Foreground-Only by Default**: Runs purely in Lua inside KOReader (30-second timer **only** while plugged in; zero extra battery drain unplugged; automatically restores `charging=1` on exit).
- **Optional Background Daemon**: Toggle **Keep Managing in Background on Exit** (default **OFF**) to hand off limit enforcement to an event-driven `lipc-wait-event` daemon (`bg_daemon.sh`) even after closing KOReader.
- **Real Hardware Health & Telemetry**: Displays battery health percentage (`charge_full / charge_full_design` in mAh), hardware `battery_cycle` count, stress flag, live voltage (V), current (mA), power (W), and temperature (°C), plus periodic health snapshot history.
- **Top-Level Tools Menu**: Placed directly under **Tools** (`sorting_hint = "tools"`), alongside **More tools** — no extra sub-navigation.
- **Bilingual (EN / 简体中文)**: Automatically follows KOReader's UI language, with a manual selector (**Auto / 简体中文 / English**) inside the plugin menu.

## Supported Hardware

Tested on:
- **Kindle Paperwhite 12th Gen Signature Edition** (`MT8113 Bellatrix`, Firmware `5.17.1.0.4`, Linux `5.15.41-lab126`)

Expected to work on other jailbroken Kindles exposing `/sys/class/power_supply/bd71827_bat/charging` (such as Paperwhite 11th Gen). On unsupported devices, the plugin fails gracefully and shows a clear notice without crashing.

## Installation

### Option 1: Download Release ZIP (Recommended)
1. Download the latest `batteryguard.koplugin-v1.1.0.zip` from the [Latest Release](https://github.com/daylight555/batteryguard.koplugin/releases/latest) page.
2. Extract the `batteryguard.koplugin` folder into your Kindle's:
   ```text
   /Internal Storage/koreader/plugins/batteryguard.koplugin/
   ```
3. Restart **KOReader**.

### Option 2: Git Clone
```sh
cd /mnt/us/koreader/plugins
git clone https://github.com/daylight555/batteryguard.koplugin.git
```

## Usage

Open **KOReader → Top Menu → Tools (wrench icon) → Battery Guard**:

| Menu Item | Description |
| :--- | :--- |
| **Battery Health & Live Status** | Shows health %, mAh, cycle count, condition/stress, voltage, live mA & W, temp, source, limiter state, sysfs nodes, and background status. Tap the bottom row to refresh. |
| **Enable Charge Limit** | Master toggle (default: **ON**). |
| **Stop Charging At (80%)** | Adjustable `50%–95%` (step `5%`). |
| **Resume Charging At (75%)** | Adjustable `40%` to `Stop Limit - 5%` (step `5%`). |
| **Top Up to 100% Once** | Temporarily bypasses the limit until unplugged. |
| **Hardware Safe Charging** | Toggles `battery_safe_charging`. |
| **Keep Managing in Background on Exit** | Default **OFF**. When **ON**, launches `bg_daemon.sh` so limits persist after exiting KOReader. |
| **Check & Apply Now (Live Current)** | Applies rules immediately and displays live current/voltage in a popup (handy for verifying bypass `~0 mA` when paused). |
| **Battery Health History** | Lists logged health snapshots (`koreader/settings/batteryguard_history.csv`) with a manual snapshot trigger. |
| **Language (界面语言)** | Switch between `Auto`, `简体中文`, and `English`. |
| **Restore Normal 100% Charging** | Disables limiting and background takeover and immediately writes `charging=1`. |

## Safety Failsafes

- **Low-battery failsafe**: Charging is forced ON (`charging=1`) whenever battery level drops below **20%**.
- **Clean exit**: When background mode is OFF (default), exiting KOReader automatically writes `charging=1`.
- **Daemon cleanup**: Stopping `bg_daemon.sh` traps `INT`/`TERM`/`HUP` and restores `charging=1`.
- **Unplug auto-restore**: Unplugging resets `charging=1` and clears any active one-time 100% top-up.

## Disclaimer

This plugin writes to kernel power-supply sysfs attributes (`charging`, `battery_safe_charging`) on rooted/jailbroken devices. Use at your own risk.

## License

[MIT](LICENSE)
