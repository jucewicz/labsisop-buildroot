#!/usr/bin/env python3
"""
grafico_linux_android.py <saida.png> <pasta_linux_e1adj> <pasta_android_e1>

Figura principal do artigo (E1, mesma RAM nos dois sistemas):
  esquerda: Linux. Curva = MiB alocados pelo oom_test; linhas = mortes do
            OOM killer do kernel (dmesg).
  direita:  Android. Mesma curva; pontos = cada morte do lmkd (logcat), no
            eixo da direita pelo oom_score_adj da vitima; linha preta = morte
            pelo OOM killer do kernel.
Tempo zero = inicio do oom_test.
"""

import re
import sys
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

saida, pl, pa = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3])


def curva(pasta):
    log = (pasta / "oom_test.log").read_text()
    pts = [(int(ms) / 1000, int(m)) for ms, m in re.findall(r"^(\d+) ms (\d+) MiB$", log, re.M)]
    return [p[0] for p in pts], [p[1] for p in pts]


def inicio(pasta):
    return float(re.search(r"inicio do oom_test: uptime ([\d.]+)",
                           (pasta / "eventos.txt").read_text()).group(1))


def mortes_kernel(pasta, t0, t_fim):
    """Mortes do dmesg no eixo do oom_test.

    O relogio do dmesg (local_clock) e o /proc/uptime nao andam exatamente
    juntos dentro de uma VM, entao os tempos sao alinhados por um ponto
    conhecido: a morte do oom_test pelo kernel acontece logo depois da ultima
    linha que ele imprimiu (t_fim)."""
    padrao = re.compile(r"\[\s*([\d.]+)\] Out of memory: Killed process \d+ \((\S+)\)"
                        r".*anon-rss:(\d+)kB.*oom_score_adj:(-?\d+)")
    m = [(float(u) - t0, n, int(r) // 1024, int(a))
         for u, n, r, a in padrao.findall((pasta / "dmesg.txt").read_text())]
    ref = [x for x, n, _, _ in m if n == "oom_test" and x == max(y for y, *_ in m)]
    desvio = (ref[0] - t_fim) if ref else 0.0
    return [(x - desvio, n, r, a) for x, n, r, a in m]


fig, (a1, a2) = plt.subplots(1, 2, figsize=(9, 3.4))

# Linux
t, m = curva(pl)
t0 = inicio(pl)
a1.plot(t, m, color="#1f6feb", lw=1.6, label="MiB alocados pelo oom_test")
for i, (x, nome, rss, adj) in enumerate(mortes_kernel(pl, t0, t[-1])):
    cor = "#c0392b" if adj > 0 else "#222222"
    a1.axvline(x, color=cor, ls="--", lw=1)
    a1.text(x, max(m) * (0.12 + 0.2 * i), f" {i + 1}ª {rss} MiB\n adj {adj}", color=cor, fontsize=7)
a1.set_title("Linux (Ubuntu 24.04, 4 GB, sem swap)\nOOM killer do kernel", fontsize=9)
a1.set_xlabel("tempo desde o início do oom_test (s)")
a1.set_ylabel("MiB alocados pelo oom_test")
a1.set_ylim(bottom=0)
a1.grid(alpha=0.3)

# Android
t, m = curva(pa)
t0 = inicio(pa)
a2.plot(t, m, color="#1f6feb", lw=1.6)
a2.set_ylim(bottom=0)
a2.set_xlabel("tempo desde o início do oom_test (s)")
a2.grid(alpha=0.3)
b = a2.twinx()
xs, ys = [], []
for linha in (pa / "kills.txt").read_text().splitlines():
    if linha.strip():
        up, desc = linha.split(maxsplit=1)
        xs.append(float(up) - t0)
        ys.append(int(re.search(r"adj (-?\d+)", desc).group(1)))
b.scatter(xs, ys, s=10, color="#c0392b", zorder=3, label=f"morte pelo lmkd ({len(xs)})")
b.set_ylim(-50, 1050)
b.set_ylabel("oom_score_adj da vítima do lmkd", color="#c0392b", fontsize=8)
for x, nome, rss, adj in mortes_kernel(pa, t0, t[-1]):
    a2.axvline(x, color="#222222", ls="--", lw=1)
    a2.text(x, max(m) * 0.55, f"kernel OOM:\n{nome}\n{rss} MiB ", color="#222222", fontsize=7, ha="right")
a2.set_title("Android 17 (4 GB, zRAM 3 GB)\nlmkd (espaço de usuário) + OOM do kernel", fontsize=9)
b.legend(loc="upper left", fontsize=7)

fig.tight_layout()
fig.savefig(saida, dpi=200)
print(saida)
