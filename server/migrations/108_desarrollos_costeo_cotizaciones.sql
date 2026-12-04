-- ============================================================================
-- El costeo espera las dos cotizaciones, no el arte
-- ============================================================================
--
-- Claudia, 04/12/2026, corrigiendo la regla de la 107:
--
--   "si es local, tipo de empaque simple y origen del empaque importado,
--    entonces el costeo debe ser cuando termina la cotizacion de la materia
--    prima, que es lo posterior para terminar de armar el costo del producto.
--    Si no esta el costo de la materia prima o del componente (material de
--    empaque) no se puede costear el producto"
--
-- La 107 habia puesto el costeo arrancando con el DISEÑO DEL ARTE. Era lo que
-- se entendia de "cuando iniciamos el diseño del arte", pero el motivo es
-- otro: no es que el costeo acompañe al arte, es que no se puede costear hasta
-- tener los dos precios.
--
-- ─── Se cargan las DOS cotizaciones, no solo la de materia prima ───────────
--
-- Ella nombro la de materia prima "que es lo posterior", y hoy es cierto:
--
--   cotización de materia prima   dia 30 → 37   (arranca con la fórmula)
--   cotización de componentes     dia  0 →  7   (su disparador no existe en
--                                                la cadena simple, asi que
--                                                arranca con el tramo)
--
-- Pero su razon es explicita y es la de los DOS: "si no esta el costo de la
-- materia prima O del componente no se puede costear". Cual de las dos cierra
-- ultima es una consecuencia de los plazos de hoy, no la regla. Si manana se
-- corrige cuando se piden las muestras del material de empaque, la de
-- componentes puede pasar a ser la ultima y el costeo tendria que correrse con
-- ella.
--
-- Entonces se cargan las dos y el motor se queda con la que ocurra despues --
-- es lo mismo que ella dijo para el clise ("lo que ocurra posterior", 095) y
-- para la compra de materia prima (102). Hoy da el mismo dia que si se cargara
-- solo la de materia prima: el 37. La diferencia aparece solo si los plazos
-- cambian, y ahi la app se corre sola en vez de quedarse vieja en silencio.
--
-- ─── Lo que mueve ──────────────────────────────────────────────────────────
--
-- El costeo de un Complejo local con etiqueta simple importada pasa del dia 0
-- (que es donde lo habia dejado la 107) al dia 37. Ninguna fecha objetivo se
-- mueve: son 14 dias adentro de un tramo de 300.
--
-- ─── Lo que NO se toca, y es una pregunta ──────────────────────────────────
--
-- Solo esta variante, que es como ella la encuadro. Pero el motivo -- no se
-- puede costear sin los dos precios -- suena general: con cualquier etiqueta,
-- el costeo tendria que esperar las cotizaciones y no el cierre de la formula.
-- Con etiqueta compleja local las dos cotizaciones cierran el dia 37 y el
-- costeo arranca el 90, asi que la regla general lo ADELANTARIA cincuenta y
-- tres dias. Eso es una decision suya, no una deduccion: queda preguntado.

UPDATE des_plantillas_variante
   SET depende_de = ARRAY['Cotización de materia prima', 'Cotización de componentes'],
       empieza_con = NULL,
       nota = 'El costeo espera las dos cotizaciones —materia prima y componentes—, la que ocurra después: sin el costo de la materia prima ni del material de empaque no se puede costear el producto. Hoy la posterior es la de materia prima (Claudia, 04/12/2026).',
       actualizado_en = now(), actualizado_por = 'migración 108'
 WHERE tipo = 'Complejo' AND origen = 'local'
   AND empaque_tipo = 'simple' AND empaque_origen = 'importado'
   AND etapa = 'Costeo';
