#!/bin/bash
# Test internet connectivity through one local SOCKS5 port of the device VPS (1080 Reality, 1081 HY2, 1082 TLS, 1083 sing-box).
# Up to 3 tries: the shared test server sometimes drops the first packets of a connection (also seen without any VPN).
online_via() { local i; for i in 1 2 3; do in_c "curl -4 -fsS -m 15 --socks5-hostname 127.0.0.1:$1 -o /dev/null https://github.com" && return 0; done; return 1; }
