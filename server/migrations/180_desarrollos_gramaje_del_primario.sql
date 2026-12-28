-- ─── El envase primario también cambia de gramaje ─────────────────────────
--
-- Claudia, 28/12/2026, mirando el caso E del protocolo 7: "en el envase
-- primario no solo se puede modificar el dimensional sino que también el
-- gramaje, ahí pasa lo mismo que con la caja... mismos pasos".
--
-- O sea: al primario se le puede cambiar el gramaje, y eso abre exactamente
-- los mismos temas que un cambio de dimensional. Es la misma forma que ya
-- tiene el terciario desde la 177, donde dimensional y gramaje hacen lo
-- mismo.
--
-- Esto obliga a dejar de deducir la respuesta en el rígido. Hasta ahora, con
-- un envase rígido, la pregunta "¿qué se le cambia al envase primario?" no se
-- mostraba: se daba por contestada en "dimensional", porque el arte de un
-- rígido vive en la etiqueta y no quedaba otra opción. Ahora sí queda otra
-- --el gramaje--, así que la pregunta se hace.
--
-- La opción "el diseño" pasa a verse también en un rígido, donde no
-- corresponde. Claudia eligió una sola pregunta con las tres opciones en vez
-- de partirla en dos, y el motivo es que el costo de equivocarse es bajo:
-- dimensional y gramaje abren lo mismo, así que confundir esos dos no cambia
-- el plan. La única que difiere es el diseño, y queda advertida en su ayuda.

-- ── 1. La tercera opción, y la advertencia en el diseño ───────────────────

UPDATE des_preguntas
   SET opciones = '[{"valor":"dimensional","etiqueta":"El dimensional","ayuda":"Cambia la medida o la forma. Se trata como material nuevo: muestras, pruebas y definición"},
                    {"valor":"gramaje","etiqueta":"El gramaje","ayuda":"Cambia el espesor o el peso del envase. Abre los mismos pasos que el dimensional"},
                    {"valor":"diseno","etiqueta":"El diseño","ayuda":"Solo para envases FLEXIBLES: el arte va impreso sobre el envase mismo. En un rígido el arte vive en la etiqueta, así que acá no corresponde"}]'::jsonb,
       ayuda = 'En un flexible el arte va impreso sobre el envase mismo, así que cambiarlo es cambiar el envase. En un rígido el arte vive en la etiqueta: al envase se le cambia el dimensional o el gramaje.',
       actualizado_en = now(), actualizado_por = 'migración 180'
 WHERE clave = 'empaque_prim_modif';

-- ── 2. Dejar de darla por contestada en el rígido ─────────────────────────

UPDATE des_preguntas
   SET fija_si_pregunta = NULL,
       fija_si_valores  = NULL,
       fija_valor       = NULL,
       actualizado_en = now(), actualizado_por = 'migración 180'
 WHERE clave = 'empaque_prim_modif';

-- ── 3. El gramaje abre lo mismo que el dimensional ────────────────────────
-- Diecinueve reglas cuelgan de empaque_prim_modif=dimensional. Cada una se
-- copia con la misma condición puesta en gramaje. Se copian los campos que
-- hacen al efecto --dias, depende_de, empieza_con-- para que la gemela haga
-- exactamente lo mismo.
--
-- Se enlaza por id y no por regla_clave: las condiciones que vienen de la 169
-- tienen regla_clave en NULL.

INSERT INTO des_item_reglas (clave, item, efecto, prioridad, dias, depende_de,
                             empieza_con, nota, actualizado_en, actualizado_por)
SELECT r.clave || '_gr', r.item, r.efecto, r.prioridad, r.dias, r.depende_de,
       r.empieza_con,
       'Gemela de ' || r.clave || ' (180): lo mismo, pero cuando lo que cambia del primario es el gramaje.',
       now(), 'migración 180'
  FROM des_item_reglas r
 WHERE r.aplica
   AND EXISTS (SELECT 1 FROM des_item_regla_condiciones c
                WHERE c.regla = r.id
                  AND c.pregunta = 'empaque_prim_modif'
                  AND c.valor = 'dimensional')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT nueva.id, nueva.clave, c.pregunta,
       CASE WHEN c.pregunta = 'empaque_prim_modif' THEN 'gramaje' ELSE c.valor END
  FROM des_item_reglas vieja
  JOIN des_item_regla_condiciones c ON c.regla = vieja.id
  JOIN des_item_reglas nueva ON nueva.clave = vieja.clave || '_gr'
 WHERE EXISTS (SELECT 1 FROM des_item_regla_condiciones d
                WHERE d.regla = vieja.id
                  AND d.pregunta = 'empaque_prim_modif'
                  AND d.valor = 'dimensional')
ON CONFLICT DO NOTHING;
