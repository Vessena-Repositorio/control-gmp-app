-- ─── La firma de contrato entra solo si NO hay contrato ────────────────────
--
-- Claudia, mirando el caso C del protocolo: "si esta firmado el contrato
-- para que lo ponemos?". Gloria marco lo mismo en el caso E: "el proveedor es
-- existente con contrato, en el gantt sale firma de contrato".
--
-- Hasta ahora "¿Hay contrato con el tercero?" se guardaba y no condicionaba
-- nada: la etapa entraba igual se contestara lo que se contestara. Por eso los
-- casos B y C daban identico, y los casos D y E tambien.
--
-- Son 45 dias. No mueven la fecha final del proyecto --el carril Tercerizado
-- no esta en el camino largo-- pero si mueven cuando queda habilitado el
-- tercero, que es cuando se puede empezar a producir ahi.

UPDATE des_item_reglas
   SET nota = 'Solo si todavia hay que hacer el contrato.',
       actualizado_en = now(), actualizado_por = 'migración 148'
 WHERE clave = 'terc_contrato_firma';

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, 'terc_contrato_firma', 'terc_contrato', 'no'
  FROM des_item_reglas r
 WHERE r.clave = 'terc_contrato_firma'
ON CONFLICT DO NOTHING;

-- ─── Que la habilitacion no se quede sin de quien colgar ───────────────────
--
-- "Habilitacion MSP del tercero" dependia solo de la firma. Si la firma ya no
-- entra, itemsDe poda esa dependencia y la habilitacion arrancaria el primer
-- dia del tramo, saltando incluso la busqueda del proveedor.
--
-- Nombrando a las dos, itemsDe se queda con las que entraron y toma la que
-- termina mas tarde. Asi queda:
--
--   proveedor nuevo,     sin contrato -> busqueda, firma, habilitacion
--   proveedor nuevo,     con contrato -> busqueda, habilitacion
--   proveedor existente, sin contrato -> firma, habilitacion
--   proveedor existente, con contrato -> habilitacion sola
--
-- En el ultimo caso no queda ninguna dependencia, y ahi vale el piso del
-- desarrollo de formula. Si tampoco hay desarrollo de formula --el importado,
-- que no lo lleva-- arranca al principio del tramo, y esta bien: con un
-- proveedor conocido y contrato firmado, la habilitacion del MSP es sobre la
-- planta del tercero y no espera a nada del producto.

UPDATE des_items
   SET depende_de = ARRAY['Firma de contrato', 'Búsqueda de proveedor'],
       empieza_con = 'Desarrollo de fórmula',
       actualizado_en = now(), actualizado_por = 'migración 148'
 WHERE etapa = 'Habilitación MSP del tercero';
