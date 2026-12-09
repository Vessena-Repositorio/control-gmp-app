-- ============================================================================
-- Simple local · Cambio de color o fragancia: cuatro temas van DESPUÉS de la
-- estabilidad, no al lado
-- ============================================================================
--
-- Claudia, 09/12/2026, punto C del pedido de ajustes:
--
--   "Corregir las dependencias de cuatro ítems del bloque Común, y solo de
--    esos cuatro: Alta Idempiere, Datos logísticos, Compra de fragancia,
--    Compra de colorante. Los cuatro son posteriores a la estabilidad: tienen
--    que depender del FIN de Estabilidad de fórmula, no de su inicio. Hoy
--    arrancan en paralelo con ella."
--
-- Los cuatro colgaban de "Desarrollo de fórmula", que es lo mismo que colgar
-- del inicio de la estabilidad: la estabilidad también arranca ahí. Ahora
-- cuelgan de la estabilidad, así que esperan a que termine.
--
-- Lo que NO se toca, porque ella lo dijo con todas las letras: Solicitud /
-- Justificación, Costeo de nueva fragancia, Alta plan de producción y
-- envasado y Liberación al mercado quedan como están, y la estabilidad de
-- este camino sigue en 30 días (los 120 de la B.1 son del Complejo).
--
-- El alta del plan ya nombraba a la estabilidad entre sus dependencias, así
-- que no cambia: sigue esperando a la que ocurra después entre las compras y
-- la estabilidad. Lo que cambia es que ahora las compras ya no pueden cerrar
-- antes que ella.

UPDATE des_plantillas
   SET depende_de = ARRAY['Estabilidad de fórmula'],
       actualizado_en = now(), actualizado_por = 'migración 120'
 WHERE tipo = 'Simple' AND origen = 'local'
   AND clase = 'Cambio de color o fragancia'
   AND etapa IN ('Alta Idempiere', 'Datos logísticos',
                 'Compra de fragancia', 'Compra de colorante');
