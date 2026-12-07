-- ============================================================================
-- Simple local: incorporación de una nueva marca
-- ============================================================================
--
-- De la planilla que completo Claudia el 07/12/2026. Es el caso del cliente
-- que trae una marca nueva sobre un producto que Vessena ya fabrica: no hay
-- formula ("fórmula no aplica"), y todo el trabajo es arte, etiqueta y altas.
--
-- ─── El costeo va primero, y no es un plazo de costeo ──────────────────────
--
-- "Costeo: 20 dias antes de que inicie el arte, es el paso de que el cliente
-- acepta; se le deja al cliente un tiempo de 20 dias para definir". O sea que
-- los 20 dias no son lo que tarda costear: son lo que se le da al cliente para
-- decidir. Se escribe como el arte esperando al costeo, que da lo mismo y se
-- lee igual de bien en el Gantt.
--
-- ─── Quién hace el arte ────────────────────────────────────────────────────
--
-- "Hay una variante si es marca de Vessena y no de un cliente, en que Vessena
-- hace el diseño del arte; los tiempos son los mismos, pero tiene que dejar
-- elegir". Por eso entran los DOS temas, 'Arte del cliente' y 'Arte de
-- Vessena', los dos OPCIONALES y con los mismos 30 dias: el proyecto deja uno
-- y saca el otro. La cadena de etiqueta (117) espera a los dos por nombre, y
-- el que no este se ignora solo.
--
-- No es la unica manera de hacerlo -- podria ser un campo del proyecto -- pero
-- asi se ve en el plan quien tiene el trabajo, que es justo lo que un Gantt
-- tiene que decir.
--
-- ─── La etiqueta ───────────────────────────────────────────────────────────
--
-- Es la cadena, que entra sola al elegir la variante (117): autoadhesiva 45,
-- wrap around 30 + 45, o importada 45 + 120. El tema 'Material de empaque'
-- esta marcado `es_empaque` para que la cadena lo reemplace, igual que en el
-- Complejo.
--
-- ─── Lo que deduje, y por eso queda dicho ──────────────────────────────────
--
-- Que el alta del plan de envasado espera la etiqueta Y el alta Idempiere.
-- Claudia dijo "una vez lleguen las etiquetas", y eso basta; se nombra tambien
-- el alta Idempiere porque sin el producto dado de alta no hay plan que cargar,
-- y porque si manana la etiqueta se acorta el alta no puede quedar antes.

INSERT INTO des_plantillas
    (tipo, origen, clase, orden, etapa, dias, bloque, carril,
     depende_de, empieza_con, opcional, es_empaque, actualizado_en, actualizado_por) VALUES
 ('Simple','local','Incorporación de nueva marca',401,'Solicitud / Justificación',15,0,'Común',
  '{}', NULL, false, false, now(),'migración 118'),

 -- El tiempo que se le da al cliente para aceptar.
 ('Simple','local','Incorporación de nueva marca',402,'Costeo',20,1,'Común',
  '{}', NULL, false, false, now(),'migración 118'),

 ('Simple','local','Incorporación de nueva marca',403,'Dimensional de Vessena',15,1,'Arte y empaque',
  '{}', NULL, false, false, now(),'migración 118'),

 -- Uno de los dos, según de quién sea la marca. Mismos días.
 ('Simple','local','Incorporación de nueva marca',404,'Arte del cliente',30,1,'Arte y empaque',
  ARRAY['Costeo','Dimensional de Vessena'], NULL, true, false, now(),'migración 118'),
 ('Simple','local','Incorporación de nueva marca',405,'Arte de Vessena',30,1,'Arte y empaque',
  ARRAY['Costeo','Dimensional de Vessena'], NULL, true, false, now(),'migración 118'),

 -- Lo reemplaza la cadena de etiqueta que elija el proyecto (117).
 ('Simple','local','Incorporación de nueva marca',406,'Material de empaque',45,1,'Arte y empaque',
  ARRAY['Arte del cliente','Arte de Vessena'], NULL, false, true, now(),'migración 118'),

 ('Simple','local','Incorporación de nueva marca',407,'Alta Idempiere',15,1,'Común',
  ARRAY['Arte del cliente','Arte de Vessena'], NULL, false, false, now(),'migración 118'),
 ('Simple','local','Incorporación de nueva marca',408,'Datos logísticos',5,1,'Común',
  '{}', 'Alta Idempiere', false, false, now(),'migración 118'),

 ('Simple','local','Incorporación de nueva marca',409,'Alta plan de producción y envasado',5,1,'Común',
  ARRAY['Etiqueta autoadhesiva (clisé incluido)','Producción del empaque','Embarque',
        'Material de empaque','Alta Idempiere'],
  NULL, false, false, now(),'migración 118'),
 ('Simple','local','Incorporación de nueva marca',410,'Liberación al mercado',1,1,'Común',
  ARRAY['Alta plan de producción y envasado'], NULL, false, false, now(),'migración 118')
ON CONFLICT DO NOTHING;

-- La plantilla vieja del Simple local se retira: no se borra, se marca que no
-- aplica, igual que en las migraciones 113 a 115.
UPDATE des_plantillas
   SET aplica = false,
       actualizado_en = now(), actualizado_por = 'migración 118'
 WHERE tipo = 'Simple' AND origen = 'local' AND orden < 100;
