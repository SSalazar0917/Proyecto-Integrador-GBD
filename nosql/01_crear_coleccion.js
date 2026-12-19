// =====================================================================
// Proyecto integrador · Lácteos del Valle S.A.S.
// Equipo: Sebastián Salazar y Luis Fernando Caicedo
// 01_crear_coleccion.js · Colección time-series de lecturas de tanques
// Motor: MongoDB 9.0 (time-series desde la 5.0)
// =====================================================================
// Uso: en mongosh o en la consola MONGOSH de Compass, pegar y ejecutar.
// Borra y recrea la colección: solo para la base de pruebas.
// =====================================================================

const bd = db.getSiblingDB("lacteos");

bd.lecturas_tanque.drop();

bd.createCollection("lecturas_tanque", {
  timeseries: {
    timeField: "ts",          // fecha y hora de la lectura, en UTC
    metaField: "meta",        // { id_tanque, id_centro, origen }
    granularity: "minutes"    // lecturas cada pocos minutos
  }
});

// Las consultas de trazabilidad filtran por tanque y rango de fechas,
// igual que la llave (Lote, Tanque, Fecha) de la base relacional.
bd.lecturas_tanque.createIndex({ "meta.id_tanque": 1, ts: 1 });

print("Colección lacteos.lecturas_tanque creada");
