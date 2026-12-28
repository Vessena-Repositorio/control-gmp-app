-- ─── La modificación se elige por nivel ───────────────────────────────────
--
-- La otra mitad del dibujo de Claudia del 28/12/2026. Hasta ahora, elegida
-- "Modificación", la app preguntaba UNA sola vez "¿qué se modifica del
-- material?" --arte o dimensional-- para todo el empaque junto, y DEDUCÍA de
-- ahí qué niveles se tocaban (puertas de la 172/173).
--
-- Eso hacía imposible el caso más común: cambiar el dimensional del envase y
-- al mismo tiempo el arte de la etiqueta. Había que elegir uno solo.
--
-- Lo que pidió, textual del papel:
--
--   ¿Qué se modifica?  (se puede elegir más de una opción)
--     - Primario    → ¿importado o local? → ¿rígido o flexible?
--                        rígido   → qué se cambia: Dimensional (única opción)
--                        flexible → ¿dimensional o diseño?
--     - Secundario  → ¿importado o local? → ¿qué se cambió? arte o dimensional
--     - Terciario   → caja o funda, dimensional o gramaje   (ya está, 177)
--
-- CÓMO SE HACE LO DE "MÁS DE UNA OPCIÓN". des_proyecto_respuestas tiene
-- PRIMARY KEY (proyecto_id, pregunta) y valor TEXT: una respuesta por
-- pregunta, no una lista. Pero las dos primeras ya existen como preguntas de
-- sí/no --"¿Se toca el empaque primario?" y "¿Se toca el secundario?"--, solo
-- que hoy la app las contesta sola. Alcanza con dejar de deducirlas: pasan a
-- preguntarse, quedan las tres juntas, y cualquier combinación es posible.
-- El motor no se toca.
--
-- QUÉ SE PIERDE AL APAGAR LAS PUERTAS. La 173 deducía, para una modificación:
--   flexible              → el primario se toca
--   rígido + arte         → el primario NO se toca (el arte va en la etiqueta)
--   flexible              → el secundario no existe
--   rígido                → el secundario se toca
-- Todo eso ahora lo dice la persona. El caso "rígido al que se le cambia el
-- arte" se describe marcando Secundario y dejando Primario sin marcar, que es
-- exactamente lo que la puerta deducía.
--
-- Se mantiene una sola deducción, la del dimensional del rígido: si el
-- primario es rígido, lo único que se le puede cambiar es el dimensional
-- --el arte de un rígido vive en la etiqueta--, así que esa pregunta no se
-- muestra y se da por contestada. Es la puerta 'fija' de la 158.

-- ── 1. Dejar de deducir qué niveles se tocan ──────────────────────────────

UPDATE des_pregunta_puertas
   SET aplica = false, actualizado_en = now(), actualizado_por = 'migración 178'
 WHERE clave IN ('prim_flexible_modif', 'prim_rigido_arte_modif',
                 'sec_flexible_modif',  'sec_rigido_modif');

-- Las tres quedan juntas arriba, como en el dibujo. El orden es solo de
-- pantalla: el motor resuelve por puertas, no por orden.
UPDATE des_preguntas
   SET orden = 23, actualizado_en = now(), actualizado_por = 'migración 178'
 WHERE clave IN ('empaque_hay_primario', 'empaque_hay_secundario',
                 'empaque_hay_terciario');

-- ── 2. "¿Rígido o flexible?" cuelga del primario ──────────────────────────
-- Antes se preguntaba apenas elegías "Modificación", aunque el primario no se
-- tocara. La puerta que cierra la saca del árbol cuando el material es nuevo,
-- donde esa pregunta ya la hace empaque_primario.

UPDATE des_preguntas
   SET abre_si_pregunta   = 'empaque_hay_primario',
       abre_si_valores    = ARRAY['si'],
       cierra_si_pregunta = 'empaque_nuevo',
       cierra_si_valores  = ARRAY['nuevo'],
       orden = 23,
       actualizado_en = now(), actualizado_por = 'migración 178'
 WHERE clave = 'empaque_primario_modif';

-- ── 3. El "qué se cambió" pasa a ser de cada nivel ────────────────────────

INSERT INTO des_preguntas
    (clave, si_lleva, titulo, ayuda, opciones, orden,
     abre_si_pregunta, abre_si_valores,
     cierra_si_pregunta, cierra_si_valores,
     fija_si_pregunta, fija_si_valores, fija_valor,
     actualizado_en, actualizado_por)
