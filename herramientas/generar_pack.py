#!/usr/bin/env python3
"""Genera datos/<liga>.csv a partir de herramientas/plantillas_<liga>.txt.

Uso: python3 herramientas/generar_pack.py premier PRE

Atributos tipo carta, calculados con nuestra propia fórmula:
  atributo = media + ajuste según el puesto + rasgos del jugador + ruido fijo
  (el ruido depende del nombre, así sale siempre igual).
Potencial: según la edad (los jóvenes pueden crecer más).
Después de generarlo, el CSV se puede editar a mano en cualquier hoja de cálculo.
"""
import csv, hashlib, sys

# Ajuste por puesto: RIT, TIR, PAS, REG, DEF, FIS
# (porteros: ESTIRADA, MANEJO, SAQUE, REFLEJOS, VELOCIDAD, COLOCACIÓN)
PLANTILLA = {
    "POR": (0, -3, -12, 2, -35, -1),
    "LD":  (4, -24, -5, -3, -3, -4),
    "LI":  (4, -24, -5, -3, -3, -4),
    "DFC": (-12, -40, -16, -20, 2, 0),
    "MCD": (-18, -14, -2, -8, 0, 0),
    "MC":  (-10, -8, 2, -2, -10, -6),
    "MCO": (-2, -1, 4, 4, -32, -12),
    "ED":  (2, -4, -4, 2, -45, -14),
    "EI":  (2, -4, -4, 2, -45, -14),
    "DC":  (-3, 3, -12, -8, -50, 0),
}
RASGO = {"r": 0, "t": 1, "p": 2, "g": 3, "d": 4, "f": 5}
GRUPO = {"POR": "POR", "LD": "DEF", "LI": "DEF", "DFC": "DEF", "MCD": "MED",
         "MC": "MED", "MCO": "MED", "ED": "DEL", "EI": "DEL", "DC": "DEL"}
EXTRA_POTENCIAL = {17: 15, 18: 14, 19: 12, 20: 10, 21: 8, 22: 6, 23: 4, 24: 3, 25: 2, 26: 1}


def ruido(nombre, i, rango):
    h = hashlib.md5(f"{nombre}|{i}".encode()).digest()[0]
    return h % (2 * rango + 1) - rango


def main():
    liga, prefijo = sys.argv[1], sys.argv[2]
    filas, club, n = [], None, 0
    for linea in open(f"herramientas/plantillas_{liga}.txt", encoding="utf-8"):
        linea = linea.strip()
        if not linea or linea.startswith("#"):
            continue
        if linea.startswith("=="):
            club = linea[2:].strip()
            continue
        nombre, puesto, edad, media, rasgos, nac = (linea.split(";") + ["", ""])[:6]
        edad, media = int(edad), int(media)
        atr = []
        for i, ajuste in enumerate(PLANTILLA[puesto]):
            v = media + ajuste + ruido(nombre, i, 3)
            for r in rasgos:
                if RASGO.get(r) == i:
                    v += 5
            atr.append(max(20, min(97, v)))
        pot = min(95, media + EXTRA_POTENCIAL.get(edad, 0) + (abs(ruido(nombre, 9, 2)) if edad <= 23 else 0))
        n += 1
        filas.append([f"{prefijo}{n:04d}", club, nombre, GRUPO[puesto], puesto, edad, media, pot] + atr + [nac or "ENG"])
    with open(f"datos/{liga}.csv", "w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["id", "club", "nombre", "posicion", "puesto", "edad", "media", "potencial",
                    "ritmo", "tiro", "pase", "regate", "defensa", "fisico", "nacionalidad"])
        w.writerows(filas)
    clubes = {}
    for fila in filas:
        clubes[fila[1]] = clubes.get(fila[1], 0) + 1
    print(len(filas), "jugadores;", {c: k for c, k in clubes.items() if k != 22} or "todos con 22")


main()
