-- ============================================================================
-- La clase de desarrollo: el eje que faltaba
-- ============================================================================
--
-- Claudia, 07/12/2026, repasando el Gantt combinacion por combinacion:
--
--   "diferenciar si es un producto nuevo o si es un cambio de formula menor,
--    ejemplo activo. Dejar elegir ahi: se abren dos caminos"
--   "tiene que elegir basicamente dentro de simple, estandar o complejo las
--    opciones de cambia fragancia, cambia activo, es un producto de un cliente
--    nuevo, etc. Las salvedades que te hice hacen a que va en el listado de
--    cosas a pedir y los tiempos"
--
-- Hasta aca la plantilla era TIPO x ORIGEN: seis caminos. Pero adentro del
-- Estandar y del Simple hay desarrollos que casi no comparten nada: uno compra
-- un producto terminado y no desarrolla formula; el otro cambia un activo y
-- lleva sesenta dias de formula y noventa de estabilidad. Meterlos en la misma
-- plantilla obliga a marcar media docena de temas como "no aplica" en cada
-- proyecto, que es justo lo que los temas opcionales vinieron a evitar.
--
-- Entonces la plantilla pasa a ser TIPO x ORIGEN x CLASE.
--
-- ─── Lo que esta migracion hace y lo que NO hace ───────────────────────────
--
-- Hace el eje: el catalogo de clases, la columna en la plantilla y en el
-- proyecto, y las reglas de que etiqueta admite cada camino.
--
-- NO toca ningun plan. Todas las filas de plantilla que ya existen quedan en
-- la clase que hoy representan, asi que ningun proyecto cambia de fecha. Los
-- planes nuevos del Estandar y del Simple entran en las migraciones que vienen.
--
-- Y EL COMPLEJO NO SE TOCA. Claudia lo escribio al pie de la planilla: "dejar
-- lo que construimos para complejo local y complejo importado porque estos
-- caminos estan ok". Tiene una sola clase y es la que ya esta.

-- ─── El catálogo de clases ──────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS des_clases (
    id      BIGSERIAL PRIMARY KEY,
    tipo    TEXT NOT NULL CHECK (tipo IN ('Complejo', 'Estandar', 'Simple')),
    clase   TEXT NOT NULL,
    orden   INTEGER NOT NULL DEFAULT 1,
    -- Para que al abrir el proyecto se entienda cual elegir sin preguntarle a
    -- nadie: el nombre solo no alcanza.
    ayuda   TEXT,
    aplica  BOOLEAN NOT NULL DEFAULT true,
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT,
    UNIQUE (tipo, clase)
);

COMMENT ON TABLE des_clases IS
    'Qué clase de desarrollo puede ser un proyecto de cada tipo. Es la cuarta pregunta al abrirlo, después de tipo, origen y etiqueta.';

INSERT INTO des_clases (tipo, clase, orden, ayuda, actualizado_en, actualizado_por) VALUES
    ('Complejo', 'Desarrollo completo', 1,
     'Producto nuevo con fórmula propia: muestras, fórmula, estabilidad, MSP y material de empaque.',
     now(), 'migración 112'),

    ('Estandar', 'Producto terminado nuevo', 1,
     'Se compra el producto ya hecho. No hay desarrollo de fórmula: habilitación MSP, sensoriales, arte y compra.',
     now(), 'migración 112'),
    ('Estandar', 'Cambio de activo de la fórmula', 2,
     'Cambia un activo de una fórmula que ya existe: sesenta días de fórmula y noventa de estabilidad. No lleva habilitación MSP.',
     now(), 'migración 112'),

    ('Simple', 'Incorporación de nueva marca', 1,
     'Marca nueva sobre un producto que ya se fabrica. No hay fórmula: el arte lo da el cliente o lo hace Vessena.',
     now(), 'migración 112'),
    ('Simple', 'Cambio de color o fragancia', 2,
     'Cambia la fragancia o el color: fórmula con estabilidad de un mes y sensorial de fragancia. No lleva habilitación MSP.',
     now(), 'migración 112'),
    ('Simple', 'Cambio de presentación', 3,
     'Otro formato del mismo producto. No hay fórmula; el arte y el dimensional se reparten entre Vessena y el proveedor.',
     now(), 'migración 112')
ON CONFLICT (tipo, clase) DO NOTHING;

-- ─── La clase, en la plantilla y en el proyecto ────────────────────────────
--
-- El default deja las filas que ya existen en la clase que hoy representan,
-- asi que nada se mueve: lo que hay cargado para el Complejo es su unico
-- desarrollo, y lo del Estandar y el Simple es lo que despues se reescribe.

ALTER TABLE des_plantillas
    ADD COLUMN IF NOT EXISTS clase TEXT;
ALTER TABLE des_proyectos
    ADD COLUMN IF NOT EXISTS clase TEXT;

COMMENT ON COLUMN des_plantillas.clase IS
    'Clase de desarrollo a la que pertenece esta fila. La plantilla es tipo × origen × clase.';
