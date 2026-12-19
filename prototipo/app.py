# =====================================================================
# Proyecto integrador · Lácteos del Valle S.A.S.
# Equipo: Sebastián Salazar y Luis Fernando Caicedo
# app.py · Prototipo de trazabilidad (pregunta guía en vivo)
# =====================================================================
# Responde: ¿qué clientes recibieron productos del lote X y a qué
# temperatura se almacenó la leche de ese lote?
#   - Clientes y origen del lote: PostgreSQL (esquema lacteos).
#   - Temperatura de almacenamiento: MongoDB (lacteos.lecturas_tanque).
#   - Las dos se cruzan por la llave (Lote, Tanque, Fecha).
# Además registra recepciones, lecturas de sensor y despachos, para
# mostrar en vivo que la respuesta cambia y que la base rechaza datos
# inválidos.
#
# Uso: prototipo\iniciar.ps1  (o: python app.py)  →  http://127.0.0.1:5000
# =====================================================================
import os
from datetime import date, datetime, timedelta, timezone
from decimal import Decimal, InvalidOperation
from pathlib import Path

import psycopg
from flask import Flask, flash, redirect, render_template, request, url_for
from psycopg import errors
from psycopg.rows import dict_row
from pymongo import MongoClient
from pymongo.errors import PyMongoError

COLOMBIA = timezone(timedelta(hours=-5))   # Colombia no tiene horario de verano
LIMITE_C = 4.0                             # Decreto 616 de 2006 (docs/calidad.md)


def cargar_env():
    """Lee prototipo/.env (clave=valor) sin dependencias extra."""
    ruta = Path(__file__).with_name(".env")
    if ruta.exists():
        for linea in ruta.read_text(encoding="utf-8-sig").splitlines():
            linea = linea.strip()
            if linea and not linea.startswith("#") and "=" in linea:
                clave, valor = linea.split("=", 1)
                os.environ.setdefault(clave.strip(), valor.strip())


cargar_env()

app = Flask(__name__)
app.secret_key = os.urandom(16)


# ---------------------------------------------------------------------
# Conexiones
# ---------------------------------------------------------------------
def pg():
    return psycopg.connect(
        host=os.environ.get("PG_HOST", "localhost"),
        port=os.environ.get("PG_PORT", "5432"),
        dbname=os.environ.get("PG_DB", "lacteos"),
        user=os.environ.get("PG_USER", "app_lacteos"),
        password=os.environ.get("PG_PASSWORD", ""),
        options="-c search_path=lacteos",
        row_factory=dict_row,
        connect_timeout=5,
    )


_mongo = None


def lecturas():
    global _mongo
    if _mongo is None:
        _mongo = MongoClient(os.environ.get("MONGO_URI", "mongodb://localhost:27017"),
                             serverSelectionTimeoutMS=3000, tz_aware=True)
    return _mongo[os.environ.get("MONGO_DB", "lacteos")]["lecturas_tanque"]


# ---------------------------------------------------------------------
# Consulta de trazabilidad (mismas consultas que sql/07_consultas.sql)
# ---------------------------------------------------------------------
SQL_LOTE = """
SELECT l.id_lote, pr.nombre AS producto, pr.presentacion, l.cantidad,
       l.fecha_produccion, l.fecha_vencimiento
FROM lote_produccion l JOIN producto pr ON pr.id_producto = l.id_producto
WHERE l.id_lote = %s"""

SQL_CLIENTES = """  -- C1 · RF-10
SELECT t.nit, t.cliente, t.ciudad, COUNT(*) AS pedidos, SUM(t.cantidad) AS unidades,
       STRING_AGG(t.estado, ', ' ORDER BY t.id_pedido) AS estados
FROM v_trazabilidad_lote_cliente t
WHERE t.id_lote = %s
GROUP BY t.nit, t.cliente, t.ciudad
ORDER BY unidades DESC"""

SQL_ORIGEN = """  -- C2 · RF-11
SELECT o.id_tanque, o.fecha_recepcion, o.id_recepcion, o.finca, o.municipio,
       o.productor, o.litros_recibidos, o.temp_llegada,
       CASE WHEN COUNT(pc.id_prueba) = 0 THEN 'sin pruebas'
            WHEN bool_and(pc.aprobada) THEN 'aprobada'
            ELSE 'rechazada' END AS calidad
FROM v_origen_lote o
LEFT JOIN prueba_calidad pc ON pc.id_recepcion = o.id_recepcion
WHERE o.id_lote = %s
GROUP BY o.id_tanque, o.fecha_recepcion, o.id_recepcion, o.finca, o.municipio,
         o.productor, o.litros_recibidos, o.temp_llegada
ORDER BY o.id_tanque, o.id_recepcion"""

