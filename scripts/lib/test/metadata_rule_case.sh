#!/bin/bash
# Run the real setup_inter_vps_isolation with a fake iptables that keeps each chain in a file, and print what
# FORWARD looks like: "<line of the metadata DROP> <how many copies>" for IPv4, then the same for IPv6.
#   metadata_rule_case fresh|again|old   (old: a server whose DROP was left below the ACCEPTs)
metadata_rule_case() {
  local d state="$1" accept="-i incusbr0 ! -o incusbr0 -j ACCEPT"
  d=$(mktemp -d)
  (
    NETWORK_PREFIX=10.0.0; INCUS_GATEWAY=10.0.0.1
    # one rule per line; a delete removes the first match only, as the real program does
    fake_tables() {
      local f="$d/$1" table=filter op chain pos=1 n; shift
      [ "$1" != -t ] || { table="$2"; shift 2; }
      op="$1"; chain="$2"; shift 2; f="$f-$table-$chain"; touch "$f"
      [ "$op" != -I ] || { pos="$1"; shift; }
      n=$(grep -nxF -m1 -e "$*" "$f" | cut -d: -f1)
      case "$op" in
        -C) [ -n "$n" ] ;;
        -D) [ -n "$n" ] && sed -i "${n}d" "$f" ;;
        -A) echo "$*" >> "$f" ;;
        -I) { head -n $((pos - 1)) "$f"; echo "$*"; tail -n +"$pos" "$f"; } > "$f.new"; mv "$f.new" "$f" ;;
      esac
    }
    iptables() { fake_tables v4 "$@"; }
    ip6tables() { fake_tables v6 "$@"; }
    modprobe() { :; }; sysctl() { :; }; incus() { :; }; save_iptables() { :; }
    if [ "$state" = old ]; then
      printf '%s\n' "$accept" "-i incusbr0 -d 169.254.169.254 -j DROP" "-i incusbr0 -d 169.254.169.254 -j DROP" > "$d/v4-filter-FORWARD"
      printf '%s\n' "-j ACCEPT" "-i incusbr0 -d fd00:ec2::254 -j DROP" > "$d/v6-filter-FORWARD"
    fi
    setup_inter_vps_isolation
    [ "$state" != again ] || { setup_inter_vps_isolation; setup_inter_vps_isolation; }
  ) >/dev/null 2>&1
  grep -qxF -e "$accept" "$d/v4-filter-FORWARD" || echo "no ACCEPT rule"
  echo "$(grep -nF 169.254.169.254 "$d/v4-filter-FORWARD" | head -1 | cut -d: -f1) $(grep -cF 169.254.169.254 "$d/v4-filter-FORWARD")" \
       "$(grep -nF fd00:ec2::254 "$d/v6-filter-FORWARD" | head -1 | cut -d: -f1) $(grep -cF fd00:ec2::254 "$d/v6-filter-FORWARD")"
  rm -rf "$d"
}
