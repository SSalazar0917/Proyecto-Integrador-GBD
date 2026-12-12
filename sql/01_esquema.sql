-- =====================================================================
-- Proyecto integrador · Lácteos del Valle S.A.S.
-- Equipo: Sebastián Salazar y Luis Fernando Caicedo
-- 01_esquema.sql · Diseño físico: esquema, tablas y restricciones
-- Motor: PostgreSQL 16
-- Fuente lógica: docs/mer.md (esquema normalizado hasta FNBC, 18 tablas)
-- =====================================================================
-- Convenciones (ver docs/diseno-fisico.md):
--   tablas en singular y snake_case; llave primaria id_<tabla>;
--   pk_, fk_, uq_, ck_ para restricciones; ix_ para índices; v_ para vistas.
--   Todas las llaves foráneas usan ON DELETE RESTRICT: la trazabilidad
--   necesita el historial completo y nada se borra en cascada.
-- =====================================================================

DROP SCHEMA IF EXISTS lacteos CASCADE;
CREATE SCHEMA lacteos;
COMMENT ON SCHEMA lacteos IS 'Base relacional de gestión y trazabilidad de Lácteos del Valle S.A.S.';
SET search_path TO lacteos;

-- ---------------------------------------------------------------------
-- Bloque 1 · Origen y recepción
-- ---------------------------------------------------------------------

CREATE TABLE productor (
    id_productor  INTEGER      GENERATED ALWAYS AS IDENTITY,
    documento     VARCHAR(20)  NOT NULL,
    nombre        VARCHAR(120) NOT NULL,
    telefono      VARCHAR(20),
    CONSTRAINT pk_productor PRIMARY KEY (id_productor),
    CONSTRAINT uq_productor_documento UNIQUE (documento)
);
COMMENT ON TABLE  productor              IS 'Persona que entrega leche desde una o más fincas.';
COMMENT ON COLUMN productor.id_productor IS 'Identificador generado por la base.';
COMMENT ON COLUMN productor.documento    IS 'Documento de identidad o NIT del productor. Llave candidata.';
COMMENT ON COLUMN productor.nombre       IS 'Nombre completo o razón social.';
COMMENT ON COLUMN productor.telefono     IS 'Teléfono de contacto. Opcional.';

CREATE TABLE finca (
    id_finca      INTEGER      GENERATED ALWAYS AS IDENTITY,
    id_productor  INTEGER      NOT NULL,
    nombre        VARCHAR(100) NOT NULL,
    municipio     VARCHAR(60)  NOT NULL,
    CONSTRAINT pk_finca PRIMARY KEY (id_finca),
    CONSTRAINT fk_finca_productor FOREIGN KEY (id_productor)
        REFERENCES productor (id_productor) ON DELETE RESTRICT ON UPDATE RESTRICT
);
COMMENT ON TABLE  finca              IS 'Unidad de producción de un productor.';
COMMENT ON COLUMN finca.id_finca     IS 'Identificador generado por la base.';
COMMENT ON COLUMN finca.id_productor IS 'Productor dueño de la finca.';
COMMENT ON COLUMN finca.nombre       IS 'Nombre de la finca.';
COMMENT ON COLUMN finca.municipio    IS 'Municipio donde está la finca.';

CREATE TABLE centro_acopio (
    id_centro  INTEGER      GENERATED ALWAYS AS IDENTITY,
    nombre     VARCHAR(100) NOT NULL,
    municipio  VARCHAR(60)  NOT NULL,
    CONSTRAINT pk_centro_acopio PRIMARY KEY (id_centro),
    CONSTRAINT uq_centro_acopio_nombre UNIQUE (nombre)
);
COMMENT ON TABLE  centro_acopio           IS 'Lugar donde se recibe y almacena la leche cruda.';
COMMENT ON COLUMN centro_acopio.id_centro IS 'Identificador generado por la base.';
COMMENT ON COLUMN centro_acopio.nombre    IS 'Nombre del centro. Único.';
COMMENT ON COLUMN centro_acopio.municipio IS 'Municipio donde está el centro.';

