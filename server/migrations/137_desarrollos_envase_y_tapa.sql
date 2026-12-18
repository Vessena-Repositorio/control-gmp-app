-- ─── Separar la tapa del envase ────────────────────────────────────────────
--
-- Claudia, 18/12/2026: "hay que separar tapa de envase, dentro de primario se
-- abren dos casos tapa o botella, dentro de botella puede ser fabricada en
-- vessena o comprada, dentro de comprada puede ser local o importada, dentro
-- de tapa lo mismo". Y, preguntado si se contesta una o las dos: "podes tener
-- todas las combinaciones de importado y local en tapa y envase y son ambas no
-- hay botella sin tapa".
--
-- Hasta aca el rigido era UNA eleccion entre PET, PEAD y Tapa. Eso obligaba a
-- elegir: o describias el envase o describias la tapa, nunca las dos. Y el
-- caso normal es justamente las dos -- una botella comprada afuera viene con
-- su tapa, que puede ser de otro origen.
--
-- El arbol queda:
--
--   ¿rígido o flexible?
--   └ rígido        <- SE ABREN LAS DOS RAMAS, siempre
--       ├ ENVASE  ¿se fabrica en Vessena o se compra?
--       │     ├ se fabrica  -> ¿sopla o inyecta? -> ¿lleva molde?
--       │     └ se compra   -> ¿local o importado?
--       └ TAPA    ¿se fabrica en Vessena o se compra?
--             ├ se fabrica  -> ¿lleva molde?
--             └ se compra   -> ¿local o importada?
--
-- Las dos ramas cuelgan de la MISMA respuesta (empaque_primario = rigido), que
-- es como el motor dice "las dos se preguntan": visiblesDe no elige entre
-- hermanas, muestra todas las que su padre abre.
--
-- OJO con el origen. Ahora puede haber dos distintos --envase importado y tapa
-- local-- y hay tres reglas que miraban un unico empaque_origen. Un O no se
-- escribe en una regla, que es un Y de condiciones: se escribe como varias
-- reglas sobre el mismo item. Si dos entran a la vez, itemsDe lo mete una sola
-- vez.

-- ─── Las preguntas nuevas ──────────────────────────────────────────────────

INSERT INTO des_preguntas
    (clave, si_lleva, titulo, ayuda, opciones, orden,
     abre_si_pregunta, abre_si_valores, actualizado_en, actualizado_por)
VALUES
 ('envase_fabricacion', NULL,
  '¿El envase se fabrica en Vessena o se compra?',
  'El envase y la tapa se preguntan por separado: pueden venir de lugares distintos.',
  '[{"valor":"vessena","etiqueta":"Se fabrica en Vessena"},
    {"valor":"comprado","etiqueta":"Se compra"}]'::jsonb,
  26, 'empaque_primario', ARRAY['rigido'], now(), 'migración 137'),

 ('envase_material', NULL,
  '¿El envase se sopla o se inyecta?',
  'Acá es donde se define si hace falta molde.',
  '[{"valor":"sopla","etiqueta":"Soplado"},
    {"valor":"inyecta","etiqueta":"Inyectado"}]'::jsonb,
  27, 'envase_fabricacion', ARRAY['vessena'], now(), 'migración 137'),

 ('envase_molde', NULL,
  '¿El envase lleva molde nuevo?',
  NULL,
  '[{"valor":"si","etiqueta":"Sí"},
    {"valor":"no","etiqueta":"No"}]'::jsonb,
  28, 'envase_fabricacion', ARRAY['vessena'], now(), 'migración 137'),

 ('envase_origen', NULL,
  '¿El envase comprado es local o importado?',
  NULL,
  '[{"valor":"local","etiqueta":"Local"},
    {"valor":"importado","etiqueta":"Importado"}]'::jsonb,
  29, 'envase_fabricacion', ARRAY['comprado'], now(), 'migración 137'),

 ('tapa_fabricacion', NULL,
  '¿La tapa se fabrica en Vessena o se compra?',
  NULL,
  '[{"valor":"vessena","etiqueta":"Se fabrica en Vessena"},
    {"valor":"comprada","etiqueta":"Se compra"}]'::jsonb,
  31, 'empaque_primario', ARRAY['rigido'], now(), 'migración 137'),

 ('tapa_molde', NULL,
  '¿La tapa lleva molde nuevo?',
  NULL,
  '[{"valor":"si","etiqueta":"Sí"},
    {"valor":"no","etiqueta":"No"}]'::jsonb,
  32, 'tapa_fabricacion', ARRAY['vessena'], now(), 'migración 137'),

 ('tapa_origen', NULL,
  '¿La tapa comprada es local o importada?',
  NULL,
  '[{"valor":"local","etiqueta":"Local"},
    {"valor":"importado","etiqueta":"Importada"}]'::jsonb,
  33, 'tapa_fabricacion', ARRAY['comprada'], now(), 'migración 137')
