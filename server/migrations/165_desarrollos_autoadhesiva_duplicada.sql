-- ─── La etiqueta autoadhesiva estaba dos veces ────────────────────────────
--
-- Claudia, 23/12/2026: "la etiqueta autoadhesiva lleva clisé, lo que yo te
-- digo es que ahora duplica: tengo la etiqueta autoadhesiva con lleva clisé y
-- tengo la compra y la producción por otro lado. La compra está bien, la
-- producción ya son los 45 días de 'etiqueta autoadhesiva lleva clisé'".
--
-- "Etiqueta autoadhesiva (clisé incluido)" la trajo la 127 desde la plantilla
-- vieja, cuando el empaque era un solo nivel y la autoadhesiva no tenía dónde
-- colgar su compra ni su producción. Valía 45 días y era, en los hechos, la
-- producción de la etiqueta.
--
-- La 159 partió el empaque en primario y secundario y le dio al secundario su
-- "Compra del material del empaque secundario" y su "Producción del empaque
-- secundario", esta última de 45 días. Desde ahí, un proyecto con etiqueta
-- adhesiva mostraba las dos cosas: la producción del secundario y la
-- autoadhesiva, que son el mismo trabajo y los mismos 45 días.
--
-- Es el mismo duplicado que resolvió la 164 con la solicitud de material de
-- etiqueta, y se resuelve igual: se retira el tema viejo, que es el que vino
-- de la plantilla, y queda el del nivel.
--
-- ─── Qué NO se pierde ─────────────────────────────────────────────────────
--
-- Lo único propio que decía el tema viejo era que el clisé va adentro. Eso no
-- dependía de él: el tema "Clisé" entra solo con wrap around, termocontraíble,
-- sleeve y faja, nunca con adhesiva, así que una etiqueta adhesiva no lo lleva
-- igual. Queda dicho en la nota de la producción del secundario, que es donde
-- alguien lo va a buscar.
--
-- Tampoco se pierde una dependencia: ningún tema nombra a la autoadhesiva en
-- depende_de, en termina_con ni en empieza_con.
--
-- Un tema retirado no se borra: deja de aplicar. Los proyectos que ya lo
-- tienen cargado lo conservan, porque su plan está materializado.

UPDATE des_item_reglas
   SET aplica = false,
       nota = 'Retirada por la 165: la producción de la etiqueta adhesiva es "Producción del empaque secundario", que ya vale los mismos 45 días.',
       actualizado_en = now(), actualizado_por = 'migración 165'
 WHERE clave = 'emp_autoadhesiva';

UPDATE des_items
   SET aplica = false,
       nota = 'Retirado por la 165. Venía de la plantilla vieja, de cuando el empaque era un solo nivel: duplicaba a "Producción del empaque secundario".',
       actualizado_en = now(), actualizado_por = 'migración 165'
 WHERE etapa = 'Etiqueta autoadhesiva (clisé incluido)';

-- Donde alguien va a buscar por qué una adhesiva no tiene clisé aparte.
UPDATE des_items
   SET nota = 'El proveedor produce el material del secundario. Si la etiqueta es autoadhesiva, estos 45 días incluyen el clisé: por eso una adhesiva no lleva el tema "Clisé".',
       actualizado_en = now(), actualizado_por = 'migración 165'
 WHERE etapa = 'Producción del empaque secundario';
