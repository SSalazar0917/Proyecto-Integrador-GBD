-- =====================================================================
-- Proyecto integrador · Lácteos del Valle S.A.S.
-- Equipo: Sebastián Salazar y Luis Fernando Caicedo
-- 04_datos_prueba.sql · Datos de prueba
-- Motor: PostgreSQL 16
-- =====================================================================
-- Datos inventados para probar el esquema y las vistas. Los parámetros de
-- laboratorio siguen los del dataset de tanques (grasa, UFC, células
-- somáticas, urea), pero los valores son ilustrativos.
-- Los id se generan solos, en el orden de inserción (1, 2, 3...).
-- =====================================================================

SET search_path TO lacteos;

INSERT INTO centro_acopio (nombre, municipio) VALUES
    ('Centro de acopio Buga',  'Guadalajara de Buga'),   -- 1
    ('Centro de acopio Tuluá', 'Tuluá');                 -- 2

INSERT INTO ruta (id_centro, nombre) VALUES
    (1, 'Ruta Norte'),    -- 1
    (1, 'Ruta Sur'),      -- 2
    (2, 'Ruta Centro');   -- 3

INSERT INTO tanque (id_centro, capacidad_litros) VALUES
    (1, 5000),   -- 1
    (1, 3000),   -- 2
    (2, 4000);   -- 3

INSERT INTO productor (documento, nombre, telefono) VALUES
    ('1111111111', 'Productor de prueba Uno',  '3000000001'),   -- 1
    ('2222222222', 'Productor de prueba Dos',  '3000000002'),   -- 2
    ('900000001',  'Lechería de prueba S.A.S.', NULL);          -- 3

INSERT INTO finca (id_productor, nombre, municipio) VALUES
    (1, 'La Esperanza', 'Guadalajara de Buga'),   -- 1
    (1, 'El Recreo',    'San Pedro'),             -- 2
    (2, 'Villa Clara',  'Guadalajara de Buga'),   -- 3
    (3, 'Monteverde',   'Tuluá');                 -- 4

-- Límites de la leche cruda: Decreto 616 de 2006 (y Decreto 1880 de 2011 para proteína),
-- según el Perfil sanitario nacional de leche cruda del Ministerio de Salud.
-- Células somáticas y urea no tienen límite legal: son informativas.
INSERT INTO tipo_prueba (nombre, categoria, unidad, limite_minimo, limite_maximo, norma) VALUES
    ('Grasa',                          'fisicoquimica',  '% m/v',            3.00,   NULL,   'Decreto 616 de 2006'),    -- 1
    ('Recuento de mesófilos aerobios', 'microbiologica', 'UFC/ml',           NULL,   700000, 'Decreto 616 de 2006'),    -- 2
    ('Células somáticas',              'microbiologica', 'cél/ml',           NULL,   NULL,   NULL),                     -- 3
    ('Urea',                           'fisicoquimica',  'mg/dl',            NULL,   NULL,   NULL),                     -- 4
    ('Proteína',                       'fisicoquimica',  '% m/v',            2.90,   NULL,   'Decreto 1880 de 2011'),   -- 5
    ('Extracto seco total',            'fisicoquimica',  '% m/m',            11.30,  NULL,   'Decreto 616 de 2006'),    -- 6
    ('Densidad a 15 °C',               'fisicoquimica',  'g/ml',             1.030,  1.033,  'Decreto 616 de 2006'),    -- 7
    ('Acidez',                         'fisicoquimica',  '% ácido láctico',  0.13,   0.17,   'Decreto 616 de 2006'),    -- 8
    ('Inhibidores (antibióticos)',     'fisicoquimica',  '0 ausencia, 1 presencia', NULL, 0, 'Decreto 616 de 2006');    -- 9

INSERT INTO recepcion (id_finca, id_tanque, id_ruta, fecha_hora_recepcion, litros, temp_llegada) VALUES
    (1, 1, 1, '2026-12-10 06:10-05', 820, 3.9),   -- 1
    (2, 1, 2, '2026-12-10 06:40-05', 690, 4.0),   -- 2
    (3, 2, 1, '2026-12-10 07:05-05', 900, 3.9),   -- 3
    (1, 1, 1, '2026-12-11 06:15-05', 760, 4.0),   -- 4
    (4, 3, 3, '2026-12-11 06:30-05', 980, 3.7),   -- 5
    (3, 2, 2, '2026-12-11 07:00-05', 540, 6.8);   -- 6 (llegó caliente y con mesófilos altos)

