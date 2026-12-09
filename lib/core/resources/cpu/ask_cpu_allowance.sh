#!/bin/bash
# Asks for CPU usage cap percentage (1-100, 0=Back). Sets CPU_ALLOWANCE_RESULT.
# A cap under 10% makes a VPS crawl (creating one took an hour at 1%), so it needs a
# confirmation and is never remembered as the next default.
ask_cpu_allowance() {
  local target="${1:-}" default val sure
  default=$(pref_get cpu_allowance 70)
  is_valid_cpu_allowance "$default" && [ "$default" -ge 10 ] || default=70
  while :; do
    read -r -p "CPU usage cap in percent (1-100) [Enter=$default]: " val
    [ "$val" = "0" ] && return 1
    val="${val:-$default}"
    if ! is_valid_cpu_allowance "$val"; then
      echo "ERROR: CPU usage cap must be a whole number between 1 and 100."
      continue
    fi
    if [ "$val" -lt 10 ]; then
      echo "WARNING: ${val}% is a percent of one core, not a number of cores. The VPS will be very slow."
      read -r -p "Use ${val}% anyway? [y/N]: " sure
      [ "$sure" = "y" ] || [ "$sure" = "Y" ] || continue
    else
      pref_set cpu_allowance "$val"
    fi
    CPU_ALLOWANCE_RESULT="$val"
    return 0
  done
}
