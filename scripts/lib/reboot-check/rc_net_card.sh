#!/bin/bash
# State of the server's network card(s) on the default route: queues and their CPU spread, queue discipline,
# offloads, ring and channel sizes.
rc_net_card() {
  local sys="${RC_SYS:-/sys}" i q
  for i in $( { ip -4 route show default; ip -6 route show default; } 2>/dev/null \
      | awk '{ for (k = 1; k < NF; k++) if ($k == "dev") print $(k + 1) }' | sort -u); do
    {
      echo "mtu $(cat "$sys/class/net/$i/mtu" 2>/dev/null)"
      echo "tx_queue_len $(cat "$sys/class/net/$i/tx_queue_len" 2>/dev/null)"
      for q in "$sys/class/net/$i/queues"/*; do
        [ -d "$q" ] || continue
        echo "queue-dir ${q##*/} rps=$(cat "$q/rps_cpus" 2>/dev/null) xps=$(cat "$q/xps_cpus" 2>/dev/null)"
      done
      tc qdisc show dev "$i" 2>/dev/null
      if command -v ethtool >/dev/null 2>&1; then
        ethtool -k "$i" 2>/dev/null | grep -E ': (on|off)' | sed 's/^/offload /'
        ethtool -g "$i" 2>/dev/null | sed 's/^/ring /'
        ethtool -l "$i" 2>/dev/null | sed 's/^/channels /'
      fi
    } | awk '{ print NR "\t" $0 }' | awk -F'\t' '
      # ring and channel output repeats its labels under two headings: keep the heading in each line
      /(ring|channels) (Pre-set|Current)/ { head = ($2 ~ /Pre-set/) ? "max" : "now" }
      /(ring|channels) / { split($2, w, " "); if ($2 ~ /Pre-set|Current|parameters for/) next; sub(/^(ring|channels) /, w[1] " " head " ", $2) }
      { print $2 }' | sed "s/^/card $i| /"
  done
}
