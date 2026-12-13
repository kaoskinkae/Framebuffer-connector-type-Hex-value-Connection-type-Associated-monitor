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
