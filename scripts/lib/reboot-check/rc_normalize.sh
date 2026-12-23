#!/bin/bash
# Drop what differs from one run to the next without anything being wrong (queue handle numbers, reference
# counts, packet counters, extra spaces), then sort so two runs can be compared line by line.
rc_normalize() {
  sed -e 's/[[:space:]]\{1,\}/ /g' -e 's/^ //' -e 's/ $//' \
    -e 's/\(qdisc [a-z_0-9]*\) [0-9a-f]*:/\1/' -e 's/ refcnt [0-9]*//' \
    -e 's/ parent [0-9a-f]*:\([0-9a-f]*\)/ parent :\1/' \
    -e 's/counter packets [0-9]* bytes [0-9]*/counter/' \
    | awk 'NF > 1' | LC_ALL=C sort
}
