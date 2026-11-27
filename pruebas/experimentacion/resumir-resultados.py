#!/usr/bin/env python3
"""Resume los JTL de la experimentacion en tablas Markdown."""
import csv
import glob
import os
import sys
from collections import defaultdict


def percentil(valores, p):
    if not valores:
        return 0.0
    ordenados = sorted(valores)
    if len(ordenados) == 1:
        return float(ordenados[0])
    pos = (len(ordenados) - 1) * p
    bajo = int(pos)
    alto = min(bajo + 1, len(ordenados) - 1)
    frac = pos - bajo
    return ordenados[bajo] * (1 - frac) + ordenados[alto] * frac


def resumir(archivo):
    with open(archivo, newline="", encoding="utf-8") as fh:
        filas = [f for f in csv.DictReader(fh) if f.get("label")]
    if not filas:
        return None

    def metricas(grupo):
        tiempos = [float(r.get("elapsed") or 0) for r in grupo]
        fallos = sum(1 for r in grupo if str(r.get("success", "")).lower() == "false")
        inicio = min(float(r["timeStamp"]) for r in grupo)
        fin = max(float(r["timeStamp"]) + float(r.get("elapsed") or 0) for r in grupo)
        dur = max((fin - inicio) / 1000.0, 0.001)
        return {
            "n": len(grupo),
            "fallos": fallos,
            "error": 100.0 * fallos / len(grupo),
            "media": sum(tiempos) / len(tiempos),
            "p50": percentil(tiempos, 0.50),
            "p90": percentil(tiempos, 0.90),
            "p95": percentil(tiempos, 0.95),
            "max": max(tiempos),
            "min": min(tiempos),
            "tp": len(grupo) / dur,
            "dur": dur,
        }

    global_ = metricas(filas)
    por_sampler = defaultdict(list)
    for fila in filas:
        por_sampler[fila["label"]].append(fila)

    return {
        "archivo": os.path.basename(archivo),
        "global": global_,
        "samplers": {k: metricas(v) for k, v in por_sampler.items()},
    }


def fmt(m):
    return (f"n={m['n']} | err={m['fallos']} ({m['error']:.2f}%) | "
            f"media={m['media']:.1f} ms | p95={m['p95']:.1f} ms | "
            f"max={m['max']:.0f} ms | tp={m['tp']:.2f}/s | dur={m['dur']:.1f} s")


def main():
    patron = sys.argv[1] if len(sys.argv) > 1 else os.path.join("resultados", "q*.jtl")
    for archivo in sorted(glob.glob(patron)):
        r = resumir(archivo)
        if not r:
            print(f"## {os.path.basename(archivo)}\n(sin muestras)\n")
            continue
        print(f"## {r['archivo']}")
        print(fmt(r["global"]))
        for nombre, m in r["samplers"].items():
            print(f"- {nombre}: {fmt(m)}")
        print()


if __name__ == "__main__":
    main()
