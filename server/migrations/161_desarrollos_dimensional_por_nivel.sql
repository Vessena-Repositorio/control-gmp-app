-- ─── El dimensional también dice de qué nivel es ──────────────────────────
--
-- Claudia, 23/12/2026, sobre el caso B: "dimensional preliminar en este caso B
-- es del secundario" y "colocar dimensional preliminar del envase primario".
--
-- Los dos temas de dimensional los prendían reglas de LOS DOS niveles apuntando
-- al mismo tema: el primario por empaque_origen / envase_origen / tapa_origen,
-- y el secundario por empaque_sec_origen, que le puso la 153. En una botella
-- con etiqueta el plan mostraba un solo "Dimensional preliminar" que en verdad
-- eran dos cosas distintas: el dimensional de la botella y el de la etiqueta.
--
-- Se parten los dos, el del material local y el del importado, con la misma
-- forma que usó la 159 para el material de empaque. Cada mitad conserva sus
-- días: 15 el preliminar, 10 la definición.
--
-- des_plantillas vuelve a quedar como está, por lo mismo que dijo la 156: es el
-- catálogo del motor viejo y sus proyectos ya tienen el plan copiado. La 149
-- sí la tocó al renombrar, así que ahí quedó "Dimensional preliminar"; no se
-- arrastra, a propósito.

-- ─── 1. El primario se queda con el tema, renombrado ──────────────────────

UPDATE des_items SET etapa = 'Dimensional preliminar del envase primario',
       actualizado_en = now(), actualizado_por = 'migración 161'
 WHERE etapa = 'Dimensional preliminar';

UPDATE des_items SET etapa = 'Definición de dimensional del envase primario',
       depende_de = ARRAY['Pruebas del empaque primario', 'Pruebas en máquina en Vessena'],
       actualizado_en = now(), actualizado_por = 'migración 161'
 WHERE etapa = 'Definición de dimensional';

-- ─── 2. Un dimensional del primario necesita que haya primario ────────────
--
-- `emp_dim_vessena` y `emp_dim_proveedor` miran la pregunta general del origen,
-- que se contesta siempre, aunque no haya primario nuevo. En el caso D del
-- protocolo --cambiar solo la etiqueta-- eso metía un dimensional del envase
-- en un proyecto sin envase. Las otras cuatro no lo necesitan: envase_origen y
-- tapa_origen solo existen si el primario es rígido, así que ya lo implican.

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, r.clave, 'empaque_hay_primario', 'si'
  FROM des_item_reglas r
 WHERE r.clave IN ('emp_dim_vessena', 'emp_dim_proveedor')
ON CONFLICT DO NOTHING;

-- ─── 3. Las mitades del secundario ────────────────────────────────────────

INSERT INTO des_items (etapa, bloque, dias, orden, carril, depende_de, nota,
                       actualizado_en, actualizado_por)
SELECT v.etapa, i.bloque, v.dias, i.orden, i.carril, v.dep, v.nota, now(), 'migración 161'
  FROM (VALUES
   ('Dimensional preliminar del secundario', 15, ARRAY[]::text[],
    'El dimensional del material del secundario cuando es local: lo hace Vessena.',
    'Dimensional preliminar del envase primario'),
   ('Definición de dimensional del secundario', 10,
    ARRAY['Pruebas del empaque secundario', 'Pruebas en máquina en Vessena'],
    'El dimensional del material del secundario cuando es importado: lo define el proveedor.',
    'Definición de dimensional del envase primario')
  ) AS v(etapa, dias, dep, nota, gemelo)
  JOIN des_items i ON i.etapa = v.gemelo
ON CONFLICT (etapa) DO NOTHING;

-- Las dos reglas del secundario que puso la 153 pasan al tema del secundario.
-- No hacen falta reglas nuevas: ya existían, solo apuntaban al tema equivocado.
UPDATE des_item_reglas
   SET item = 'Dimensional preliminar del secundario',
       actualizado_en = now(), actualizado_por = 'migración 161'
 WHERE clave = 'emp_dim_vessena_secundario';

UPDATE des_item_reglas
   SET item = 'Definición de dimensional del secundario',
       actualizado_en = now(), actualizado_por = 'migración 161'
 WHERE clave = 'emp_dim_proveedor_secundario';

-- ─── 4. Lo que esperaba el dimensional espera las dos mitades ─────────────

UPDATE des_items
   SET depende_de = array_replace(
                      array_replace(depende_de, 'Dimensional preliminar',
                                    'Dimensional preliminar del envase primario'),
                      'Definición de dimensional',
                      'Definición de dimensional del envase primario')
                    || ARRAY['Dimensional preliminar del secundario',
                             'Definición de dimensional del secundario'],
       actualizado_en = now(), actualizado_por = 'migración 161'
 WHERE 'Dimensional preliminar' = ANY (depende_de)
    OR 'Definición de dimensional' = ANY (depende_de);