CREATE TABLE ruta (
    id_ruta    INTEGER     GENERATED ALWAYS AS IDENTITY,
    id_centro  INTEGER     NOT NULL,
    nombre     VARCHAR(60) NOT NULL,
    CONSTRAINT pk_ruta PRIMARY KEY (id_ruta),
    CONSTRAINT uq_ruta_centro_nombre UNIQUE (id_centro, nombre),
    CONSTRAINT fk_ruta_centro FOREIGN KEY (id_centro)
        REFERENCES centro_acopio (id_centro) ON DELETE RESTRICT ON UPDATE RESTRICT
);
COMMENT ON TABLE  ruta           IS 'Ruta de recolección de leche organizada por un centro de acopio.';
COMMENT ON COLUMN ruta.id_ruta   IS 'Identificador generado por la base.';
COMMENT ON COLUMN ruta.id_centro IS 'Centro de acopio que organiza la ruta.';
COMMENT ON COLUMN ruta.nombre    IS 'Nombre de la ruta. Único dentro de cada centro.';

CREATE TABLE tanque (
    id_tanque         INTEGER      GENERATED ALWAYS AS IDENTITY,
    id_centro         INTEGER      NOT NULL,
    capacidad_litros  NUMERIC(8,1) NOT NULL,
    CONSTRAINT pk_tanque PRIMARY KEY (id_tanque),
    CONSTRAINT fk_tanque_centro FOREIGN KEY (id_centro)
        REFERENCES centro_acopio (id_centro) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_tanque_capacidad CHECK (capacidad_litros > 0)
);
COMMENT ON TABLE  tanque                  IS 'Tanque de almacenamiento de leche cruda, con sensores IoT.';
COMMENT ON COLUMN tanque.id_tanque        IS 'Identificador generado por la base. Parte de la llave de trazabilidad.';
COMMENT ON COLUMN tanque.id_centro        IS 'Centro de acopio donde está el tanque.';
COMMENT ON COLUMN tanque.capacidad_litros IS 'Capacidad máxima en litros. Mayor que 0.';

CREATE TABLE recepcion (
    id_recepcion          INTEGER      GENERATED ALWAYS AS IDENTITY,
    id_finca              INTEGER      NOT NULL,
    id_tanque             INTEGER      NOT NULL,
    id_ruta               INTEGER      NOT NULL,
    fecha_hora_recepcion  TIMESTAMPTZ  NOT NULL DEFAULT now(),
    litros                NUMERIC(8,1) NOT NULL,
    temp_llegada          NUMERIC(4,1) NOT NULL,
    CONSTRAINT pk_recepcion PRIMARY KEY (id_recepcion),
    CONSTRAINT fk_recepcion_finca FOREIGN KEY (id_finca)
        REFERENCES finca (id_finca) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_recepcion_tanque FOREIGN KEY (id_tanque)
        REFERENCES tanque (id_tanque) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_recepcion_ruta FOREIGN KEY (id_ruta)
        REFERENCES ruta (id_ruta) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_recepcion_litros CHECK (litros > 0),
    CONSTRAINT ck_recepcion_temp CHECK (temp_llegada BETWEEN -5 AND 40)
);
COMMENT ON TABLE  recepcion                      IS 'Cada entrega de leche de una finca en un tanque.';
COMMENT ON COLUMN recepcion.id_recepcion         IS 'Identificador generado por la base.';
COMMENT ON COLUMN recepcion.id_finca             IS 'Finca de origen de la leche.';
COMMENT ON COLUMN recepcion.id_tanque            IS 'Tanque donde se deposita la leche.';
COMMENT ON COLUMN recepcion.id_ruta              IS 'Ruta de recolección por la que llegó.';
COMMENT ON COLUMN recepcion.fecha_hora_recepcion IS 'Momento de la recepción, con zona horaria. Por defecto, el momento del registro.';
COMMENT ON COLUMN recepcion.litros               IS 'Litros recibidos. Mayor que 0.';
COMMENT ON COLUMN recepcion.temp_llegada         IS 'Temperatura de la leche al llegar, en °C. Entre -5 y 40 (supuesto).';

