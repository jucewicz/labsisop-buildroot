#!/bin/sh
#
# monitor.sh [intervalo_s]
#
# Imprime em CSV, a cada intervalo, a memoria do sistema e a pressao de
# memoria (PSI). Funciona no Linux e no Android (adb shell): usa so
# /proc/uptime, /proc/meminfo e /proc/pressure/memory.
#

INTERVALO=${1:-1}

echo "uptime_s,MemFree_kB,MemAvailable_kB,SwapTotal_kB,SwapFree_kB,Committed_AS_kB,psi_some_avg10,psi_full_avg10"
while :; do
	up=$(cut -d' ' -f1 /proc/uptime)
	mem=$(awk '/^(MemFree|MemAvailable|SwapTotal|SwapFree|Committed_AS):/ { printf "%s,", $2 }' /proc/meminfo)
	psi=$(awk '/^some/ { split($2, a, "="); s = a[2] }
		   /^full/ { split($2, a, "="); f = a[2] }
		   END     { printf "%s,%s", s, f }' /proc/pressure/memory 2>/dev/null)
	echo "$up,$mem$psi"
	sleep "$INTERVALO"
done
