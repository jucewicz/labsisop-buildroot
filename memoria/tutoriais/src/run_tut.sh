#!/bin/sh
# Executa os passos dos tutoriais 4.1 e 4.2 e imprime tudo no console.
cd /root/tut
dmesg -n 1	# mensagens do kernel so via "dmesg", nao misturadas no console
s() { echo; echo "################ $* ################"; }
oom() {	# roda um teste de memoria e mostra so o fim da saida e o log do kernel
	dmesg -c >/dev/null
	./$1 > /tmp/$1.log 2>&1
	echo "status=$?"
	tail -3 /tmp/$1.log
	echo "--- dmesg:"
	dmesg | grep -E "invoked oom-killer|Out of memory|Killed process" | head -8
}

s "AMBIENTE"
uname -a; cat /proc/cmdline; getconf PAGESIZE 2>/dev/null

s "4.1 sec2: free"
free -m
s "4.1 sec3: /proc/meminfo"
cat /proc/meminfo
s "4.1 sec4: vmstat"
vmstat -s 2>/dev/null || vmstat
s "4.1 sec5: top (1 iteracao)"
top -b -n 1 | head -15
s "4.1 sec6.2: /proc/buddyinfo"
cat /proc/buddyinfo
s "4.1 sec6.6: /proc/slabinfo (inicio)"
head -25 /proc/slabinfo

s "4.1 sec7.1: teste1 (malloc sem escrever), overcommit_memory=$(cat /proc/sys/vm/overcommit_memory)"
oom teste1
s "4.1 sec7.1: teste2 (malloc + memset)"
oom teste2
s "4.1 sec7.1: teste3 (aloca tudo, usa depois)"
oom teste3
s "4.1: programa do professor (1 byte por pagina)"
oom professor

s "4.1 sec7.2: overcommit_memory=2, ratio=50"
echo 2 > /proc/sys/vm/overcommit_memory
grep -E "CommitLimit|Committed_AS" /proc/meminfo
oom teste1
oom teste2
s "4.1 sec7.2: overcommit_ratio=80"
echo 80 > /proc/sys/vm/overcommit_ratio
grep -E "CommitLimit|Committed_AS" /proc/meminfo
oom teste1
echo 50 > /proc/sys/vm/overcommit_ratio
echo 0 > /proc/sys/vm/overcommit_memory

s "4.1 sec7.3: pilha"
echo "ulimit -s: $(ulimit -s)"
./getstklim
(ulimit -s 10; ls / >/dev/null; echo "ls com pilha de 10 KiB: status=$?")
(ulimit -s 100; ./getstklim; ulimit -s 200; echo "aumentar o soft acima do hard (200 > 100): status=$?")
(ulimit -s unlimited; ./getstklim)

s "4.2 sec3: programa de segmentos (2 execucoes, para ver ASLR)"
cat /proc/sys/kernel/randomize_va_space
./seg > /tmp/seg1.log & P1=$!
sleep 2
cat /tmp/seg1.log
s "4.2 sec5: /proc/$P1/maps"
cat /proc/$P1/maps
s "4.2 sec4: modulo mem_exp (pid=$P1)"
dmesg -c >/dev/null
modprobe mem_exp pid=$P1 || insmod $(find /lib/modules -name mem_exp.ko) pid=$P1
rmmod mem_exp
dmesg
kill $P1
./seg > /tmp/seg2.log & P2=$!
sleep 2
s "4.2: segunda execucao do seg"
cat /tmp/seg2.log
kill $P2
