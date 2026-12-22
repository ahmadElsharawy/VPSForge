#!/bin/bash
# Run the real _ensure_host_zram, and the script it writes, with stub commands in a temp folder. Prints facts as key=value.
# zram_case MODE: install | nozram | run | guard
zram_case() {
  local mode=$1 d bin c
  d=$(mktemp -d); bin=$d/bin; mkdir -p "$bin" "$d/sys"
  export ZD=$d
  for c in systemctl mkswap sysctl; do
    printf '#!/bin/bash\necho "%s $*" >> "$ZD/log"\nexit 0\n' "$c" > "$bin/$c"
  done
  printf '#!/bin/bash\necho "modprobe $*" >> "$ZD/log"\n[ -e "$ZD/nozram" ] && exit 1\nexit 0\n' > "$bin/modprobe"
  printf '#!/bin/bash\ncase "$*" in *--show*) cat "$ZD/swapon.out" 2>/dev/null ;; *) echo "swapon $*" >> "$ZD/log" ;; esac\nexit 0\n' > "$bin/swapon"
  chmod +x "$bin"/*
  printf 'MemTotal:        4000000 kB\n' > "$d/meminfo"
  [ "$mode" = nozram ] && touch "$d/nozram" || mkdir -p "$d/sys/zram0"
  [ "$mode" = guard ] && echo "/dev/zram0" > "$d/swapon.out"
  (
    PATH="$bin:$PATH"; ZRAM_SCRIPT=$d/sbin/z.sh; ZRAM_UNIT=$d/unit/z.service; export ZRAM_SYS_DIR=$d/sys
    _ensure_host_zram >/dev/null 2>&1
    if [ -f "$ZRAM_SCRIPT" ]; then
      echo "script=yes"; [ -x "$ZRAM_SCRIPT" ] && echo "exec=yes"
      [ "$mode" = run ] || [ "$mode" = guard ] && { ZRAM_MEMINFO=$d/meminfo bash "$ZRAM_SCRIPT" >/dev/null 2>&1; echo "script_rc=$?"; }
    else
      echo "script=no"
    fi
    [ -f "$ZRAM_UNIT" ] && { echo "unit=yes"; grep -q "^ExecStart=$ZRAM_SCRIPT\$" "$ZRAM_UNIT" && echo "unit_execstart=ok"; grep -q '^WantedBy=multi-user.target' "$ZRAM_UNIT" && echo "unit_wantedby=ok"; } || echo "unit=no"
    grep -q '^systemctl enable --now vpsforge-zram.service' "$d/log" 2>/dev/null && echo "enabled=yes" || echo "enabled=no"
    echo "disksize=$(cat "$d/sys/zram0/disksize" 2>/dev/null)"
    echo "algo=$(cat "$d/sys/zram0/comp_algorithm" 2>/dev/null)"
    grep -q '^swapon -p 100 /dev/zram0' "$d/log" 2>/dev/null && echo "swapon=yes" || echo "swapon=no"
    grep -q '^mkswap /dev/zram0' "$d/log" 2>/dev/null && echo "mkswap=yes" || echo "mkswap=no"
    grep -q '^sysctl -q -w vm.page-cluster=0' "$d/log" 2>/dev/null && echo "pagecluster=yes" || echo "pagecluster=no"
  )
  rm -rf "$d"
}
