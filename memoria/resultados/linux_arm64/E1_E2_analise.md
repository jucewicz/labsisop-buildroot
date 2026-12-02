# E1 e E2: Linux ARM64 × Linux x86_64

Coletado em 2026-12-01/02 na VM `lab-memoria` (VirtualBox 7.2, Ubuntu 24.04.5 Server ARM64, kernel 6.8.0-142,
2 GB, 2 vCPU, **swap desligado**, `systemd-oomd` não instalado). 3 repetições de cada experimento.

## Cuidado metodológico encontrado (registrar no artigo)

Na primeira rodada, o **`unattended-upgrades`** (atualização automática do Ubuntu) estava instalando ~100 pacotes
em segundo plano. Ele elevou o `Committed_AS` em repouso de **241 MB para 846–1.070 MB**, e o `malloc` do E2 em modo 2
falhou em **~140 MiB**, em vez de ~700. No E1, o `oom_test` chegou a 735–810 MiB, em vez de ~850.
Os dados foram guardados em `contaminado_unattended_upgrades/` e **todos os experimentos foram refeitos** depois de
esperar a atualização terminar e parar `apt-daily.timer`, `apt-daily-upgrade.timer`, `packagekit` e `fwupd`.
Com isso, o `Committed_AS` em repouso ficou em 241 MB (x86_64: 242 MB).
→ Lição: processos de fundo mudam o resultado do modo estrito de overcommit, porque ele conta a memória *prometida* a todos.

## E1: 3 vítimas de 300 MiB + oom_test (aloca e escreve até morrer)

| | vítimas adj 0 | vítimas adj 900 (valor de app em cache no Android) |
|---|---|---|
| **ARM64** (3/3) | morre **só o oom_test** (839–855 MiB); as 3 vítimas sobrevivem | morrem as **3 vítimas primeiro**, depois o oom_test (1.734–1.753 MiB) |
| **x86_64** (3/3) | morre só o oom_test (~870 MiB) | as 3 vítimas, depois o oom_test (~1.765 MiB) |
| intervalo entre mortes | — | **ARM64: 40–80 ms**; x86_64: 3–4 s |

`oom_score` antes do teste: **769** (adj 0) e **1369** (adj 900). Confere com o código do kernel 6.8
(`fs/proc/base.c:565`, `mm/oom_kill.c:201-238`):
`oom_score = (1000 + pontos×1000/totalpages) × 2/3`, com `pontos = RSS + swap + tabelas de páginas + adj×totalpages/1000`
→ 300 MiB de 1.953 MiB ≈ 154 → (1000+154)×2/3 = 769; com adj 900: (1000+154+900)×2/3 = 1369.

**Conclusão (igual nas duas arquiteturas):** o kernel já tem o mecanismo de "matar primeiro o menos importante".
Basta alguém definir o `oom_score_adj`. A diferença do Android está na **política** (quem define e quando mata).

## Decisão: papel do x86_64 no artigo (2026-12-02)

A comparação do artigo é **só Linux ARM64 × Android ARM64**. O x86_64 entra em **uma frase na Metodologia** e
**uma nos Resultados**. Veredito para os Resultados: o comportamento foi **idêntico** (mesmos processos mortos, na
mesma ordem, e valores de MiB a ~2–3 % de distância), então vale a frase:
"O comportamento foi idêntico em x86_64, o que indica que as diferenças observadas se devem à política do sistema,
não à arquitetura."
As diferenças de configuração do E0 (`min_free_kbytes`, ordem máxima do buddy) são pequenas e não mudaram o
comportamento. Ficam fora do artigo, ou no máximo numa nota se sobrar espaço.

## (Fora do artigo) Thrashing antes do OOM do kernel (figura `figuras/e1_comparacao.png`)

> Esta seção e a figura de 4 painéis **não entram no artigo**: o platô vem da emulação lenta do QEMU sem KVM
> e não aparece no Linux ARM64. Ficam só como registro.

