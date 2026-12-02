# Contexto para continuar o trabalho: Gerência de memória (Linux × Android)

Este arquivo resume tudo o que já foi feito e o que falta, para uma nova sessão continuar o trabalho no Mac do aluno.

---

## 1. Quem é o aluno e como ele prefere aprender

- Pedro (GitHub `jucewicz`), disciplina **Laboratório de Sistemas Operacionais (PUCRS)**, 6º semestre.
- Prefere explicações **simples, com exemplos**, **passo a passo**, mandando **poucos passos por vez**, e explicando **por que** cada comando está sendo feito.
- Sempre separar onde cada comando roda: **Mac**, **VM Ubuntu** ou **emulador Android (adb)**.
- Tudo o que for afirmado no artigo precisa de **referência** (o aluno pediu explicitamente).

## 2. O enunciado (resumo)

- Antes: fazer os **tutoriais 4.1** (ferramentas de memória: free, /proc/meminfo, vmstat, top, buddy, slab, overcommit, OOM, pilha) e **4.2** (segmentos de processo, módulo de kernel com `mm_struct`/VMAs, `/proc/<pid>/maps`) no **Buildroot + QEMU** (o ambiente da disciplina fica num GitHub Codespace).
- Depois: um **artigo** que investigue a gerência de memória do **Linux** e a compare com **outro sistema** (escolhido: **Android**), com **investigação prática que vá além dos tutoriais**.
- O que dá nota: **análise crítica e comparativa**, ligando **teoria + decisões de projeto + evidências experimentais**, discutindo as diferenças **pelo contexto e pelos objetivos** de cada sistema. Trabalhos só descritivos são "insuficientes".
- Entrega: **PDF**, no máximo **3 páginas** (figuras, tabelas e referências não contam), formatação livre, recomendada em **duas colunas**.
- O professor indicou este programa (tutorial 4.1): aloca blocos de 1 MiB e escreve 1 byte a cada 4 KiB para forçar uso real de RAM até o OOM.

## 3. A tese do artigo

O Android **usa o kernel Linux**. A comparação é: **mesmo mecanismo, políticas diferentes, por contextos diferentes.**

**Pergunta de pesquisa:** *"Quando a memória acaba, quem decide quem morre, quando e por quê, no Linux e no Android?"*

| | Linux (desktop/servidor) | Android |
|---|---|---|
| Quem mata quando a RAM acaba | OOM killer do kernel, no último momento (alguns desktops também têm o `systemd-oomd`) | **lmkd** (espaço de usuário), antes, usando **PSI** e `oom_score_adj` |
| Swap | disco (ou nenhum) | **zRAM** (swap comprimido na RAM) |
| Critério da vítima | heurística do kernel (quem usa mais memória + `oom_score_adj`) | importância para o usuário: cache (adj ≥ 900) morre primeiro, primeiro plano (adj 0) por último |
| Criação de processos | fork + exec | fork do **Zygote** (páginas do framework compartilhadas, PSS × RSS) |

## 4. Onde está o material

Repositório público: `https://github.com/jucewicz/labsisop-buildroot`, **branch `claude/trusting-euler-oizj1g`**, pasta **`memoria/`**.

Para baixar só a pasta:

```sh
git clone --depth 1 --filter=blob:none --sparse --branch claude/trusting-euler-oizj1g https://github.com/jucewicz/labsisop-buildroot.git
cd labsisop-buildroot && git sparse-checkout set memoria
```

| Arquivo | O que é |
|---|---|
| `src/oom_test.c` | programa do professor melhorado: página real via `sysconf`, tempo em ms, `fflush`. `oom_test` = aloca até morrer; `oom_test <MiB>` = aloca e fica parado (vítima) |
| `src/overcommit_test.c` | aloca 1 MiB sem escrever (1º programa do tutorial 4.1); imprime a cada GiB |
| `scripts/config.sh` | **E0**: overcommit, swap, zRAM, página, `max_map_count`, PSI |
| `scripts/monitor.sh` | CSV a cada N s: MemFree, MemAvailable, Swap, Committed_AS, PSI (Linux e Android) |
| `scripts/procs.sh` | processos com `oom_score_adj` e RSS |
| `scripts/e1.sh` | **E1 no Linux** (rodar como root dentro do sistema): `e1.sh <saida> [MiB_vitima] [n_vitimas] [adj_vitimas]` |
| `scripts/e1_android.sh` | **E1 no Android** (roda no Mac, controla o emulador via adb). **Ainda não testado** |
| `scripts/android_kills.py` | extrai do `logcat -v monotonic` as mortes do lmkd (formato "uptime descrição") |
| `scripts/grafico.py` | gera `memoria.png` (MemAvailable × tempo, com as mortes marcadas). Precisa de `matplotlib` |
| `resultados/linux/` | resultados já obtidos no Linux x86_64 (abaixo) |

