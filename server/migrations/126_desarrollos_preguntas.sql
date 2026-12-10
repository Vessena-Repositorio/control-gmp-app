-- ============================================================================
-- Las preguntas que cambian el plan
-- ============================================================================
--
-- Claudia, 09/12/2026, punto B.1 del pedido de ajustes. Dos temas del Complejo
-- local ya no tienen un plazo fijo: dependen de algo que hay que preguntar.
--
--   Solicitud de muestras de MP
--     Materia prima importada -> 45 días
--     Materia prima local -> 30 días
--     "Si la MP es esencia, son siempre 45 días y la app no pregunta el
--      origen."
--
--   Datos logísticos
--     "No depende de local o importado. Depende de la caja o la funda:
--      se usa una caja o funda ya existente -> 15 días;
--      requiere desarrollar una caja o funda nueva -> 45 días."
--
-- ─── Por qué una tabla de preguntas y no dos columnas ──────────────────────
--
-- Porque van a ser más. En este mismo pedido ya hay una tercera (equipamiento)
-- y una cuarta (si el producto es cosmético, que lleva la habilitación de 90 a
-- 120 días), y ella misma dice de la del cosmético que "tiene que salir de una
-- marca del proyecto, no de una carga manual". Con una columna por pregunta,
-- cada una nueva es una migración, un campo en el formulario y un if en el
-- código. Así, es una fila.
--
-- La esencia entra como una TERCERA OPCIÓN de la misma pregunta y no como una
-- pregunta aparte: "la app no pregunta el origen" se cumple igual -- quien
-- elige "es una esencia" no tiene que decir de dónde viene -- y es una
-- pregunta menos en pantalla.
--
-- ─── Cuándo se pregunta ────────────────────────────────────────────────────
--
-- `si_lleva` nombra el tema que la pregunta afecta: si el plan del proyecto no
-- tiene ese tema, la pregunta no se hace. Así no hay que listar caminos a
-- mano, y el día que otro camino gane el tema, la pregunta lo acompaña.
--
-- `tipo`, `origen` y `clase` acotan además dónde vale, porque un mismo nombre
-- de tema puede estar en caminos donde la pregunta no cambia nada: "Datos
-- logísticos" existe también en el Simple local con cambio de color, y ahí
-- Claudia no pidió nada. Preguntar algo que no mueve ninguna fecha es peor
-- que no preguntarlo.

CREATE TABLE IF NOT EXISTS des_preguntas (
    clave    TEXT PRIMARY KEY,
    -- Se pregunta solo si el plan del proyecto tiene este tema.
    si_lleva TEXT NOT NULL,
    -- Y solo en estos caminos. NULL = en cualquiera.
    tipo     TEXT CHECK (tipo IN ('Complejo', 'Estandar', 'Simple')),
    origen   TEXT CHECK (origen IN ('local', 'importado')),
    clase    TEXT,
    titulo   TEXT NOT NULL,
    ayuda    TEXT,
    -- [{"valor": "...", "etiqueta": "...", "ayuda": "..."}]
    opciones JSONB NOT NULL,
    por_defecto TEXT,
    orden    INTEGER NOT NULL DEFAULT 1,
    aplica   BOOLEAN NOT NULL DEFAULT true,
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT
);

COMMENT ON TABLE des_preguntas IS
    'Preguntas que se hacen al abrir el proyecto y que cambian su plan. Se hacen solo si el plan lleva el tema que nombra si_lleva.';

CREATE TABLE IF NOT EXISTS des_proyecto_respuestas (
    proyecto_id BIGINT NOT NULL REFERENCES des_proyectos(id) ON DELETE CASCADE,
    pregunta    TEXT NOT NULL,
    valor       TEXT NOT NULL,
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT,
    PRIMARY KEY (proyecto_id, pregunta)
);

COMMENT ON TABLE des_proyecto_respuestas IS
    'Lo que contestó cada proyecto. Cambiar una respuesta recalcula el Gantt entero.';

-- ─── La condición nueva en la tabla de reglas ──────────────────────────────
--
-- Es la misma mecánica que la 107 (la regla depende de la etiqueta) y la 111
-- (depende de un tema opcional): una condición más sobre la misma tabla, así
-- las tres se leen juntas en la pantalla de Plantillas.

ALTER TABLE des_plantillas_variante
    ADD COLUMN IF NOT EXISTS pregunta  TEXT,
    ADD COLUMN IF NOT EXISTS respuesta TEXT;

