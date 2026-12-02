#!/usr/bin/env python3
"""
android_kills.py <logcat.txt> > kills.txt

Le um logcat salvo com "adb logcat -d -v monotonic" e extrai as mortes feitas
pelo lmkd (tag lowmemorykiller). Saida: "<uptime_s> <descricao>" por linha,
no formato que o grafico.py le.
"""

import re
import sys

# Exemplo de linha:
#  1234.567  456  456 I lowmemorykiller: Kill 'com.android.chrome' (7890), uid 10123,
#  oom_score_adj 900 to free 154320kB rss, 0kB swap; reason: ...
padrao = re.compile(
    r"^\s*([\d.]+).*lowmemorykiller: Kill '([^']+)' \((\d+)\).*?oom_score_adj (-?\d+)"
    r"(?:.*?to free (\d+)kB rss)?(?:.*?reason: (.*))?$")

for linha in open(sys.argv[1], errors="replace"):
    m = padrao.search(linha)
    if not m:
        continue
    up, nome, pid, adj, rss, motivo = m.groups()
    nome = nome.split(".")[-1] if nome.count(".") > 1 else nome
    rss_mib = f"{int(rss) // 1024} MiB, " if rss else ""
    print(f"{up} {nome} pid {pid}\n{rss_mib}adj {adj}".replace("\n", "\\n"))
    if motivo:
        print(f"# motivo: {motivo.strip()}", file=sys.stderr)