ON CONFLICT (clave) DO NOTHING;

-- ─── Las viejas se retiran ─────────────────────────────────────────────────
--
-- No se borran: los proyectos que ya las contestaron conservan su respuesta, y
-- si hubiera que volver atras estan como estaban. Dejan de preguntarse.
UPDATE des_preguntas
   SET aplica = false,
       actualizado_en = now(), actualizado_por = 'migración 137'
 WHERE clave IN ('empaque_rigido', 'tapa', 'sopla_inyecta', 'molde');

-- ─── Las reglas ────────────────────────────────────────────────────────────

-- El molde ahora puede venir de cualquiera de las dos ramas.
UPDATE des_item_reglas
   SET aplica = false,
       nota = COALESCE(nota, '') || ' — reemplazada en la 137 por molde_envase y molde_tapa',
       actualizado_en = now(), actualizado_por = 'migración 137'
 WHERE clave = 'molde_si';

INSERT INTO des_item_reglas (clave, item, efecto, prioridad, nota, actualizado_en, actualizado_por)
VALUES
 ('molde_envase', 'Moldes y matricería', 'entra', 1,
  'El molde del envase, cuando se sopla o se inyecta en Vessena.', now(), 'migración 137'),
 ('molde_tapa',   'Moldes y matricería', 'entra', 1,
  'El molde de la tapa. Si entran las dos reglas el tema va una sola vez.', now(), 'migración 137'),

 -- El dimensional lo hace quien tiene el material a mano, y ahora hay dos
 -- materiales que pueden venir de lados distintos.
 ('emp_dim_vessena_envase',   'Dimensional de Vessena', 'entra', 1, NULL, now(), 'migración 137'),
 ('emp_dim_vessena_tapa',     'Dimensional de Vessena', 'entra', 1, NULL, now(), 'migración 137'),
 ('emp_dim_proveedor_envase', 'Definición de dimensional', 'entra', 1, NULL, now(), 'migración 137'),
 ('emp_dim_proveedor_tapa',   'Definición de dimensional', 'entra', 1, NULL, now(), 'migración 137'),

 -- El embarque entra si viene algo de afuera, sea el envase o la tapa.
 ('emp_embarque_envase', 'Embarque', 'entra', 1,
  'Si el envase es importado hay embarque, aunque la tapa sea local.', now(), 'migración 137'),
 ('emp_embarque_tapa',   'Embarque', 'entra', 1,
  'Y al reves. Las dos sobre el mismo tema: entra una vez.', now(), 'migración 137')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('molde_envase', 'envase_molde', 'si'),
    ('molde_tapa',   'tapa_molde',   'si'),

    ('emp_dim_vessena_envase',   'empaque_nuevo',  'nuevo'),
    ('emp_dim_vessena_envase',   'envase_origen',  'local'),
    ('emp_dim_vessena_tapa',     'empaque_nuevo',  'nuevo'),
    ('emp_dim_vessena_tapa',     'tapa_origen',    'local'),

    ('emp_dim_proveedor_envase', 'empaque_nuevo',  'nuevo'),
    ('emp_dim_proveedor_envase', 'envase_origen',  'importado'),
    ('emp_dim_proveedor_tapa',   'empaque_nuevo',  'nuevo'),
    ('emp_dim_proveedor_tapa',   'tapa_origen',    'importado'),

    ('emp_embarque_envase', 'envase_origen', 'importado'),
    ('emp_embarque_tapa',   'tapa_origen',   'importado')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT DO NOTHING;
