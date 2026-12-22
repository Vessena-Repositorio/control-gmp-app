-- ─── Una modificación de empaque sigue las mismas reglas que uno nuevo ────
--
-- Claudia, 22/12/2026, contestando si el arte de una modificación es el del
-- primario o el del secundario: "ya sea nuevo o modificacion sigue las mismas
-- reglas".
--
-- Hasta hoy "¿Lleva empaque primario nuevo?" y "¿Lleva empaque secundario
-- nuevo?" se preguntaban SOLO si el material era nuevo. Con una modificación
-- el árbol no preguntaba ninguna de las dos, así que no había forma de decir
-- qué se está modificando -- el envase o la etiqueta -- y el plan salía igual
-- para los dos casos.
--
-- Eso alcanzaba mientras el arte era uno solo. Desde la 156 hay arte del
-- primario y arte del secundario, y para elegir cuál va hay que haber
-- preguntado de qué pieza se trata. Sin esto, una modificación se quedaba sin
-- arte ninguno.
--
-- ─── Lo que esto NO cambia ─────────────────────────────────────────────────
--
-- Solo se abren las preguntas. Los temas de la cadena del empaque -- las
-- muestras, las pruebas, el dimensional, la producción -- siguen entrando solo
-- con material NUEVO, que es como estaban. Una modificación sigue llevando lo
-- que llevaba: el arte y la compra del material. Extenderle la cadena entera
-- le agregaría meses a proyectos que hoy no los tienen, y eso no es lo que se
-- preguntó.

UPDATE des_preguntas
   SET abre_si_valores = ARRAY['nuevo', 'modificacion'],
       actualizado_en = now(), actualizado_por = 'migración 155'
 WHERE clave IN ('empaque_hay_primario', 'empaque_hay_secundario')
   AND abre_si_pregunta = 'empaque_nuevo';

-- La ayuda lo dice, porque la pregunta ahora aparece en un caso donde antes no
-- salía y conviene que se entienda por qué.
UPDATE des_preguntas
   SET ayuda = 'El envase que toca el producto: la botella, el pote, el bidón o el doypack. Se pregunta igual si el material es nuevo o si es una modificación.',
       actualizado_en = now(), actualizado_por = 'migración 155'
 WHERE clave = 'empaque_hay_primario';
