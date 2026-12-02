-- ============================================================================
-- Plantillas: las etapas de cada tipo de desarrollo, con sus dias y su bloque
-- ============================================================================
--
-- Cambia el motor de fechas. Hasta la 085 la fecha objetivo salia de un plazo
-- fijo por tipo y origen (6/8, 7/9, 9/11, los del Comite) mas una cadena de
-- empaque con eslabones en fila. Ese modelo no puede escribir lo que pasa de
-- verdad: que el material de empaque lleva 7 meses y corre EN PARALELO con la
-- formula, la estabilidad y el MSP (Claudia, 02/12/2026).
--
-- Este si. Las etapas con el mismo `bloque` corren juntas; los bloques van uno
-- detras de otro. La duracion del proyecto es la suma, bloque por bloque, de
-- la etapa mas larga. Es el modelo que ya usaba la planilla de Desarrollos
-- (dashboard_desarrollos_data.xlsx, hoja Plantillas), con 41 proyectos y dos
-- años de historia encima, asi que no se inventa nada: se adopta.
--
-- Y es DATO, no codigo. Cada vez que un tiempo estaba en un archivo .js habia
-- que desplegar para corregirlo; en una sola tarde cambiaron tres. Aca se
-- editan desde la pantalla.
--
-- Los plazos del Comite no se borran: quedan como referencia, a la vista al
-- lado de lo que da la plantilla. Cuando dos fuentes no coinciden, la app lo
-- dice en vez de elegir una por su cuenta.
--
-- ─── Lo que se sabe de los numeros que entran acá ───────────────────────────
--
-- Son los de la planilla tal cual, sin tocar, para que la migracion sea
-- verificable contra el origen. Dos ya se sabe que estan mal y hay que
-- corregirlos DESDE LA PANTALLA, no acá:
--
--   · Estandar, bloque 1 (material de empaque): dice 45 dias local y 75
--     importado. Con los 210 que corresponden, el estandar local da 8,6 meses
--     y el unico estandar local realmente lanzado tardo 8,3. Ocho dias de
--     diferencia: el 210 es el bueno.
--   · Simple, bloque 1: 14 dias para "Registro MSP + Material empaque +
--     Estabilidad MP". Catorce dias no alcanzan ni para el clise, y los
--     simples locales reales tardaron 117 y 124 dias.
--
-- Se dejan como estaban a proposito: la correccion la hace quien sabe, y queda
-- registrada como un cambio con fecha y autor, no escondida en una migracion.

CREATE TABLE IF NOT EXISTS des_plantillas (
    id      BIGSERIAL PRIMARY KEY,
    tipo    TEXT NOT NULL CHECK (tipo IN ('Complejo', 'Estandar', 'Simple')),
    origen  TEXT NOT NULL CHECK (origen IN ('local', 'importado')),
    orden   INTEGER NOT NULL,
    etapa   TEXT NOT NULL,
    dias    INTEGER NOT NULL CHECK (dias >= 0),
    -- Las etapas del mismo bloque corren en paralelo. El bloque 0 es la
    -- apertura; de ahi en adelante cada bloque espera a que termine el anterior.
    bloque  INTEGER NOT NULL DEFAULT 0,
    aplica  BOOLEAN NOT NULL DEFAULT true,
    rol     TEXT,          -- clave de des_roles; opcional
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT,
    UNIQUE (tipo, origen, orden)
);

CREATE INDEX IF NOT EXISTS des_plantillas_camino_idx ON des_plantillas (tipo, origen, bloque, orden);

