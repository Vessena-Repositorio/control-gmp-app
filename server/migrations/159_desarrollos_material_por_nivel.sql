-- ─── El material de empaque dice de qué nivel es ──────────────────────────
--
-- Pedido de Claudia, repetido: "en la parte de material de empaque en el gantt
-- necesito que diga siempre a qué se refiere, si es el primario o el
-- secundario".
--
-- La 155 y la 156 partieron el ARTE en primario y secundario, pero el MATERIAL
-- quedó siendo uno solo. En una botella con etiqueta el plan mostraba un único
-- "Solicitud de muestras de material de empaque" sin decir si eran las muestras
-- de la botella o las del material de la etiqueta, que vienen de proveedores
-- distintos y se prueban por separado.
--
-- Se parten cinco temas. Cada mitad conserva los días que tenía el tema entero:
-- no se inventa ningún número nuevo. Las dos mitades corren en paralelo, así
-- que en un proyecto de dos niveles el plan dura lo mismo que antes, y en uno
-- de un solo nivel entra una sola mitad, con el nombre correcto.
--
--   Solicitud de muestras de material de empaque 30 d -> del empaque primario / secundario
--   Pruebas de empaque                           30 d -> del empaque primario / secundario
--   Definición de Material de empaque            45 d -> del material del empaque primario / secundario
--   Compra de material de empaque                30 d -> del material del empaque primario / secundario
--   Producción del empaque                       45 d -> del empaque primario / secundario
--
-- NO se parten dos de los siete que tenía anotados:
--
--  - "Pruebas en máquina en Vessena" es la línea de envasado, no el material.
--    Gloria lo confirmó el 23/12 en el caso F: cambiando solo el secundario la
--    prueba en máquina aplica igual. Es un tema solo.
--  - "Definición del arte" ya tiene su partición aguas arriba, en los dos temas
--    de diseño que creó la 156. Partir también la definición duplicaría el
--    mismo paso.
--
-- El nombre de un tema viaja suelto por depende_de y empieza_con, que no tienen
-- cascade (la mordida de la 149 y de la 156). Acá son nueve temas los que
-- apuntan a los cinco que se parten, y están todos al final del archivo.

-- ─── 1. Las mitades del primario: renombre, así las reglas viajan solas ───
--
-- des_item_reglas.item tiene ON UPDATE CASCADE, así que renombrar el tema se
-- lleva sus reglas. A cada regla de entrada hay que agregarle el nivel.

UPDATE des_items SET etapa = 'Solicitud de muestras del empaque primario',
       empieza_con = 'Diseño del Arte del envase primario',
       actualizado_en = now(), actualizado_por = 'migración 159'
 WHERE etapa = 'Solicitud de muestras de material de empaque';

UPDATE des_items SET etapa = 'Pruebas del empaque primario',
       depende_de = ARRAY['Solicitud de muestras del empaque primario'],
       actualizado_en = now(), actualizado_por = 'migración 159'
 WHERE etapa = 'Pruebas de empaque';

UPDATE des_items SET etapa = 'Definición del material del empaque primario',
       depende_de = ARRAY['Pruebas del empaque primario', 'Pruebas en máquina en Vessena'],
       actualizado_en = now(), actualizado_por = 'migración 159'
 WHERE etapa = 'Definición de Material de empaque';

UPDATE des_items SET etapa = 'Compra del material del empaque primario',
       depende_de = ARRAY['Definición del arte', 'Arte del cliente',
                          'Diseño del Arte del envase primario'],
       actualizado_en = now(), actualizado_por = 'migración 159'
 WHERE etapa = 'Compra de material de empaque';

UPDATE des_items SET etapa = 'Producción del empaque primario',
       depende_de = ARRAY['Compra del material del empaque primario'],
       actualizado_en = now(), actualizado_por = 'migración 159'
 WHERE etapa = 'Producción del empaque';

-- ─── 2. El nivel en las reglas que ya existían ────────────────────────────
--
-- Sin esto las mitades del primario entrarían en un proyecto que solo cambia
-- la etiqueta.

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, r.clave, 'empaque_hay_primario', 'si'
  FROM des_item_reglas r
 WHERE r.clave IN ('emp_nuevo_muestras', 'emp_nuevo_pruebas', 'emp_nuevo_material',
                   'emp_compra_nuevo', 'emp_compra_modif', 'emp_nuevo_produccion',
                   'pruebas_tras_molde_empaque', 'pruebas_tras_molde_tapa_empaque')
