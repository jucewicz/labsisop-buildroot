# Tutoriais 4.1 e 4.2: execução no Buildroot (2026-12-02)

**Ambiente:** Buildroot da disciplina no Codespace `improved-space-enigma`, Linux **4.13.9 i686** (32 bits), glibc,
QEMU `qemu-system-i386` com a linha do `start-qemu.sh` (128 MB de RAM, padrão do QEMU; 117 MiB visíveis), sem swap.
Saída completa: `resultados/buildroot_console.log` (+ `buildroot_console_ratio.log` para a repetição do 7.2).

**Como foi executado:** programas e módulo compilados com a toolchain do Buildroot
(`modules/mem_exp/Makefile`, no padrão do `simple_driver`) e copiados para uma **cópia** da imagem
(`output/images/rootfs_tut.ext2`). Um script de boot (`S99tutmem`) roda tudo só quando o kernel recebe
`tutmem=1`. A imagem original (`rootfs.ext2`) não foi alterada.

## Tutorial 4.1

| Passo | Resultado no Buildroot | Comparação com o tutorial / com os nossos experimentos |
|---|---|---|
| `free`, `/proc/meminfo`, `vmstat -s`, `top` | 117 MiB total, ~5 MiB usados, sem swap | ok (saída no log) |
| `/proc/buddyinfo` | zonas **DMA** e **Normal**, ordens 0–10 (maior bloco 4 MiB) | com 128 MB, só DMA e Normal têm memória; o ARM64 do Ubuntu tem uma zona e ordens 0–13 |
| `/proc/slabinfo` | caches por tipo de objeto (`ext4_inode_cache`, `TCPv6`...) | ok |
| teste1 (malloc sem escrever), modo 0 | **`malloc failure after 3055 MiB`**, ninguém morto | Diferente do tutorial (176.956 MiB e "Killed"): em **32 bits** o espaço de endereçamento do usuário acaba em ~3 GiB antes da RAM. No Ubuntu ARM64 (64 bits): ~290–610 GiB e depois OOM |
| teste2 (malloc + memset) | **Killed** pelo OOM killer (~108 MiB de RSS, score 893) | como no tutorial |
| teste3 (aloca tudo, usa depois) | malloc aceitou ~3 GiB virtuais; **Killed** no memset (score 891) | como no tutorial |
| programa do professor | **Killed** pelo OOM killer (~108 MiB de RSS) | como no tutorial e nos nossos E1 |
| modo 2, ratio 50 | `CommitLimit` 60.360 kB; malloc falha em **47–48 MiB**, sem mortes | como no tutorial (33 MiB com 512 MB + swap, outra máquina) |
| modo 2, ratio 80 | `CommitLimit` 96.604 kB; malloc falha em **82 MiB** | como no tutorial (aumentar o ratio aumenta o limite) |
| pilha (`ulimit -s`, `getrlimit`) | 8192 KiB; `ls` com pilha de 10 KiB → **Segmentation fault**; `getstklim` 8388608 / −1; 102400 / 102400; `unlimited` → −1 / −1 | como no tutorial. Rodando como **root**, aumentar o limite acima do hard **funcionou** (no tutorial, como usuário comum, deu "Operation not permitted") |

## Tutorial 4.2

- **Programa de segmentos (Buildroot, i686):** Data 0x47b008, BSS 0x47b014, Code 0x4781de, Stack 0xbfc06658.
  Na 2ª execução: Data 0x4ea008, Code 0x4e71de, Stack 0xbff10b48 → **os endereços mudam (ASLR ativo,
  `randomize_va_space`=2)**.
- **`/proc/<pid>/maps`:** 21 regiões: 5 do executável (r--p, r-xp, r--p, r--p, rw-p), `[heap]`, libc, `[vvar]`,
  `[vdso]`, ld-linux e `[stack]`. Os endereços do programa caem dentro delas (Data/BSS na região rw-p do executável,
  Code na r-xp, Stack na `[stack]`).
- **Módulo `mem_exp` (kernel 4.13):** compilou e rodou **sem alteração**. Ele mostrou **21 VMAs**, iguais às linhas do
  `maps`, e `start_code` 0x477000 / `end_code` 0x47833d, `start_data` 0x47aed4 / `end_data` 0x47b00c,
  `start_stack` 0xbfc06740 → **os endereços aproximados do programa C estão corretos** (cada um cai no segmento esperado).
- **Host × simulador** (pergunta do tutorial):
  - Codespace x86_64: Code 0x5834…b1c9, Stack 0x7ffc…; ARM64 (Ubuntu): Code 0xbbe1…0958, Stack 0xffff…
  - Os hosts usam endereços de **48 bits** (64 bits); o Buildroot i686 usa endereços de 32 bits, com a pilha perto de
    0xc0000000 (limite usuário/kernel de 3 GiB).
  - Nos três, os endereços mudam a cada execução (ASLR). Nos hosts o executável é **PIE** e é carregado em endereço alto
    aleatório; no Buildroot também é PIE (0x47…/0x4e…), em endereços baixos.

## Observação para o artigo (uma frase, se couber)
O módulo do tutorial percorre as VMAs pela lista `mm->mmap`/`vm_next`. Essa lista **não existe mais** desde o Linux 6.1
(foi substituída pela *maple tree*), então o módulo não compilaria nos kernels 6.8/6.12 dos nossos experimentos.
→ **Antes de citar, conferir a referência** (documentação do kernel sobre maple tree / notas da versão 6.1).
