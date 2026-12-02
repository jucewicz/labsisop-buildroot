#!/usr/bin/env python3
"""
grafico.py <pasta_execucao> [titulo]

Gera <pasta>/memoria.png: MemAvailable (e swap/zRAM usado, se houver) ao
longo do tempo, com uma linha vertical em cada processo morto.

Arquivos lidos na pasta:
  mem.csv     saida do monitor.sh
  eventos.txt linha "inicio do oom_test: uptime <s>" (marca o tempo zero)
  dmesg.txt   (Linux) mortes do OOM killer do kernel
  kills.txt   (Android) uma morte por linha: "<uptime_s> <descricao>"
"""

import csv
import re
import sys
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

pasta = Path(sys.argv[1])
titulo = sys.argv[2] if len(sys.argv) > 2 else pasta.name

with open(pasta / "mem.csv") as f:
    linhas = list(csv.DictReader(f))

inicio = None
eventos = pasta / "eventos.txt"
if eventos.exists():
    m = re.search(r"inicio do oom_test: uptime ([\d.]+)", eventos.read_text())
    if m:
        inicio = float(m.group(1))
if inicio is None:
    inicio = float(linhas[0]["uptime_s"])

t = [float(l["uptime_s"]) - inicio for l in linhas]
disp = [int(l["MemAvailable_kB"]) / 1024 for l in linhas]
swap = [(int(l["SwapTotal_kB"]) - int(l["SwapFree_kB"])) / 1024 for l in linhas]

mortes = []
dmesg = pasta / "dmesg.txt"
if dmesg.exists():
    padrao = re.compile(r"\[\s*([\d.]+)\] Out of memory: Killed process (\d+) \((\S+)\).*anon-rss:(\d+)kB.*oom_score_adj:(-?\d+)")
    for m in padrao.finditer(dmesg.read_text()):
        rss = int(m.group(4)) // 1024
        mortes.append((float(m.group(1)), f"{m.group(3)} pid {m.group(2)}\n{rss} MiB, adj {m.group(5)}"))
kills = pasta / "kills.txt"
if kills.exists():
    for linha in kills.read_text().splitlines():
        if linha.strip():
            up, desc = linha.split(maxsplit=1)
            mortes.append((float(up), desc.replace("\\n", "\n")))

fig, ax = plt.subplots(figsize=(7, 3.6))
# Pontos = amostras reais. Sob pressao de memoria o proprio monitor pode
# demorar a rodar, entao trechos sem pontos sao amostras que faltaram.
ax.plot(t, disp, color="#1f6feb", linewidth=1.5, marker="o", markersize=2.5,
        label="MemAvailable")
if max(swap) > 0:
    ax.plot(t, swap, color="#d97706", linewidth=1.5, marker="o", markersize=2.5,
            label="swap/zRAM usado")
for i, (up, desc) in enumerate(mortes):
    x = up - inicio
    ax.axvline(x, color="#c0392b", linestyle="--", linewidth=1)
    rotulo = "\n".join(" " + linha for linha in desc.split("\n"))
    ax.text(x, max(disp) * (0.95 - 0.17 * (i % 4)), rotulo, color="#c0392b",
            fontsize=7, va="top")
ax.set_xlabel("tempo desde o início do oom_test (s)")
ax.set_ylabel("MiB")
ax.set_title(titulo, fontsize=10)
ax.set_ylim(bottom=0)
ax.grid(alpha=0.3)
ax.legend(loc="lower left", fontsize=8)
fig.tight_layout()
fig.savefig(pasta / "memoria.png", dpi=150)
print(pasta / "memoria.png")
