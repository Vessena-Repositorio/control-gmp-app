-- ============================================================================
-- El Estándar importado, cambio de activo: la plantilla que faltaba
-- ============================================================================
--
-- La 114 dejó esta clase sin plan, dicho con todas las letras: "un cambio de
-- activo en un producto que fabrica un tercero afuera es otra conversación".
-- Claudia la tuvo el 08/12/2026, al mirar el PDF con las trece posibilidades:
--
--   "estandar importado cambio de activo: solicitud 15 dias, envio de muestras
--    a uruguay 30 dias, evaluacion performance 20 dias, costeo 15 dias, en el
--    proveedor produccion 45 dias, envio 120 dias, liberacion 1 dia una vez
--    que llega"
--
-- Siete temas, y ninguno de los que tiene el producto terminado nuevo de la
-- 114: acá no hay habilitación MSP, no hay arte y no hay alta Idempiere. Es un
-- producto que ya se vende; lo único que cambia es un activo de la fórmula que
-- el proveedor fabrica afuera.
--
-- ─── Lo que dice ella, y lo que deduje yo ──────────────────────────────────
--
-- DE ELLA son los siete temas, sus plazos y el orden en que los escribió.
-- También "una vez que llega": la liberación espera el envío, no la fecha.
--
-- DEDUJE YO el único enganche que no dijo: que la PRODUCCIÓN EN EL PROVEEDOR
-- espera al costeo. Los escribió en ese orden y en un cambio de activo el
-- costo cambia (activo nuevo, precio nuevo), así que aprobarlo antes de que el
-- proveedor largue una producción es lo que tiene sentido. Pero es discutible,
-- y vale decir por qué: en el producto terminado nuevo de la 114 el costeo NO
-- tranca la compra, corre por al lado. Si acá tampoco tranca, son quince días
-- menos -- 231 en vez de 246 -- y se corrige desde Plantillas cambiándole al
-- tema "Producción en el proveedor" la dependencia: en vez del costeo, la
-- evaluación de performance. Ojo con sacarle la dependencia y nada más: así
-- quedaría sin esperar a nadie y arrancaría el día uno del tramo (181 días),
-- que no es lo que se quiere decir.
--
-- ─── Los 45 + 120, otra vez ────────────────────────────────────────────────
--
-- Son los mismos números que la 114 y que la cadena de etiqueta importada, y
-- por la misma razón que explica la 114: van como dos temas encadenados y no
-- como uno de 165, para que el Gantt muestre dónde está cada cosa. Acá el de
-- 45 se llama "Producción en el proveedor" y no "Compra de producto
-- terminado", porque eso es lo que pasa: no se compra nada nuevo, el proveedor
-- vuelve a producir con el activo cambiado.
--
-- ─── Lo que queda preguntado ───────────────────────────────────────────────
--
-- Si un cambio de activo de un producto importado necesita o no tocar la
-- habilitación MSP. Ella no lo nombró y por eso no está: inventarle noventa
-- días a un plan sería peor que preguntarlo.
--
-- Total: 15 + 30 + 20 + 15 + 45 + 120 + 1 = 246 días (8,1 meses). El plazo del
-- Comité para el Estándar importado es de 9 meses, así que entra.

INSERT INTO des_plantillas
    (tipo, origen, clase, orden, etapa, dias, bloque, carril,
     depende_de, empieza_con, opcional, actualizado_en, actualizado_por) VALUES
 ('Estandar','importado','Cambio de activo de la fórmula',201,'Solicitud / Justificación',15,0,'Común',
  '{}', NULL, false, now(),'migración 119'),

 -- Las muestras del proveedor con el activo cambiado, y la evaluación acá.
 ('Estandar','importado','Cambio de activo de la fórmula',202,'Envío de muestras a Uruguay',30,1,'Fórmula',
  '{}', NULL, false, now(),'migración 119'),
 ('Estandar','importado','Cambio de activo de la fórmula',203,'Evaluación de performance',20,1,'Fórmula',
  ARRAY['Envío de muestras a Uruguay'], NULL, false, now(),'migración 119'),

 -- El costeo, con la performance aprobada. Ver arriba: esta dependencia y la
 -- que viene son el único enganche que no dijo ella.
 ('Estandar','importado','Cambio de activo de la fórmula',204,'Costeo',15,1,'Común',
  ARRAY['Evaluación de performance'], NULL, false, now(),'migración 119'),

 ('Estandar','importado','Cambio de activo de la fórmula',205,'Producción en el proveedor',45,1,'Común',
  ARRAY['Costeo'], NULL, false, now(),'migración 119'),
 ('Estandar','importado','Cambio de activo de la fórmula',206,'Envío del producto terminado',120,1,'Común',
  ARRAY['Producción en el proveedor'], NULL, false, now(),'migración 119'),

 -- "Una vez que llega".
 ('Estandar','importado','Cambio de activo de la fórmula',207,'Liberación al mercado',1,1,'Común',
  ARRAY['Envío del producto terminado'], NULL, false, now(),'migración 119')
ON CONFLICT DO NOTHING;