COMMENT ON COLUMN des_plantillas_variante.pregunta IS
    'Clave de des_preguntas: la regla se aplica solo si el proyecto contestó `respuesta` a esta pregunta.';

ALTER TABLE des_plantillas_variante
    DROP CONSTRAINT IF EXISTS des_plantillas_variante_con_condicion;
ALTER TABLE des_plantillas_variante
    ADD CONSTRAINT des_plantillas_variante_con_condicion
    CHECK (si_lleva IS NOT NULL
           OR (pregunta IS NOT NULL AND respuesta IS NOT NULL)
           OR (empaque_tipo IS NOT NULL AND empaque_origen IS NOT NULL));

-- Una pregunta sin respuesta, o al revés, no es una condición.
ALTER TABLE des_plantillas_variante
    DROP CONSTRAINT IF EXISTS des_plantillas_variante_pregunta_entera;
ALTER TABLE des_plantillas_variante
    ADD CONSTRAINT des_plantillas_variante_pregunta_entera
    CHECK ((pregunta IS NULL) = (respuesta IS NULL));

DROP INDEX IF EXISTS des_plantillas_variante_regla_idx;
CREATE UNIQUE INDEX IF NOT EXISTS des_plantillas_variante_regla_idx
    ON des_plantillas_variante
       (tipo, origen, COALESCE(empaque_tipo, ''), COALESCE(empaque_origen, ''),
        COALESCE(si_lleva, ''), COALESCE(pregunta, ''), COALESCE(respuesta, ''), etapa);

-- ─── Las dos preguntas ─────────────────────────────────────────────────────

INSERT INTO des_preguntas
    (clave, si_lleva, tipo, origen, clase, titulo, ayuda, opciones, por_defecto, orden,
     actualizado_en, actualizado_por) VALUES

 ('mp_origen', 'Solicitud de muestras de MP', 'Complejo', 'local', NULL,
  '¿De dónde viene la materia prima?',
  'Cambia cuánto tardan las muestras. Una esencia tarda lo mismo venga de donde venga, así que no hace falta decir el origen.',
  '[{"valor":"local","etiqueta":"Local","ayuda":"30 días"},
    {"valor":"importada","etiqueta":"Importada","ayuda":"45 días"},
    {"valor":"esencia","etiqueta":"Es una esencia","ayuda":"45 días, sea local o importada"}]'::jsonb,
  'local', 1, now(), 'migración 126'),

 ('caja', 'Datos logísticos', 'Complejo', 'local', NULL,
  '¿La caja o la funda ya existe?',
  'Los datos logísticos no dependen de que el producto sea local o importado: dependen de si hay que desarrollar el embalaje.',
  '[{"valor":"existente","etiqueta":"Se usa una caja o funda ya existente","ayuda":"15 días"},
    {"valor":"nueva","etiqueta":"Hay que desarrollar una caja o funda nueva","ayuda":"45 días"}]'::jsonb,
  'existente', 2, now(), 'migración 126')

ON CONFLICT (clave) DO NOTHING;

-- ─── Las reglas que disparan ───────────────────────────────────────────────
--
-- Solo las que se apartan de la plantilla. "Local" son los 30 días que ya
-- tiene cargados el tema, y "existente" los 15: si mañana alguien corrige ese
-- número desde Plantillas, el caso normal lo sigue solo.

INSERT INTO des_plantillas_variante
    (tipo, origen, empaque_tipo, empaque_origen, si_lleva, pregunta, respuesta,
     etapa, dias, nota, actualizado_en, actualizado_por) VALUES

 ('Complejo','local',NULL,NULL,NULL,'mp_origen','importada',
  'Solicitud de muestras de MP', 45,
  'Materia prima importada: 45 días en vez de 30 (Claudia, 09/12/2026).',
  now(),'migración 126'),

 ('Complejo','local',NULL,NULL,NULL,'mp_origen','esencia',
  'Solicitud de muestras de MP', 45,
  'Una esencia son siempre 45 días, sea local o importada.',
  now(),'migración 126'),

 ('Complejo','local',NULL,NULL,NULL,'caja','nueva',
  'Datos logísticos', 45,
  'Hay que desarrollar la caja o la funda: 45 días en vez de 15.',
  now(),'migración 126')

ON CONFLICT DO NOTHING;
