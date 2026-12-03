-- ============================================================================
-- La solicitud pasa de 7 a 15 dias: el Comite se reune cada 15
-- ============================================================================
--
-- Claudia, 02/12/2026: "en solicitud ejemplo ya tengo que pasarlo a 15 dias
-- porque nos reunimos en comite cada 15 dias".
--
-- Los 7 dias venian de la planilla y eran una estimacion de cuanto lleva
-- juntar la justificacion. Pero el tramo no termina cuando el papel esta
-- listo: termina cuando el Comite lo aprueba, y el Comite se reune cada
-- quince. Un proyecto que llega con todo pronto al dia siguiente de una
-- reunion espera dos semanas igual.
--
-- Son 8 dias mas en los seis caminos. A los proyectos ya abiertos no les mueve
-- nada: cada uno se llevo su copia de las etapas el dia de la apertura.
--
-- Solo toca las filas que siguen en 7: si alguien ya la corrigio desde la
-- pantalla, esa correccion vale mas que esta migracion.

UPDATE des_plantillas
   SET dias = 15,
       actualizado_en = now(),
       actualizado_por = 'migración 089'
 WHERE etapa = 'Solicitud / Justificación'
   AND dias = 7;
