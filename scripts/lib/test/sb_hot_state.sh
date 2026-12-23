#!/bin/bash
# Compare what the fake sing-box in folder $1 has loaded with devices.txt and the block rules. Prints "ok", or every
# problem: a device that is on and not loaded or blocked, or a loaded user that nobody holds but is not blocked.
sb_hot_state() {
  local d="$1" on name id slot uuid m tool bad=""
  on=$(awk -F'|' '$8 == "" || $8 == "on" { print $1 "|" $2 }' "$d/devices.txt")
  if [ -z "$on" ]; then
    [ -f "$d/running.json" ] || { echo ok; return; }
  elif [ ! -f "$d/running.json" ]; then
    echo "not running"; return
  fi
  while IFS='|' read -r name id; do
    [ -n "$id" ] || continue
    grep -q "\"uuid\":\"$id\"" "$d/running.json" || bad="$bad not-loaded:$name"
  done <<< "$on"
  while IFS='|' read -r slot uuid; do
    m=$((7700000 + slot))
    if grep -q "|$uuid\$" <<< "$on"; then
      grep -qs -e "--mark $m " "$d/ipt/iptables/filter/VPSF_SBB" && bad="$bad blocked-but-on:$uuid"
    elif ! grep -qxF "$uuid" "$d/sb_spares.txt"; then
      for tool in iptables ip6tables; do
        grep -qsxF -e "-m mark --mark $m -j REJECT" "$d/ipt/$tool/filter/VPSF_SBB" || bad="$bad open:$tool:$uuid"
        grep -qsxF -e "-p udp -m connmark --mark $m -j DROP" "$d/ipt/$tool/filter/VPSF_SBI" || bad="$bad udp-open:$tool:$uuid"
      done
    fi
  done < <(grep -o '"name":"u[0-9]*","uuid":"[^"]*"' "$d/running.json" | sed 's/"name":"u\([0-9]*\)","uuid":"\([^"]*\)"/\1|\2/' | sort -u)
  echo "${bad:-ok}"
}
