-- ─── Definir el material y dimensional del secundario son 15 días ─────────
--
-- Claudia, 23/12/2026. Le pregunté si los 15 días que dijo para ese paso eran
-- siempre o solo para el caso B, que es el local. Contestó: "me refería al
-- caso D solo". El caso D tiene la etiqueta IMPORTADA.
--
-- La 160 había dejado ese paso en 15 días cuando el material es local, con una
-- regla, y en los 45 que traía de la 159 cuando es importado. Si el importado
-- también son 15, entonces no hay diferencia por origen: el valor de base pasa
-- a 15 y vale para los dos.
--
-- Esto es SOLO el secundario. La definición del material y dimensional del
-- PRIMARIO queda como está -- 15 local, 45 importado -- porque lo que se dijo
-- fue del caso D, que no lleva primario nuevo. Y tiene sentido que no sean
-- iguales: el primario arrastra molde y matricería, una etiqueta no.
--
-- La regla emp_material_sec_local queda, aunque ahora diga lo mismo que la
-- base. No molesta y deja escrito de dónde salieron los 15 del local, que es
-- un dato de Claudia y no una deducción.

UPDATE des_items
   SET dias = 15,
       nota = 'Cerrar el material y el dimensional del secundario con el proveedor. 15 días venga de donde venga el material (165/167): a diferencia del primario, acá no hay molde de por medio.',
       actualizado_en = now(), actualizado_por = 'migración 167'
 WHERE etapa = 'Definición del material y dimensional del empaque secundario';
