#!/bin/sh
#
# procs.sh: lista os processos com o seu oom_score_adj e RSS, do maior adj
# para o menor (Linux e Android). No Android, adj alto = processo menos
# importante (ex.: 900+ = app em cache).
#

echo "oom_score_adj pid rss_kB nome"
for d in /proc/[0-9]*; do
	adj=$(cat "$d/oom_score_adj" 2>/dev/null) || continue
	rss=$(awk '/^VmRSS/ { print $2 }' "$d/status" 2>/dev/null)
	[ -n "$rss" ] || continue	# threads do kernel nao tem RSS
	nome=$(tr '\0' ' ' < "$d/cmdline" 2>/dev/null | cut -c1-60)
	echo "$adj ${d#/proc/} $rss $nome"
done | sort -rn
