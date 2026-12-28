-- ─── El alta del plan también espera a la caja ────────────────────────────
--
-- Claudia, 28/12/2026: "si que espere a la caja".
--
-- 'Alta plan de producción y envasado' dependía de ocho temas: la compra de
-- materia prima, el embarque, el equipamiento, los moldes, y la compra y la
-- producción del empaque primario y del secundario. Del terciario, nada --no
-- podía, porque hasta la 182 la caja no se compraba ni se fabricaba.
--
-- Por eso en el caso H --la modificación que toca solo el terciario-- el alta
-- quedaba del día 16 al 29: se daba de alta el plan de producción mientras la
-- caja recién se iba a fabricar en el día 115.
--
-- Se le agregan los dos temas del terciario, igual que están los dos de cada
-- una de las otras mitades. Donde el terciario no entra, las dependencias se
-- podan solas y ningún otro caso se mueve.

UPDATE des_items
   SET depende_de = depende_de
                 || ARRAY['Compra del material del empaque terciario',
                          'Producción del empaque terciario'],
       actualizado_en = now(), actualizado_por = 'migración 183'
 WHERE etapa = 'Alta plan de producción y envasado'
   AND NOT ('Producción del empaque terciario' = ANY (depende_de));
