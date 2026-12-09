-- ============================================================================
-- Estándar local · Cambio de activo de la fórmula: sin arte, con performance
-- ============================================================================
--
-- Claudia, 09/12/2026, punto D del pedido de ajustes. Cuatro cosas.
--
-- ─── D.1 · se va el bloque de arte y empaque ───────────────────────────────
--
-- "Sacar del camino los ítems Diseño del arte, Clisé y Producción del
--  empaque. En este camino solo cambia la fórmula, el empaque queda igual."
--
-- Los tres estaban como opcionales, con el comentario "ver si requiere, dejar
-- elegir" de la 113. Ahora no se eligen: no van. No se borran, se marcan que
-- no aplican -- la base no deja borrar y además los proyectos viejos que los
-- tengan cargados los siguen mostrando.
--
-- El alta del plan los nombraba entre sus dependencias. Se le saca el nombre
-- del empaque y queda esperando solo la estabilidad, que es lo que queda.
--
-- ─── D.2 · dos dependencias que estaban mal ────────────────────────────────
--
-- "Costeo depende del FIN de Desarrollo de fórmula. Alta Idempiere va después
--  de Costeo, no en paralelo."
--
-- Las dos colgaban de las pruebas sensoriales.
--
-- ─── D.3 · performance es otro ítem ────────────────────────────────────────
--
-- "Pruebas sensoriales y Performance son dos ítems separados, no el mismo con
--  otro nombre. El camino lleva los dos. Pruebas sensoriales -- se hacen en
--  Vessena, queda con la duración actual. Performance -- se hace en
--  laboratorio externo. 60 días en total: 30 días de envío de la muestra + 30
--  días de ensayo. Los 60 días de Performance van además de los 90 de
--  habilitación. Performance no existe en los demás caminos."
--
-- Va como UN tema de 60 días y no como dos de 30, al revés de lo que hicimos
-- con la producción y el envío del importado (114, 119). La diferencia es que
-- ahí los dos plazos son de dos cosas distintas que se miran por separado;
-- acá ella misma lo llamó "un ítem" y el desglose es interno. Si mañana hace
-- falta ver el envío aparte, se parte en dos desde Plantillas.
--
-- ─── D.4 · las duraciones, y la habilitación que no estaba ─────────────────
--
-- "Estabilidad de fórmula -> 90 días, no 120. Habilitación -> 90 días."
--
-- La estabilidad ya estaba en 90: lo que dice es que los 120 de la B.1 son
-- del Complejo y acá no se aplican. No se toca.
--
-- La habilitación es otra cosa: ESTE CAMINO NO LA TENÍA. La 112 lo decía al
-- revés ("No lleva habilitación MSP") y la 113 no la escribió. Pero el pedido
-- de ahora la nombra dos veces -- "los 60 de Performance van además de los 90
-- de habilitación" y "Habilitación -> 90 días" -- así que se agrega con el
-- nombre nuevo que pide la B.1, "Habilitación MSP + Registro".
--
-- CORRE EN PARALELO Y NADIE LA ESPERA, igual que en el Estándar importado de
-- la 114, donde ella escribió "SI, pero no tranca, puede ir corriendo en
-- paralelo". Lo mismo para performance. Consecuencia que hay que mirar: la
-- liberación al mercado queda ANTES de que cierren las dos. Es la misma
-- pregunta abierta que el Estándar local producto terminado nuevo, y se
-- arregla desde Plantillas el día que se decida.

-- ─── D.1 ───────────────────────────────────────────────────────────────────
UPDATE des_plantillas
   SET aplica = false,
       actualizado_en = now(), actualizado_por = 'migración 121'
 WHERE tipo = 'Estandar' AND origen = 'local'
   AND clase = 'Cambio de activo de la fórmula'
   AND etapa IN ('Diseño del arte', 'Clisé', 'Producción del empaque');

UPDATE des_plantillas
   SET depende_de = ARRAY['Estabilidad de fórmula'],
       actualizado_en = now(), actualizado_por = 'migración 121'
 WHERE tipo = 'Estandar' AND origen = 'local'
   AND clase = 'Cambio de activo de la fórmula'
   AND etapa = 'Alta plan de producción y envasado';

-- ─── D.2 ───────────────────────────────────────────────────────────────────
UPDATE des_plantillas
   SET depende_de = ARRAY['Desarrollo de fórmula'],
       actualizado_en = now(), actualizado_por = 'migración 121'
 WHERE tipo = 'Estandar' AND origen = 'local'
   AND clase = 'Cambio de activo de la fórmula'
   AND etapa = 'Costeo';

UPDATE des_plantillas
   SET depende_de = ARRAY['Costeo'],
       actualizado_en = now(), actualizado_por = 'migración 121'
 WHERE tipo = 'Estandar' AND origen = 'local'
   AND clase = 'Cambio de activo de la fórmula'
   AND etapa = 'Alta Idempiere';

-- ─── D.3 y D.4 ─────────────────────────────────────────────────────────────
INSERT INTO des_plantillas
    (tipo, origen, clase, orden, etapa, dias, bloque, carril,
     depende_de, empieza_con, opcional, actualizado_en, actualizado_por) VALUES
 ('Estandar','local','Cambio de activo de la fórmula',212,'Performance',60,1,'Fórmula',
  ARRAY['Desarrollo de fórmula'], NULL, false, now(),'migración 121'),
 ('Estandar','local','Cambio de activo de la fórmula',213,'Habilitación MSP + Registro',90,1,'Fórmula',
  '{}', NULL, false, now(),'migración 121')
ON CONFLICT DO NOTHING;
