-- ─── Si el envase primario es rígido, lleva etiqueta ──────────────────────
--
-- Lo dictó Claudia el 23/12/2026, mirando el caso C del protocolo 3:
--
--   "nunca podés poner que si el envase es rígido no lleva secundario porque
--    si no estaríamos vendiendo un producto que tiene envase y no etiqueta,
--    eso no es lógico"
--
-- Hasta ahora la app dejaba contestar que no. El plan que salía de ahí era
-- absurdo y nadie lo notaba: entraba "Definición del arte" pero no "Diseño del
-- Arte del secundario", o sea se definía un arte que nunca se había diseñado.
-- Quince temas, 195 días, y ni un solo tema de diseño.

-- ─── La tercera puerta del árbol ──────────────────────────────────────────
--
-- No alcanza con cerrar la pregunta como hizo la 154 con el flexible. Una
-- pregunta cerrada no aporta respuesta, y las dos que cuelgan de ella --el
-- origen y el tipo de secundario-- se cerrarían también. Hace falta lo
-- contrario: no preguntarla y darla por contestada.
--
-- Así que al lado de `abre_si` y `cierra_si` va `fija_si`. El motor la lee en
-- `resolver()` y la devuelve por `fijadasDe()`, que porFlujo y /flujo suman a
-- lo contestado. La pregunta no se muestra y su respuesta pesa igual.

ALTER TABLE des_preguntas
    ADD COLUMN IF NOT EXISTS fija_si_pregunta TEXT,
    ADD COLUMN IF NOT EXISTS fija_si_valores  TEXT[],
    ADD COLUMN IF NOT EXISTS fija_valor       TEXT;

COMMENT ON COLUMN des_preguntas.fija_si_pregunta IS
    'Pregunta que, contestada con alguno de fija_si_valores, hace que esta no se muestre y valga como contestada con fija_valor. La tercera puerta, al lado de abre_si y cierra_si: no es "no preguntar" (eso es cierra_si) sino "no preguntar porque la respuesta ya se sabe". La respuesta fijada pisa lo que hubiera guardado de antes.';

-- ─── La regla ─────────────────────────────────────────────────────────────
--
-- Las tres puertas de esta pregunta cuelgan del mismo padre y se reparten sus
-- valores, que es justo lo que las hace legibles juntas:
--
--   primario flexible  -> cerrada   (154: el doypack lleva el arte encima)
--   primario rígido    -> fijada en "sí"            (158: esta migración)
--   sin primario nuevo -> se pregunta  (el caso de cambiar solo la etiqueta)

UPDATE des_preguntas
   SET fija_si_pregunta = 'empaque_primario',
       fija_si_valores  = ARRAY['rigido'],
       fija_valor       = 'si',
       ayuda = 'La etiqueta, la faja, el sleeve o el termocontraible. No se pregunta si el primario es flexible, porque el doypack lleva el arte impreso encima; y tampoco si es rígido, porque un envase rígido siempre lleva etiqueta.',
       actualizado_en = now(), actualizado_por = 'migración 158'
 WHERE clave = 'empaque_hay_secundario';

-- La ayuda de la opción "rígido" decía que PUEDE llevar secundario. Ya no es
-- puede: lleva.
UPDATE des_preguntas
   SET opciones = '[{"valor":"rigido","etiqueta":"Rígido","ayuda":"Botella, pote, bidón. Lleva envase, tapa y etiqueta: la etiqueta no se pregunta porque siempre va"},
                    {"valor":"flexible","etiqueta":"Flexible","ayuda":"Doypack o film: el arte va impreso encima, así que no lleva empaque secundario"}]'::jsonb,
       actualizado_en = now(), actualizado_por = 'migración 158'
 WHERE clave = 'empaque_primario';
