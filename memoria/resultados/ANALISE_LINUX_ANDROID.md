# Linux ARM64 × Android ARM64: resultados (base para Resultados e Discussão)

Data dos experimentos: 2026-12-02. Referências conferidas: `REFERENCIAS_CONFERIDAS.md`.

## Ambientes (tabela da Metodologia)

| | Linux | Android |
|---|---|---|
| Virtualização | VirtualBox 7.2 (Apple M5, Hypervisor.framework) | Android Emulator (Apple M5, Hypervisor.framework) |
| Sistema | Ubuntu 24.04.5 Server | Android 17 (API 37), imagem "Google APIs" arm64-v8a |
| Kernel | 6.8.0-151-generic | 6.12.81-android16 |
| RAM / CPU | 4 GB (MemTotal 3.993.420 kB) / 2 | 4 GB (MemTotal 4.009.164 kB) / 2 |
| Página | 4 KiB | 4 KiB |
| Swap | swapfile de 2 GB **desligado** | **zRAM de 3 GB (lz4)**, padrão da imagem |

**Por que 4 GB, e não 2:** o emulador do Android 17 força no mínimo 4096 MB (log: "Increasing RAM size to 4096MB";
testado com outras telas e com o AVF desligado). A VM Linux foi aumentada para 4 GB e todos os experimentos do
Linux foram refeitos. Os resultados com 2 GB (`linux_arm64/`) mostraram o mesmo comportamento.

**Boot frio a cada repetição** no Android (`rodar_e1_android.sh`) e 8 apps abertos antes de cada E1 (Settings,
Chrome, Relógio, Contatos, Telefone, Mensagens, Câmera, Agenda), que vão para o cache ao voltar à tela inicial.

## E0: configuração (mesmo kernel, políticas diferentes)

| Parâmetro | Linux (Ubuntu) | Android 17 | Interpretação |
|---|---|---|---|
| `overcommit_memory` | 0 (heurístico) | **1 (sempre aceita)** | ver E2 |
| `Committed_AS` em repouso | 233 MB | **~194–203 GB** | o ART/Zygote reserva espaço virtual enorme |
| `CommitLimit` | 1,95 GB | 4,9 GB (não aplicado no modo 1) | |
| Swap | disco (desligado) | zRAM 3 GB, lz4 | troca CPU por espaço, sem gravar no flash |
| `watermark_scale_factor` | 10 (0,1%) | **104 (~1%)** | kswapd acorda mais cedo |
| `page-cluster` | 3 (8 páginas) | **0 (1 página)** | sem readahead do swap: no zRAM ler = descomprimir |
| `max_map_count` | 1.048.576 (Ubuntu) | 65.530 (padrão do kernel) | ver E2 |
| `min_free_kbytes` | 45.056 | 45.056 | igual |
| Matador em espaço de usuário | nenhum (`systemd-oomd` não instalado) | **lmkd** (PSI) | |

## E1: quem morre, quando e em que ordem (3 repetições, mesmo padrão nas 3)

**Linux** (3 vítimas de 300 MiB + `oom_test`):
- vítimas com adj 0 → morre **só o `oom_test`** (2.767–2.776 MiB), e as vítimas sobrevivem;
- vítimas com adj 900 → as **3 vítimas** e depois o `oom_test` (3.656–3.675 MiB);
- **a 1ª morte só acontece quando a memória disponível chega a ~0** (o `oom_test` tinha alocado ~2.770 MiB,
  e o MemAvailable antes era 2.730 MiB);
- uma única entidade decide: o OOM killer do kernel, pela "badness" (RSS + adj).

**Android** (8 apps abertos + `oom_test` com adj 0):

| | run1 | run2 | run3 |
|---|---|---|---|
| MemAvailable antes | 1.873 MiB | 1.854 MiB | 1.871 MiB |
| 1ª morte pelo lmkd | 0,51 s | 0,39 s | 0,41 s |
| memória ainda disponível na 1ª morte | **~744 MiB (40%)** | **~717 MiB (39%)** | **~785 MiB (42%)** |
| mortes pelo lmkd | 57 | 63 | 63 |
| … com adj ≥ 900 (cache) | 45 | 49 | 46 |
| … com adj 0 (primeiro plano, inclusive o launcher) | 1 | 5 | 7 |
| inversões na ordem de adj | 1 | 4 | 1 |
| zRAM usado no pico | 2.936 MiB (cheio) | 2.936 MiB | 2.936 MiB |
| PSI `full avg10` máximo | 16% | 16% | 16% |
| quem matou o `oom_test` | **kernel OOM** (3.255 MiB RSS) | kernel (3.250) | kernel (3.253) |
| `oom_test` alocou no total | 5.925 MiB | 5.909 MiB | 5.923 MiB |

Leitura:
1. **O lmkd mata cedo**, com ~40% da memória ainda disponível, enquanto o kernel do Linux espera chegar a zero.
2. **Ordem estrita por importância (adj)**: o cache (985 → 900) primeiro, depois 700, 200, 100 e por fim 0.
   As poucas "inversões" (1 a 4 por execução) provavelmente são processos cujo adj mudou durante o teste (não
   verificado). Isso confirma `find_and_kill_process`
   (do adj 1000 para baixo). No Linux, o adj só **pesa** na conta junto com o tamanho.
