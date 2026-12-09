-- ============================================================================
-- Un Complejo siempre elige etiqueta, y por eso el Complejo importado se cae
-- ============================================================================
--
-- Claudia, 09/12/2026, punto A.4 del pedido de ajustes:
--
--   "Un desarrollo Complejo cambia la fórmula y el envase, y en ese caso
--    siempre cambia el arte y el empaque. La combinación «Complejo + sin
--    etiqueta a elegir» es inválida: la app no la tiene que ofrecer y tiene
--    que bloquearla al crearla, no avisar después.
--    Consecuencia: eliminar el camino «Complejo importado · Desarrollo
--    completo · sin etiqueta a elegir» (376 días). Quedan 13 caminos."
--
-- La regla se escribe UNA vez -- el Complejo exige etiqueta -- y la
-- consecuencia sale sola: el Complejo importado no admite ninguna etiqueta
-- ("el manufacturador se encarga del empaque", 112), así que exigir una lo
-- deja sin combinación posible y desaparece de la lista. Que es exactamente
-- como ella lo contó: primero la regla, después la consecuencia.
--
-- ─── Lo que NO cambia ──────────────────────────────────────────────────────
--
-- El Estándar y el Simple importado siguen igual. Ella aclaró que "sin
-- etiqueta a elegir" sigue siendo válido en los cuatro caminos del Estándar y
-- en Simple importado · Cambio de presentación, y eso ya es así.
--
-- (De paso queda contestada una de las tres cosas que le había marcado sobre
-- el PDF: que en el Estándar la etiqueta elegida no cambia el plan. Le parece
-- bien que sea así.)
--
-- ─── Los proyectos que ya existen ──────────────────────────────────────────
--
-- No se tocan. Si hay un Complejo importado abierto, sigue con sus etapas
-- copiadas y su fecha: lo que se bloquea es crear uno nuevo o reclasificar
-- uno existente a esa combinación. Las filas de plantilla tampoco se borran.

UPDATE des_etiquetas_camino
   SET exige = true,
       nota = 'Un Complejo cambia la fórmula y el envase, así que siempre cambia el arte y el empaque: elegir etiqueta no es opcional (Claudia, 09/12/2026).',
       actualizado_en = now(), actualizado_por = 'migración 123'
 WHERE tipo = 'Complejo';

-- Queda dicho en la tabla por qué el importado ya no se puede crear: es la
-- combinación de permite vacío con exige, no una marca aparte.
UPDATE des_etiquetas_camino
   SET nota = 'El manufacturador se encarga del empaque, así que no hay etiqueta para elegir; y como el Complejo exige una, esta combinación no se puede crear (Claudia, 09/12/2026).',
       actualizado_en = now(), actualizado_por = 'migración 123'
 WHERE tipo = 'Complejo' AND origen = 'importado';
