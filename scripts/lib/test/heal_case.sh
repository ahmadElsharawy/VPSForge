#!/bin/bash
# Run the real self-heal part of check.sh with a fake `ip` (wg0 up or down) and a fake wg_apply.sh. Prints "applied" or "none".
#   heal_case <up|down> <check.sh argument or -> <WG_PORT or ->
heal_case() {
  local st="$1" arg="$2" port="$3" d flags
  d=$(mktemp -d)
  vpn_guest_check_script | sed "s#^D=/etc/vpsforge-vpn#D=$d#" > "$d/check.sh"
  printf '#!/bin/sh\ntouch "%s/applied"\n' "$d" > "$d/wg_apply.sh"
  mkdir "$d/bin"
  if [ "$st" = up ]; then flags='<POINTOPOINT,NOARP,UP,LOWER_UP>'; else flags='<POINTOPOINT,NOARP>'; fi
  printf '#!/bin/sh\necho "5: wg0: %s mtu 1340 state X"\n' "$flags" > "$d/bin/ip"
  chmod +x "$d/bin/ip"
  [ "$arg" = - ] && arg=""
  [ "$port" = - ] && port=""
  ( cd "$d" && PATH="$d/bin:$PATH" WG_PORT="$port" AWG_PORT="" sh check.sh $arg >/dev/null 2>&1 )
  if [ -e "$d/applied" ]; then echo applied; else echo none; fi
  rm -rf "$d"
}
