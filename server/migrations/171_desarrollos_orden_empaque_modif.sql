-- ─── La pregunta de la modificación aparecía antes que la que la abre ─────
--
-- La 169 le dio a `empaque_modif` el orden 21, que es el mismo que tiene
-- `empaque_nuevo`. El árbol ordena por `orden` y desempata por la clave, y
-- 'empaque_modif' va antes que 'empaque_nuevo' alfabéticamente, así que en la
-- pantalla quedaba así:
--
--     ¿Qué se modifica del material?            <- la hija
--     ¿El material es nuevo o es una modificación?   <- la madre
--
-- Se ve al generar el protocolo 4, en los tres casos de modificación. No
-- rompe ningún plan -- las respuestas son las mismas y el orden de las
-- preguntas no entra en el cálculo -- pero se lee al revés.
--
-- El orden 23 estaba libre, así que la primaria se corre un lugar y la nueva
-- se mete en el 22, entre su madre y la primera de las piezas:
--
--     20  empaque_origen
--     21  empaque_nuevo
--     22  empaque_modif        <- acá
--     23  empaque_hay_primario
--     24  empaque_primario

UPDATE des_preguntas
   SET orden = 23, actualizado_en = now(), actualizado_por = 'migración 171'
 WHERE clave = 'empaque_hay_primario';

UPDATE des_preguntas
   SET orden = 22, actualizado_en = now(), actualizado_por = 'migración 171'
 WHERE clave = 'empaque_modif';

DO $$
DECLARE mal INTEGER;
BEGIN
    SELECT count(*) INTO mal
      FROM des_preguntas m, des_preguntas h
     WHERE m.clave = 'empaque_nuevo' AND h.clave = 'empaque_modif'
       AND (h.orden, h.clave) < (m.orden, m.clave);
    IF mal > 0 THEN
        RAISE WARNING '171: empaque_modif sigue apareciendo antes que empaque_nuevo.';
    END IF;
END $$;