COMMENT ON COLUMN des_proyectos.clase IS
    'Clase de desarrollo que eligió el proyecto. Decide qué plantilla se le copia al abrirlo.';

UPDATE des_plantillas SET clase = 'Desarrollo completo'
 WHERE tipo = 'Complejo' AND clase IS NULL;
UPDATE des_plantillas SET clase = 'Producto terminado nuevo'
 WHERE tipo = 'Estandar' AND clase IS NULL;
UPDATE des_plantillas SET clase = 'Incorporación de nueva marca'
 WHERE tipo = 'Simple' AND clase IS NULL;

ALTER TABLE des_plantillas
    ALTER COLUMN clase SET NOT NULL;

-- El UNIQUE (tipo, origen, orden) ya no alcanza: dos clases del mismo camino
-- tienen cada una su orden 1. Se agrega la clase y se deja el viejo mientras
-- haya una sola clase por camino; cuando entren los planes nuevos, el indice
-- nuevo es el que manda.
CREATE UNIQUE INDEX IF NOT EXISTS des_plantillas_clase_orden_idx
    ON des_plantillas (tipo, origen, clase, orden);
CREATE INDEX IF NOT EXISTS des_plantillas_clase_idx
    ON des_plantillas (tipo, origen, clase, bloque, orden);

-- Los proyectos que ya estan abiertos se quedan con la clase que les
-- corresponde hoy. No les mueve nada -- sus etapas son una copia del dia de la
-- apertura -- pero deja que la ficha diga de que clase son.
UPDATE des_proyectos SET clase = 'Desarrollo completo'
 WHERE tipo = 'Complejo' AND clase IS NULL;
UPDATE des_proyectos SET clase = 'Producto terminado nuevo'
 WHERE tipo = 'Estandar' AND clase IS NULL;
UPDATE des_proyectos SET clase = 'Incorporación de nueva marca'
 WHERE tipo = 'Simple' AND clase IS NULL;

-- ─── Qué etiqueta admite cada camino ───────────────────────────────────────
--
-- De la hoja «Combinaciones» que completo Claudia. Hasta ahora la app ofrecia
-- las cuatro cadenas a cualquier producto local y ninguna a los importados, y
-- eso dejaba crear combinaciones que no existen -- un Estandar local sin
-- etiqueta, por ejemplo -- y no dejaba crear una que si existe: el Estandar
-- importado, que segun ella "todos llevan etiqueta".
--
--   Complejo  local      simple y compleja, obligatoria
--   Complejo  importado  ninguna: el manufacturador se encarga del empaque
--   Estandar  local      solo simple, obligatoria ("no aplica" la compleja,
--                        porque se compra el producto terminado)
--   Estandar  importado  solo simple, obligatoria
--   Simple    local      simple y compleja, obligatoria
--   Simple    importado  ninguna: el proveedor entrega el producto terminado

CREATE TABLE IF NOT EXISTS des_etiquetas_camino (
    tipo    TEXT NOT NULL CHECK (tipo IN ('Complejo', 'Estandar', 'Simple')),
    origen  TEXT NOT NULL CHECK (origen IN ('local', 'importado')),
    -- Vacio = este camino NO elige etiqueta.
    permite TEXT[] NOT NULL DEFAULT '{}',
    exige   BOOLEAN NOT NULL DEFAULT false,
    nota    TEXT,
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT,
    PRIMARY KEY (tipo, origen)
);

COMMENT ON TABLE des_etiquetas_camino IS
    'Qué variantes de etiqueta admite cada camino, y si elegir una es obligatorio. Reemplaza la regla escrita en el código de que solo los productos locales eligen.';

INSERT INTO des_etiquetas_camino (tipo, origen, permite, exige, nota, actualizado_en, actualizado_por) VALUES
    ('Complejo', 'local',     ARRAY['simple', 'complejo'], true,
     'Las cuatro cadenas. Claudia marcó «sin elegir: NO».', now(), 'migración 112'),
    ('Complejo', 'importado', '{}', false,
     'El manufacturador se encarga del empaque y es de línea en general.', now(), 'migración 112'),
    ('Estandar', 'local',     ARRAY['simple'], true,
     'Solo simple: la compleja «no aplica porque es el producto terminado, y si hay cambio de activo tampoco».', now(), 'migración 112'),
    ('Estandar', 'importado', ARRAY['simple'], true,
     'Todos llevan etiqueta, y es simple. Hasta la 112 la app no dejaba que un producto importado eligiera.', now(), 'migración 112'),
    ('Simple',   'local',     ARRAY['simple', 'complejo'], true,
     'Las cuatro. Claudia marcó «sin elegir: NO».', now(), 'migración 112'),
    ('Simple',   'importado', '{}', false,
     'El proveedor entrega el producto terminado, no el material de empaque.', now(), 'migración 112')
ON CONFLICT (tipo, origen) DO NOTHING;