## 5. O que já foi feito: Linux x86_64 (verificação)

Ambiente: VM QEMU (sem KVM) com **Ubuntu 24.04, kernel 6.8.0-147, x86_64, 2 GB, sem swap, 2 vCPU**; programas compilados com `gcc -O2 -static`. Cada experimento repetido **3 vezes**, com o mesmo resultado nas 3.

**E0:** `overcommit_memory=0`, `overcommit_ratio=50`, `CommitLimit` 983 MiB, sem swap/zRAM, página 4096, `max_map_count` 1048576, PSI disponível, `systemd-oomd` não instalado (imagem de servidor).

**E2 (overcommit):**
- Modo 0: o `overcommit_test` chegou a **~295 GiB virtuais** (`total-vm` ≈ 310 GB) numa máquina de 2 GB e foi **morto pelo OOM killer** (3/3). Mesmo sem escrever, ele usava ~1,2 GB de RAM: ~4 KiB por bloco (cabeçalho do malloc) **+ ~600 MB de tabelas de páginas** (`pgtables:607848kB` no dmesg). Bate com o tutorial ("got 176956 MiB / Killed").
- Modo 2 (estrito): `malloc` **falhou** em ~715 MiB (`ENOMEM`), tanto no `overcommit_test` quanto no `oom_test`, e **nenhum processo foi morto**.

**E1 (3 vítimas de 300 MiB + oom_test):**
- Vítimas com `oom_score_adj 0`: o kernel matou **só o oom_test** (~870 MiB); as vítimas sobreviveram (3/3).
- Vítimas com `oom_score_adj 900` (valor dos apps em cache no Android): o kernel matou **as 3 vítimas primeiro**, uma a cada ~3–4 s, e só depois o oom_test (~1.765 MiB) (3/3). Conclusão: **o kernel Linux já tem o mecanismo**; a diferença do Android está na **política** (quem define os adj e quando matar).
- Observação: durante a falta de memória o próprio monitor ficou sem amostras por alguns segundos. Os gráficos usam pontos para mostrar isso.

## 6. O que falta fazer (Opção B, escolhida pelo aluno)

O ideal: Linux e Android **no mesmo Mac M5, ambos ARM64, ambos com 2 GB**.

**Decisão sobre o x86_64:** a comparação do artigo é só **Linux ARM64 × Android ARM64** (tabelas e gráficos). O x86_64 aparece apenas como verificação de consistência: uma frase na Metodologia ("os experimentos do Linux também foram executados em x86_64...") e uma nos Resultados (se o comportamento for igual, isso indica que as diferenças vêm da política, não da arquitetura; se for diferente, vira uma frase de discussão). O Buildroot/QEMU (i386, kernel 4.13) aparece só como o ambiente dos tutoriais, sem entrar na comparação.

### 6.1 Linux ARM64: FEITO (2026-12-01/02)

Detalhes e números em `resultados/linux_arm64/E0_analise.md` e `resultados/linux_arm64/E1_E2_analise.md`.

**Ambiente (mudou em relação ao plano):** **VirtualBox 7.2**, não VMware (o VMware não está instalado no Mac). A VM `lab-memoria` é um clone da `lab-base`: Ubuntu 24.04.5 **Server** ARM64, kernel **6.8.0-142**, 2 GB, 2 vCPU, **swap desligado** (`swapoff -a`), `systemd-oomd` **não instalado** (imagem de servidor; por isso o passo 7, E1 com o oomd, não foi feito). Os programas foram compilados com `gcc -O2`, sem `-static`. Acesso pelo Mac: `ssh -p 2222 -i ~/.ssh/lab_memoria jucewicz@127.0.0.1` (sudo sem senha só nessa VM).

**Cuidado metodológico:** na 1ª rodada, o `unattended-upgrades` estava instalando ~100 pacotes em segundo plano e elevou o `Committed_AS` em repouso de 241 MB para ~850–1.070 MB (o E2 em modo 2 falhava em ~140 MiB). Esses dados estão em `contaminado_unattended_upgrades/`, e tudo foi **refeito** depois de parar `apt-daily*.timer`, `packagekit` e `fwupd`. O apt instalou o kernel 6.8.0-151, mas a VM segue no 142: **não reiniciar** (volta o swap e muda o kernel).

