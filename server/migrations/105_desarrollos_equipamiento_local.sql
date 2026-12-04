-- ============================================================================
-- El equipamiento de producción local son 300 días
-- ============================================================================
--
-- Claudia, 04/12/2026: "Equipamiento para produccion local es 300 dias".
--
-- Tenia 120, y los 120 eran mios. Salieron de partir la compuesta
-- 'Equipamiento, moldes y pruebas empaque' de la planilla (090), que valia 120
-- enteros: al partirla le copie los 120 a cada una de las tres, porque no
-- sabia como se repartian. Equipar una linea no lleva lo mismo que hacer un
-- molde ni que probar un material, pero inventar la diferencia era peor.
--
-- 300 dias son diez meses. Tiene sentido: una linea nueva se cotiza, se
-- compra, se embarca, se monta y se valida.
--
-- ─── Lo que mueve, y la vuelta que tiene ───────────────────────────────────
--
-- El equipamiento arranca con el tramo 1 y no espera a nadie, asi que 300 dias
-- lo hacen el tema mas largo de ese tramo: pasa a durar 300 en vez de 240, y
-- el Complejo local queda en 345 dias en vez de 285.
--
-- PERO el equipamiento es OPCIONAL (096): se pregunta al abrir el proyecto y,
-- si no va, no entra en el plan ni empuja la fecha. Entonces los 345 son el
-- numero de la PLANTILLA -- lo que muestra la pantalla Plantillas -- y el de un
-- proyecto que si lleve equipamiento. Un Complejo local que no lo lleve sigue
-- en 285. Esa diferencia de dos meses entre dos proyectos del mismo tipo es
-- real y ahora se ve, que es justo para lo que estaba el campo opcional.
--
-- Solo el LOCAL. Ella dijo "para produccion local" y es lo unico que se toca.
-- El Complejo importado se queda con los 120 que puse yo, y sigue siendo un
-- numero sin confirmar: ahi el equipamiento es del manufacturador, asi que
-- puede ser que no lleve ninguno y el tema no aplique nunca. Es una pregunta,
-- no algo que se deduzca.
--
-- 'Moldes y matricería' tampoco se toca: sigue con los mismos 120 copiados de
-- la compuesta, y tambien es opcional. Si un molde no lleva 120 dias, se
-- corrige desde Plantillas.

UPDATE des_plantillas
   SET dias = 300,
       actualizado_en = now(), actualizado_por = 'migración 105'
 WHERE etapa = 'Equipamiento' AND origen = 'local';
