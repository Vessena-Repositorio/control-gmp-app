-- ============================================================================
-- Las especificaciones son 15 días, no 90
-- ============================================================================
--
-- Claudia, 04/12/2026, leyendo el carril de fórmula del Complejo:
--
--   "especificaciones es 15 dias"
--
-- 'Ensayos y especificaciones' tiene hoy 90 días en el Complejo y 14 en el
-- Estandar. Los 90 no eran nunca de las especificaciones: venian de la
-- compuesta 'Ensayos, especificaciones y datos logisticos' de la planilla
-- (086), que valia 90 enteros, y al partirla en dos (099) se copiaron los 90 a
-- cada mitad a proposito, porque no se sabia como se repartian. Ahora se sabe
-- la mitad: las especificaciones son 15.
--
-- ─── Lo que esto deja a la vista ───────────────────────────────────────────
--
-- Que los 90 dias del Complejo eran de los DATOS LOGISTICOS, o de ninguna de
-- las dos. 'Datos logisticos' se queda en 90 y por eso el tramo sigue durando
-- 90 y el proyecto no se acorta ni un dia. No lo toco: Claudia dijo lo que
-- valen las especificaciones, no lo que valen los datos logisticos, y bajarlo
-- yo seria inventar el numero que falta. Queda como la proxima pregunta.
--
-- En el Estandar si mueve: su tramo duraba 14 dias -- lo mas largo de ensayos,
-- alta Idempiere y sensoriales, los tres en 14 -- y pasa a 15. Un dia. Es el
-- precio de que un mismo tema valga lo mismo en todos los caminos, y es lo que
-- ella pidio: que las especificaciones sean 15, sin "menos en el Estandar".
--
-- El Simple NO se toca. Su tema es 'Ensayos, especificaciones e informe
-- estabilidad' (14), una compuesta que ademas trae el informe de estabilidad.
-- Ponerle 15 seria decir que el informe no lleva nada, y partirla para darle
-- 15 a una mitad seria elegir yo cuanto lleva la otra. Es la segunda pregunta.

UPDATE des_plantillas
   SET dias = 15,
       actualizado_en = now(), actualizado_por = 'migración 100'
 WHERE etapa = 'Ensayos y especificaciones'
   AND dias <> 15;