**Resultados (3/3 em todos; iguais ao x86_64, então vale a frase "comportamento idêntico"):**
- E0: igual ao x86_64 (overcommit 0, ratio 50, `CommitLimit` 1.000.256 kB = 50 % da RAM). Diferenças só de configuração, sem efeito no comportamento: `min_free_kbytes` 22.528 (1 zona de memória) contra 45.056 (2 zonas), conferido em `mm/khugepaged.c`; ordem máxima do buddy 13 (Ubuntu) contra 10.
- E1, adj 0: morre só o `oom_test` (839–855 MiB), as vítimas sobrevivem. E1, adj 900: as 3 vítimas morrem primeiro, depois o `oom_test` (1.734–1.753 MiB). O `oom_score` medido (769 e 1369) confere com `fs/proc/base.c:565`.
- E2, modo 0: 288–292 GiB virtuais, depois morto pelo OOM (~590 MB de tabelas de páginas). Modo 2: `malloc` falha em 699–703 MiB e ninguém morre.
- O evento inteiro dura ~0,2 s (o x86_64 no QEMU sem KVM levava ~30 s). Por isso o monitor de 1 s quase não pega nada. O script novo `scripts/grafico_alocacao.py` desenha a partir do log em ms do `oom_test`. O "travamento de ~10 s antes do OOM" visto no x86_64 é efeito da emulação: **não entra no artigo**.

### 6.2 Android ARM64 (emulador do Android Studio)

1. Android Studio → Device Manager → aparelho com imagem **ARM64 "Google APIs"** (não "Google Play"; a Google APIs permite `adb root`). Advanced: **RAM 2048 MB**, 2 núcleos.
2. SDK Manager → SDK Tools → **NDK (Side by side)**.
3. Compilar no Mac:

   ```sh
   NDK=~/Library/Android/sdk/ndk/<versão>/toolchains/llvm/prebuilt/darwin-x86_64/bin
   mkdir -p android-bin
   $NDK/aarch64-linux-android30-clang -O2 -o android-bin/oom_test src/oom_test.c
   $NDK/aarch64-linux-android30-clang -O2 -o android-bin/overcommit_test src/overcommit_test.c
   ```

4. Com o emulador ligado: 3× `sh scripts/e1_android.sh resultados/android/e1_runN`, depois `python3 scripts/grafico.py resultados/android/e1_runN "Android (2 GB)"`.
5. E2 no Android: `adb root`, `adb shell /data/local/tmp/mem/overcommit_test`, `adb shell dmesg | grep -i "killed process"`.
6. Opcional (E3, compartilhamento pelo Zygote): `adb shell dumpsys meminfo <pacote>` de dois apps (PSS × RSS) e `/proc/<pid>/maps` mostrando bibliotecas do framework compartilhadas.

**Pontos de atenção no `e1_android.sh` (não testado):**
- Ele roda o `oom_test` com `oom_score_adj 0` (via `echo 0 > /proc/self/oom_score_adj` antes do `exec`), para ser comparável ao Linux. Registrar no artigo.
- A lista de apps abertos está na variável `APPS`. Os pacotes que não existirem na imagem são ignorados. Conferir em `procs_antes.txt` se os apps ficaram com adj alto (cache).
- As mortes do lmkd vêm do `logcat` (tag `lowmemorykiller`), e as do kernel, do `dmesg`. Se o formato da linha do lmkd for diferente, ajustar a regex em `android_kills.py`.
- O emulador pode ter configurações de lmkd/zRAM diferentes de um celular real (registrar com `getprop | grep ro.lmk` e no `config.sh`).
- **Hipóteses para conferir:** o lmkd mata os apps em cache **antes** de a RAM acabar (com MemAvailable ainda alto, por causa do PSI), o zRAM enche antes das mortes, e o kernel OOM quase não age.

## 7. Estrutura planejada do artigo (~3 páginas, duas colunas)

