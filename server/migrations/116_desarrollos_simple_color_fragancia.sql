-- ============================================================================
-- Simple local: cambio de color o fragancia
-- ============================================================================
--
-- De la planilla que completo Claudia el 07/12/2026, mas lo que agrego al
-- pasar: "falto ese punto, debo poder comprar la fragancia 90 dias para llegar
-- a Vessena, colorante 30 dias".
--
-- Es el unico camino del Simple que desarrolla formula. Ella lo dijo asi:
-- "FORMULA aplica, aplica estabilidad pero de 1 mes y sensorial a nivel de
-- fragancia. Costeo de nueva fragancia aplica; envio de muestras de fragancias
-- para la formula aplica tambien, asi como del colorante nuevo".
--
-- NO lleva habilitacion MSP (respuesta 6 de la planilla).
--
-- ─── Los cuatro temas opcionales, de a pares ───────────────────────────────
--
-- Un cambio de color no pide muestras de fragancia, y uno de fragancia no pide
-- colorante. Los cuatro temas -- las dos solicitudes de muestras y las dos
-- compras -- son OPCIONALES y se eligen al abrir el proyecto. Lo que no va, no
-- entra en el plan ni empuja la fecha.
--
-- ─── LA ETIQUETA NO ESTÁ EN ESTA MIGRACIÓN ─────────────────────────────────
--
-- Claudia la dejo como opcional y escribio: "diferenciar aca si es importado o
-- local, y si es local diferenciar si es autoadhesiva o wrap around". Eso pide
-- cadenas propias del Simple, que son distintas de las del Complejo porque en
-- el Simple el arte es un tema aparte y la cadena arranca DESPUES del arte.
-- Entra en la migracion que viene, y ahi el alta del plan de envasado va a
-- esperar tambien a la etiqueta.
--
-- ─── Lo que deduje, y por eso queda dicho ──────────────────────────────────
--
-- 1. CUANDO SE COMPRAN la fragancia y el colorante. Ella dio los plazos -- 90 y
--    30 dias -- pero no desde cuando se cuentan. Se cuelgan del cierre del
--    desarrollo de formula: antes de tener la formula no se sabe que comprar.
--
-- 2. QUE EL ALTA DEL PLAN DE ENVASADO TAMBIEN ESPERE A LA ESTABILIDAD. Ella
--    dijo "luego de compra de fragancia o color", pero las dos compras son
--    opcionales: si el proyecto no lleva ninguna, el alta quedaria sin nada que
--    esperar y arrancaria el dia uno del tramo, antes de que exista la formula.
--    Nombrando tambien la estabilidad, sin compras espera a la estabilidad y
--    con compras espera a la que ocurra despues. Es el mismo recurso que ella
--    misma uso en el Estandar: "al arte si lleva cambio, si no a la
--    estabilidad".

INSERT INTO des_plantillas
    (tipo, origen, clase, orden, etapa, dias, bloque, carril,
     depende_de, empieza_con, opcional, actualizado_en, actualizado_por) VALUES
 ('Simple','local','Cambio de color o fragancia',301,'Solicitud / Justificación',15,0,'Común',
  '{}', NULL, false, now(),'migración 116'),

 -- Las muestras: lo que haya cambiado. Las dos son opcionales.
 ('Simple','local','Cambio de color o fragancia',302,'Solicitud de muestras de fragancia',30,1,'Fórmula',
  '{}', NULL, true, now(),'migración 116'),
 ('Simple','local','Cambio de color o fragancia',303,'Solicitud de muestras de colorante',30,1,'Fórmula',
  '{}', NULL, true, now(),'migración 116'),

 -- La fórmula espera las muestras que el proyecto sí lleve. Si no lleva
 -- ninguna, arranca con el tramo.
 ('Simple','local','Cambio de color o fragancia',304,'Desarrollo de fórmula',30,1,'Fórmula',
  ARRAY['Solicitud de muestras de fragancia','Solicitud de muestras de colorante'],
  NULL, false, now(),'migración 116'),
 ('Simple','local','Cambio de color o fragancia',305,'Estabilidad de fórmula',30,1,'Fórmula',
  ARRAY['Desarrollo de fórmula'], NULL, false, now(),'migración 116'),
 ('Simple','local','Cambio de color o fragancia',306,'Pruebas sensoriales',20,1,'Fórmula',
  ARRAY['Desarrollo de fórmula'], NULL, false, now(),'migración 116'),

 -- "Conjunto con solicitud muestra": arranca el mismo día que se piden.
 ('Simple','local','Cambio de color o fragancia',307,'Costeo de nueva fragancia',15,1,'Común',
  '{}', 'Solicitud de muestras de fragancia', false, now(),'migración 116'),

 ('Simple','local','Cambio de color o fragancia',308,'Alta Idempiere',7,1,'Común',
  ARRAY['Desarrollo de fórmula'], NULL, false, now(),'migración 116'),
 ('Simple','local','Cambio de color o fragancia',309,'Datos logísticos',7,1,'Común',
  ARRAY['Desarrollo de fórmula'], NULL, false, now(),'migración 116'),

 -- Las compras, cada una pareja de su muestra: también opcionales.
 ('Simple','local','Cambio de color o fragancia',310,'Compra de fragancia',90,1,'Común',
  ARRAY['Desarrollo de fórmula'], NULL, true, now(),'migración 116'),
 ('Simple','local','Cambio de color o fragancia',311,'Compra de colorante',30,1,'Común',
  ARRAY['Desarrollo de fórmula'], NULL, true, now(),'migración 116'),

 ('Simple','local','Cambio de color o fragancia',312,'Alta plan de producción y envasado',7,1,'Común',
  ARRAY['Compra de fragancia','Compra de colorante','Estabilidad de fórmula'],
  NULL, false, now(),'migración 116'),
 ('Simple','local','Cambio de color o fragancia',313,'Liberación al mercado',1,1,'Común',
  ARRAY['Alta plan de producción y envasado'], NULL, false, now(),'migración 116')
ON CONFLICT DO NOTHING;
