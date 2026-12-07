-- ============================================================================
-- El Simple importado: cambio de presentación
-- ============================================================================
--
-- Claudia, 07/12/2026: "hay una salvedad aca, porque si es simple importado en
-- general es un cambio de presentacion, por lo que hacemos el diseño de la
-- etiqueta pero el proveedor chino nos entrega el PRODUCTO TERMINADO, no el
-- material de empaque".
--
-- Por eso este camino NO elige etiqueta (112): no se compra material impreso,
-- se compra el producto ya envasado. El arte igual se hace -- lo entrega
-- Vessena -- y el dimensional lo da el proveedor.
--
-- ─── Cómo se llaman las cosas ──────────────────────────────────────────────
--
-- Ella escribio "produccion 45 dias, envio 120 dias". Es lo mismo que en el
-- Estandar importado, donde lo dijo como "compra del producto terminado... 45
-- dias en producir" y 120 de traer. Se usan LOS MISMOS DOS NOMBRES en los dos
-- caminos -- 'Compra de producto terminado' y 'Envío del producto terminado'
-- -- para que el Gantt y los indicadores hablen de una sola cosa. Si prefiere
-- que se llamen "producción", se renombra desde Plantillas.
--
-- Y es otra vez la regla de los importados: 45 de producir y 120 de traer, en
-- fila.
--
-- ─── El alta del plan de envasado no va ────────────────────────────────────
--
-- En la planilla la marco "no". Tiene sentido: el producto viene envasado, asi
-- que no hay envasado propio que planificar.
--
-- ─── Lo que ordené yo, y por eso queda dicho ───────────────────────────────
--
-- Ella puso el costeo y el alta Idempiere "luego de solicitud justificacion",
-- y la solicitud es el tramo 0: todo el resto arranca despues por el orden de
-- los tramos, asi que los dos salen con el tramo y sin dependencia escrita.
-- El arte espera al costeo Y al dimensional: ella dijo "al cerrar el costeo"
-- para el arte y "antes de arte de vessena" para el dimensional, que juntas
-- son eso.

INSERT INTO des_plantillas
    (tipo, origen, clase, orden, etapa, dias, bloque, carril,
     depende_de, empieza_con, opcional, actualizado_en, actualizado_por) VALUES
 ('Simple','importado','Cambio de presentación',101,'Solicitud / Justificación',15,0,'Común',
  '{}', NULL, false, now(),'migración 115'),
 ('Simple','importado','Cambio de presentación',102,'Costeo',20,1,'Común',
  '{}', NULL, false, now(),'migración 115'),
 ('Simple','importado','Cambio de presentación',103,'Dimensional del proveedor',10,1,'Arte y empaque',
  '{}', NULL, false, now(),'migración 115'),
 ('Simple','importado','Cambio de presentación',104,'Arte de Vessena',15,1,'Arte y empaque',
  ARRAY['Costeo','Dimensional del proveedor'], NULL, false, now(),'migración 115'),
 ('Simple','importado','Cambio de presentación',105,'Alta Idempiere',15,1,'Común',
  '{}', NULL, false, now(),'migración 115'),
 ('Simple','importado','Cambio de presentación',106,'Datos logísticos',7,1,'Común',
  '{}', 'Alta Idempiere', false, now(),'migración 115'),
 ('Simple','importado','Cambio de presentación',107,'Compra de producto terminado',45,1,'Común',
  ARRAY['Arte de Vessena'], NULL, false, now(),'migración 115'),
 ('Simple','importado','Cambio de presentación',108,'Envío del producto terminado',120,1,'Común',
  ARRAY['Compra de producto terminado'], NULL, false, now(),'migración 115'),
 ('Simple','importado','Cambio de presentación',109,'Liberación al mercado',1,1,'Común',
  ARRAY['Envío del producto terminado'], NULL, false, now(),'migración 115')
ON CONFLICT DO NOTHING;

-- La plantilla vieja del Simple importado se retira igual que las del Estandar
-- (113, 114): no se borra, se marca que no aplica.
UPDATE des_plantillas
   SET aplica = false,
       actualizado_en = now(), actualizado_por = 'migración 115'
 WHERE tipo = 'Simple' AND origen = 'importado' AND orden < 100;

-- Los proyectos de Simple importado que ya estan abiertos quedaron con la
-- clase que puso la 112 por defecto, que para el Simple era "Incorporación de
-- nueva marca". En el importado esa clase no tiene plan: la que corresponde es
-- el cambio de presentacion. No les mueve ninguna fecha -- sus etapas son una
-- copia del dia de la apertura -- pero deja la ficha diciendo la verdad.
UPDATE des_proyectos
   SET clase = 'Cambio de presentación'
 WHERE tipo = 'Simple' AND origen = 'importado'
   AND clase = 'Incorporación de nueva marca';
