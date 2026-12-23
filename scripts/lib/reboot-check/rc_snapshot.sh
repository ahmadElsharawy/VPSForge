#!/bin/bash
# Print the whole state (server, network card, every VPS), one sorted "where| what" line each.
rc_snapshot() {
  { rc_host; rc_net_card; rc_vpss; } | rc_normalize
}
