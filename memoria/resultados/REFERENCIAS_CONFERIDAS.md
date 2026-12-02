# Referências conferidas (texto lido em 2026-12-02)

Cada item diz **qual frase do artigo ele sustenta**.

## Documentação do kernel Linux (docs.kernel.org, versão atual)

- **Overcommit Accounting** — https://docs.kernel.org/mm/overcommit-accounting.html
  - Modos 0 (heurístico, padrão; "obvious overcommits of address space are refused"), 1 ("always overcommit")
    e 2 (o total prometido não passa de swap + `overcommit_ratio`% da RAM, padrão 50%; o processo recebe erro na
    alocação em vez de ser morto). `CommitLimit` e `Committed_AS` aparecem em `/proc/meminfo`.
  - Sustenta: E2 (modos 0 × 2 no Linux; modo 1 no Android) e a fórmula do `CommitLimit` no E0.

- **Documentation for /proc/sys/vm** — https://docs.kernel.org/admin-guide/sysctl/vm.html
  - `user_reserve_kbytes`: no modo 2, reserva min(3% do tamanho do processo, 128 MB); `admin_reserve_kbytes`:
    min(3% das páginas livres, 8 MB). → Explica por que o `malloc` no modo 2 falha ~30 MiB antes de
    `CommitLimit − Committed_AS` (3% de ~700 MiB ≈ 21 MiB + 8 MiB).
  - `watermark_scale_factor`: controla a agressividade do kswapd; padrão 10 = distância de 0,1% da memória
    entre as marcas d'água. → O Android usa 104 (~1%): o kswapd acorda mais cedo.
  - `page-cluster`: quantas páginas consecutivas são lidas do swap; 0 = 1 página (sem readahead); padrão 3
    (8 páginas). → O Android usa 0 (zRAM: ler do swap é descomprimir, não tem custo de busca em disco).
  - `max_map_count`: padrão 65530. → O Android usa o padrão; o Ubuntu aumenta para 1.048.576.
  - `min_free_kbytes`: o kernel pode aumentá-lo quando o THP está ativo.

- **PSI – Pressure Stall Information** — https://docs.kernel.org/accounting/psi.html
  - Mede o tempo que as tarefas ficam paradas esperando CPU, memória ou E/S; "some" e "full".
  - Sustenta: o que o monitor mede e por que o lmkd o usa.

- **zram** — https://docs.kernel.org/admin-guide/blockdev/zram.html (baixada; usar para definir zRAM como
  dispositivo de bloco comprimido na RAM, usado como swap).

## Android (AOSP)

- **Low memory killer daemon** — https://source.android.com/docs/core/perf/lmkd
  - O lmkd monitora a pressão de memória com **monitores PSI** (`ro.lmk.use_psi`, padrão true), substituindo o
    antigo driver LMK do kernel e os eventos vmpressure. O antigo driver do kernel tinha "poor performance
    [that] resulted in thrashing and no kills".
  - Desde o Android 11, a estratégia considera o uso de memória e o thrashing para evitar "memory starvation
    and performance degradation".

- **Código-fonte do lmkd** — https://android.googlesource.com/platform/system/memory/lmkd, `lmkd.cpp`,
  commit `767ae23` (branch main)
  - O lmkd só conhece os processos **registrados pelo framework** via comando `LMK_PROCPRIO`
    (`cmd_procprio` → `apply_proc_prio` → `proc_insert`, linhas ~957 e 1274). → Explica por que o `oom_test`
    (processo nativo iniciado pelo shell) **nunca foi morto pelo lmkd** e acabou morto pelo OOM killer do kernel.
  - A escolha da vítima percorre os níveis de adj **de `OOM_SCORE_ADJ_MAX` (1000) para baixo**
    (`find_and_kill_process`, linha 2546); entre os perceptíveis, escolhe o mais pesado.
  - Os motivos registrados no logcat ("low/min watermark is breached", "swap is low", "even after kill")
    vêm das linhas ~2950–2990. Nos experimentos, os motivos foram **marcas d'água e swap baixo**, não PSI.

## Código-fonte do Linux 6.8 (github.com/torvalds/linux, tag v6.8)
- `fs/proc/base.c:565` (`oom_score` = (1000 + badness×1000/totalpages)×2/3)
- `mm/oom_kill.c:201` (`oom_badness`: RSS + swap + tabelas de páginas + adj×totalpages/1000)
- `mm/khugepaged.c:2577` (`set_recommended_min_free_kbytes`)
- `arch/arm64/Kconfig:1551` (`ARCH_FORCE_MAX_ORDER`, padrão 10 para 4K)

## Ainda falta conferir
- As páginas do Android Developers da seção 8 do CONTEXTO.md foram lidas na sessão anterior; reler a de
  *Processes and app lifecycle* para citar a tabela de importância dos processos.
- Livros (Silberschatz, Tanenbaum, Gorman): conferir capítulo/página na biblioteca.
