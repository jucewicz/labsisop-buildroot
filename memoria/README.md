# Gerência de memória: Linux × Android

Programas, scripts e resultados dos experimentos do artigo.

## Estrutura

```text
src/oom_test.c         aloca 1 MiB por vez e escreve em cada página até ser morto
                       (ou "oom_test <MiB>": aloca <MiB> e fica parado = vítima)
src/overcommit_test.c  aloca 1 MiB por vez SEM escrever (overcommit)
scripts/config.sh      E0: configuração de memória (overcommit, swap, zRAM, PSI...)
scripts/monitor.sh     CSV com MemAvailable, swap e PSI a cada N segundos
scripts/procs.sh       processos com oom_score_adj e RSS
scripts/e1.sh          E1 no Linux (rodar como root dentro do sistema)
scripts/e1_android.sh  E1 no Android (rodar no Mac, controla o emulador por adb)
scripts/android_kills.py  extrai do logcat as mortes feitas pelo lmkd
scripts/grafico.py     gera memoria.png de uma execução
resultados/linux/      resultados já obtidos no Linux
resultados/android/    (a fazer)
```

## Linux: como foi feito

VM QEMU com **Ubuntu 24.04 (kernel 6.8.0-147, x86_64), 2 GB de RAM, sem swap**, 2 vCPUs.
Programas compilados com `gcc -O2 -static`.

```sh
sudo sh config.sh                   # E0
./overcommit_test                   # E2, modo 0 (padrão)
echo 2 > /proc/sys/vm/overcommit_memory && ./overcommit_test && ./oom_test   # E2, modo 2
sudo sh e1.sh e1_run1 300 3         # E1: 3 vítimas de 300 MiB, adj 0
sudo sh e1.sh e1adj_run1 300 3 900  # E1: vítimas com oom_score_adj 900 (como apps em cache)
python3 grafico.py e1_run1 "título"
```

## Android: o que falta fazer (no Mac)

1. **Android Studio** → Device Manager → criar um aparelho (ex.: *Medium Phone*) com imagem
   **ARM64 "Google APIs"** (não "Google Play": a "Google APIs" permite `adb root`).
   Em *Advanced settings*, **RAM = 2048 MB**, a mesma da VM Linux.
2. **NDK:** Android Studio → SDK Manager → SDK Tools → *NDK (Side by side)*.
3. **Compilar** (troque `<versão>` pela pasta instalada em `~/Library/Android/sdk/ndk/`):

   ```sh
   NDK=~/Library/Android/sdk/ndk/<versão>/toolchains/llvm/prebuilt/darwin-x86_64/bin
   mkdir -p android-bin
   $NDK/aarch64-linux-android30-clang -O2 -o android-bin/oom_test src/oom_test.c
   $NDK/aarch64-linux-android30-clang -O2 -o android-bin/overcommit_test src/overcommit_test.c
   ```

4. **Rodar o E1** com o emulador ligado (3 vezes):

   ```sh
   sh scripts/e1_android.sh resultados/android/e1_run1
   python3 scripts/grafico.py resultados/android/e1_run1 "Android (2 GB)"
   ```

5. **E2 (overcommit)** no Android:

   ```sh
   adb root
   adb shell /data/local/tmp/mem/overcommit_test
   adb shell dmesg | grep -i "killed process"
   ```
