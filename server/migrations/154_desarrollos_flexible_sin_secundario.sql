-- ─── Si el primario es flexible, el empaque secundario no aplica ──────────
--
-- Claudia, 22/12/2026: "Si el primario es flexible entonces el empaque
-- secundario no aplica esa es otra regla."
--
-- Un doypack o un film lleva el arte impreso encima: no hay etiqueta, faja ni
-- sleeve que ponerle. Hoy el arbol igual pregunta "¿Lleva empaque secundario
-- nuevo?" y, si se contesta que si, mete en el plan la etiqueta, su clise, su
-- solicitud de material y su embarque. Son temas que ese proyecto no tiene.
--
-- ─── Por que una columna nueva y no una regla `no_entra` ───────────────────
--
-- Con `no_entra` sobre cada tema del secundario el plan quedaria bien, pero la
-- pregunta se seguiria haciendo y la respuesta se ignoraria en silencio: se
-- contesta "si lleva secundario" y no aparece ninguno. Eso es justo lo que el
-- modulo no hace. Lo correcto es no preguntar.
--
-- Y no alcanza con mudar de quien cuelga la pregunta. `abre_si_pregunta` es
-- uno solo, asi que para que `empaque_hay_secundario` dejara de abrirse habria
-- que colgarla de `empaque_primario = rigido` -- y entonces un proyecto SIN
-- primario nuevo (`empaque_hay_primario = no`) y CON etiqueta nueva no podria
-- contestarla nunca, que es exactamente el caso que la 147 vino a habilitar.
--
-- Hace falta la otra mitad de la condicion: una pregunta puede tener una
-- puerta que la CIERRA, aparte de la que la abre. Es generico y se lee igual
-- que `abre_si`: el padre tiene que estar visible y contestado con uno de esos
-- valores. Si el padre no esta visible, la puerta no cierra nada.

ALTER TABLE des_preguntas
    ADD COLUMN IF NOT EXISTS cierra_si_pregunta TEXT,
    ADD COLUMN IF NOT EXISTS cierra_si_valores  TEXT[];

COMMENT ON COLUMN des_preguntas.cierra_si_pregunta IS
    'Pregunta que, contestada con alguno de cierra_si_valores, deja esta fuera del arbol aunque abre_si la abra. La otra mitad de abre_si: el padre tiene que estar visible para que cuente.';

UPDATE des_preguntas
   SET cierra_si_pregunta = 'empaque_primario',
       cierra_si_valores  = ARRAY['flexible'],
       ayuda = 'La etiqueta, la faja, el sleeve o el termocontraible. No se pregunta si el primario es flexible: el doypack lleva el arte impreso encima y no tiene secundario.',
       actualizado_en = now(), actualizado_por = 'migración 154'
 WHERE clave = 'empaque_hay_secundario';

-- Queda dicho tambien en la opcion que lo provoca, que es donde se decide.
UPDATE des_preguntas
   SET opciones = '[{"valor":"rigido","etiqueta":"Rígido","ayuda":"Botella, pote, bidón. Lleva envase y tapa, y puede llevar secundario"},
                    {"valor":"flexible","etiqueta":"Flexible","ayuda":"Doypack o film: el arte va impreso encima, así que no lleva empaque secundario"}]'::jsonb,
       actualizado_en = now(), actualizado_por = 'migración 154'
 WHERE clave = 'empaque_primario';
