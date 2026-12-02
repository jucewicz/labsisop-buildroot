#!/bin/sh
# Repeticao do passo 7.2 com overcommit_ratio=80 (saida direto no console).
cd /root/tut
dmesg -n 1
for r in 50 80; do
	echo 2 > /proc/sys/vm/overcommit_memory
	echo $r > /proc/sys/vm/overcommit_ratio
	echo "################ 4.1 sec7.2 (repeticao): overcommit_memory=2 ratio=$r ################"
	grep -E "CommitLimit|Committed_AS" /proc/meminfo
	./teste1 | tail -3
	./teste2 | tail -2
done
echo 0 > /proc/sys/vm/overcommit_memory; echo 50 > /proc/sys/vm/overcommit_ratio
