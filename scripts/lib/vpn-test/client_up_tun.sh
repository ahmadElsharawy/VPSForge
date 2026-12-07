#!/bin/bash
# Bring up a WireGuard ("wg") or AmneziaWG ("awg") tunnel to the VPN VPS inside the device VPS, for the
# device $2, on interface wgt/awgt. Only the test targets are routed into it (not all traffic), straight to the
# VPS address and inner port. The client tools: wireguard-tools from apt, amneziawg-go and awg copied from the VPN VPS.
client_up_tun() {
  local kind="$1" conf ifn port addr t
  if [ "$kind" = wg ]; then ifn=wgt; port=$VPN_WG_INNER_PORT; conf=$(vpn_device_wg_conf "$S" "$2")
  else ifn=awgt; port=$VPN_AWG_INNER_PORT; conf=$(vpn_device_awg_conf "$S" "$2"); fi
  [ -n "$conf" ] || return 1
  addr=$(sed -n 's/^Address = //p' <<< "$conf"); addr="${addr%%/*}"
  sed -e '/^Address/d;/^DNS/d;/^MTU/d' -e "s#^Endpoint = .*#Endpoint = $SIP:$port#" <<< "$conf" | incus exec "$C" -- sh -c "cat > /root/$ifn.conf"
  if [ "$kind" = wg ]; then
    in_c 'command -v wg >/dev/null || (export DEBIAN_FRONTEND=noninteractive; apt-get -o Acquire::ForceIPv4=true install -y -qq --no-install-recommends wireguard-tools >/dev/null)' || return 1
    in_c 'ip link del wgt 2>/dev/null; ip link add wgt type wireguard && wg setconf wgt /root/wgt.conf' || return 1
  else
    if ! in_c 'test -x /usr/local/bin/awg && test -x /usr/local/bin/amneziawg-go'; then
      for t in awg amneziawg-go; do
        incus file pull "$S/usr/local/bin/$t" /tmp/vpnt-$t >/dev/null 2>&1 || return 1
        incus file push --mode 0755 /tmp/vpnt-$t "$C/usr/local/bin/$t" >/dev/null 2>&1; rm -f /tmp/vpnt-$t
      done
    fi
    incus config device get "$C" vpnt-tun type >/dev/null 2>&1 || incus config device add "$C" vpnt-tun unix-char source=/dev/net/tun path=/dev/net/tun >/dev/null 2>&1
    in_c 'pkill -x amneziawg-go; sleep 1; ip link del awgt 2>/dev/null; mkdir -p /var/run/amneziawg; /usr/local/bin/amneziawg-go awgt && /usr/local/bin/awg setconf awgt /root/awgt.conf' || return 1
  fi
  in_c "ip addr add $addr/32 dev $ifn && ip link set $ifn mtu 1340 up" || return 1
  for t in $XIP $INCUS_GATEWAY $HOSTIF $PUBLIC_IP 1.1.1.1; do in_c "ip route replace $t/32 dev $ifn" || return 1; done
  in_c "curl -4 -s -m 12 --interface $ifn -o /dev/null http://1.1.1.1/" >/dev/null 2>&1 || true   # first packet starts the handshake
}
