#!/bin/bash
# Remove temporary firewall rules permitting container-to-container traffic.
iso_close() { local o; for o in "$CIP" "$XIP"; do [ -n "$o" ] || continue; while iptables -D FORWARD -s "$o" -d "$SIP" -j ACCEPT 2>/dev/null; do :; done; while iptables -D FORWARD -s "$SIP" -d "$o" -j ACCEPT 2>/dev/null; do :; done; done; }
