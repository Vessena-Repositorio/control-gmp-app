-- ============================================================================
-- El empaque son 90 + 30, y el sensorial corre junto a la estabilidad
-- ============================================================================
--
-- Claudia, 04/12/2026:
--
--   "pruebas de empaque va dentro de material de empaque, osea son 120 dias
--    de empaque y dentro de esos 120 dias 30 dias son de pruebas luego de los
--    90 dias de desarrollo de material de empaque"
--
--   "sensorial es luego de desarrollo de formula, va paralelo con estabilidad"
--
-- ─── 1. El empaque del camino: 90 de material y 30 de pruebas ──────────────
--
-- Estas dos etapas venian con numeros que nunca fueron de nadie. 'Material de
-- empaque' salio de partir la fila compuesta de 210 dias (migracion 087) y se
-- quedo con los 210 enteros; 'Pruebas de empaque' salio de la de 120 y se
-- quedo con los 120. Las dos en paralelo, cuando en realidad una va detras de
-- la otra.
--
-- Ahora son lo que dijo Claudia: 90 el material, 30 las pruebas, encadenadas,
-- 120 en total. Solo el Complejo -- es de donde salieron esos 210 y 120. El
-- 'Material de empaque' del Estandar (45 local, 75 importado) y el del Simple
-- (14) vinieron de otras compuestas y no los nombro; tocarlos seria yo.
--
-- OJO CON CUANDO ESTO APLICA. Si el proyecto elige variante de empaque, estas
-- dos etapas DESAPARECEN y el plazo sale de la cadena de la seccion (092 y
-- 094): el empaque tiene que salir de un solo lugar. O sea que estos 90 + 30
-- valen solo para el proyecto que no elige variante -- el producto terminado
-- importado, donde el empaque lo hace el fabricante.
--
-- Y queda una pregunta para Claudia: la cadena de la seccion, para el complejo
-- local, da 135 dias (arte 60, tipo de material y dimensional 30, solicitud de
-- muestras 30, pruebas en maquina 15, clise 30, produccion 45, con las que
-- corren en paralelo). Si el empaque son 120, esos numeros estan largos. No
-- los toco: la cadena la reviso ella el 02/12 y los 120 de aca no dicen nada
-- sobre el arte ni sobre la impresion.

UPDATE des_plantillas
   SET dias = 90,
       actualizado_en = now(),
       actualizado_por = 'migración 098'
 WHERE etapa = 'Material de empaque' AND tipo = 'Complejo';

UPDATE des_plantillas
   SET dias = 30,
       depende_de = ARRAY['Material de empaque'],
       offset_dias = 0,
       actualizado_en = now(),
       actualizado_por = 'migración 098'
 WHERE etapa = 'Pruebas de empaque';

-- ─── 2. El sensorial va con la estabilidad ─────────────────────────────────
--
-- 'Pruebas sensoriales' estaba en el tramo 2, donde la dejo la 087 al partir
-- 'Alta Idempiere + Pruebas sensoriales'. Esa compuesta juntaba dos cosas que
-- no tienen nada que ver: el alta en el sistema es administrativa y va al
-- final, el sensorial se hace sobre la formula recien desarrollada.
--
-- Se muda al tramo de la formula, detras del 'Desarrollo de fórmula' y por lo
-- tanto en paralelo con la estabilidad, que depende de lo mismo. El 'Alta
-- Idempiere' se queda donde estaba.
--
-- Solo el Complejo: el Estandar parte de una formula que ya existe y el Simple
-- es un cambio de presentacion, asi que ninguno tiene 'Desarrollo de fórmula'
-- al que esperar. Ahi el sensorial se queda en el tramo 2.
--
-- No mueve ninguna fecha: el tramo 1 lo manda la cadena formula → estabilidad
-- → MSP (240 dias) y el sensorial termina a los 104; el tramo 2 lo manda
-- 'Ensayos, especificaciones y datos logísticos' con 90, asi que sacarle una
-- etapa de 14 no lo acorta.

UPDATE des_plantillas p
   SET bloque = (SELECT f.bloque FROM des_plantillas f
                  WHERE f.tipo = p.tipo AND f.origen = p.origen
                    AND f.etapa = 'Desarrollo de fórmula'),
       depende_de = ARRAY['Desarrollo de fórmula'],
       offset_dias = 0,
       actualizado_en = now(),
       actualizado_por = 'migración 098'
 WHERE p.etapa = 'Pruebas sensoriales'
   AND EXISTS (SELECT 1 FROM des_plantillas f
                WHERE f.tipo = p.tipo AND f.origen = p.origen
                  AND f.etapa = 'Desarrollo de fórmula');

-- Los proyectos ya abiertos no se tocan: se llevaron su copia de etapas el dia
-- de la apertura y su fecha es un compromiso.
