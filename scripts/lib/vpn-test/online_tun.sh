#!/bin/bash
# Test internet connectivity through a tunnel interface (wgt, awgt) of the device VPS: a plain HTTP request to 1.1.1.1.
online_tun() { in_c "curl -4 -sS -m 12 --interface $1 -o /dev/null http://1.1.1.1/"; }
