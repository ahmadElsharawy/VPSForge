#!/bin/bash
# Temporarily permit direct traffic between the VPN VPS and the client and third test containers.
iso_open()  { local o; for o in "$CIP" "$XIP"; do iptables -I FORWARD 1 -s "$o" -d "$SIP" -j ACCEPT; iptables -I FORWARD 1 -s "$SIP" -d "$o" -j ACCEPT; done; }
