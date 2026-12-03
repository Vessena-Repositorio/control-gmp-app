-- ============================================================================
-- Fórmula, estabilidad y MSP: una detrás de otra, no las tres juntas
-- ============================================================================
--
-- Claudia, 02/12/2026: "concatenar, desarrollo de formula luego estabilidad,
-- luego MSP en el bloque 1, osea cuando uno termina empieza el otro cada uno
-- con sus tiempos".
--
-- Al separar la etapa compuesta (087) los tres temas quedaron con los 210 dias
-- de la fila que los contenia y arrancando todos el mismo dia, como si
-- corrieran en paralelo. No corren: no se puede empezar la estabilidad sin la
-- formula, ni tramitar el MSP sin el informe de estabilidad.
--
-- Se encadenan con `offset_dias`, el mismo mecanismo que usa la cadena del
-- material de empaque: cada etapa dice cuantos dias despues del arranque del
-- bloque empieza. Siguen en el bloque 1, asi que la cadena entera sigue
-- corriendo en paralelo con el empaque, el equipamiento y los moldes.
--
-- ─── Los numeros ───────────────────────────────────────────────────────────
--
-- El bloque dura 210 dias (7 meses) y eso no se toca: es el total que ya
-- estaba. Lo que se reparte es como se divide entre los tres.
--
--   Desarrollo de formula    60 d   deducido: lo que queda
--   Estabilidad de formula   90 d   3 meses, de la cadena del panel
--   Habilitación MSP         60 d   2 meses, de la cadena del panel
--                           ----
--                            210 d
--
-- Los de estabilidad y MSP salen de las cadenas de tiempo del panel de
-- noviembre, que les daba 3 y 2 meses. El de la formula es lo que queda para
-- que la suma de los 210, asi que ese conviene revisarlo en pantalla.
--
-- Solo toca las filas que HOY estan en 210 y sin desfase: si alguien ya las
-- ajusto desde la pantalla, esa correccion vale mas que esta migracion, y
-- correrla dos veces no vuelve a moverlas.

UPDATE des_plantillas SET dias = 60, offset_dias = 0,
       actualizado_en = now(), actualizado_por = 'migración 093'
 WHERE etapa = 'Desarrollo de fórmula' AND dias = 210 AND offset_dias = 0;

UPDATE des_plantillas SET dias = 90, offset_dias = 60,
       actualizado_en = now(), actualizado_por = 'migración 093'
 WHERE etapa = 'Estabilidad de fórmula' AND dias = 210 AND offset_dias = 0;

UPDATE des_plantillas SET dias = 60, offset_dias = 150,
       actualizado_en = now(), actualizado_por = 'migración 093'
 WHERE etapa = 'Habilitación MSP' AND dias = 210 AND offset_dias = 0
   AND tipo = 'Complejo';

-- El "Habilitación MSP" del Estandar queda como esta: ahi no viene detras de
-- una estabilidad -- el Estandar lleva estabilidad solo si varia el activo --
-- sino en paralelo con el material de empaque y la solicitud de muestras.
