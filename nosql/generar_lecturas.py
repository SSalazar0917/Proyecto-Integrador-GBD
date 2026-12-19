# =====================================================================
# Proyecto integrador · Lácteos del Valle S.A.S.
# Equipo: Sebastián Salazar y Luis Fernando Caicedo
# generar_lecturas.py · Lecturas SINTÉTICAS de temperatura de los tanques
# =====================================================================
# Estas lecturas NO vienen del dataset de Mendeley: las inventa este
# script para probar la trazabilidad mientras se descargan los CSV
# (SCRUM-16). Cada documento lleva meta.origen = "sintetico".
#
# Modelo (supuesto del equipo, documentado en docs/nosql.md):
#   - Una lectura cada 15 minutos por tanque, los días 10 y 11 de
#     diciembre de 2026 en hora de Colombia.
#   - La leche del tanque se mantiene cerca de 3,6 °C.
#   - Cada recepción de sql/04_datos_prueba.sql calienta el tanque según
#     su temperatura de llegada, y el efecto se disipa en una hora.
#   - El agitador se enciende 30 minutos después de cada recepción y
#     5 minutos al inicio de cada hora.
#   - Semilla fija: el archivo sale idéntico en cada ejecución.
#
# Uso:  python generar_lecturas.py   (crea lecturas_tanque_sinteticas.json)
# =====================================================================
import json
import math
import random
from datetime import datetime, timedelta, timezone
from pathlib import Path

COL = timezone(timedelta(hours=-5))
INICIO = datetime(2026, 12, 10, 0, 0, tzinfo=COL)
FIN = datetime(2026, 12, 12, 0, 0, tzinfo=COL)
PASO = timedelta(minutes=15)
BASE_C = 3.6

TANQUES = {1: 1, 2: 1, 3: 2}  # id_tanque -> id_centro (04_datos_prueba.sql)

# (id_tanque, fecha y hora de llegada, temp_llegada) de 04_datos_prueba.sql
RECEPCIONES = [
    (1, datetime(2026, 12, 10, 6, 10, tzinfo=COL), 3.9),
    (1, datetime(2026, 12, 10, 6, 40, tzinfo=COL), 4.0),
    (2, datetime(2026, 12, 10, 7, 5, tzinfo=COL), 3.9),
    (1, datetime(2026, 12, 11, 6, 15, tzinfo=COL), 4.0),
    (3, datetime(2026, 12, 11, 6, 30, tzinfo=COL), 3.7),
    (2, datetime(2026, 12, 11, 7, 0, tzinfo=COL), 6.8),
]


def lectura(rng, id_tanque, ts):
    temp = BASE_C + rng.gauss(0, 0.08)
    agitador = ts.minute == 0
    for t, llegada, temp_llegada in RECEPCIONES:
        if t != id_tanque or ts < llegada:
            continue
        minutos = (ts - llegada).total_seconds() / 60
        temp += max(0.0, temp_llegada - BASE_C) * 0.7 * math.exp(-minutos / 60)
        if minutos <= 30:
            agitador = True
    return {
        "ts": {"$date": ts.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")},
        "meta": {"id_tanque": id_tanque, "id_centro": TANQUES[id_tanque], "origen": "sintetico"},
        "temp_leche_c": round(temp, 2),
        "agitador": agitador,
    }


def main():
    rng = random.Random(616)
    docs = []
    for id_tanque in TANQUES:
        ts = INICIO
        while ts < FIN:
            docs.append(lectura(rng, id_tanque, ts))
            ts += PASO
    salida = Path(__file__).with_name("lecturas_tanque_sinteticas.json")
    salida.write_text(json.dumps(docs, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"{len(docs)} lecturas en {salida.name}")


if __name__ == "__main__":
    main()
