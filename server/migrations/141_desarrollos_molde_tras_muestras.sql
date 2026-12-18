-- ─── El molde arranca cuando terminan las muestras, siempre ────────────────
--
-- Claudia, 18/12/2026: "molde y matriceria empieza luego que termina la parte
-- de solicitud de muestra".
--
-- Esto reemplaza las dos reglas condicionales de la 138 y la 140, que ataban
-- el molde a la solicitud SOLO cuando algo era importado. La regla real es mas
-- simple y vale siempre: el molde se corta con las muestras en la mano, venga
-- lo que venga de donde venga.
--
-- Va en des_items y no como regla justamente por eso: no depende de lo que se
-- conteste. Si en un proyecto no hay solicitud de muestras, itemsDe poda la
-- dependencia sola y el molde arranca con el tramo, como antes.
--
-- Las dos reglas viejas se apagan en vez de borrarse. Hacian lo mismo que esto
-- pero en dos casos particulares; dejarlas seria tener la misma regla escrita
-- en tres lugares, que es como empiezan a separarse.
--
-- Se deja `pronto_para = 'Pruebas en máquina en Vessena'`, que es el
-- compromiso --el molde tiene que estar antes de las pruebas-- y no mueve
-- fechas: las informa. Ahora que las pruebas esperan al molde de verdad (138 y
-- 139), ese compromiso se cumple solo.

UPDATE des_items
   SET depende_de = ARRAY['Solicitud de muestras de material de empaque'],
       actualizado_en = now(), actualizado_por = 'migración 141'
 WHERE etapa = 'Moldes y matricería';

UPDATE des_item_reglas
   SET aplica = false,
       nota = COALESCE(nota, '') || ' — reemplazada en la 141: el molde espera las muestras siempre, no solo con importado',
       actualizado_en = now(), actualizado_por = 'migración 141'
 WHERE clave IN ('molde_tras_muestra_tapa', 'molde_tras_muestra_envase');
