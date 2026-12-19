# Prototipo de trazabilidad

**Proyecto:** Lácteos del Valle S.A.S. · Proyecto integrador
**Equipo:** Sebastián Salazar y Luis Fernando Caicedo
**Sesión:** 19-dic-2026
**Resultado:** una aplicación web local que responde la pregunta guía en vivo y permite registrar datos para mostrar que la respuesta cambia y que las bases rechazan datos inválidos.

| Archivo | Contenido |
| --- | --- |
| [prototipo/app.py](../prototipo/app.py) | Aplicación Flask: consultas y registros |
| [prototipo/templates/](../prototipo/templates/) | Páginas: consultar lote y registrar datos |
| [prototipo/configurar.ps1](../prototipo/configurar.ps1) | Instala las librerías y crea el usuario `app_lacteos` (se corre una vez) |
| [prototipo/iniciar.ps1](../prototipo/iniciar.ps1) | Abre el prototipo en `http://127.0.0.1:5000` |
| [sql/08_rol_app.sql](../sql/08_rol_app.sql) | Permisos mínimos del usuario de la aplicación |

---

## 1. Alcance

**Hecho:** la entrega final pide un prototipo funcional que responda la pregunta guía en vivo.

**Decisión del equipo (19-dic):** opción B, consulta más registro. No es un CRUD completo: editar y borrar en las 18 tablas ya lo hacen pgAdmin y Compass, y no lo pide el caso.

| Función | Base | Requerimiento |
| --- | --- | --- |
| Consultar un lote: producto, clientes, origen y temperatura de almacenamiento | PostgreSQL y MongoDB | RF-10, RF-11, RF-12 |
| Ver los controles de calidad de datos (vistas `v_control_*`) | PostgreSQL | RNF-02 |
| Registrar una recepción de leche | PostgreSQL | RF-03 |
| Registrar una lectura del sensor de un tanque | MongoDB | RF-09 |
| Registrar un despacho (pedido con un lote) | PostgreSQL | RF-08 |

## 2. Arquitectura

```mermaid
flowchart LR
    U[Navegador] -->|HTTP local| A[Aplicación Flask<br/>prototipo/app.py]
    A -->|usuario app_lacteos<br/>SELECT + INSERT| P[(PostgreSQL 16<br/>esquema lacteos)]
    A -->|lecturas_tanque| M[(MongoDB 9.0<br/>time-series)]
    P -. llave Lote, Tanque, Fecha .- M
```

- El navegador nunca se conecta a las bases: lo hace la aplicación.
- La aplicación entra a PostgreSQL como `app_lacteos`, que solo puede leer el esquema e insertar en `recepcion`, `pedido` y `detalle_pedido`. No puede borrar, actualizar ni cambiar la estructura (RNF-07).
- La contraseña vive en `prototipo/.env`, que no se sube a GitHub.
- Las consultas son las mismas de [07_consultas.sql](../sql/07_consultas.sql) (C1, C2 y C3) y de [02_temperatura_lote.js](../nosql/02_temperatura_lote.js).
- Si MongoDB no responde, la página muestra igual los datos de PostgreSQL y avisa del fallo.
- En la parte de nube, la misma aplicación se apunta a las bases administradas cambiando `.env`.

## 3. Reglas que se ven en vivo

| Qué se intenta | Quién lo rechaza | Mensaje |
| --- | --- | --- |
| Ruta y tanque de centros de acopio distintos | *Trigger* `trg_recepcion_mismo_centro` | Nombra el trigger y los dos centros |
| Litros ≤ 0 o temperatura fuera de -5 a 40 °C | `CHECK` de `recepcion` | Nombra la restricción |
| Despachar un lote vencido (RN-13) | La aplicación, antes de guardar | Fecha de vencimiento |
| Despachar un lote con leche no aprobada (RN-09) | La aplicación, antes de guardar | Recepciones no aprobadas |
| Cantidad o precio ≤ 0 en un despacho | `CHECK` de `detalle_pedido` | El pedido tampoco se guarda: van en una sola transacción |
| Lectura de un tanque que no existe | La aplicación consulta PostgreSQL antes de escribir en MongoDB | Consistencia entre las dos bases |

RN-09 y RN-13 se validan en la aplicación porque cruzan varias tablas y la normalización no las resuelve ([bitácora del 5-dic](bitacora.md)). Las vistas de control siguen detectando cualquier caso que entre por otro camino.

## 4. Cómo correrlo

Requisitos: PostgreSQL 16 con la base montada, MongoDB con `lacteos.lecturas_tanque` ([nosql.md](nosql.md)) y Python 3.10 o más reciente.

```powershell
cd "ruta\del\repositorio"
powershell -ExecutionPolicy Bypass -File .\prototipo\configurar.ps1   # una vez
powershell -ExecutionPolicy Bypass -File .\prototipo\iniciar.ps1      # cada vez
```

`configurar.ps1` pide la contraseña de `postgres` y una nueva para `app_lacteos`, sin mostrarlas. Si se vuelve a montar la base, hay que correrlo otra vez.

## 5. Guion para la sustentación

1. Consultar el **lote 1**: dos clientes, origen en los tanques 1 y 2 del 10-dic, temperatura entre 3,4 y 4,0 °C.
2. Registrar una **lectura de 6,5 °C** en el tanque 2 el 10-12-2026 y volver a consultar: el tanque 2 pasa a "superó 4 °C".
3. **Despachar** 100 unidades del lote 1 al comedor institucional y volver a consultar: aparece un tercer cliente.
4. Intentar una recepción con **ruta y tanque de centros distintos**: el trigger la rechaza.
5. Intentar una recepción de **-5 litros** o a **50 °C**: el `CHECK` la rechaza y dice cuál.

Con los datos de prueba actuales ningún lote usa leche rechazada (la recepción 6 no entró a ningún lote), así que RN-09 no se puede mostrar en vivo sin agregar un lote con ese origen.

Para volver al estado inicial, montar de nuevo las bases (`montar_bd.ps1`, reimportar las lecturas) y correr `configurar.ps1`.
