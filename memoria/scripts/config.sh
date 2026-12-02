#!/bin/sh
#
# config.sh: mostra a configuracao de memoria do sistema (experimento E0).
# Funciona no Linux e no Android (adb shell; alguns campos pedem adb root).
#

mostra() {
	printf '%-36s ' "$1"
	cat "$1" 2>/dev/null | tr '\n' ' ' || printf '(indisponivel)'
	echo
}

echo "== sistema"
uname -a
echo "pagina: $(getconf PAGESIZE 2>/dev/null || getconf PAGE_SIZE)"
grep -E '^(MemTotal|SwapTotal|CommitLimit)' /proc/meminfo

echo "== swap"
cat /proc/swaps

echo "== /proc/sys/vm"
for f in overcommit_memory overcommit_ratio overcommit_kbytes swappiness \
	 min_free_kbytes watermark_scale_factor max_map_count oom_kill_allocating_task \
	 panic_on_oom page-cluster; do
	mostra /proc/sys/vm/$f
done

echo "== zram"
for d in /sys/block/zram*; do
	[ -e "$d" ] || continue
	mostra "$d/disksize"
	mostra "$d/comp_algorithm"
	mostra "$d/mm_stat"
done

echo "== PSI de memoria"
cat /proc/pressure/memory 2>/dev/null || echo "(sem PSI)"