SQL_VENTANAS = """  -- C3 · RF-12: llave de cruce con MongoDB
SELECT o.id_tanque, o.fecha_recepcion, o.litros_usados,
       (o.fecha_recepcion::timestamp       AT TIME ZONE 'America/Bogota') AS desde,
       ((o.fecha_recepcion + 1)::timestamp AT TIME ZONE 'America/Bogota') AS hasta
FROM lote_origen o
WHERE o.id_lote = %s
ORDER BY o.id_tanque, o.fecha_recepcion"""

CONTROLES = [
    ("v_control_recepcion_sin_prueba", "Recepciones sin pruebas de calidad"),
    ("v_control_lote_sin_origen", "Lotes sin origen registrado"),
    ("v_control_consumo_tanque", "Lotes que usaron más leche de la recibida"),
    ("v_control_lote_despachado_sin_aprobacion", "Lotes despachados con leche no aprobada"),
    ("v_control_prueba_fuera_de_limite", "Pruebas aprobadas fuera del límite legal"),
    ("v_control_recepcion_caliente", "Recepciones que llegaron a más de 4 °C"),
]


def temperatura(ventana):
    """Agregación en MongoDB (nosql/02_temperatura_lote.js) para un tanque y día."""
    filtro = {"meta.id_tanque": ventana["id_tanque"],
              "ts": {"$gte": ventana["desde"], "$lt": ventana["hasta"]}}
    col = lecturas()
    stats = list(col.aggregate([
        {"$match": filtro},
        {"$group": {"_id": None,
                    "lecturas": {"$sum": 1},
                    "temp_min": {"$min": "$temp_leche_c"},
                    "temp_max": {"$max": "$temp_leche_c"},
                    "temp_prom": {"$avg": "$temp_leche_c"},
                    "sobre_limite": {"$sum": {"$cond": [{"$gt": ["$temp_leche_c", LIMITE_C]}, 1, 0]}},
                    "sinteticas": {"$sum": {"$cond": [{"$eq": ["$meta.origen", "sintetico"]}, 1, 0]}}}},
    ]))
    serie = [(d["ts"], d["temp_leche_c"]) for d in
             col.find(filtro, {"ts": 1, "temp_leche_c": 1, "_id": 0}).sort("ts", 1)]
    resultado = {**ventana, "serie": serie, "grafica": grafica(serie, ventana)}
    if stats and stats[0].get("lecturas"):
        s = stats[0]
        resultado.update(lecturas=s["lecturas"], temp_min=s["temp_min"], temp_max=s["temp_max"],
                         temp_prom=round(s["temp_prom"], 2),
                         pct_sobre=round(100 * s["sobre_limite"] / s["lecturas"], 1),
                         sinteticas=s["sinteticas"])
    else:
        resultado.update(lecturas=0)
    return resultado


def grafica(serie, ventana, ancho=360, alto=90):
    """Puntos de una línea SVG; la franja roja marca el límite de 4 °C."""
    if not serie:
        return None
    t0, t1 = ventana["desde"], ventana["hasta"]
    total = (t1 - t0).total_seconds()
    temps = [t for _, t in serie]
    y_min = min(min(temps), 3.0)
    y_max = max(max(temps), LIMITE_C + 1)

    def y(v):
        return round(alto - (v - y_min) / (y_max - y_min) * alto, 1)

    puntos = " ".join(f"{round((ts - t0).total_seconds() / total * ancho, 1)},{y(v)}" for ts, v in serie)
    return {"puntos": puntos, "limite_y": y(LIMITE_C), "ancho": ancho, "alto": alto,
            "y_min": round(y_min, 1), "y_max": round(y_max, 1)}


