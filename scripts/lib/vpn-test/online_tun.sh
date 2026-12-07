#!/bin/bash
# Test internet connectivity through a tunnel interface (wgt, awgt) of the device VPS: a plain HTTP request to 1.1.1.1.
# Up to 4 tries: the first packets of a userspace tunnel on a busy test server are sometimes lost.
online_tun() { local i; for i in 1 2 3 4; do in_c "curl -4 -sS -m 8 --interface $1 -o /dev/null http://1.1.1.1/" && return 0; done; return 1; }