ON CONFLICT DO NOTHING;

-- Las dos reglas del molde no repetían la condición de entrada, que es la
-- trampa de este motor: toda regla que no sea 'no_entra' mete el tema en el
-- plan. Con un empaque "modificación" y molde nuevo metían las pruebas aunque
-- la regla que las prende pida "nuevo". Se arregla acá, de paso.
INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, r.clave, 'empaque_nuevo', 'nuevo'
  FROM des_item_reglas r
 WHERE r.clave IN ('pruebas_tras_molde_empaque', 'pruebas_tras_molde_tapa_empaque')
ON CONFLICT DO NOTHING;

-- `emp_muestras_arranca_flex` sobra: existía para que las muestras arrancaran
-- con el arte del flexible, y ahora el tema del primario ya arranca con el arte
-- del primario, sea rígido o flexible.
UPDATE des_item_reglas
   SET aplica = false, nota = 'Retirada por la 159: el tema del primario ya arranca con el arte del primario.',
       actualizado_en = now(), actualizado_por = 'migración 159'
 WHERE clave = 'emp_muestras_arranca_flex';

-- ─── 3. Las mitades del secundario ────────────────────────────────────────

INSERT INTO des_items (etapa, bloque, dias, orden, carril, depende_de, empieza_con, nota,
                       actualizado_en, actualizado_por)
SELECT v.etapa, i.bloque, v.dias, i.orden, i.carril, v.dep, v.emp, v.nota, now(), 'migración 159'
  FROM (VALUES
   ('Solicitud de muestras del empaque secundario', 30,
    ARRAY[]::text[], 'Diseño del Arte del secundario',
    'Las muestras del material del secundario: la etiqueta, la faja, el sleeve.',
    'Solicitud de muestras del empaque primario'),
   ('Pruebas del empaque secundario', 30,
    ARRAY['Solicitud de muestras del empaque secundario'], 'Pruebas en máquina en Vessena',
    'Probar el material del secundario sobre el envase.',
    'Pruebas del empaque primario'),
   ('Definición del material del empaque secundario', 45,
    ARRAY['Pruebas del empaque secundario', 'Pruebas en máquina en Vessena'], NULL,
    'Cerrar el material del secundario con el proveedor.',
    'Definición del material del empaque primario'),
   ('Compra del material del empaque secundario', 30,
    ARRAY['Definición del arte', 'Arte del cliente', 'Diseño del Arte del secundario'], NULL,
    'Emitir la compra del material del secundario.',
    'Compra del material del empaque primario'),
   ('Producción del empaque secundario', 45,
    ARRAY['Compra del material del empaque secundario', 'Clisé'], NULL,
    'El proveedor produce el material del secundario.',
    'Producción del empaque primario')
  ) AS v(etapa, dias, dep, emp, nota, gemelo)
  JOIN des_items i ON i.etapa = v.gemelo
ON CONFLICT (etapa) DO NOTHING;