@app.route("/")
def consultar():
    lote_txt = request.args.get("lote", "").strip()
    datos = {"lote_txt": lote_txt}
    try:
        with pg() as con:
            datos["lotes"] = con.execute(
                "SELECT id_lote FROM lote_produccion ORDER BY id_lote").fetchall()
            datos["controles"] = [
                {"nombre": nombre, "filas": con.execute(f"SELECT count(*) AS n FROM {vista}").fetchone()["n"]}
                for vista, nombre in CONTROLES]
            if lote_txt:
                if not lote_txt.isdigit():
                    flash("El lote debe ser un número.", "error")
                else:
                    id_lote = int(lote_txt)
                    datos["lote"] = con.execute(SQL_LOTE, (id_lote,)).fetchone()
                    if datos["lote"] is None:
                        flash(f"No existe el lote {id_lote}.", "error")
                    else:
                        datos["clientes"] = con.execute(SQL_CLIENTES, (id_lote,)).fetchall()
                        datos["origen"] = con.execute(SQL_ORIGEN, (id_lote,)).fetchall()
                        datos["ventanas"] = con.execute(SQL_VENTANAS, (id_lote,)).fetchall()
    except psycopg.OperationalError as e:
        flash(f"No hay conexión con PostgreSQL: {primera_linea(e)}", "error")
        return render_template("consultar.html", **datos)

    if datos.get("ventanas"):
        try:
            datos["temperaturas"] = [temperatura(v) for v in datos["ventanas"]]
        except PyMongoError as e:
            datos["mongo_error"] = primera_linea(e)
    return render_template("consultar.html", limite=LIMITE_C, **datos)


# ---------------------------------------------------------------------
# Registro de datos
# ---------------------------------------------------------------------
MENSAJES = {
    "ck_recepcion_litros": "Los litros deben ser mayores que cero.",
    "ck_recepcion_temp": "La temperatura de llegada debe estar entre -5 y 40 °C.",
    "ck_detalle_cantidad": "La cantidad debe ser mayor que cero.",
    "ck_detalle_precio": "El precio unitario debe ser mayor que cero.",
    "fk_recepcion_finca": "La finca no existe.",
    "fk_recepcion_tanque": "El tanque no existe.",
    "fk_recepcion_ruta": "La ruta no existe.",
}


def explicar(e):
    """Traduce el error de la base a un mensaje que dice qué regla se violó."""
    restriccion = getattr(e.diag, "constraint_name", None)
    if restriccion in MENSAJES:
        return f"La base rechazó el dato ({restriccion}): {MENSAJES[restriccion]}"
    return f"La base rechazó el dato: {primera_linea(e)}"


def primera_linea(e):
    return str(e).strip().splitlines()[0] if str(e).strip() else type(e).__name__


def fecha_hora(texto):
    return datetime.strptime(texto, "%Y-%m-%dT%H:%M").replace(tzinfo=COLOMBIA)


def numero(texto, nombre):
    try:
        return Decimal(texto.replace(",", "."))
    except (InvalidOperation, AttributeError):
        raise ValueError(f"{nombre} no es un número válido.")


def catalogos():
    with pg() as con:
        return {
            "fincas": con.execute("""SELECT f.id_finca, f.nombre, p.nombre AS productor
                                     FROM finca f JOIN productor p USING (id_productor)
                                     ORDER BY f.id_finca""").fetchall(),
            "rutas": con.execute("""SELECT r.id_ruta, r.nombre, c.nombre AS centro
                                    FROM ruta r JOIN centro_acopio c USING (id_centro)
                                    ORDER BY r.id_ruta""").fetchall(),
            "tanques": con.execute("""SELECT t.id_tanque, t.capacidad_litros, c.nombre AS centro
                                      FROM tanque t JOIN centro_acopio c USING (id_centro)
                                      ORDER BY t.id_tanque""").fetchall(),
            "clientes": con.execute("SELECT id_cliente, nombre, ciudad FROM cliente ORDER BY nombre").fetchall(),
            "lotes": con.execute("""SELECT l.id_lote, pr.nombre AS producto, l.fecha_vencimiento
                                    FROM lote_produccion l JOIN producto pr USING (id_producto)
                                    ORDER BY l.id_lote""").fetchall(),
        }


@app.route("/registrar")
def registrar():
    try:
        datos = catalogos()
    except psycopg.OperationalError as e:
        flash(f"No hay conexión con PostgreSQL: {primera_linea(e)}", "error")
        datos = {}
    ahora = datetime.now(COLOMBIA).strftime("%Y-%m-%dT%H:%M")
    return render_template("registrar.html", ahora=ahora, **datos)


@app.post("/registrar/recepcion")
def registrar_recepcion():
    f = request.form
    try:
        valores = (int(f["id_finca"]), int(f["id_tanque"]), int(f["id_ruta"]),
                   fecha_hora(f["fecha_hora"]), numero(f["litros"], "Litros"),
                   numero(f["temp_llegada"], "Temperatura"))
        with pg() as con:
            fila = con.execute("""INSERT INTO recepcion (id_finca, id_tanque, id_ruta,
                                      fecha_hora_recepcion, litros, temp_llegada)
                                  VALUES (%s, %s, %s, %s, %s, %s) RETURNING id_recepcion""",
                               valores).fetchone()
        aviso = (f" Llegó a {num(valores[5])} °C: queda en el control de recepciones calientes."
                 if valores[5] > Decimal(str(LIMITE_C)) else "")
        flash(f"Recepción {fila['id_recepcion']} registrada en el tanque {valores[1]}.{aviso}", "ok")
    except ValueError as e:
        flash(str(e), "error")
    except errors.RaiseException as e:      # trigger trg_recepcion_mismo_centro
        flash(f"La base rechazó el dato (trg_recepcion_mismo_centro): {e.diag.message_primary}", "error")
    except psycopg.Error as e:
        flash(explicar(e), "error")
    return redirect(url_for("registrar"))


