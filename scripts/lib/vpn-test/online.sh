#!/bin/bash
# Test internet connectivity through the local SOCKS5 proxy in client container (Reality, port 1080).
online() { online_via 1080; }