3. **O lmkd nunca matou o `oom_test`**, o processo que realmente causava a falta de memória. Ele só conhece os
   processos registrados pelo framework (`LMK_PROCPRIO`). Por isso o OOM killer do kernel continua existindo no Android
   como **última linha de defesa**: as duas camadas convivem.
4. **Efeito colateral visível:** com o `oom_test` fora do alcance do lmkd, ele matou ~60 apps, inclusive o launcher
   (adj 0, a tela inicial), que foi morto 1–2 vezes por execução (no teste run0, renasceu e foi morto 7 vezes). No Linux, o "culpado" morre direto, porque é o maior.
5. **zRAM:** o `oom_test` chegou a ~5,9 GB num aparelho de 4 GB. O zRAM encheu (2,9 GB) antes da morte pelo kernel.
   **Ressalva:** as páginas do `oom_test` têm 1 byte escrito e o resto zero, então comprimem muito mais do que dados reais.
6. **Motivos registrados pelo lmkd** (logcat): "low/min watermark is breached" e "… and swap is low"; nenhum
   "device is not responding". Ou seja, o PSI acorda o lmkd, mas a decisão é por marcas d'água e swap livre
   (código do lmkd, linhas ~2950–2990).

Figura principal: `figuras/fig_e1_run1.png` (run2 e run3 iguais).
Nota técnica da figura: os tempos do dmesg foram alinhados ao log do `oom_test` pela morte do próprio `oom_test`,
porque o relógio do dmesg e o `/proc/uptime` divergem ~0,1 s dentro da VM.

## E2: overcommit (3 repetições)

| | Linux | Android |
|---|---|---|
| modo padrão | **0**: ~610 GiB virtuais, depois **morto pelo OOM killer** (tabelas de páginas ~1,25 GB) | **1**: o `malloc` falha em **32.711 MiB** e o processo **aborta** (SIGABRT), sem nenhuma morte por OOM nem pelo lmkd |
| limite que parou | memória física (tabelas de páginas) | **`max_map_count` = 65.530** (processo com 65.536 mapas) |
| modo 2 (estrito) | `malloc` falha em ~1.660 MiB, **ninguém morre** | **o sistema para de criar processos**: até o `adb shell` falhava com "fork failed: Out of memory", porque `Committed_AS` (78 GB) ≫ `CommitLimit` (5 GB) |

Leitura: o Android **não pode** usar contabilidade estrita, porque o próprio framework (ART/Zygote) promete dezenas
de GB de espaço virtual que nunca usa. O modo 1 é uma decisão de projeto forçada pela arquitetura do framework. O limite
prático vira o número de mapeamentos, e não a memória.

## Frase de consistência x86_64 (pela decisão do aluno)
"O comportamento do Linux foi idêntico em x86_64 (Ubuntu 24.04, kernel 6.8, 2 GB), o que indica que as diferenças
observadas se devem à política do sistema, não à arquitetura." (resultados em `linux/` do repositório)

## Limitações para o artigo
- Emulador ≠ celular real (sem a política do fabricante, `ro.lmk.*` em valores padrão, CPU do Mac).
- O `oom_test` não é um app: ele mede o pior caso (um processo nativo invisível para o lmkd).
- As páginas do `oom_test` comprimem demais no zRAM.
- Só 3 repetições; Linux 6.8 × Android 6.12 (kernels diferentes).

## E1 com zRAM no Linux (controle do ponto 3.3) — 2026-12-02

Linux com um zRAM igual ao do Android (3.006.868 kB, lz4, prioridade 100); o resto da configuração ficou no padrão
(`watermark_scale_factor` 10, `page-cluster` 3, swappiness 60). Pasta: `linux_arm64_4g_zram/`. O zRAM foi removido ao final.

| | RAM disp. + zRAM livre antes | alocado pelo `oom_test` na 1ª morte | sobrava |
|---|---|---|---|
| Linux+zRAM run1/2/3 | ~5.650 MiB | 5.625–5.641 MiB | **5–28 MiB (~0%)** |
| Android run1/2/3 | ~4.390 MiB | 1.086–1.137 MiB | **~3.270 MiB (~74%)** |

- adj 0 (3/3): morre só o `oom_test` (~5,6 GB alocados), e as vítimas sobrevivem.
- adj 900 (3/3): as 3 vítimas e depois o `oom_test` (~6,5 GB). As vítimas morreram com `anon-rss` de 128 kB porque as
  páginas delas já estavam no zRAM; o kernel conta o swap na "badness" (`oom_badness`: RSS + swap + tabelas).
- **Conclusão:** com o mesmo zRAM, o Linux continua matando só no esgotamento (RAM **e** zRAM) e pelo critério do kernel.
  A antecipação do Android vem do **lmkd**, e não do zRAM.
- Nota: no cálculo do Linux, os tempos do dmesg foram alinhados pela morte do `oom_test` (como na figura).