@app.post("/registrar/lectura")
def registrar_lectura():
    f = request.form
    try:
        id_tanque = int(f["id_tanque"])
        ts = fecha_hora(f["fecha_hora"])
        temp = float(numero(f["temp_leche_c"], "Temperatura"))
        if not -5 <= temp <= 40:            # mismo dominio que recepcion.temp_llegada
            raise ValueError("La temperatura debe estar entre -5 y 40 °C.")
        with pg() as con:                   # consistencia entre las dos bases
            tanque = con.execute("SELECT id_centro FROM tanque WHERE id_tanque = %s",
                                 (id_tanque,)).fetchone()
        if tanque is None:
            raise ValueError(f"El tanque {id_tanque} no existe en la base relacional.")
        lecturas().insert_one({
            "ts": ts.astimezone(timezone.utc),
            "meta": {"id_tanque": id_tanque, "id_centro": tanque["id_centro"], "origen": "registro_manual"},
            "temp_leche_c": temp,
            "agitador": "agitador" in f,
        })
        aviso = " Está por encima de 4 °C." if temp > LIMITE_C else ""
        flash(f"Lectura de {num(temp)} °C registrada en el tanque {id_tanque} "
              f"({ts:%d-%m-%Y %H:%M}).{aviso}", "ok")
    except ValueError as e:
        flash(str(e), "error")
    except psycopg.Error as e:
        flash(explicar(e), "error")
    except PyMongoError as e:
        flash(f"No se pudo guardar en MongoDB: {primera_linea(e)}", "error")
    return redirect(url_for("registrar"))


@app.post("/registrar/despacho")
def registrar_despacho():
    f = request.form
    try:
        id_cliente, id_lote = int(f["id_cliente"]), int(f["id_lote"])
        cantidad = int(f["cantidad"])
        precio = numero(f["precio_unitario"], "Precio unitario")
        with pg() as con:
            lote = con.execute("SELECT fecha_vencimiento FROM lote_produccion WHERE id_lote = %s",
                               (id_lote,)).fetchone()
            if lote is None:
                raise ValueError(f"El lote {id_lote} no existe.")
            if lote["fecha_vencimiento"] <= date.today():       # RN-13
                raise ValueError(f"RN-13: el lote {id_lote} venció el "
                                 f"{lote['fecha_vencimiento']:%d-%m-%Y} y no se puede despachar.")
            calidad = con.execute(SQL_ORIGEN, (id_lote,)).fetchall()
            if not calidad:
                raise ValueError(f"El lote {id_lote} no tiene origen registrado: se perdería la trazabilidad.")
            malas = [r["id_recepcion"] for r in calidad if r["calidad"] != "aprobada"]
            if malas:                                            # RN-09
                raise ValueError(f"RN-09: el lote {id_lote} usa leche no aprobada "
                                 f"(recepciones {', '.join(map(str, malas))}).")
            with con.transaction():         # pedido y detalle se guardan juntos o ninguno
                pedido = con.execute("""INSERT INTO pedido (id_cliente, estado)
                                        VALUES (%s, 'despachado') RETURNING id_pedido""",
                                     (id_cliente,)).fetchone()["id_pedido"]
                con.execute("""INSERT INTO detalle_pedido (id_pedido, id_lote, cantidad, precio_unitario)
                               VALUES (%s, %s, %s, %s)""", (pedido, id_lote, cantidad, precio))
        flash(f"Pedido {pedido} despachado: {cantidad} unidades del lote {id_lote}. "
              f"Consulta el lote para ver al nuevo cliente.", "ok")
    except ValueError as e:
        flash(str(e), "error")
    except psycopg.Error as e:
        flash(explicar(e), "error")
    return redirect(url_for("registrar"))


@app.template_filter("num")
def num(valor, decimales=1):
    if valor is None:
        return "—"
    return f"{float(valor):,.{decimales}f}".replace(",", "X").replace(".", ",").replace("X", ".")


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=int(os.environ.get("PUERTO", "5000")), debug=False)
