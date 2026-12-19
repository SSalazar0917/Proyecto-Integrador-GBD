// =====================================================================
// Proyecto integrador · Lácteos del Valle S.A.S.
// Equipo: Sebastián Salazar y Luis Fernando Caicedo
// 02_temperatura_lote.js · RF-12: temperatura de almacenamiento de un lote
// Motor: MongoDB 9.0
// =====================================================================
// Segunda mitad de la pregunta guía. Los tanques y las ventanas salen de
// la consulta C3 de sql/07_consultas.sql (llave Lote, Tanque, Fecha):
// para el lote 1 son los tanques 1 y 2 el 10-dic-2026, de 05:00 UTC del
// 10-dic a 05:00 UTC del 11-dic (el día completo en hora de Colombia).
// El límite de 4 °C viene del Decreto 616 de 2006 (docs/calidad.md).
// =====================================================================

const bd = db.getSiblingDB("lacteos");

// PARÁMETRO: una entrada por cada fila de C3
const origen = [
  { id_tanque: 1, desde: ISODate("2026-12-10T05:00:00Z"), hasta: ISODate("2026-12-11T05:00:00Z") },
  { id_tanque: 2, desde: ISODate("2026-12-10T05:00:00Z"), hasta: ISODate("2026-12-11T05:00:00Z") }
];

bd.lecturas_tanque.aggregate([
  { $match: { $or: origen.map(o => ({
      "meta.id_tanque": o.id_tanque,
      ts: { $gte: o.desde, $lt: o.hasta }
  })) } },
  { $group: {
      _id: "$meta.id_tanque",
      lecturas:   { $sum: 1 },
      temp_min:   { $min: "$temp_leche_c" },
      temp_max:   { $max: "$temp_leche_c" },
      temp_prom:  { $avg: "$temp_leche_c" },
      sobre_4c:   { $sum: { $cond: [{ $gt: ["$temp_leche_c", 4] }, 1, 0] } },
      sinteticas: { $sum: { $cond: [{ $eq: ["$meta.origen", "sintetico"] }, 1, 0] } }
  } },
  { $project: {
      _id: 0,
      id_tanque: "$_id",
      lecturas: 1,
      temp_min: 1,
      temp_max: 1,
      temp_prom: { $round: ["$temp_prom", 2] },
      pct_sobre_4c: { $round: [{ $multiply: [{ $divide: ["$sobre_4c", "$lecturas"] }, 100] }, 1] },
      sinteticas: 1
  } },
  { $sort: { id_tanque: 1 } }
]);
