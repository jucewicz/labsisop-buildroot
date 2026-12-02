#!/bin/sh
#
# rodar_e1_android.sh <pasta_saida>
#
# Roda no Mac. Reinicia o emulador com boot frio (sem snapshot), espera o
# boot terminar e o sistema assentar, e chama o e1_android.sh. Assim cada
# repeticao parte do mesmo estado inicial, como um celular recem-ligado.
#

OUT=${1:?uso: rodar_e1_android.sh <pasta_saida>}
SDK=$HOME/Library/Android/sdk
export PATH=$SDK/platform-tools:$PATH
AQUI=$(cd "$(dirname "$0")" && pwd)
AVD=${AVD:-Medium_Phone_API_37.0}

adb emu kill >/dev/null 2>&1
sleep 8
nohup "$SDK/emulator/emulator" -avd "$AVD" -no-snapshot >/dev/null 2>&1 &
adb wait-for-device
until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do
	sleep 3
done
echo "boot completo; esperando 60 s para o sistema assentar"
sleep 60

sh "$AQUI/e1_android.sh" "$OUT"