INSERT INTO prueba_calidad (id_recepcion, id_tipo_prueba, valor, aprobada) VALUES
    (1, 1, 3.6, TRUE),  (1, 2, 45000, TRUE),  (1, 5, 3.2, TRUE),  (1, 7, 1.031, TRUE),
    (1, 8, 0.15, TRUE), (1, 9, 0, TRUE),
    (2, 1, 3.4, TRUE),  (2, 2, 60000, TRUE),  (2, 9, 0, TRUE),
    (3, 1, 3.8, TRUE),  (3, 2, 52000, TRUE),  (3, 3, 210000, TRUE), (3, 9, 0, TRUE),
    (4, 1, 3.5, TRUE),  (4, 2, 48000, TRUE),  (4, 9, 0, TRUE),
    (5, 1, 3.7, TRUE),  (5, 2, 55000, TRUE),  (5, 4, 25, TRUE),     (5, 9, 0, TRUE),
    (6, 1, 3.3, TRUE),  (6, 2, 850000, FALSE), (6, 9, 0, TRUE);   -- recepción 6: mesófilos por encima del límite

INSERT INTO producto (nombre, presentacion) VALUES
    ('Leche entera',    'Bolsa 1 l'),     -- 1
    ('Yogur natural',   'Vaso 200 g'),    -- 2
    ('Queso campesino', 'Bloque 500 g');  -- 3

INSERT INTO lote_produccion (id_producto, fecha_produccion, cantidad, fecha_vencimiento) VALUES
    (1, '2026-12-11', 2200, '2026-12-21'),   -- 1
    (2, '2026-12-11', 3000, '2027-01-05'),   -- 2
    (3, '2026-12-12',  180, '2027-01-11');   -- 3

INSERT INTO lote_origen (id_lote, id_tanque, fecha_recepcion, litros_usados) VALUES
    (1, 1, '2026-12-10', 1400),
    (1, 2, '2026-12-10',  800),
    (2, 1, '2026-12-11',  600),
    (3, 3, '2026-12-11',  900);

INSERT INTO insumo (nombre, unidad) VALUES
    ('Cultivo láctico', 'kg'),        -- 1
    ('Cuajo',           'l'),         -- 2
    ('Bolsa de 1 l',    'unidades');  -- 3

INSERT INTO lote_insumo (id_lote, id_insumo, cantidad) VALUES
    (1, 3, 2200),
    (2, 1, 1.5),
    (3, 2, 0.4);

INSERT INTO bodega (nombre, ubicacion) VALUES
    ('Bodega Buga', 'Planta principal, Guadalajara de Buga'),  -- 1
    ('Bodega Cali', 'Centro de distribución, Cali');          -- 2

INSERT INTO inventario (id_lote, id_bodega, cantidad_disponible) VALUES
    (1, 1,  700),
    (1, 2,  500),
    (2, 1, 2600),
    (3, 1,  180);

INSERT INTO cliente (nit, nombre, ciudad, tipo) VALUES
    ('800000001', 'Supermercado de prueba A',        'Cali',     'supermercado'),    -- 1
    ('800000002', 'Supermercado de prueba B',        'Palmira',  'supermercado'),    -- 2
    ('890000003', 'Comedor institucional de prueba', 'Tuluá',    'institucional');   -- 3

INSERT INTO pedido (id_cliente, fecha, estado) VALUES
    (1, '2026-12-11', 'despachado'),   -- 1
    (2, '2026-12-11', 'entregado'),    -- 2
    (3, '2026-12-12', 'registrado');   -- 3

INSERT INTO detalle_pedido (id_pedido, id_lote, cantidad, precio_unitario) VALUES
    (1, 1, 600, 4200),
    (1, 2, 200, 2900),
    (2, 1, 400, 4150),
    (3, 2, 200, 2800);
