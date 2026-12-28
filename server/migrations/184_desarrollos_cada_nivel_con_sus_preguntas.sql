-- ─── El rígido o flexible, justo después de "¿se toca el primario?" ──────
--
-- Claudia, 28/12/2026: "para todos la pregunta si es rígido o flexible debe
-- venir luego de preguntar si se toca el empaque primario".
--
-- En la rama de material NUEVO ya salía así. El problema estaba en la de
-- modificación, y la causa es un empate: la 178 le puso orden 23 a las tres
-- preguntas de "¿se toca?" para que aparecieran juntas, y resulta que
-- empaque_primario_modif --el rígido o flexible de la modificación-- ya tenía
-- 23. Cuatro preguntas con el mismo orden: el desempate la mandó al final del
-- montón, detrás del secundario y del terciario.
--
--     23  empaque_hay_primario     ¿Se toca el empaque primario?
--     23  empaque_hay_secundario   ¿Se toca el empaque secundario?
--     23  empaque_hay_terciario    ¿Se modifica el empaque terciario?
--     23  empaque_primario_modif   ¿El envase primario es rígido o flexible?
--
-- Se separan, y de paso cada nivel queda con sus preguntas juntas: primero si
-- se toca, y enseguida todo lo de ese nivel. Queda así:
--
--     22  ¿Se toca el empaque primario?
--     23  ¿El envase primario es rígido o flexible?   (modificación)
--     24  ¿El primario es rígido o flexible?          (material nuevo)
--     24  ¿Qué se le cambia al envase primario?
--     25-33  el flexible, el envase, el molde, la tapa
--     34  ¿Se toca el empaque secundario?
--     35-36  el origen, el tipo, qué se le cambia
--     37  ¿Se modifica el empaque terciario?
--     38-39  caja o funda, qué se modifica
--
-- Los dos que quedan en 24 nunca se ven juntos: uno es de material nuevo y el
-- otro de modificación.
--
-- Esto es solo el orden en que se muestran. No toca ninguna regla, así que
-- ningún plan cambia.

UPDATE des_preguntas SET orden = 22, actualizado_en = now(), actualizado_por = 'migración 184'
 WHERE clave = 'empaque_hay_primario';

UPDATE des_preguntas SET orden = 23, actualizado_en = now(), actualizado_por = 'migración 184'
 WHERE clave = 'empaque_primario_modif';

UPDATE des_preguntas SET orden = 34, actualizado_en = now(), actualizado_por = 'migración 184'
 WHERE clave = 'empaque_hay_secundario';

UPDATE des_preguntas SET orden = 37, actualizado_en = now(), actualizado_por = 'migración 184'
 WHERE clave = 'empaque_hay_terciario';