| Seção | Tamanho | Conteúdo |
|---|---|---|
| Resumo | 5–6 linhas | pergunta, método, principal resultado |
| 1. Introdução | ~0,3 pág. | por que a gerência de memória importa; o Android usa o kernel Linux; a pergunta |
| 2. Fundamentação | ~0,7 pág. | memória virtual, paginação sob demanda, overcommit, swap, OOM killer, `oom_score_adj`; Android: zRAM, lmkd + PSI, ciclo de vida dos processos, Zygote |
| 3. Metodologia | ~0,4 pág. | ambientes (tabela), programas, coleta, 3 repetições |
| 4. Resultados | ~0,7 pág. + figuras e tabelas | gráficos de MemAvailable com as mortes; tabela "quem morreu e em que ordem"; tabela do E2 |
| 5. Discussão | ~0,6 pág. | **o mais importante**: cada resultado ligado à decisão de projeto e ao contexto |
| 6. Conclusão e limitações | ~0,3 pág. | emulador ≠ celular; RAM pequena; x86 × ARM; poucas repetições |

**Argumentos para a Discussão:**
- Por que o Android não usa swap em disco: desgaste e lentidão do flash, bateria → zRAM troca CPU por espaço.
- Por que matar cedo: no celular, um app em cache pode ser reiniciado e restaurar o estado (ciclo de vida); travar o app em uso é pior para o usuário. Num servidor, matar um processo pode perder trabalho, então o OOM killer é o último recurso.
- Por que a decisão saiu do kernel: o lmkd sabe o que o kernel não sabe (qual app o usuário está vendo).
- O experimento com adj 900 no Linux prova que o mecanismo é o mesmo; muda quem define a política.
- Overcommit: o mesmo mecanismo; mostrar com dados se a configuração é igual ou diferente.

## 8. Referências (anotar a data de acesso dos sites)

Conferidas (conteúdo lido, páginas atualizadas em 2026):
- Android Developers. *Overview of memory management*. https://developer.android.com/topic/performance/memory-overview (paginação, Zygote, PSS, apps em cache).
- Android Developers. *System-wide troubleshooting*. https://developer.android.com/topic/performance/memory/guide/system-wide-memory (zRAM, lmkd no logcat, OOM do kernel no dmesg, PSI, kswapd).
- Android Developers. *kswapd and lmkd interaction*. https://developer.android.com/topic/performance/memory/guide/kswapd-lmkd-interaction (PSI, `ro.lmk.*`, adj: cache ≥ 900, serviço 500, FGS 200, primeiro plano 0).
- Android Developers. *Memory reclaim: eviction and swap*. https://developer.android.com/topic/performance/memory/guide/reclaim (memcg, zRAM).
- Android Developers. *Processes and app lifecycle*. https://developer.android.com/guide/components/activities/process-lifecycle
- Android Developers. *dumpsys*. https://developer.android.com/tools/dumpsys
- Android Developers. *Support 16 KB page sizes*. https://developer.android.com/guide/practices/page-sizes

A verificar (bloqueadas no ambiente anterior; abrir e confirmar antes de citar):
- Linux Kernel Documentation. *Overcommit Accounting*. https://docs.kernel.org/mm/overcommit-accounting.html
- Linux Kernel Documentation. *The /proc Filesystem* (meminfo, oom_score_adj, smaps). https://docs.kernel.org/filesystems/proc.html
- Linux Kernel Documentation. *zram*. https://docs.kernel.org/admin-guide/blockdev/zram.html
- Linux Kernel Documentation. *PSI – Pressure Stall Information*. https://docs.kernel.org/accounting/psi.html
- AOSP. *Low memory killer daemon (lmkd)*. https://source.android.com/docs/core/perf/lmkd
- systemd. *systemd-oomd.service* (man page), se o `systemd-oomd` entrar no artigo.

Livros:
- SILBERSCHATZ, A.; GALVIN, P. B.; GAGNE, G. *Operating System Concepts*. 10. ed. Wiley, 2018.
- TANENBAUM, A. S.; BOS, H. *Modern Operating Systems*. 4. ed. Pearson, 2015 (tem uma seção sobre o Android).
- GORMAN, M. *Understanding the Linux Virtual Memory Manager*. Prentice Hall, 2004.

**Regra:** frase sobre **como um sistema funciona** → referência. Frase sobre **o que aconteceu no experimento** → dado próprio (tabela, figura ou log).

## 9. Próximo passo imediato

O Linux ARM64 está feito (6.1). Próximo: **6.2 Android ARM64**. O Android Studio **ainda não está instalado** no Mac: o aluno precisa instalar o Android Studio com o NDK e criar o emulador ARM64 "Google APIs" com 2 GB. Depois disso, a sessão controla o emulador pelo `adb` e testa o `e1_android.sh`.