INSERT INTO des_plantillas (tipo, origen, orden, etapa, dias, bloque) VALUES
    -- Complejo importado — 7 + 210 + 90 + 90 = 397 dias (13,0 meses)
    ('Complejo', 'importado',  1, 'Solicitud / Justificación',                        7, 0),
    ('Complejo', 'importado',  2, 'Desarrollo fórmula + estabilidad + MSP + empaque', 210, 1),
    ('Complejo', 'importado',  3, 'Equipamiento, moldes y pruebas empaque',           120, 1),
    ('Complejo', 'importado',  4, 'Ensayos, especificaciones y datos logísticos',      90, 2),
    ('Complejo', 'importado',  5, 'Alta Idempiere + Pruebas sensoriales',              14, 2),
    ('Complejo', 'importado',  6, 'Gestión muestras + Cotizaciones MP/COMP',           21, 2),
    ('Complejo', 'importado',  7, 'Costeo',                                            14, 3),
    ('Complejo', 'importado',  8, 'Compras (MP + material empaque)',                   90, 3),
    ('Complejo', 'importado',  9, 'Alta plan de producción y envasado',                14, 3),
    ('Complejo', 'importado', 10, 'Liberación al mercado',                              1, 3),

    -- Complejo local — 7 + 210 + 90 + 30 = 337 dias (11,1 meses)
    ('Complejo', 'local',  1, 'Solicitud / Justificación',                         7, 0),
    ('Complejo', 'local',  2, 'Desarrollo fórmula + estabilidad + MSP + empaque', 210, 1),
    ('Complejo', 'local',  3, 'Equipamiento, moldes y pruebas empaque',           120, 1),
    ('Complejo', 'local',  4, 'Ensayos, especificaciones y datos logísticos',      90, 2),
    ('Complejo', 'local',  5, 'Alta Idempiere + Pruebas sensoriales',              14, 2),
    ('Complejo', 'local',  6, 'Gestión muestras + Cotizaciones MP/COMP',            7, 2),
    ('Complejo', 'local',  7, 'Costeo',                                            14, 3),
    ('Complejo', 'local',  8, 'Compras (MP + material empaque)',                   30, 3),
    ('Complejo', 'local',  9, 'Alta plan de producción y envasado',                14, 3),
    ('Complejo', 'local', 10, 'Liberación al mercado',                              1, 3),

    -- Estandar importado — 7 + 75 + 14 + 75 = 171 dias (5,6 meses)
    ('Estandar', 'importado', 1, 'Solicitud / Justificación',                                 7, 0),
    ('Estandar', 'importado', 2, 'Material empaque + Habilitación MSP + Solicitud muestras', 75, 1),
    ('Estandar', 'importado', 3, 'Ensayos y especificaciones',                               14, 2),
    ('Estandar', 'importado', 4, 'Alta Idempiere + Pruebas sensoriales',                     14, 2),
    ('Estandar', 'importado', 5, 'Costeo',                                                   14, 3),
    ('Estandar', 'importado', 6, 'Compras producto terminado',                               75, 3),
    ('Estandar', 'importado', 7, 'Liberación al mercado',                                     1, 3),

    -- Estandar local — 7 + 45 + 14 + 30 = 96 dias (3,2 meses)
    ('Estandar', 'local', 1, 'Solicitud / Justificación',                                 7, 0),
    ('Estandar', 'local', 2, 'Material empaque + Habilitación MSP + Solicitud muestras', 45, 1),
    ('Estandar', 'local', 3, 'Ensayos y especificaciones',                               14, 2),
    ('Estandar', 'local', 4, 'Alta Idempiere + Pruebas sensoriales',                     14, 2),
    ('Estandar', 'local', 5, 'Costeo',                                                   14, 3),
    ('Estandar', 'local', 6, 'Compras producto terminado',                               30, 3),
    ('Estandar', 'local', 7, 'Liberación al mercado',                                     1, 3),

    -- Simple importado — 7 + 14 + 14 + 120 = 155 dias (5,1 meses)
    ('Simple', 'importado', 1, 'Solicitud / Justificación',                         7, 0),
    ('Simple', 'importado', 2, 'Registro MSP + Material empaque + Estabilidad MP', 14, 1),
    ('Simple', 'importado', 3, 'Ensayos, especificaciones e informe estabilidad',  14, 2),
    ('Simple', 'importado', 4, 'Alta Idempiere + Pruebas sensoriales',             14, 2),
    ('Simple', 'importado', 5, 'Gestión muestras + Cotizaciones MP/COMP',          14, 2),
    ('Simple', 'importado', 6, 'Costeo',                                           14, 3),
    ('Simple', 'importado', 7, 'Compras material empaque',                        120, 3),
    ('Simple', 'importado', 8, 'Alta plan de producción y envasado',               14, 3),
    ('Simple', 'importado', 9, 'Liberación al mercado',                             1, 3),

    -- Simple local — 7 + 14 + 14 + 30 = 65 dias (2,1 meses)
    ('Simple', 'local', 1, 'Solicitud / Justificación',                         7, 0),
    ('Simple', 'local', 2, 'Registro MSP + Material empaque + Estabilidad MP', 14, 1),
    ('Simple', 'local', 3, 'Ensayos, especificaciones e informe estabilidad',  14, 2),
    ('Simple', 'local', 4, 'Alta Idempiere + Pruebas sensoriales',             14, 2),
    ('Simple', 'local', 5, 'Gestión muestras + Cotizaciones MP/COMP',          14, 2),
    ('Simple', 'local', 6, 'Costeo',                                           14, 3),
    ('Simple', 'local', 7, 'Compras material empaque',                         30, 3),
    ('Simple', 'local', 8, 'Alta plan de producción y envasado',               14, 3),
    ('Simple', 'local', 9, 'Liberación al mercado',                             1, 3)