O gráfico mostra a memória alocada pelo oom_test (log com ms) e as mortes (dmesg):
- **x86_64:** platô de **~10–15 s** em ~800 MiB antes da primeira morte. No monitor: MemAvailable entre **0 e 15 MiB**
  durante esse tempo e PSI `full avg10` subindo até **28–44 %**. O sistema ficou parado tentando recuperar memória
  (descartando cache de arquivos, inclusive código de programas) antes de desistir e chamar o OOM killer.
- **ARM64:** o mesmo caminho foi percorrido em **~0,2 s** e o PSI quase não subiu (≤ 0,18 %).
- **Por que tão diferente:** o x86_64 rodou no **QEMU sem KVM** (CPU emulada por software, muito mais lenta), e o ARM64 no
  VirtualBox com virtualização por hardware do Apple M5 (o alocador do x86_64 levou 30 s para chegar a 1,7 GB; o do ARM64, 0,23 s).
  **Não é ARM contra x86.**
- **Por que isso importa para a comparação com o Android:** o OOM killer do kernel só age quando a recuperação de memória
  **falha**. Num sistema lento (ou com muita memória de arquivos para descartar), o usuário fica um tempo com tudo
  travado antes disso. Esse tempo travado é exatamente o que o PSI mede, e é o sinal que o **lmkd** do Android
  (e o `systemd-oomd` em desktops) usam para matar **antes**. O x86_64 lento serviu, sem querer, de "câmera lenta" do problema.

## E2: overcommit (`overcommit_test` aloca 1 MiB sem escrever)

| | modo 0 (heurístico, padrão) | modo 2 (estrito, ratio 50) |
|---|---|---|
| **ARM64** (3/3) | **288–292 GiB virtuais** e morto pelo OOM killer; `anon-rss` ~1,19 GB, dos quais **~590 MB são tabelas de páginas** | `malloc` falha em **699–703 MiB** (`ENOMEM`), **nenhum processo morto** (overcommit_test e oom_test) |
| **x86_64** (3/3) | 295 GiB, morto; tabelas de páginas ~600 MB | falha em ~715 MiB, nenhum morto |

Modo 2: `CommitLimit` 1.000.256 kB − `Committed_AS` ~249.000 kB ≈ 733 MiB disponíveis; o `malloc` falhou em ~700 MiB.
A diferença de ~30 MiB provavelmente vem das reservas `user_reserve_kbytes`/`admin_reserve_kbytes` (**a conferir** em
https://docs.kernel.org/admin-guide/sysctl/vm.html antes de afirmar).

**Leitura:** no modo 0, o "custo" de prometer memória que não existe não é zero, porque cada página virtual tocada pelo `malloc`
(cabeçalho de 1 MiB) cria entradas de **tabela de páginas**, e é isso que acaba esgotando a RAM real. No modo 2, o erro
aparece **no `malloc`** (o programa pode tratar), e não como morte por sinal.

## Referências usadas aqui
- Código-fonte do Linux 6.8: `fs/proc/base.c` (`proc_oom_score`), `mm/oom_kill.c` (`oom_badness`), `mm/khugepaged.c`.
  https://github.com/torvalds/linux/tree/v6.8 (conferido em 2026-12-01).
- Linux Kernel Documentation. *PSI – Pressure Stall Information*. https://docs.kernel.org/accounting/psi.html (**a conferir**)
- Linux Kernel Documentation. *Overcommit Accounting*. https://docs.kernel.org/mm/overcommit-accounting.html (**a conferir**)
- AOSP. *Low memory killer daemon*. https://source.android.com/docs/core/perf/lmkd (**a conferir**)
- Dados próprios: pastas `e1_run*`, `e1adj_run*`, `e2_*.txt`, `contaminado_unattended_upgrades/`; x86_64 em
  `labsisop-buildroot/memoria/resultados/linux/`.

**Frase que ainda precisa de referência antes de entrar no artigo:** "o OOM killer só é chamado quando a recuperação de
memória falha" (procurar na documentação do kernel ou em Gorman, cap. 13, *Out Of Memory Management*).