CREATE TABLE tipo_prueba (
    id_tipo_prueba  INTEGER       GENERATED ALWAYS AS IDENTITY,
    nombre          VARCHAR(60)   NOT NULL,
    categoria       VARCHAR(15)   NOT NULL,
    unidad          VARCHAR(25)   NOT NULL,
    limite_minimo   NUMERIC(14,3),
    limite_maximo   NUMERIC(14,3),
    norma           VARCHAR(60),
    CONSTRAINT pk_tipo_prueba PRIMARY KEY (id_tipo_prueba),
    CONSTRAINT uq_tipo_prueba_nombre UNIQUE (nombre),
    CONSTRAINT ck_tipo_prueba_categoria CHECK (categoria IN ('fisicoquimica', 'microbiologica')),
    CONSTRAINT ck_tipo_prueba_limites CHECK (limite_minimo IS NULL OR limite_maximo IS NULL
                                             OR limite_minimo <= limite_maximo)
);
COMMENT ON TABLE  tipo_prueba                IS 'Catálogo de pruebas de laboratorio con sus límites de aceptación.';
COMMENT ON COLUMN tipo_prueba.id_tipo_prueba IS 'Identificador generado por la base.';
COMMENT ON COLUMN tipo_prueba.nombre         IS 'Nombre de la prueba (grasa, mesófilos, densidad...). Único.';
COMMENT ON COLUMN tipo_prueba.categoria      IS 'fisicoquimica o microbiologica.';
COMMENT ON COLUMN tipo_prueba.unidad         IS 'Unidad en que se expresa el resultado (%, UFC/ml, g/ml...).';
COMMENT ON COLUMN tipo_prueba.limite_minimo  IS 'Valor mínimo aceptable. Nulo si la norma no fija mínimo.';
COMMENT ON COLUMN tipo_prueba.limite_maximo  IS 'Valor máximo aceptable. Nulo si la norma no fija máximo.';
COMMENT ON COLUMN tipo_prueba.norma          IS 'Norma que fija los límites. Nulo si la prueba es solo informativa.';

CREATE TABLE prueba_calidad (
    id_prueba       INTEGER       GENERATED ALWAYS AS IDENTITY,
    id_recepcion    INTEGER       NOT NULL,
    id_tipo_prueba  INTEGER       NOT NULL,
    valor           NUMERIC(14,3) NOT NULL,
    aprobada        BOOLEAN       NOT NULL,
    CONSTRAINT pk_prueba_calidad PRIMARY KEY (id_prueba),
    CONSTRAINT uq_prueba_recepcion_tipo UNIQUE (id_recepcion, id_tipo_prueba),
    CONSTRAINT fk_prueba_recepcion FOREIGN KEY (id_recepcion)
        REFERENCES recepcion (id_recepcion) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_prueba_tipo FOREIGN KEY (id_tipo_prueba)
        REFERENCES tipo_prueba (id_tipo_prueba) ON DELETE RESTRICT ON UPDATE RESTRICT
);
COMMENT ON TABLE  prueba_calidad                IS 'Resultado de una prueba de laboratorio sobre una recepción.';
COMMENT ON COLUMN prueba_calidad.id_prueba      IS 'Identificador generado por la base.';
COMMENT ON COLUMN prueba_calidad.id_recepcion   IS 'Recepción analizada.';
COMMENT ON COLUMN prueba_calidad.id_tipo_prueba IS 'Tipo de prueba. Una sola prueba de cada tipo por recepción.';
COMMENT ON COLUMN prueba_calidad.valor          IS 'Valor medido, en la unidad del tipo de prueba.';
COMMENT ON COLUMN prueba_calidad.aprobada       IS 'Decisión del laboratorio al momento del análisis. Se guarda porque los límites pueden cambiar con el tiempo.';

-- ---------------------------------------------------------------------
-- Bloque 2 · Transformación e inventario
-- ---------------------------------------------------------------------

