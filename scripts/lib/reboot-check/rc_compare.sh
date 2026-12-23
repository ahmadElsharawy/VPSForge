#!/bin/bash
# Show the lines that are only in the saved state (gone) and only in the new one (new). Returns 1 when any.
#   rc_compare <saved> <now>
rc_compare() {
  local gone new
  gone=$(LC_ALL=C comm -23 "$1" "$2")
  new=$(LC_ALL=C comm -13 "$1" "$2")
  if [ -z "$gone" ] && [ -z "$new" ]; then
    echo "OK: nothing differs from before the reboot ($(wc -l < "$2" | tr -d ' ') lines)."
    return 0
  fi
  [ -z "$gone" ] || { echo "GONE or changed since before (-):"; sed 's/^/- /' <<< "$gone"; }
  [ -z "$new" ] || { echo "NEW or changed now (+):"; sed 's/^/+ /' <<< "$new"; }
  return 1
}
