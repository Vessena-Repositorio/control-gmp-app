-- ============================================================================
-- Complejo local: las duraciones nuevas, y el nombre de la habilitación
-- ============================================================================
--
-- Claudia, 09/12/2026, punto B.1 del pedido de ajustes. Esta migración escribe
-- SOLO lo que no depende de una pregunta; lo condicional viene aparte, cuando
-- la app sepa preguntarlo.
--
--   Solicitud de muestras de fragancia .... 45 días (antes 30)
--   Estabilidad de fórmula ................ 120 días (antes 90)
--   Habilitación MSP ...................... 90 días (antes 60),
--                                           y pasa a llamarse
--                                           "Habilitación MSP + Registro"
--   Moldes y matricería ................... 90 días (antes 60)
--
-- ─── Lo que queda a medio camino, y por qué ────────────────────────────────
--
-- "Solicitud de muestras de MP" pasa de 15 a 30 días. Los 15 de hoy ya no son
-- ninguno de los dos valores que ella definió -- importada 45, local 30 --
-- así que dejarlos sería dejar el camino mal calculado mientras tanto. Se
-- pone el caso local, que es el más común, y cuando la app sepa preguntar el
-- origen de la materia prima, los 45 de la importada salen de la respuesta.
-- Lo mismo para la esencia, que son siempre 45 y no se pregunta.
--
-- "Datos logísticos" se queda en 15 y no se toca: 15 es exactamente el valor
-- que ella definió para la caja o funda ya existente. Los 45 de la caja nueva
-- entran con la pregunta.
--
-- ─── El renombre ───────────────────────────────────────────────────────────
--
-- Se renombra en los dos caminos del Complejo, local e importado, aunque el
-- importado esté por salir de la lista de combinaciones válidas (A.4): la
-- fila sigue existiendo y los proyectos viejos la siguen mostrando, así que
-- no conviene que queden dos nombres distintos para lo mismo.
--
-- Nadie depende de "Habilitación MSP" por nombre en el Complejo, así que el
-- renombre no deja ninguna dependencia colgada. (Las dependencias se resuelven
-- por nombre, y una que no encuentra a quién esperar se ignora: por eso esto
-- se mira antes de renombrar nada.)

UPDATE des_plantillas
   SET dias = 45, actualizado_en = now(), actualizado_por = 'migración 122'
 WHERE tipo = 'Complejo' AND origen = 'local'
   AND etapa = 'Solicitud de muestras de fragancia';

UPDATE des_plantillas
   SET dias = 120, actualizado_en = now(), actualizado_por = 'migración 122'
 WHERE tipo = 'Complejo' AND origen = 'local'
   AND etapa = 'Estabilidad de fórmula';

UPDATE des_plantillas
   SET dias = 90, actualizado_en = now(), actualizado_por = 'migración 122'
 WHERE tipo = 'Complejo' AND origen = 'local'
   AND etapa = 'Moldes y matricería';

UPDATE des_plantillas
   SET dias = 30, actualizado_en = now(), actualizado_por = 'migración 122'
 WHERE tipo = 'Complejo' AND origen = 'local'
   AND etapa = 'Solicitud de muestras de MP';

UPDATE des_plantillas
   SET dias = 90, etapa = 'Habilitación MSP + Registro',
       actualizado_en = now(), actualizado_por = 'migración 122'
 WHERE tipo = 'Complejo' AND origen = 'local'
   AND etapa = 'Habilitación MSP';

-- El importado: solo el nombre, para que no queden dos nombres para lo mismo.
UPDATE des_plantillas
   SET etapa = 'Habilitación MSP + Registro',
       actualizado_en = now(), actualizado_por = 'migración 122'
 WHERE tipo = 'Complejo' AND origen = 'importado'
   AND etapa = 'Habilitación MSP';
