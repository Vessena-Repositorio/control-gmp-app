-- ─── El tercerizado corre seguido, sin esperar la estabilidad ──────────────
--
-- Claudia, 18/12/2026, mirando el Gantt con el hueco: "luego de la seleccion
-- los pasos inmediatos son la firma del contrato y el ingreso al MSP".
--
-- En la 143 la firma y la habilitacion quedaron colgadas de la estabilidad de
-- formula, porque eso fue lo que ella dijo del bloque entero antes de verlo
-- dibujado. El resultado era un hueco largo: la busqueda terminaba el dia 75 y
-- la firma no arrancaba hasta el 226.
--
-- Ahora la cadena corre seguida: se elige el proveedor, se firma, se entra al
-- MSP. Nada de eso espera a que la formula este probada.
--
-- Se mantienen ENCADENADOS entre si y no en paralelo. Claudia los nombro
-- juntos como "los pasos inmediatos", pero ese orden --primero el contrato,
-- despues el MSP-- ya estaba dibujado asi en el Gantt que miro y lo que marco
-- fue el hueco, no el orden.
--
-- La firma lleva ademas `empieza_con` del desarrollo de formula, como piso.
-- Con un proveedor que ya trabaja con nosotros la busqueda no entra al plan,
-- itemsDe poda esa dependencia y la firma se quedaria sin ninguna: arrancaria
-- el primer dia del tramo, antes del briefing. Con el piso arranca junto con
-- el desarrollo, que es donde Claudia puso la busqueda.

UPDATE des_items
   SET depende_de = ARRAY['Búsqueda de proveedor'],
       empieza_con = 'Desarrollo de fórmula',
       actualizado_en = now(), actualizado_por = 'migración 145'
 WHERE etapa = 'Firma de contrato';

UPDATE des_items
   SET depende_de = ARRAY['Firma de contrato'],
       actualizado_en = now(), actualizado_por = 'migración 145'
 WHERE etapa = 'Habilitación MSP del tercero';