CREATE TABLE producto (
    id_producto   INTEGER     GENERATED ALWAYS AS IDENTITY,
    nombre        VARCHAR(80) NOT NULL,
    presentacion  VARCHAR(40) NOT NULL,
    CONSTRAINT pk_producto PRIMARY KEY (id_producto),
    CONSTRAINT uq_producto_nombre_presentacion UNIQUE (nombre, presentacion)
);
COMMENT ON TABLE  producto              IS 'Derivado lácteo que fabrica la planta.';
COMMENT ON COLUMN producto.id_producto  IS 'Identificador generado por la base.';
COMMENT ON COLUMN producto.nombre       IS 'Nombre del producto (leche entera, yogur, queso...).';
COMMENT ON COLUMN producto.presentacion IS 'Presentación comercial (bolsa 1 l, vaso 200 g...).';

CREATE TABLE lote_produccion (
    id_lote            INTEGER GENERATED ALWAYS AS IDENTITY,
    id_producto        INTEGER NOT NULL,
    fecha_produccion   DATE    NOT NULL DEFAULT CURRENT_DATE,
    cantidad           INTEGER NOT NULL,
    fecha_vencimiento  DATE    NOT NULL,
    CONSTRAINT pk_lote_produccion PRIMARY KEY (id_lote),
    CONSTRAINT fk_lote_producto FOREIGN KEY (id_producto)
        REFERENCES producto (id_producto) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_lote_cantidad CHECK (cantidad > 0),
    CONSTRAINT ck_lote_vencimiento CHECK (fecha_vencimiento > fecha_produccion)
);
COMMENT ON TABLE  lote_produccion                   IS 'Cantidad de un producto fabricada en una fecha.';
COMMENT ON COLUMN lote_produccion.id_lote           IS 'Identificador generado por la base. Parte de la llave de trazabilidad.';
COMMENT ON COLUMN lote_produccion.id_producto       IS 'Producto fabricado.';
COMMENT ON COLUMN lote_produccion.fecha_produccion  IS 'Fecha de fabricación. Por defecto, la fecha del registro.';
COMMENT ON COLUMN lote_produccion.cantidad          IS 'Unidades fabricadas. Mayor que 0.';
COMMENT ON COLUMN lote_produccion.fecha_vencimiento IS 'Fecha de vencimiento. Posterior a la de producción.';

CREATE TABLE lote_origen (
    id_lote          INTEGER      NOT NULL,
    id_tanque        INTEGER      NOT NULL,
    fecha_recepcion  DATE         NOT NULL,
    litros_usados    NUMERIC(8,1) NOT NULL,
    CONSTRAINT pk_lote_origen PRIMARY KEY (id_lote, id_tanque, fecha_recepcion),
    CONSTRAINT fk_lote_origen_lote FOREIGN KEY (id_lote)
        REFERENCES lote_produccion (id_lote) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_lote_origen_tanque FOREIGN KEY (id_tanque)
        REFERENCES tanque (id_tanque) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_lote_origen_litros CHECK (litros_usados > 0)
);
COMMENT ON TABLE  lote_origen                 IS 'Leche que usó cada lote, por tanque y fecha de recepción. Llave de trazabilidad (Lote, Tanque, Fecha).';
COMMENT ON COLUMN lote_origen.id_lote         IS 'Lote que usó la leche.';
COMMENT ON COLUMN lote_origen.id_tanque       IS 'Tanque de donde salió la leche.';
COMMENT ON COLUMN lote_origen.fecha_recepcion IS 'Fecha en que esa leche se recibió en el tanque.';
COMMENT ON COLUMN lote_origen.litros_usados   IS 'Litros tomados de ese tanque y fecha. Mayor que 0.';

CREATE TABLE insumo (
    id_insumo  INTEGER     GENERATED ALWAYS AS IDENTITY,
    nombre     VARCHAR(60) NOT NULL,
    unidad     VARCHAR(15) NOT NULL,
    CONSTRAINT pk_insumo PRIMARY KEY (id_insumo),
    CONSTRAINT uq_insumo_nombre UNIQUE (nombre)
);
COMMENT ON TABLE  insumo           IS 'Catálogo de insumos de producción (cultivos, azúcar, empaques...).';
COMMENT ON COLUMN insumo.id_insumo IS 'Identificador generado por la base.';
COMMENT ON COLUMN insumo.nombre    IS 'Nombre del insumo. Único.';
COMMENT ON COLUMN insumo.unidad    IS 'Unidad de medida (kg, l, unidades...).';