VALUES
 ('empaque_prim_modif', NULL,
  '¿Qué se le cambia al envase primario?',
  'En un flexible el arte va impreso sobre el envase mismo, así que cambiarlo es cambiar el envase. En un rígido el arte vive en la etiqueta: lo único que se le puede cambiar al envase es el dimensional, y por eso esta pregunta no aparece.',
  '[{"valor":"dimensional","etiqueta":"El dimensional","ayuda":"Cambia la medida o la forma. Se trata como material nuevo: muestras, pruebas y definición"},
    {"valor":"diseno","etiqueta":"El diseño","ayuda":"Solo cambia lo impreso sobre el envase. No se vuelve a pedir muestra ni a probar el material"}]'::jsonb,
  24, 'empaque_hay_primario', ARRAY['si'],
  'empaque_nuevo', ARRAY['nuevo'],
  'empaque_primario_modif', ARRAY['rigido'], 'dimensional',
  now(), 'migración 178'),

 ('empaque_sec_modif', NULL,
  '¿Qué se le cambia al empaque secundario?',
  'La etiqueta, la faja o el sleeve. Retocar el arte no obliga a pedir muestras ni a probar el material; cambiarle la medida sí.',
  '[{"valor":"arte","etiqueta":"El arte","ayuda":"Solo cambia lo impreso. Se compra y se produce el material, sin muestras ni pruebas"},
    {"valor":"dimensional","etiqueta":"El dimensional","ayuda":"Cambia la medida o la forma. Se trata como material nuevo"}]'::jsonb,
  36, 'empaque_hay_secundario', ARRAY['si'],
  'empaque_nuevo', ARRAY['nuevo'],
  NULL, NULL, NULL,
  now(), 'migración 178')
ON CONFLICT (clave) DO NOTHING;

-- ── 4. Las tres reglas que no eran de ningún nivel ────────────────────────
-- Cotización de componentes, Pruebas en máquina en Vessena y Definición del
-- arte entraban con CUALQUIER cambio de dimensional, sin mirar el nivel. Para
-- no cambiarles el comportamiento, cada una se parte en dos: la original pasa
-- a mirar el dimensional del primario y la gemela el del secundario. Entra
-- igual que antes, venga el cambio del nivel que venga.
--
-- Esto va ANTES de repartir el resto, porque la copia necesita leer las
-- condiciones viejas todavía con empaque_modif.

INSERT INTO des_item_reglas (clave, item, efecto, prioridad, dias, depende_de,
                             empieza_con, nota, actualizado_en, actualizado_por)
SELECT r.clave || '_sec', r.item, r.efecto, r.prioridad, r.dias, r.depende_de,
       r.empieza_con,
       'Gemela de ' || r.clave || ' (178): la misma regla, pero mirando el dimensional del secundario.',
       now(), 'migración 178'
  FROM des_item_reglas r
 WHERE r.clave IN ('emp_nuevo_cotiz_md', 'emp_nuevo_maquina_md', 'emp_arte_vessena_md')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT nueva.id, nueva.clave,
       CASE WHEN c.pregunta = 'empaque_modif' THEN 'empaque_sec_modif' ELSE c.pregunta END,
       c.valor
  FROM des_item_reglas vieja
  JOIN des_item_regla_condiciones c ON c.regla = vieja.id
  JOIN des_item_reglas nueva ON nueva.clave = vieja.clave || '_sec'
 WHERE vieja.clave IN ('emp_nuevo_cotiz_md', 'emp_nuevo_maquina_md', 'emp_arte_vessena_md')
ON CONFLICT DO NOTHING;

-- ── 5. Repartir las reglas que miraban la pregunta global ─────────────────
-- Se enlaza por id y no por regla_clave: la 169 dejó esas condiciones con
-- regla_clave en NULL, así que filtrar por clave no las encontraría.

UPDATE des_item_regla_condiciones c
   SET pregunta = 'empaque_prim_modif'
  FROM des_item_reglas r
 WHERE r.id = c.regla
   AND c.pregunta = 'empaque_modif'
   AND r.clave IN ('emp_nuevo_muestras_md', 'emp_nuevo_pruebas_md',
                   'emp_compra_nuevo_md', 'emp_dim_vessena_md',
                   'emp_nuevo_material_md', 'emp_compra_prim_local_md',
                   'emp_dim_vessena_envase_md', 'emp_dim_proveedor_md',
                   'emp_nuevo_produccion_md', 'emp_muestras_prim_local_md',
                   'emp_dim_vessena_tapa_md', 'emp_material_prim_local_md',
                   'pruebas_tras_molde_tapa_empaque_md',
                   'emp_dim_proveedor_envase_md', 'emp_dim_proveedor_tapa_md',
                   'pruebas_tras_molde_empaque_md',
                   'emp_nuevo_cotiz_md', 'emp_nuevo_maquina_md',
                   'emp_arte_vessena_md');

UPDATE des_item_regla_condiciones c
   SET pregunta = 'empaque_sec_modif'
  FROM des_item_reglas r
 WHERE r.id = c.regla
   AND c.pregunta = 'empaque_modif'
   AND r.clave IN ('emp_compra_sec_local_md', 'emp_sec_muestras_md',
                   'emp_sec_pruebas_md', 'emp_sec_compra_md',
                   'emp_sec_produccion_md', 'emp_muestras_sec_local_md',
                   'emp_sec_material_md', 'emp_dim_vessena_secundario_md',
                   'emp_material_sec_local_md',
                   'emp_sec_muestras_tras_molde_md',
                   'emp_sec_muestras_tras_molde_tapa_md');

-- ── 6. Retirar la pregunta global ─────────────────────────────────────────
-- No se borra: los proyectos que ya la contestaron conservan su respuesta y
-- su plan, que de todas formas está copiado en des_proyecto_etapas.

UPDATE des_preguntas
   SET aplica = false, actualizado_en = now(), actualizado_por = 'migración 178'
 WHERE clave = 'empaque_modif';