-- Las reglas del secundario, espejo de las del primario.
INSERT INTO des_item_reglas (clave, item, efecto, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('emp_sec_muestras',   'Solicitud de muestras del empaque secundario',   'entra', 0,
  'Las muestras del secundario entran si hay secundario nuevo.', now(), 'migración 159'),
 ('emp_sec_pruebas',    'Pruebas del empaque secundario',                 'entra', 0,
  'Las pruebas del secundario entran si hay secundario nuevo.', now(), 'migración 159'),
 ('emp_sec_material',   'Definición del material del empaque secundario', 'entra', 0,
  'La definición del material del secundario entra si hay secundario nuevo.', now(), 'migración 159'),
 ('emp_sec_compra',     'Compra del material del empaque secundario',     'entra', 0,
  'La compra del material del secundario entra si hay secundario nuevo.', now(), 'migración 159'),
 ('emp_sec_compra_modif','Compra del material del empaque secundario',    'entra', 0,
  'También con una modificación del secundario: hay que comprar igual.', now(), 'migración 159'),
 ('emp_sec_produccion', 'Producción del empaque secundario',              'entra', 0,
  'La producción del secundario entra si hay secundario nuevo.', now(), 'migración 159')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, r.clave, c.pregunta, c.valor
  FROM (VALUES
   ('emp_sec_muestras',    'empaque_nuevo',          'nuevo'),
   ('emp_sec_muestras',    'empaque_hay_secundario', 'si'),
   ('emp_sec_pruebas',     'empaque_nuevo',          'nuevo'),
   ('emp_sec_pruebas',     'empaque_hay_secundario', 'si'),
   ('emp_sec_material',    'empaque_nuevo',          'nuevo'),
   ('emp_sec_material',    'empaque_hay_secundario', 'si'),
   ('emp_sec_compra',      'empaque_nuevo',          'nuevo'),
   ('emp_sec_compra',      'empaque_hay_secundario', 'si'),
   ('emp_sec_compra_modif','empaque_nuevo',          'modificacion'),
   ('emp_sec_compra_modif','empaque_hay_secundario', 'si'),
   ('emp_sec_produccion',  'empaque_nuevo',          'nuevo'),
   ('emp_sec_produccion',  'empaque_hay_secundario', 'si')
  ) AS c(regla_clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = c.regla_clave
ON CONFLICT DO NOTHING;

-- ─── 4. Los nueve temas que apuntaban a los nombres viejos ────────────────
--
-- Sin esto itemsDe poda la dependencia en silencio y el tema arranca el primer
-- día del tramo. Es exactamente lo que pasó en la 149.

-- Los componentes son la botella y la tapa: van con el primario.
UPDATE des_items SET empieza_con = 'Solicitud de muestras del empaque primario',
       actualizado_en = now(), actualizado_por = 'migración 159'
 WHERE etapa = 'Cotización de componentes';

-- La etiqueta es el secundario, aunque el nombre del tema no lo diga.
UPDATE des_items SET empieza_con = 'Solicitud de muestras del empaque secundario',
       actualizado_en = now(), actualizado_por = 'migración 159'
 WHERE etapa = 'Solicitud de material de etiqueta';

UPDATE des_items
   SET depende_de = array_replace(depende_de, 'Solicitud de muestras de material de empaque',
                                  'Solicitud de muestras del empaque primario'),
       actualizado_en = now(), actualizado_por = 'migración 159'
 WHERE etapa = 'Moldes y matricería';

-- La prueba en máquina espera las muestras de los dos niveles.
UPDATE des_items
   SET depende_de = ARRAY['Solicitud de muestras del empaque primario',
                          'Solicitud de muestras del empaque secundario'],
       actualizado_en = now(), actualizado_por = 'migración 159'
 WHERE etapa = 'Pruebas en máquina en Vessena';

-- Lo que esperaba las pruebas de empaque espera las de los dos niveles.
UPDATE des_items
   SET depende_de = array_replace(depende_de, 'Pruebas de empaque', 'Pruebas del empaque primario')
                    || ARRAY['Pruebas del empaque secundario'],
       actualizado_en = now(), actualizado_por = 'migración 159'
 WHERE 'Pruebas de empaque' = ANY (depende_de);

-- El embarque espera la producción de los dos niveles.
UPDATE des_items
   SET depende_de = array_replace(depende_de, 'Producción del empaque', 'Producción del empaque primario')
                    || ARRAY['Producción del empaque secundario'],
       actualizado_en = now(), actualizado_por = 'migración 159'
 WHERE 'Producción del empaque' = ANY (depende_de);

-- El alta de producción espera la compra de los dos niveles. De paso se va
-- 'Material de empaque', que puse en la 157 y resultó no existir como tema:
-- itemsDe la podaba siempre, así que no hacía nada salvo confundir.
UPDATE des_items
   SET depende_de = array_remove(
                      array_replace(depende_de, 'Compra de material de empaque',
                                    'Compra del material del empaque primario'),
                      'Material de empaque')
                    || ARRAY['Compra del material del empaque secundario'],
       actualizado_en = now(), actualizado_por = 'migración 159'
 WHERE 'Compra de material de empaque' = ANY (depende_de);
