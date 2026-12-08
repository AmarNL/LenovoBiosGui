# LenovoBiosGui

> **Guide & Preview:** [amarnl.github.io/guides/lenovobiosgui.html](https://amarnl.github.io/guides/lenovobiosgui.html) · **Hub:** [amarnl.github.io](https://amarnl.github.io/)

Windows GUI tool (C# WinForms + PowerShell) to inspect, filter, and safely edit Lenovo BIOS/UEFI settings from Windows via `root\wmi` (`Lenovo_BiosSetting` and `Lenovo_GetBiosSelections`).

## Features

- Live search/filter across all BIOS/UEFI settings
- Automatically marks password-related and single-option settings as **read-only** for safety
- Both a compiled C# WinForms executable (`L1BiosSettings.exe` / `L1BiosGui.cs`) and a PowerShell GUI (`bios-settings-gui.ps1` + `Launch-BiosSettings.cmd`)
- Auto-elevates to Administrator when launched

## Files

| File | Purpose |
| :--- | :--- |
| `L1BiosGui.cs` | C# WinForms source code |
| `L1BiosSettings.exe` | Compiled Windows GUI executable (with `app.manifest`) |
| `app.manifest` | UAC Administrator elevation manifest |
| `bios-settings-gui.ps1` | PowerShell WinForms GUI version |
| `Launch-BiosSettings.cmd` | Quick launcher for the PowerShell GUI |

## Usage

Run `L1BiosSettings.exe` or `Launch-BiosSettings.cmd` as Administrator on a Lenovo ThinkPad/workstation, filter settings, adjust editable values, click **Apply**, and reboot for changes to take effect.
