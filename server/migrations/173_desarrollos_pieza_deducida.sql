-- ─── En una modificación, la pieza se deduce ──────────────────────────────
--
-- Claudia, 23/12/2026: "tenemos que preguntar antes si es flexible o rígido
-- para que no pregunte si el primario es nuevo".
--
-- Hoy una modificación pregunta la pieza con las mismas dos preguntas que el
-- material nuevo -- "¿Lleva empaque primario NUEVO?" y la del secundario -- y
-- eso es contradictorio: ya se dijo que no es nuevo. Y en un flexible la
-- respuesta está forzada, porque el arte de un doypack está impreso sobre el
-- envase y no puede estar en otro lado.
--
--     flexible  + lo que sea     -> primario, y no hay secundario
--     rígido    + arte           -> secundario: el arte va en la etiqueta
--     rígido    + dimensional    -> hay que preguntar cuál
--
-- ─── La pregunta nueva ────────────────────────────────────────────────────
--
-- `empaque_primario` (rígido o flexible) cuelga de "¿lleva primario nuevo?",
-- así que no sirve acá: es justo la pregunta que se quiere sacar. Va una
-- hermana para el camino de la modificación, que pregunta lo mismo y cuelga
-- de `empaque_nuevo`. Se hace ANTES que la de qué se modifica, que es lo que
-- se pidió.

INSERT INTO des_preguntas
    (clave, si_lleva, titulo, ayuda, opciones, orden,
     abre_si_pregunta, abre_si_valores, actualizado_en, actualizado_por)
VALUES
 ('empaque_primario_modif', NULL,
  '¿El envase primario es rígido o flexible?',
  'Se pregunta antes que nada porque de acá sale qué pieza se modifica: en un flexible el arte va impreso sobre el envase, y en un rígido va en la etiqueta.',
  '[{"valor":"rigido","etiqueta":"Rígido","ayuda":"Botella, pote, bidón. El arte va en la etiqueta"},
    {"valor":"flexible","etiqueta":"Flexible","ayuda":"Doypack o film: el arte va impreso sobre el envase"}]'::jsonb,
  21, 'empaque_nuevo', ARRAY['modificacion'], now(), 'migración 173')
ON CONFLICT (clave) DO NOTHING;

-- Y la de qué se modifica pasa a hacerse después de esa.
UPDATE des_preguntas
   SET orden = 22, actualizado_en = now(), actualizado_por = 'migración 173'
 WHERE clave = 'empaque_modif';

-- ─── Las puertas ──────────────────────────────────────────────────────────
--
-- Con `empaque_primario_modif` contestada, las dos preguntas de la pieza
-- dejan de hacerse en la modificación y pasan a deducirse. Lo que no se puede
-- deducir -- el rígido al que le cambia el dimensional -- se sigue
-- preguntando, pero con la redacción arreglada.

INSERT INTO des_pregunta_puertas (clave, pregunta, tipo, valor, nota,
                                  actualizado_en, actualizado_por)
VALUES
 ('prim_flexible_modif', 'empaque_hay_primario', 'fija', 'si',
  'En un flexible lo que se modifica es el envase mismo: el arte va impreso encima.',
  now(), 'migración 173'),
 ('prim_rigido_arte_modif', 'empaque_hay_primario', 'fija', 'no',
  'En un rígido el arte va en la etiqueta, así que un cambio de arte no toca el envase.',
  now(), 'migración 173'),
 ('sec_flexible_modif', 'empaque_hay_secundario', 'cierra', NULL,
  'Un flexible no lleva secundario, igual que en el material nuevo (154).',
  now(), 'migración 173'),
 ('sec_rigido_modif', 'empaque_hay_secundario', 'fija', 'si',
  'Un rígido siempre lleva etiqueta, igual que en el material nuevo (158).',
  now(), 'migración 173'),
 -- Y la que evita preguntar lo mismo dos veces. `empaque_primario` cuelga de
 -- "¿se toca el primario?", así que al fijar esa en "sí" la de rígido o
 -- flexible se abría de nuevo, y quedaban las dos: la del camino de la
 -- modificación y la de siempre. Se fija con lo ya contestado.
 ('prim_tipo_flexible_modif', 'empaque_primario', 'fija', 'flexible',
  'Ya se contestó en "¿El envase primario es rígido o flexible?": no se vuelve a preguntar.',
  now(), 'migración 173'),
 ('prim_tipo_rigido_modif', 'empaque_primario', 'fija', 'rigido',
  'La otra mitad.', now(), 'migración 173')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_pregunta_puerta_condiciones (puerta, pregunta, valor)
VALUES
 ('prim_flexible_modif',     'empaque_primario_modif', 'flexible'),
 ('prim_rigido_arte_modif',  'empaque_primario_modif', 'rigido'),
 ('prim_rigido_arte_modif',  'empaque_modif',          'arte'),
 ('sec_flexible_modif',      'empaque_primario_modif', 'flexible'),
 ('sec_rigido_modif',        'empaque_primario_modif', 'rigido'),
 ('prim_tipo_flexible_modif','empaque_primario_modif', 'flexible'),
 ('prim_tipo_rigido_modif',  'empaque_primario_modif', 'rigido')
ON CONFLICT DO NOTHING;

-- ─── La redacción ─────────────────────────────────────────────────────────
--
-- Las dos preguntas decían "nuevo" y desde la 155 también se hacen en una
-- modificación. En el único caso donde queda uno de los dos -- el rígido con
-- cambio de dimensional -- tiene que leerse bien.

UPDATE des_preguntas
   SET titulo = '¿Se toca el empaque primario?',
       ayuda = 'El envase que toca el producto: la botella, el pote, el bidón o el doypack. En una modificación solo se pregunta si el envase es rígido y lo que cambia es la medida: en los demás casos sale de lo ya contestado.',
       actualizado_en = now(), actualizado_por = 'migración 173'
 WHERE clave = 'empaque_hay_primario';

UPDATE des_preguntas
   SET titulo = '¿Se toca el empaque secundario?',
       actualizado_en = now(), actualizado_por = 'migración 173'
 WHERE clave = 'empaque_hay_secundario';

DO $$
DECLARE n INTEGER;
BEGIN
    SELECT count(*) INTO n
      FROM des_pregunta_puertas p
     WHERE p.actualizado_por = 'migración 173'
       AND NOT EXISTS (SELECT 1 FROM des_pregunta_puerta_condiciones c WHERE c.puerta = p.clave);
    IF n > 0 THEN
        RAISE WARNING '173: % puertas quedaron sin condiciones y correrian siempre.', n;
    END IF;
END $$;
