-- ─── Ese paso es el material Y el dimensional ─────────────────────────────
--
-- Claudia, 23/12/2026: "no es solo definicion del material del empaque
-- secundario o primario, tambien es definicion del dimensional, osea hay que
-- cambiar a material y dimensional".
--
-- Los dos temas que creó la 159 se llamaban solo "del material" y en realidad
-- en ese paso se cierran las dos cosas con el proveedor. Solo cambia el
-- nombre: los días (15 en local, 45 en importado, por la 160), las reglas y
-- las dependencias quedan como están.
--
-- des_item_reglas.item tiene ON UPDATE CASCADE, así que las cuatro reglas de
-- estos temas viajan solas. Lo único que hay que seguir a mano es la
-- dependencia de "Definición del arte", que es el único tema que les apunta.

UPDATE des_items
   SET etapa = 'Definición de material y dimensional del empaque primario',
       nota = 'Cerrar con el proveedor el material del primario y su dimensional.',
       actualizado_en = now(), actualizado_por = 'migración 163'
 WHERE etapa = 'Definición del material del empaque primario';

UPDATE des_items
   SET etapa = 'Definición de material y dimensional del empaque secundario',
       nota = 'Cerrar con el proveedor el material del secundario y su dimensional.',
       actualizado_en = now(), actualizado_por = 'migración 163'
 WHERE etapa = 'Definición del material del empaque secundario';

UPDATE des_items
   SET depende_de = array_replace(
                      array_replace(depende_de,
                        'Definición del material del empaque primario',
                        'Definición de material y dimensional del empaque primario'),
                      'Definición del material del empaque secundario',
                      'Definición de material y dimensional del empaque secundario'),
       actualizado_en = now(), actualizado_por = 'migración 163'
 WHERE 'Definición del material del empaque primario' = ANY (depende_de)
    OR 'Definición del material del empaque secundario' = ANY (depende_de);
