# Framebuffer, Connector Types, and Displays Guide on macOS (AMD Radeon)

This guide explains how to identify which physical port (Framebuffer) on your AMD graphics card each display is using in macOS, what connector type is currently assigned to it, and what hexadecimal value it needs to be configured properly (for example, in OpenCore / WhateverGreen).

---

## 1. Quick Diagnostic Command

Run this command in **Terminal** to list the active Framebuffers (`@0` to `@5`), their current connector type, and the identifier of the connected display:

```bash
for i in {0..5}; do
  echo "=== Framebuffer @${i} ==="
  ioreg -r -n "ATY,AMD,RadeonFramebuffer@${i}" -l | grep -E "connector-type|port-number|IODisplayName|display0|name"
  echo ""
done
```

---

## 2. Reference Table: Connector Types

The value returned by `ioreg` under `connector-type` is in **decimal** format. Use this table to translate it into the actual connection type and its required **hexadecimal (Little Endian)** value for *DeviceProperties* patches:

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

### Step-by-step analysis:

1. **Display identification:**
   * The codes `220e-3545` and `22f0-3320` correspond to the hexadecimal **Vendor ID** and **Product ID** of your displays (for example, *HP 24fw* and *HP 24es*). You can verify which code belongs to each monitor in *System Information > Graphics/Displays* or by running `ioreg -lw0 | grep IODisplayPrefsKey`.

2. **Current state vs. Required fix:**
   * **Framebuffer `@2` (`AppleDisplay-220e-3545` / HP 24fw):** Currently reports `1024` (HDMI). If this display is physically connected via DisplayPort, you must force the connector to **`<00 08 00 00>`** (`2048`).
   * **Framebuffer `@3` (`AppleDisplay-22f0-3320` / HP 24es):** Currently reports `2048` (DisplayPort). If this display is physically connected via HDMI (or you need to enable HDMI audio), you must force the connector to **`<00 04 00 00>`** (`1024`).

> **Note on index numbering:** In `ioreg`, Framebuffers usually start at `@0`, whereas in some tools or *WhateverGreen* patches (`framebuffer-conX-type`), index `con0` corresponds to `@0`, `con1` to `@1`, `con2` to `@2`, and so on. Always double-check the associated `port-number` before applying the patch.

---

## 4. Visual Terminal Script (Quick Alternative)

To avoid cross-referencing data manually without relying on Hackintool's UI, you can save and run this Bash script to display a clean table directly in your Terminal:

```bash
#!/bin/bash
printf "%-15s %-12s %-18s %-25s\n" "FRAMEBUFFER" "PORT-NUM" "CURRENT CONNECTOR" "DETECTED DISPLAY"
printf "%-15s %-12s %-18s %-25s\n" "-----------" "--------" "-----------------" "----------------"

for i in {0..5}; do
  DATA=\((ioreg -r -n "ATY,AMD,RadeonFramebuffer@\){i}" -l)
  if [ -n "\$DATA" ]; then
    CONN=(echo "DATA" | grep '"connector-type"' | awk -F'= ' '{print \$2}' | tr -d ' ')
    PORT=(echo "DATA" | grep '"port-number"' | awk -F'= ' '{print \$2}' | tr -d ' ')
    DISP=(echo "DATA" | grep -o 'AppleDisplay-[a-zA-Z0-9-]*' | head -n 1)
    
    case "\$CONN" in
      2) TYPE="LVDS (<02000000>)" ;;
      4) TYPE="DVI (<04000000>)" ;;
      1024) TYPE="HDMI (<00040000>)" ;;
      2048) TYPE="DP (<00080000>)" ;;
      *) TYPE="Other (\$CONN)" ;;
    esac
    
    [ -z "\$DISP" ] && DISP="No display"
    printf "%-15s %-12s %-18s %-25s\n" "@i" "{PORT:-N/A}" "TYPE" "DISP"
  fi
done
```

