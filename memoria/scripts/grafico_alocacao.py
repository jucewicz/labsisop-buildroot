#!/usr/bin/env python3
"""
grafico_alocacao.py <saida.png> <pasta1> <titulo1> [<pasta2> <titulo2> ...]

Um painel por execucao do E1: memoria alocada pelo oom_test (MiB) ao longo
do tempo, com uma linha vertical em cada processo morto pelo OOM killer.

Diferente do grafico.py (que usa o monitor de 1 s), este usa o log do proprio
oom_test (uma linha por MiB, com o tempo em ms), entao funciona mesmo quando
o evento inteiro dura menos de 1 s.

Arquivos lidos em cada pasta:
  oom_test.log  linhas "<ms> ms <n> MiB"
  eventos.txt   linha "inicio do oom_test: uptime <s>" (tempo zero)
  dmesg.txt     linhas "Out of memory: Killed process ..."
"""

import re
import sys
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

saida = sys.argv[1]
pares = list(zip(sys.argv[2::2], sys.argv[3::2]))

fig, eixos = plt.subplots(1, len(pares), figsize=(3.6 * len(pares), 3.2), squeeze=False)

for ax, (pasta, titulo) in zip(eixos[0], pares):
    pasta = Path(pasta)
    log = (pasta / "oom_test.log").read_text()
    pts = [(int(ms), int(mib)) for ms, mib in re.findall(r"^(\d+) ms (\d+) MiB$", log, re.M)]
    t_s = [ms / 1000 for ms, _ in pts]
    mib = [m for _, m in pts]

    inicio = float(re.search(r"inicio do oom_test: uptime ([\d.]+)",
                             (pasta / "eventos.txt").read_text()).group(1))
    padrao = re.compile(r"\[\s*([\d.]+)\] Out of memory: Killed process \d+ \((\S+)\)"
                        r".*anon-rss:(\d+)kB.*oom_score_adj:(-?\d+)")
    mortes = [(float(up) - inicio, int(rss) // 1024, int(adj))
              for up, _, rss, adj in padrao.findall((pasta / "dmesg.txt").read_text())]

    ax.plot(t_s, mib, color="#1f6feb", linewidth=1.5, label="alocado pelo oom_test")
    for i, (x, rss, adj) in enumerate(mortes):
        cor = "#c0392b" if adj > 0 else "#555555"
        ax.axvline(x, color=cor, linestyle="--", linewidth=1)
        ax.text(x, max(mib) * (0.30 + 0.17 * i), f" {i + 1}ª: {rss} MiB\n adj {adj}",
                color=cor, fontsize=7, va="top")
    ax.set_title(titulo, fontsize=9)
    ax.set_xlabel("tempo desde o início do oom_test (s)")
    ax.set_ylabel("MiB")
    ax.set_ylim(bottom=0)
    ax.grid(alpha=0.3)

fig.tight_layout()
fig.savefig(saida, dpi=150)
print(saida)
