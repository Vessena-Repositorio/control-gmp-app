-- ============================================================================
-- Los dos planes del Estándar local
-- ============================================================================
--
-- De la planilla que completo Claudia el 07/12/2026, mas la respuesta que
-- faltaba: "hay que agregarlo en estandar local, demoran las muestras 15 dias
-- porque estan en el pais".
--
-- El Estandar local tiene dos desarrollos que casi no comparten nada, y por eso
-- existe el eje de CLASE (112):
--
--   Producto terminado nuevo       se compra el producto ya hecho. NO hay
--                                  desarrollo de formula: muestras,
--                                  sensoriales, arte, habilitacion y compra.
--   Cambio de activo de la formula sesenta dias de formula y noventa de
--                                  estabilidad. NO lleva habilitacion MSP
--                                  (respuesta 1 de la planilla).
--
-- ─── La plantilla vieja no se borra ────────────────────────────────────────
--
-- Se marca `aplica = false`. Borrar filas esta bloqueado a proposito en este
-- repositorio -- el guardia de migraciones destructivas -- y ademas conviene
-- que quede: es el unico registro de como se calculaban los Estandar hasta
-- hoy, y los proyectos abiertos antes de esto se llevaron su copia igual.
--
-- Los `orden` nuevos arrancan en 101 y 201 para no chocar con los viejos, que
-- siguen existiendo aunque no apliquen.
--
-- ─── Dos cosas que salen de la planilla y hay que mirar en el Gantt ────────
--
-- 1. En «producto terminado nuevo» la habilitacion MSP son 90 dias y arranca
--    "luego del arte solo". El arte cierra el dia 45 del tramo, asi que la MSP
--    corre hasta el 135. Pero la liberacion al mercado, que Claudia engancho
--    "luego de finalizar la compra del producto terminado", cierra el dia 91.
--    O sea: EL PRODUCTO SE LIBERA ANTES DE QUE TERMINE LA HABILITACION. Puede
--    ser correcto -- la MSP es un tramite que corre por detras -- o puede
--    faltar una dependencia. Se corrige desde Plantillas.
--
-- 2. En «cambio de activo» el alta del plan de envasado espera "al arte si
--    lleva cambio, sino a la estabilidad". Eso no necesita ninguna condicion
--    escrita: el arte es OPCIONAL, y un tema que el proyecto no lleva
--    desaparece del plan y deja de ser esperado. Se nombran los dos y el motor
--    se queda con el que ocurra despues.

UPDATE des_plantillas
   SET aplica = false,
       actualizado_en = now(), actualizado_por = 'migración 113'
 WHERE tipo = 'Estandar' AND origen = 'local' AND orden < 100;

-- ─── Producto terminado nuevo ──────────────────────────────────────────────

INSERT INTO des_plantillas
    (tipo, origen, clase, orden, etapa, dias, bloque, carril,
     depende_de, empieza_con, opcional, actualizado_en, actualizado_por) VALUES
 ('Estandar','local','Producto terminado nuevo',101,'Solicitud / Justificación',15,0,'Común',
  '{}', NULL, false, now(),'migración 113'),
 ('Estandar','local','Producto terminado nuevo',102,'Entrega de muestras',15,1,'Fórmula',
  '{}', NULL, false, now(),'migración 113'),
 ('Estandar','local','Producto terminado nuevo',103,'Pruebas sensoriales',20,1,'Fórmula',
  ARRAY['Entrega de muestras'], NULL, false, now(),'migración 113'),
 ('Estandar','local','Producto terminado nuevo',104,'Diseño del arte',30,1,'Arte y empaque',
  '{}', 'Pruebas sensoriales', false, now(),'migración 113'),
 ('Estandar','local','Producto terminado nuevo',105,'Habilitación MSP',90,1,'Fórmula',
  ARRAY['Diseño del arte'], NULL, false, now(),'migración 113'),
 ('Estandar','local','Producto terminado nuevo',106,'Alta Idempiere',15,1,'Común',
  ARRAY['Pruebas sensoriales'], NULL, false, now(),'migración 113'),
 ('Estandar','local','Producto terminado nuevo',107,'Costeo',15,1,'Común',
  ARRAY['Pruebas sensoriales'], NULL, false, now(),'migración 113'),
 ('Estandar','local','Producto terminado nuevo',108,'Compra de producto terminado',45,1,'Común',
  ARRAY['Diseño del arte'], NULL, false, now(),'migración 113'),
 ('Estandar','local','Producto terminado nuevo',109,'Liberación al mercado',1,1,'Común',
  ARRAY['Compra de producto terminado'], NULL, false, now(),'migración 113')
ON CONFLICT DO NOTHING;

-- ─── Cambio de activo de la fórmula ────────────────────────────────────────

INSERT INTO des_plantillas
    (tipo, origen, clase, orden, etapa, dias, bloque, carril,
     depende_de, empieza_con, opcional, actualizado_en, actualizado_por) VALUES
 ('Estandar','local','Cambio de activo de la fórmula',201,'Solicitud / Justificación',15,0,'Común',
  '{}', NULL, false, now(),'migración 113'),
 ('Estandar','local','Cambio de activo de la fórmula',202,'Desarrollo de fórmula',60,1,'Fórmula',
  '{}', NULL, false, now(),'migración 113'),
 ('Estandar','local','Cambio de activo de la fórmula',203,'Estabilidad de fórmula',90,1,'Fórmula',
  ARRAY['Desarrollo de fórmula'], NULL, false, now(),'migración 113'),
 ('Estandar','local','Cambio de activo de la fórmula',204,'Pruebas sensoriales',15,1,'Fórmula',
  ARRAY['Desarrollo de fórmula'], NULL, false, now(),'migración 113'),
 -- El arte es opcional: "ver si requiere, dejar elegir". Si no va, los tres
 -- temas desaparecen y lo que los esperaba deja de esperarlos.
 ('Estandar','local','Cambio de activo de la fórmula',205,'Diseño del arte',30,1,'Arte y empaque',
  '{}', NULL, true, now(),'migración 113'),
 ('Estandar','local','Cambio de activo de la fórmula',206,'Clisé',30,1,'Arte y empaque',
  ARRAY['Diseño del arte'], NULL, true, now(),'migración 113'),
 ('Estandar','local','Cambio de activo de la fórmula',207,'Producción del empaque',30,1,'Arte y empaque',
  ARRAY['Clisé'], NULL, true, now(),'migración 113'),
 ('Estandar','local','Cambio de activo de la fórmula',208,'Alta Idempiere',15,1,'Común',
  ARRAY['Pruebas sensoriales'], NULL, false, now(),'migración 113'),
 ('Estandar','local','Cambio de activo de la fórmula',209,'Costeo',15,1,'Común',
  ARRAY['Pruebas sensoriales'], NULL, false, now(),'migración 113'),
 ('Estandar','local','Cambio de activo de la fórmula',210,'Alta plan de producción y envasado',7,1,'Común',
  ARRAY['Producción del empaque','Estabilidad de fórmula'], NULL, false, now(),'migración 113'),
 ('Estandar','local','Cambio de activo de la fórmula',211,'Liberación al mercado',1,1,'Común',
  ARRAY['Alta plan de producción y envasado'], NULL, false, now(),'migración 113')
ON CONFLICT DO NOTHING;
