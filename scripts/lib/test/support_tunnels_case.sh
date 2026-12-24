#!/bin/bash
# Offline test: one support tunnel per router. Taken ports are skipped, every port gets its own login and key,
# and the key of one port is written with a rule that opens only that port.
support_tunnels_case() {
  local d out
  d=$(mktemp -d)
  out=$(
    PORT_FORWARD_RULES_FILE="$d/rules"; echo 'tcp|0.0.0.0|8083|10.0.0.9|80' > "$d/rules"
    list_vps_listening_ports() { echo 8081; }
    get_vps_saved_port() { echo 9001; }
    tunnel_get_records() { echo '8080|3000|8080||active'; }
    port_forward_host_conflict() { [ "$1" != 8084 ]; }
    tunnel_access_remove() { :; }
    tunnel_create() { [ "$2" != "${BAD:-}" ] && echo "$2 $3 $4" >> "$d/made"; }
    tunnel_support_add v1 8080 3; echo "rc=$?"
    BAD=8082 tunnel_support_add v1 8080 1; echo "rc=$?"
  )
  t "support tunnels: taken ports are skipped, a failure is reported" "OK 8082 OK 8085 OK 8086 rc=0 FAIL 8082 rc=1" "$(tr '\n' ' ' <<< "$out" | sed 's/ $//')"
  t "support tunnels: each one carries the router's SSH port" "8082 22 8082" "$(head -n 1 "$d/made")"
  (
    . "$LIB_DIR/core/proxy/tunnel/tunnel_access_prepare.sh"   # an earlier test replaced it
    # the real tunnel_access_prepare with an `incus` that keeps what it is given, per port
    _tunnel_access_configure_sshd() { :; }
    incus() {
      local port="" pub="" a
      for a in "$@"; do case "$a" in TPORT=*) port="${a#TPORT=}" ;; TPUB=*) pub="${a#TPUB=}" ;; esac; done
      case "$*" in
        *'.key"; rm -f'*) cat > "$d/$port.key" ;;
        *'cat "/etc/vpsforge-tunnel/$TPORT.key"'*) cat "$d/$port.key" 2>/dev/null ;;
        *permitlisten*) cat >/dev/null; echo "$pub" > "$d/$port.pub"; printf '%s\n' "$*" > "$d/$port.cmd" ;;
        *) cat >/dev/null ;;
      esac
    }
    tunnel_access_prepare v1 1.2.3.4 9001 8082 22 && echo "$TUNNEL_ACCESS_USER" >> "$d/users"
    tunnel_access_prepare v1 1.2.3.4 9001 8085 22 && echo "$TUNNEL_ACCESS_USER" >> "$d/users"
    cp "$d/8082.pub" "$d/first.pub"
    tunnel_access_prepare v1 1.2.3.4 9001 8082 22
  ) >/dev/null 2>&1
  t "support tunnels: a login for each router" "vftun8082 vftun8085" "$(tr '\n' ' ' < "$d/users" | sed 's/ $//')"
  t "support tunnels: a different key for each router" "differ" "$([ -s "$d/8082.pub" ] && [ -s "$d/8085.pub" ] && { cut -d' ' -f2 "$d/8082.pub" | grep -qxF "$(cut -d' ' -f2 "$d/8085.pub")" && echo same || echo differ; })"
  t "support tunnels: asking again keeps the router's key" "same" "$(cmp -s <(cut -d' ' -f1,2 "$d/first.pub") <(cut -d' ' -f1,2 "$d/8082.pub") && echo same)"
  t "support tunnels: the key opens its own port only" 1 "$(grep -c 'restrict,port-forwarding,permitlisten=.*0.0.0.0:%s.*permitopen=.*command=.*TPORT' "$d/8082.cmd")"
  rm -rf "$d"
}
