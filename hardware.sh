#!/usr/bin/env bash
# Print which packages/*.txt lists apply to this machine, one per line.
set -euo pipefail

echo common

case $(grep -m1 vendor_id /proc/cpuinfo) in
  *AuthenticAMD*) echo amd-cpu ;;
  *GenuineIntel*) echo intel-cpu ;;
esac

laptop=false
case $(cat /sys/class/dmi/id/chassis_type 2>/dev/null) in
  8|9|10|14|30|31|32) laptop=true; echo laptop ;;
esac

# PCI class 03 is display
vendors=$(for d in /sys/bus/pci/devices/*; do
  [[ $(<"$d/class") == 0x03* ]] && cat "$d/vendor"; done || true)
nvidia=false
[[ $vendors == *0x10de* ]] && { nvidia=true; echo nvidia; }
# A desktop with an NVIDIA card doesn't use the graphics built into its CPU
if ! $nvidia || $laptop; then
  [[ $vendors == *0x1002* ]] && echo amd-gpu
  [[ $vendors == *0x8086* ]] && echo intel-gpu
fi
exit 0
