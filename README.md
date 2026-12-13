# Mapping AMD Radeon displays to framebuffers in macOS

> **Original work and credits**
>
> **Apple** provides `ioreg`, which supplies the registry data used in this report. **Acidanthera** maintains [WhateverGreen](https://github.com/acidanthera/WhateverGreen). The [Bash report](./radeon-ports.sh) is a separate diagnostic example for this guide.

[![focus · AMD Radeon](https://img.shields.io/badge/focus-AMD%20Radeon-166b72?style=flat)](https://github.com/kaoskinkae/Framebuffer-connector-type-Hex-value-Connection-type-Associated-monitor#readme)

This guide explains how to identify which physical port (Framebuffer) on your AMD graphics card each display is using in macOS, what connector type is currently assigned to it, and what hexadecimal value it needs to be configured properly (for example, in OpenCore / WhateverGreen).

---

## Upstream releases · 2026-12-13

[acidanthera/WhateverGreen 1.7.1](https://github.com/acidanthera/WhateverGreen/releases/tag/1.7.1) is the graphics plugin reference. The connector report itself only reads IORegistry and does not require this download.

[Verified package names, authors and checksums](https://github.com/kaoskinkae/kaoskinkae/blob/main/KEXTS.md)

## 1. Quick Diagnostic Command

Run this command in **Terminal** to list the active Framebuffers (`@0` to `@5`), their current connector type, and the identifier of the connected display:

```bash
for i in {0..5}; do
  echo "=== Framebuffer @${i} ==="
  ioreg -r -n "ATY,AMD,RadeonFramebuffer@${i}" -l | grep -E "connector-type|port-number|AppleDisplay|IODisplayName|display0|name"
  echo ""
done
```

---

## 2. Reference Table: Connector Types

The value returned by `ioreg` under `connector-type` may appear as a decimal number or a byte sequence. Use this table to translate it into the actual connection type and its required **hexadecimal (Little Endian)** value for *DeviceProperties* patches:

| Decimal Value (`ioreg`) | Hexadecimal Value (`config.plist`) | Connector Type | Common Usage |
| :--- | :--- | :--- | :--- |
| `2` | `<02 00 00 00>` | **LVDS / eDP** | Internal laptop displays |
| `4` | `<04 00 00 00>` | **DVI-D** | Digital DVI (Single/Dual Link) |
| `16` | `<10 00 00 00>` | **VGA** | Legacy analog connection |
| `512` | `<00 02 00 00>` | **DVI-I** | DVI with both analog and digital support |
| `1024` | `<00 04 00 00>` | **HDMI** | Standard HDMI ports (requires this value for HDMI audio) |
| `2048` | `<00 08 00 00>` | **DisplayPort (DP)** | DisplayPort and USB-C / Thunderbolt ports |

---

## 3. Practical Interpretation Example

Suppose running the previous command returns the following output:

```text
=== Framebuffer @2 ===
  "connector-type" = 1024
  "AppleDisplay-220e-3545"

=== Framebuffer @3 ===
  "connector-type" = 2048
  "AppleDisplay-22f0-3320"
```

In this sample, `@2` reports HDMI and `@3` reports DisplayPort. Disconnect one monitor, repeat the query and compare the display IDs. Record the physical socket separately from the reported type. These values belong to the AMD example. Intel connector codes can differ.

## 4. Print a connector summary

Open [radeon-ports.sh](./radeon-ports.sh), download the raw file and run it from its folder in Terminal. The script reads IORegistry without modifying your configuration or requiring administrator privileges.

```bash
bash radeon-ports.sh
```

**Reading the output** — It checks the six example node names and prints the first display ID found per node. A missing ID can also mean the display uses a different naming scheme.

```bash
#!/bin/bash
printf '%-12s %-14s %-18s %s\n' FRAMEBUFFER PORT CONNECTOR DISPLAY
for i in {0..5}; do
  data=$(ioreg -r -n "ATY,AMD,RadeonFramebuffer@${i}" -l) || continue
  [ -n "$data" ] || continue
  conn=$(awk -F'= ' '/"connector-type"/ {gsub(/[[:space:]]/, "", $2); print tolower($2); exit}' <<< "$data")
  port=$(awk -F'= ' '/"port-number"/ {print $2; exit}' <<< "$data")
  display=$(grep -Eo 'AppleDisplay-[[:alnum:]-]+' <<< "$data" | head -n 1)
  case "$conn" in
    2|'<02000000>') type=LVDS ;;
    4|'<04000000>') type=DVI-D ;;
    16|'<10000000>') type=VGA ;;
    512|'<00020000>') type=DVI-I ;;
    1024|'<00040000>') type=HDMI ;;
    2048|'<00080000>') type=DisplayPort ;;
    *) type="Other (${conn:-unknown})" ;;
  esac
  printf '%-12s %-14s %-18s %s\n' "@$i" "${port:-N/A}" "$type" "${display:-No display ID}"
done
```

If only the header appears, inspect `ioreg -l | grep RadeonFramebuffer` and adapt the node names or index range to your GPU.

[![GitHub · kaoskinkae | YouTube · Hackintosh España — More than a club...](https://raw.githubusercontent.com/kaoskinkae/kaoskinkae/main/assets/signature.svg)](https://www.youtube.com/channel/UC9ZWGmlQehkUruNIhNRYwBw)
