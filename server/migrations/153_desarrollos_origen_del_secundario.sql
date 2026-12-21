-- ─── El empaque secundario también pregunta de dónde viene ─────────────────
--
-- Claudia, 21/12/2026: "el secundario tambien tiene que preguntar si es local
-- o importado primero porque cambian los tiempos".
--
-- El envase y la tapa ya tienen su origen propio desde la 137
-- (envase_origen, tapa_origen) con sus reglas de embarque y de dimensional.
-- El secundario no: se colgaba del empaque_origen global, que es una sola
-- respuesta para todo el empaque. Si la botella es local y la etiqueta
-- importada, hoy no hay forma de decirlo.
--
-- Lo que cambia de verdad es el EMBARQUE: son 120 dias. Y ademas cambia quien
-- hace el dimensional, que es lo mismo que la 137 resolvio para las otras dos
-- piezas.
--
-- "Primero" es literal: va con orden 35 y el tipo de secundario pasa a 36, asi
-- la pregunta del origen aparece ANTES de la del tipo.

UPDATE des_preguntas
   SET orden = 36,
       actualizado_en = now(), actualizado_por = 'migración 153'
 WHERE clave = 'empaque_secundario';

INSERT INTO des_preguntas
    (clave, si_lleva, titulo, ayuda, opciones, orden,
     abre_si_pregunta, abre_si_valores, actualizado_en, actualizado_por)
VALUES
 ('empaque_sec_origen', NULL,
  '¿El empaque secundario es local o importado?',
  'Se pregunta aparte del envase y de la tapa: la botella puede ser local y la etiqueta importada. Si es importado hay embarque, que son 4 meses.',
  '[{"valor":"local","etiqueta":"Local","ayuda":"El dimensional lo hace Vessena"},
    {"valor":"importado","etiqueta":"Importado","ayuda":"Entra el embarque y el dimensional lo define el proveedor"}]'::jsonb,
  35, 'empaque_hay_secundario', ARRAY['si'], now(), 'migración 153')
ON CONFLICT (clave) DO NOTHING;

-- ─── Las tres reglas, calcadas de las del envase y la tapa ─────────────────
--
-- OJO CON EL NOMBRE: el tema se llama "Dimensional preliminar" desde la 149,
-- no "Dimensional de Vessena". La clave de la regla conserva el nombre viejo
-- para que se lea en familia con emp_dim_vessena_envase y _tapa, que es lo que
-- hace falta para encontrarlas juntas.

INSERT INTO des_item_reglas (clave, item, efecto, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('emp_embarque_secundario', 'Embarque', 'entra', 1,
  'Si el secundario es importado hay embarque, aunque el envase sea local.',
  now(), 'migración 153'),
 ('emp_dim_vessena_secundario', 'Dimensional preliminar', 'entra', 1,
  'Secundario local: el dimensional lo hace Vessena.', now(), 'migración 153'),
 ('emp_dim_proveedor_secundario', 'Definición de dimensional', 'entra', 1,
  'Secundario importado: el dimensional lo define el proveedor.',
  now(), 'migración 153')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('emp_embarque_secundario',     'empaque_sec_origen', 'importado'),

    ('emp_dim_vessena_secundario',  'empaque_sec_origen', 'local'),
    ('emp_dim_vessena_secundario',  'empaque_nuevo',      'nuevo'),

    ('emp_dim_proveedor_secundario','empaque_sec_origen', 'importado'),
    ('emp_dim_proveedor_secundario','empaque_nuevo',      'nuevo')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT DO NOTHING;

-- ─── Lo que queda sin número ───────────────────────────────────────────────
--
-- "Solicitud de material de etiqueta", el tema que nacio con la 147, vale 30
-- dias venga de donde venga. Si el material de etiqueta importado lleva mas,
-- hay que preguntarle a Claudia cuanto: el embarque de arriba cubre el
-- traslado, pero no el pedido en si.
