#!/bin/sh
#
# e2_android.sh <pasta_saida>
#
# E2 no Android (roda no Mac, via adb): overcommit_test com a configuracao
# padrao do Android (overcommit_memory=1) e, depois, com o modo estrito (2).
# Ao final reinicia o emulador para desfazer a mudanca.
#

OUT=${1:?uso: e2_android.sh <pasta_saida>}
export PATH=$HOME/Library/Android/sdk/platform-tools:$PATH
DIR=/data/local/tmp/mem
mkdir -p "$OUT"
adb root >/dev/null; adb wait-for-device

o="$OUT/e2_overcommit_padrao.txt"
adb shell "cat /proc/sys/vm/overcommit_memory /proc/sys/vm/max_map_count; grep -E 'CommitLimit|Committed_AS' /proc/meminfo" > "$o"
for n in 1 2 3; do
	adb shell "dmesg -C"
	adb logcat -c
	r=$(adb shell "cd $DIR && echo 0 > /proc/self/oom_score_adj && ./overcommit_test > oc.log 2>&1; echo status=\$?; tail -1 oc.log" | tr '\r\n' '  ')
	echo "execucao $n: $r" >> "$o"
	adb shell "dmesg | grep -E 'Killed process'" >> "$o"
	echo "  mortes pelo lmkd: $(adb logcat -d | grep -c 'lowmemorykiller: Kill')" >> "$o"
	sleep 20
done

o="$OUT/e2_overcommit_modo2.txt"
adb shell "echo 2 > /proc/sys/vm/overcommit_memory; cat /proc/sys/vm/overcommit_memory; grep -E 'CommitLimit|Committed_AS' /proc/meminfo" > "$o"
for n in 1 2 3; do
	adb shell "dmesg -C"
	r=$(adb shell "cd $DIR && ./overcommit_test 2>&1 | tail -1; ./oom_test 2>&1 | tail -1" | tr '\r\n' '  ')
	echo "execucao $n: $r" >> "$o"
	echo "  mortes no dmesg: $(adb shell "dmesg | grep -c 'Killed process'" | tr -d '\r')" >> "$o"
done
adb shell "echo 1 > /proc/sys/vm/overcommit_memory"
echo "restaurado: $(adb shell cat /proc/sys/vm/overcommit_memory | tr -d '\r')" >> "$o"
cat "$OUT"/e2_*.txt