CREATE TABLE lote_insumo (
    id_lote    INTEGER       NOT NULL,
    id_insumo  INTEGER       NOT NULL,
    cantidad   NUMERIC(10,2) NOT NULL,
    CONSTRAINT pk_lote_insumo PRIMARY KEY (id_lote, id_insumo),
    CONSTRAINT fk_lote_insumo_lote FOREIGN KEY (id_lote)
        REFERENCES lote_produccion (id_lote) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_lote_insumo_insumo FOREIGN KEY (id_insumo)
        REFERENCES insumo (id_insumo) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_lote_insumo_cantidad CHECK (cantidad > 0)
);
COMMENT ON TABLE  lote_insumo           IS 'Insumos que consumió cada lote.';
COMMENT ON COLUMN lote_insumo.id_lote   IS 'Lote que consumió el insumo.';
COMMENT ON COLUMN lote_insumo.id_insumo IS 'Insumo consumido.';
COMMENT ON COLUMN lote_insumo.cantidad  IS 'Cantidad consumida, en la unidad del insumo. Mayor que 0.';

CREATE TABLE bodega (
    id_bodega  INTEGER      GENERATED ALWAYS AS IDENTITY,
    nombre     VARCHAR(60)  NOT NULL,
    ubicacion  VARCHAR(100) NOT NULL,
    CONSTRAINT pk_bodega PRIMARY KEY (id_bodega),
    CONSTRAINT uq_bodega_nombre UNIQUE (nombre)
);
COMMENT ON TABLE  bodega           IS 'Lugar de almacenamiento de producto terminado.';
COMMENT ON COLUMN bodega.id_bodega IS 'Identificador generado por la base.';
COMMENT ON COLUMN bodega.nombre    IS 'Nombre de la bodega. Único.';
COMMENT ON COLUMN bodega.ubicacion IS 'Dirección o ubicación de la bodega.';

CREATE TABLE inventario (
    id_inventario        INTEGER GENERATED ALWAYS AS IDENTITY,
    id_lote              INTEGER NOT NULL,
    id_bodega            INTEGER NOT NULL,
    cantidad_disponible  INTEGER NOT NULL DEFAULT 0,
    CONSTRAINT pk_inventario PRIMARY KEY (id_inventario),
    CONSTRAINT uq_inventario_lote_bodega UNIQUE (id_lote, id_bodega),
    CONSTRAINT fk_inventario_lote FOREIGN KEY (id_lote)
        REFERENCES lote_produccion (id_lote) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_inventario_bodega FOREIGN KEY (id_bodega)
        REFERENCES bodega (id_bodega) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_inventario_cantidad CHECK (cantidad_disponible >= 0)
);
COMMENT ON TABLE  inventario                     IS 'Existencias de un lote en una bodega.';
COMMENT ON COLUMN inventario.id_inventario       IS 'Identificador generado por la base.';
COMMENT ON COLUMN inventario.id_lote             IS 'Lote almacenado.';
COMMENT ON COLUMN inventario.id_bodega           IS 'Bodega donde está. Un solo registro por lote y bodega.';
COMMENT ON COLUMN inventario.cantidad_disponible IS 'Unidades disponibles. No negativo; por defecto 0.';

-- ---------------------------------------------------------------------
-- Bloque 3 · Comercialización
-- ---------------------------------------------------------------------

CREATE TABLE cliente (
    id_cliente  INTEGER      GENERATED ALWAYS AS IDENTITY,
    nit         VARCHAR(15)  NOT NULL,
    nombre      VARCHAR(120) NOT NULL,
    ciudad      VARCHAR(60)  NOT NULL,
    tipo        VARCHAR(15)  NOT NULL,
    CONSTRAINT pk_cliente PRIMARY KEY (id_cliente),
    CONSTRAINT uq_cliente_nit UNIQUE (nit),
    CONSTRAINT ck_cliente_tipo CHECK (tipo IN ('supermercado', 'institucional'))
);
COMMENT ON TABLE  cliente            IS 'Supermercado o cliente institucional que compra productos.';
COMMENT ON COLUMN cliente.id_cliente IS 'Identificador generado por la base.';
COMMENT ON COLUMN cliente.nit        IS 'NIT del cliente. Llave candidata.';
COMMENT ON COLUMN cliente.nombre     IS 'Razón social.';
COMMENT ON COLUMN cliente.ciudad     IS 'Ciudad de entrega.';
COMMENT ON COLUMN cliente.tipo       IS 'supermercado o institucional.';

