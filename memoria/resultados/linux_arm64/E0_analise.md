# E0 — Configuração de memória: Linux ARM64 × Linux x86_64

Coletado em 2026-12-01 com `config.sh` (repositório labsisop-buildroot, `memoria/scripts/`).

## Ambientes

| | Linux ARM64 (este) | Linux x86_64 (verificação) |
|---|---|---|
| Virtualização | VirtualBox 7.2 num Mac Apple M5 | QEMU sem KVM |
| SO / kernel | Ubuntu 24.04.5 Server, 6.8.0-142-generic | Ubuntu 24.04, 6.8.0-147-generic |
| RAM / vCPU | 2 GB (MemTotal 2.000.512 kB) / 2 | 2 GB (MemTotal 2.013.836 kB) / 2 |
| Swap | swapfile de 2 GB **desligado** com `swapoff -a` | nenhum |
| Página | 4096 B | 4096 B |

## Iguais nos dois (mesmo kernel, mesma política padrão)

`overcommit_memory=0`, `overcommit_ratio=50`, `swappiness=60`, `max_map_count=1048576`,
`oom_kill_allocating_task=0`, `panic_on_oom=0`, `page-cluster=3`, sem zRAM, PSI disponível,
`systemd-oomd` não instalado (imagem de servidor), THP em `madvise`.

**CommitLimit confere com a fórmula da documentação do kernel** (Overcommit Accounting):
`CommitLimit = RAM × overcommit_ratio/100 + swap`
- sem swap: 2.000.512 × 0,5 = **1.000.256 kB** ✓
- com o swapfile de fábrica: 1.000.256 + 2.097.148 = **3.097.404 kB** ✓ (arquivo `e0_com_swap.txt`)

→ Consequência para o E2 em modo 2: o limite de `malloc` com swap ligado seria ~3× maior. Por isso o swap
precisa estar desligado para comparar com o x86_64.

## Diferenças encontradas (dependem da arquitetura, não da política)

### 1. `min_free_kbytes`: 22.528 (ARM64) × 45.056 (x86_64), exatamente o dobro

Causa: **número de zonas de memória**. Com THP habilitado, o kernel aumenta o `min_free_kbytes` para um valor
proporcional ao número de zonas com memória (`set_recommended_min_free_kbytes()`, em `mm/khugepaged.c`):

`recomendado = pageblock × zonas × (2 + 3×3)` = 512 páginas × zonas × 11 = **5.632 páginas (22.528 kB) por zona**

- ARM64: `/proc/zoneinfo` mostra **uma só zona com memória** (`DMA`, managed 500.128 páginas) → 22.528 kB.
- x86_64: duas zonas (`DMA` de 16 MB + `DMA32`) → 2 × 22.528 = 45.056 kB.

Efeito: o x86_64 guarda 2× mais memória de reserva (marca d'água `min`), então o kswapd/OOM entram um pouco
antes. É pequeno (~22 MB a mais em 2 GB), mas deve aparecer como explicação se os números do E1/E2 diferirem.

### 2. Maior bloco do buddy: 32 MiB (ARM64) × 4 MiB (x86_64)

`/proc/buddyinfo` no ARM64 tem **14 colunas** (ordens 0 a 13), porque o Ubuntu compila o kernel ARM64 com
`CONFIG_ARCH_FORCE_MAX_ORDER=13` (`/boot/config-6.8.0-142-generic`). Isso é **escolha da distribuição**: no
`arch/arm64/Kconfig` do Linux 6.8 (linha 1551) o padrão para páginas de 4 KiB é **10**, e o texto de ajuda diz
que a opção serve para "allocate very large blocks of physically contiguous memory". No x86_64 o padrão é ordem 10
(11 colunas, maior bloco 2¹⁰ × 4 KiB = 4 MiB, como no dmesg do tutorial 4.1). No ARM64: 2¹³ × 4 KiB = 32 MiB.
Liga com a seção 6.2 do tutorial 4.1 (sistema buddy).

## Referências para citar estas frases
- Linux Kernel Documentation. *Overcommit Accounting*. https://docs.kernel.org/mm/overcommit-accounting.html
- Linux Kernel Documentation. *Documentation for /proc/sys/vm/* (min_free_kbytes, overcommit_*). https://docs.kernel.org/admin-guide/sysctl/vm.html
- Código-fonte do Linux 6.8: `mm/khugepaged.c` (`set_recommended_min_free_kbytes`), `arch/arm64/Kconfig` (`ARCH_FORCE_MAX_ORDER`). https://elixir.bootlin.com/linux/v6.8/source
- Dados próprios: `e0.txt`, `e0_com_swap.txt` (ARM64); `resultados/linux/e0_config.txt` (x86_64).

**Conferido (2026-12-01):** `set_recommended_min_free_kbytes` em `mm/khugepaged.c` v6.8, linhas 2577–2609
(`pageblock_nr_pages * nr_zones * 2` + `pageblock_nr_pages * nr_zones * MIGRATE_PCPTYPES * MIGRATE_PCPTYPES`), e
`ARCH_FORCE_MAX_ORDER` em `arch/arm64/Kconfig` v6.8, linha 1551 (padrão 10 para 4K).
**Ainda a conferir:** a fórmula do CommitLimit na página *Overcommit Accounting*. Os números batem, mas falta abrir a página.
