#!/bin/sh
#
# e1_android.sh <pasta_saida>
#
# Experimento E1 no Android. Roda NO MAC (ou em qualquer host com adb) e
# controla o emulador:
#   1. abre alguns apps e volta para a tela inicial (eles viram "cache");
#   2. salva a configuracao e a lista de processos com oom_score_adj;
#   3. inicia o monitor de memoria no aparelho;
#   4. roda o oom_test ate alguem ser morto;
#   5. traz de volta os logs do lmkd (logcat) e do kernel (dmesg).
#
# Pre-requisitos: emulador ligado com imagem "Google APIs" (permite adb root)
# e os binarios oom_test e overcommit_test compilados com o NDK em ../android-bin/.
#
# Apps abertos: variavel APPS (pacotes separados por espaco). Os que nao
# existirem na imagem sao ignorados.
#

OUT=${1:?uso: e1_android.sh <pasta_saida>}
DIR=/data/local/tmp/mem
AQUI=$(cd "$(dirname "$0")" && pwd)
APPS=${APPS:-"com.android.settings com.android.chrome com.google.android.deskclock com.google.android.contacts com.google.android.dialer com.google.android.apps.messaging com.android.camera2 com.google.android.calendar"}

mkdir -p "$OUT"
adb root >/dev/null && adb wait-for-device

adb shell "mkdir -p $DIR"
adb push "$AQUI/../android-bin/oom_test" "$AQUI/../android-bin/overcommit_test" \
	 "$AQUI/monitor.sh" "$AQUI/config.sh" "$AQUI/procs.sh" "$DIR/" >/dev/null
adb shell "chmod 755 $DIR/*"

echo "abrindo apps..."
for app in $APPS; do
	adb shell monkey -p "$app" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1 \
		&& echo "  $app" && sleep 4
done
adb shell input keyevent KEYCODE_HOME
sleep 10

adb shell "sh $DIR/config.sh" > "$OUT/e0_config.txt"
adb shell "getprop | grep -E 'ro.lmk|ro.config.low_ram|ro.build.version'" >> "$OUT/e0_config.txt"
adb shell "sh $DIR/procs.sh" > "$OUT/procs_antes.txt"

adb logcat -c
adb shell "dmesg -C" 2>/dev/null
adb shell "nohup sh $DIR/monitor.sh 1 > $DIR/mem.csv 2>/dev/null &"
sleep 3

# O shell do adb pode ter um oom_score_adj especial; o oom_test roda com
# adj 0, como um processo comum do Linux, para a comparacao ser justa.
echo "inicio do oom_test: uptime $(adb shell "cut -d' ' -f1 /proc/uptime" | tr -d '\r')" > "$OUT/eventos.txt"
adb shell "cd $DIR && echo 0 > /proc/self/oom_score_adj && exec ./oom_test" > "$OUT/oom_test.log" 2>&1
echo "oom_test terminou: uptime $(adb shell "cut -d' ' -f1 /proc/uptime" | tr -d '\r')" >> "$OUT/eventos.txt"
sleep 5

adb shell "pkill -f monitor.sh"
adb pull "$DIR/mem.csv" "$OUT/mem.csv" >/dev/null
adb shell "sh $DIR/procs.sh" > "$OUT/procs_depois.txt"
adb logcat -d -v monotonic > "$OUT/logcat.txt"
adb shell dmesg > "$OUT/dmesg.txt" 2>&1
python3 "$AQUI/android_kills.py" "$OUT/logcat.txt" > "$OUT/kills.txt" 2> "$OUT/kills_motivos.txt"

echo "mortes pelo lmkd: $(wc -l < "$OUT/kills.txt")"
echo "mortes pelo kernel: $(grep -c 'Killed process' "$OUT/dmesg.txt")"
tail -1 "$OUT/oom_test.log"
echo "pronto: $OUT"
