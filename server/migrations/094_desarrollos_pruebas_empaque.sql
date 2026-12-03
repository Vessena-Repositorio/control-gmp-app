-- ============================================================================
-- "Pruebas de empaque" también la manda la sección de material de empaque
-- ============================================================================
--
-- Claudia, 02/12/2026: "prueba material de empaque tambien esta en el bloque
-- de material de empaque".
--
-- Cuando se marcaron las etapas del empaque (092) deje esta afuera, razonando
-- que probaba el envase salido del molde nuevo y no el material impreso, y lo
-- dije para que me corrigiera si estaba equivocado. Lo estaba: es parte del
-- empaque, y la cadena ya la tiene como "Pruebas en máquina en Vessena".
--
-- Al marcarla, cuando el proyecto elige variante esta etapa desaparece y su
-- plazo pasa a salir de la cadena, junto con el resto del empaque. Si no elige
-- -- el producto terminado importado -- queda como esta, con sus dias propios.
--
-- No mueve ninguna duracion: en el bloque 1 del Complejo los 120 dias de esta
-- etapa ya estaban tapados por los 210 de la cadena de formula, que es la que
-- manda el tramo.

UPDATE des_plantillas
   SET es_empaque = true,
       actualizado_en = now(),
       actualizado_por = 'migración 094'
 WHERE etapa = 'Pruebas de empaque'
   AND NOT es_empaque;
