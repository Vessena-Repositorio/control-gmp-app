-- ============================================================================
-- El material de empaque es su propia cadena, con su tipo y su origen
-- ============================================================================
--
-- Claudia, 02/12/2026. Hasta ahora `origen` significaba dos cosas a la vez y
-- eso mezclaba dos preguntas distintas: de donde viene el PRODUCTO TERMINADO,
-- y de donde viene y cuan complicada es la ETIQUETA. El plazo del empaque no
-- depende del producto: un Simple local con etiqueta importada compleja puede
-- tardar mas que un Estandar local con etiqueta simple local, y con el modelo
-- anterior los dos caian en la misma plantilla y les salia la misma fecha.
--
-- Armarlo como plantillas completas serian 24 caminos para mantener. Se parte
-- en dos: el camino del PRODUCTO (6, los que ya estan) y el camino del
-- EMPAQUE (4). El proyecto elige uno de cada uno.
--
-- ─── Lo que dijo Claudia, y lo que deduje ──────────────────────────────────
--
-- SUYO:
--   · El producto terminado importado NO lleva esta eleccion. "Solo tiene
--     diseño de arte simple; el manufacturador se encarga del desarrollo del
--     material de empaque y es de linea en general."
--   · El empaque COMPLEJO tiene etapas: diseño, tipo de material, dimensional,
--     solicitud de muestras -- "aca es donde demora si es importado" -- y
--     pruebas en maquina en Vessena.
--   · El empaque SIMPLE "solo es arte, porque el dimensional ya esta: es otra
--     etiqueta mas de lo que ya tenemos".
--   · Eleccion del material y dimensional: 2 meses si es importado, 1 si es
--     local.
--   · El empaque complejo, en total, son 7 meses.
--
-- DEDUCIDO, y por eso hay que revisarlo en pantalla:
--   · El reparto de los 7 meses del complejo local entre sus etapas. El total
--     es el suyo y el dimensional tambien; diseño, muestras, pruebas, clise y
--     produccion los distribui yo para que sumen 210 dias exactos.
--   · Clise 1 mes, produccion 2 y embarque 4 vienen de la cadena de empaque
--     que ya estaba cargada.
--   · El arte del empaque simple: mes y medio, que es lo que ella habia dado
--     para el arte de un proyecto Simple.
--   · Las muestras del importado: el doble que las del local, porque dijo que
--     ahi es donde demora, pero no dijo cuanto.
--
-- ─── Como se engancha con lo que ya hay ────────────────────────────────────
--
-- La cadena del empaque es SECUENCIAL -- el clise se hace sobre el arte -- y
-- al mismo tiempo corre EN PARALELO con la formula, el MSP y las muestras del
-- producto. Para eso `offset_dias`: cada etapa dice cuantos dias despues del
-- arranque de su bloque empieza. Asi una subcadena en fila vive adentro de un
-- bloque que corre en paralelo con el resto, sin inventar otro mecanismo.

ALTER TABLE des_plantillas
    ADD COLUMN IF NOT EXISTS offset_dias INTEGER NOT NULL DEFAULT 0;

ALTER TABLE des_proyecto_etapas
    ADD COLUMN IF NOT EXISTS offset_dias INTEGER NOT NULL DEFAULT 0;

COMMENT ON COLUMN des_proyecto_etapas.offset_dias IS
    'Dias despues del arranque del bloque en que empieza esta etapa. 0 = arranca con el bloque.';

-- El proyecto elige su variante de empaque. NULL en los dos campos = no
-- aplica, que es el caso del producto terminado importado.
ALTER TABLE des_proyectos
    ADD COLUMN IF NOT EXISTS empaque_tipo   TEXT CHECK (empaque_tipo IN ('simple', 'complejo')),
    ADD COLUMN IF NOT EXISTS empaque_origen TEXT CHECK (empaque_origen IN ('local', 'importado'));

-- ─── Las cuatro cadenas del empaque ─────────────────────────────────────────
--
-- Secuenciales: cada etapa empieza cuando termina la anterior. El `orden` es
-- el orden real de la cadena.
CREATE TABLE IF NOT EXISTS des_plantillas_empaque (
    id      BIGSERIAL PRIMARY KEY,
    tipo    TEXT NOT NULL CHECK (tipo IN ('simple', 'complejo')),
    origen  TEXT NOT NULL CHECK (origen IN ('local', 'importado')),
    orden   INTEGER NOT NULL,
    etapa   TEXT NOT NULL,
    dias    INTEGER NOT NULL CHECK (dias >= 0),
    aplica  BOOLEAN NOT NULL DEFAULT true,
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT,
    UNIQUE (tipo, origen, orden)
);

INSERT INTO des_plantillas_empaque (tipo, origen, orden, etapa, dias) VALUES
    -- Complejo local — 210 dias (7 meses, el total que dio Claudia)
    ('complejo', 'local', 1, 'Diseño del arte',                    60),
    ('complejo', 'local', 2, 'Tipo de material y dimensional',     30),
    ('complejo', 'local', 3, 'Solicitud de muestras',              30),
    ('complejo', 'local', 4, 'Pruebas en máquina en Vessena',      15),
    ('complejo', 'local', 5, 'Clisé',                              30),
    ('complejo', 'local', 6, 'Producción del empaque',             45),

    -- Complejo importado — 345 dias (11,3 meses). Sin clise; el embarque manda,
    -- y las muestras demoran el doble que en el local.
    ('complejo', 'importado', 1, 'Diseño del arte',                 60),
    ('complejo', 'importado', 2, 'Tipo de material y dimensional',  60),
    ('complejo', 'importado', 3, 'Solicitud de muestras',           60),
    ('complejo', 'importado', 4, 'Pruebas en máquina en Vessena',   15),
    ('complejo', 'importado', 5, 'Producción del empaque',          30),
    ('complejo', 'importado', 6, 'Embarque',                       120),

    -- Simple local — 135 dias (4,4 meses). Solo arte: el dimensional ya esta,
    -- es otra etiqueta mas de las que ya tenemos.
    ('simple', 'local', 1, 'Diseño del arte',       45),
    ('simple', 'local', 2, 'Clisé',                 30),
    ('simple', 'local', 3, 'Producción del empaque', 60),

    -- Simple importado — 195 dias (6,4 meses)
    ('simple', 'importado', 1, 'Diseño del arte',        45),
    ('simple', 'importado', 2, 'Producción del empaque', 30),
    ('simple', 'importado', 3, 'Embarque',              120)
ON CONFLICT (tipo, origen, orden) DO NOTHING;

CREATE INDEX IF NOT EXISTS des_plant_empaque_idx ON des_plantillas_empaque (tipo, origen, orden);
