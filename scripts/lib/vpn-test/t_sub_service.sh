#!/bin/bash
# Check that the test VPN's subscription web server runs.
# the subscription server runs inside the VPN VPS (the host runs no VPN service)
t_sub_service() { incus exec "$S" -- systemctl is-active --quiet "vpsforge-vpnsub-$PORT"; }