CREATE TABLE pedido (
    id_pedido   INTEGER     GENERATED ALWAYS AS IDENTITY,
    id_cliente  INTEGER     NOT NULL,
    fecha       DATE        NOT NULL DEFAULT CURRENT_DATE,
    estado      VARCHAR(12) NOT NULL DEFAULT 'registrado',
    CONSTRAINT pk_pedido PRIMARY KEY (id_pedido),
    CONSTRAINT fk_pedido_cliente FOREIGN KEY (id_cliente)
        REFERENCES cliente (id_cliente) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_pedido_estado CHECK (estado IN ('registrado', 'despachado', 'entregado', 'cancelado'))
);
COMMENT ON TABLE  pedido            IS 'Solicitud de compra de un cliente.';
COMMENT ON COLUMN pedido.id_pedido  IS 'Identificador generado por la base.';
COMMENT ON COLUMN pedido.id_cliente IS 'Cliente que hace el pedido.';
COMMENT ON COLUMN pedido.fecha      IS 'Fecha del pedido. Por defecto, la fecha del registro.';
COMMENT ON COLUMN pedido.estado     IS 'registrado, despachado, entregado o cancelado (lista supuesta). Por defecto, registrado.';

CREATE TABLE detalle_pedido (
    id_pedido        INTEGER       NOT NULL,
    id_lote          INTEGER       NOT NULL,
    cantidad         INTEGER       NOT NULL,
    precio_unitario  NUMERIC(12,2) NOT NULL,
    CONSTRAINT pk_detalle_pedido PRIMARY KEY (id_pedido, id_lote),
    CONSTRAINT fk_detalle_pedido FOREIGN KEY (id_pedido)
        REFERENCES pedido (id_pedido) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_detalle_lote FOREIGN KEY (id_lote)
        REFERENCES lote_produccion (id_lote) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT ck_detalle_cantidad CHECK (cantidad > 0),
    CONSTRAINT ck_detalle_precio CHECK (precio_unitario > 0)
);
COMMENT ON TABLE  detalle_pedido                 IS 'Lote y cantidad despachados en un pedido.';
COMMENT ON COLUMN detalle_pedido.id_pedido       IS 'Pedido al que pertenece la línea.';
COMMENT ON COLUMN detalle_pedido.id_lote         IS 'Lote despachado. Permite la trazabilidad lote-cliente.';
COMMENT ON COLUMN detalle_pedido.cantidad        IS 'Unidades despachadas. Mayor que 0.';
COMMENT ON COLUMN detalle_pedido.precio_unitario IS 'Precio por unidad al momento de la venta, en pesos. Mayor que 0.';

-- ---------------------------------------------------------------------
-- Regla de negocio que no se resuelve con la estructura:
-- la ruta y el tanque de una recepción deben ser del mismo centro.
-- ---------------------------------------------------------------------

CREATE FUNCTION fn_recepcion_mismo_centro() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF (SELECT id_centro FROM lacteos.ruta   WHERE id_ruta   = NEW.id_ruta)
       <>
       (SELECT id_centro FROM lacteos.tanque WHERE id_tanque = NEW.id_tanque) THEN
        RAISE EXCEPTION 'La ruta % y el tanque % pertenecen a centros de acopio distintos',
            NEW.id_ruta, NEW.id_tanque;
    END IF;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION fn_recepcion_mismo_centro() IS 'Impide registrar una recepción cuya ruta y tanque son de centros distintos.';

CREATE TRIGGER trg_recepcion_mismo_centro
    BEFORE INSERT OR UPDATE OF id_ruta, id_tanque ON recepcion
    FOR EACH ROW EXECUTE FUNCTION fn_recepcion_mismo_centro();