ON CONFLICT (tipo, origen, orden) DO NOTHING;

-- ─── Las etapas de cada proyecto ────────────────────────────────────────────
--
-- Copia de la plantilla hecha el dia que el proyecto se abre, con las fechas
-- ya resueltas. Es copia y no referencia a proposito: si mañana se corrige la
-- plantilla, los proyectos en curso NO cambian de fecha solos. La fecha de un
-- proyecto abierto es un compromiso, no un calculo que se rehace cada vez que
-- alguien edita una tabla.
CREATE TABLE IF NOT EXISTS des_proyecto_etapas (
    id            BIGSERIAL PRIMARY KEY,
    proyecto_id   BIGINT NOT NULL REFERENCES des_proyectos (id) ON DELETE CASCADE,
    orden         INTEGER NOT NULL,
    bloque        INTEGER NOT NULL,
    etapa         TEXT NOT NULL,
    dias          INTEGER NOT NULL,
    -- Cuando tiene que estar terminada. Sale del fin de su bloque, asi que
    -- todas las etapas de un bloque comparten fecha: corren juntas.
    fecha_fin     DATE,
    estado        TEXT NOT NULL DEFAULT 'pendiente'
                  CHECK (estado IN ('pendiente', 'hecha', 'no_aplica')),
    fecha_hecha   DATE,
    comentario    TEXT,
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT,
    UNIQUE (proyecto_id, orden)
);

CREATE INDEX IF NOT EXISTS des_proy_etapas_idx ON des_proyecto_etapas (proyecto_id, bloque, orden);

-- ─── Cargas retroactivas ────────────────────────────────────────────────────
--
-- De los 13 proyectos "cumplidos" de la planilla, SEIS tienen la misma fecha
-- de ingreso que de lanzamiento, y uno tiene seis dias. No son proyectos: son
-- altas cargadas despues, cuando el producto ya estaba en la calle. Contarlos
-- en Cumplimiento haria creer que se lanza en un mes.
ALTER TABLE des_proyectos
    ADD COLUMN IF NOT EXISTS migracion BOOLEAN NOT NULL DEFAULT false;

COMMENT ON COLUMN des_proyectos.migracion IS
    'Carga retroactiva: el proyecto ya estaba terminado cuando se cargo. No entra en Cumplimiento.';
