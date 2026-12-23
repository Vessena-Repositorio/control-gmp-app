-- ─── El dimensional del secundario estaba dos veces ───────────────────────
--
-- Claudia, 23/12/2026, mirando el caso D: "no se necesita definición del
-- dimensional del empaque secundario porque es lo mismo que el anterior. El
-- anterior es más abarcativo".
--
-- El anterior es "Definición del material y dimensional del empaque
-- secundario", que la 163 renombró justamente porque en ese paso se cierran
-- las dos cosas con el proveedor: el material Y el dimensional. Desde ese
-- renombre, "Definición de dimensional del secundario" -- los 10 días que la
-- 161 creó para el secundario importado -- quedó diciendo lo mismo, y menos.
--
-- Es el tercer duplicado de la misma familia, y sale igual que los otros dos:
-- la 164 retiró la solicitud de material de etiqueta y la 165 la etiqueta
-- autoadhesiva. Todos nacieron cuando el empaque era un solo nivel o cuando el
-- paso todavía no decía todo lo que hace.
--
-- ─── Solo el secundario ───────────────────────────────────────────────────
--
-- El primario tiene el mismo par -- "Definición de dimensional del envase
-- primario" contra "Definición del material y dimensional del empaque
-- primario" -- y por simetría se leería igual de duplicado. No se toca: lo que
-- se dijo fue del secundario, y el primario tiene moldes y matricería de por
-- medio, que el secundario no. Queda preguntado.
--
-- ─── Lo que lo nombra ─────────────────────────────────────────────────────
--
-- La 161 hizo que lo que esperaba al dimensional espere a las dos mitades, así
-- que hay temas con "Definición de dimensional del secundario" en depende_de.
-- Se les saca el nombre en vez de dejarlo colgado: itemsDe poda solo, pero una
-- dependencia a un tema retirado es ruido que el día de mañana confunde.

UPDATE des_item_reglas
   SET aplica = false,
       nota = 'Retirada por la 166: lo cubre "Definición del material y dimensional del empaque secundario", que es el mismo paso y más abarcativo.',
       actualizado_en = now(), actualizado_por = 'migración 166'
 WHERE clave = 'emp_dim_proveedor_secundario';

UPDATE des_items
   SET aplica = false,
       nota = 'Retirado por la 166: duplicaba a "Definición del material y dimensional del empaque secundario".',
       actualizado_en = now(), actualizado_por = 'migración 166'
 WHERE etapa = 'Definición de dimensional del secundario';

UPDATE des_items
   SET depende_de = array_remove(depende_de, 'Definición de dimensional del secundario'),
       actualizado_en = now(), actualizado_por = 'migración 166'
 WHERE 'Definición de dimensional del secundario' = ANY (depende_de);
