#!/bin/sh
#
# e1.sh <pasta_saida> [MiB_por_vitima] [num_vitimas] [oom_score_adj_vitimas]
#
# Experimento E1 (Linux): o que acontece quando a RAM acaba?
#   1. inicia o monitor de memoria;
#   2. inicia algumas "vitimas" que seguram memoria e ficam paradas
#      (opcionalmente com um oom_score_adj, como o Android faz com apps em cache);
#   3. anota o oom_score de cada processo;
#   4. roda o oom_test ate o sistema matar alguem;
#   5. guarda quem sobreviveu e o log do kernel.
#
# Rodar como root, dentro da pasta onde estao oom_test e monitor.sh.
#

OUT=${1:?uso: e1.sh <pasta_saida> [MiB_por_vitima] [num_vitimas] [oom_score_adj_vitimas]}
MIB=${2:-300}
NV=${3:-3}
ADJ=${4:-0}

mkdir -p "$OUT"
dmesg -C

./monitor.sh 1 > "$OUT/mem.csv" &
MON=$!
sleep 3

for i in $(seq 1 "$NV"); do
	./oom_test "$MIB" > "$OUT/vitima$i.log" 2>&1 &
	echo "$ADJ" > /proc/$!/oom_score_adj
done
sleep 20	# tempo para as vitimas terminarem de alocar

echo "pid oom_score oom_score_adj rss_kB comando" > "$OUT/oom_scores.txt"
for p in $(pgrep -x oom_test); do
	echo "$p $(cat /proc/$p/oom_score) $(cat /proc/$p/oom_score_adj)" \
	     "$(awk '/^VmRSS/ { print $2 }' /proc/$p/status) $(cat /proc/$p/cmdline | tr '\0' ' ')"
done >> "$OUT/oom_scores.txt"

echo "inicio do oom_test: uptime $(cut -d' ' -f1 /proc/uptime)" > "$OUT/eventos.txt"
./oom_test > "$OUT/oom_test.log" 2>&1
echo "oom_test terminou: status $? uptime $(cut -d' ' -f1 /proc/uptime)" >> "$OUT/eventos.txt"
sleep 5

echo "sobreviventes:" >> "$OUT/eventos.txt"
pgrep -ax oom_test >> "$OUT/eventos.txt"

kill "$MON"
pkill -x oom_test
dmesg > "$OUT/dmesg.txt"
echo "pronto: $OUT"
