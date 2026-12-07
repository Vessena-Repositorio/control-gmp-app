-- ============================================================================
-- El Estándar importado: la combinación que faltaba
-- ============================================================================
--
-- Claudia, 07/12/2026: "faltaria la combinacion ESTANDAR IMPORTADO - ETIQUETA
-- SIMPLE: seria el caso de una fragancia nueva, por ejemplo. La etiqueta es
-- simple; recordar que se compra el Producto terminado".
--
-- Hasta la 112 esta combinacion no se podia ni crear: el codigo decia que solo
-- el producto local elegia etiqueta. Ahora el camino existe y le falta el plan.
--
-- El Estandar importado tiene las mismas dos clases que el local, pero esta
-- migracion solo escribe la de PRODUCTO TERMINADO NUEVO, que es la que ella
-- detallo. La de cambio de activo queda sin plantilla hasta que se defina: un
-- cambio de activo en un producto que fabrica un tercero afuera es otra
-- conversacion.
--
-- ─── Los 45 + 120, y por qué van separados ─────────────────────────────────
--
-- Ella confirmo que van EN FILA, y agrego algo mas util que la respuesta: "es
-- como una regla para todos los materiales de empaque importado, 45 dias de
-- produccion y 120 de envio". Por eso se escriben como DOS temas encadenados y
-- no como uno de 165: el Gantt muestra donde esta cada cosa, y el dia que
-- cambie uno de los dos plazos se corrige el que corresponde.
--
-- Son los mismos numeros que ya tiene la cadena de etiqueta simple importada
-- (45 de produccion + 120 de embarque), asi que la regla se sostiene sola.
--
-- ─── La habilitación MSP ───────────────────────────────────────────────────
--
-- "SI, pero no tranca" (respuesta 3 de la planilla, sobre el Simple importado;
-- aca escribio "puede ir corriendo en paralelo"). Son 90 dias que arrancan con
-- el tramo y que NADIE espera: corre por detras de punta a punta. Si manana
-- algo tiene que esperarla, se le agrega la dependencia desde Plantillas.
--
-- ─── Lo que deduje, y por eso queda dicho ──────────────────────────────────
--
-- Que las pruebas sensoriales arrancan al llegar las muestras. Claudia dejo en
-- blanco ese enganche en el importado, pero en el local dijo "arranca luego de
-- que entregan las muestras", y aca el envio de muestras es un tema propio de
-- treinta dias. Es la misma regla con el plazo del pais que corresponde.

INSERT INTO des_plantillas
    (tipo, origen, clase, orden, etapa, dias, bloque, carril,
     depende_de, empieza_con, opcional, actualizado_en, actualizado_por) VALUES
 ('Estandar','importado','Producto terminado nuevo',101,'Solicitud / Justificación',15,0,'Común',
  '{}', NULL, false, now(),'migración 114'),
 -- Corre en paralelo de punta a punta: nadie la espera.
 ('Estandar','importado','Producto terminado nuevo',102,'Habilitación MSP',90,1,'Fórmula',
  '{}', NULL, false, now(),'migración 114'),
 ('Estandar','importado','Producto terminado nuevo',103,'Envío de muestras desde el país',30,1,'Fórmula',
  '{}', NULL, false, now(),'migración 114'),
 ('Estandar','importado','Producto terminado nuevo',104,'Pruebas sensoriales',20,1,'Fórmula',
  ARRAY['Envío de muestras desde el país'], NULL, false, now(),'migración 114'),
 ('Estandar','importado','Producto terminado nuevo',105,'Diseño del arte',30,1,'Arte y empaque',
  '{}', 'Pruebas sensoriales', false, now(),'migración 114'),
 ('Estandar','importado','Producto terminado nuevo',106,'Alta Idempiere',7,1,'Común',
  ARRAY['Pruebas sensoriales'], NULL, false, now(),'migración 114'),
 ('Estandar','importado','Producto terminado nuevo',107,'Costeo',15,1,'Común',
  ARRAY['Pruebas sensoriales'], NULL, false, now(),'migración 114'),
 ('Estandar','importado','Producto terminado nuevo',108,'Compra de producto terminado',45,1,'Común',
  ARRAY['Diseño del arte'], NULL, false, now(),'migración 114'),
 ('Estandar','importado','Producto terminado nuevo',109,'Envío del producto terminado',120,1,'Común',
  ARRAY['Compra de producto terminado'], NULL, false, now(),'migración 114'),
 ('Estandar','importado','Producto terminado nuevo',110,'Liberación al mercado',1,1,'Común',
  ARRAY['Envío del producto terminado'], NULL, false, now(),'migración 114')
ON CONFLICT DO NOTHING;

-- La plantilla vieja del Estandar importado se retira igual que la del local
-- (113): no se borra, se marca que no aplica.
UPDATE des_plantillas
   SET aplica = false,
       actualizado_en = now(), actualizado_por = 'migración 114'
 WHERE tipo = 'Estandar' AND origen = 'importado' AND orden < 100;
