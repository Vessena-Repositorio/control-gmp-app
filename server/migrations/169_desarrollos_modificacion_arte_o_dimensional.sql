-- ─── Una modificación es de arte o de dimensional ─────────────────────────
--
-- Claudia, 23/12/2026, mirando el caso E:
--
--   "si se elige modificación las opciones son dos: o cambio de arte o cambio
--    de dimensional. En el cambio de dimensional aplica la solicitud de
--    muestras, prueba en máquina, pruebas de laboratorio, etc., como si
--    'fuera' algo 'nuevo'. Si es cambio de arte entonces no aplica todo lo de
--    'si fuera algo nuevo'".
--
-- Esto contesta lo que quedó abierto en la 155, cuando una modificación pasó a
-- preguntar la pieza pero no se tocó la cadena: la respuesta es que depende de
-- QUÉ se modifica. Cambiar el arte de una etiqueta no obliga a volver a pedir
-- muestras ni a probar el material; cambiarle el dimensional, sí, y en los
-- hechos es material nuevo.
--
-- ─── Por qué treinta reglas gemelas y no una condición nueva ──────────────
--
-- Las condiciones de una regla son un Y, y un O se escribe como dos reglas:
-- está dicho en el comentario de des_item_regla_condiciones desde la 127. Lo
-- que hace falta acá es exactamente un O -- "entra si el material es nuevo O
-- si es una modificación de dimensional" -- sobre las treinta reglas que hoy
-- dependen de `empaque_nuevo = nuevo`.
--
-- Escribirlas a mano sería copiar treinta veces un conjunto de condiciones que
-- ya está en la base, y es justo la clase de copia en la que se cuelan los
-- errores (la 167 murió por copiar mal UN nombre). Así que las genera el
-- propio SQL a partir de las que existen: misma regla, mismo efecto, mismos
-- días y mismas dependencias, con `empaque_nuevo = nuevo` cambiado por
-- `empaque_nuevo = modificacion` y una condición más,
-- `empaque_modif = dimensional`.
--
-- La clave de la gemela es la de la original con `_md` al final, para que se
-- encuentren juntas y para que esta migración sea idempotente.
--
-- EL PRECIO, QUE HAY QUE SABER: desde hoy, toda regla nueva que dependa de
-- `empaque_nuevo = nuevo` necesita su gemela, o la modificación de dimensional
-- se va a quedar sin ese tema. Es el mismo precio que ya se paga por repetir
-- la condición de entrada en las reglas de días.

-- ─── 1. La pregunta ───────────────────────────────────────────────────────

INSERT INTO des_preguntas
    (clave, si_lleva, titulo, ayuda, opciones, orden,
     abre_si_pregunta, abre_si_valores, actualizado_en, actualizado_por)
VALUES
 ('empaque_modif', NULL,
  '¿Qué se modifica del material?',
  'No es lo mismo retocar el arte que cambiarle la medida al envase o a la etiqueta: lo segundo obliga a pedir muestras y a probar el material otra vez, como si fuera nuevo.',
  '[{"valor":"arte","etiqueta":"El arte","ayuda":"Solo cambia lo impreso. No se vuelve a pedir muestra ni a probar el material"},
    {"valor":"dimensional","etiqueta":"El dimensional","ayuda":"Cambia la medida o la forma. Se trata como material nuevo: muestras, pruebas en máquina y de laboratorio"}]'::jsonb,
  21, 'empaque_nuevo', ARRAY['modificacion'], now(), 'migración 169')
ON CONFLICT (clave) DO NOTHING;

-- Queda dicho en la opción que la abre.
UPDATE des_preguntas
   SET opciones = '[{"valor":"nuevo","etiqueta":"Material nuevo","ayuda":"Se desarrolla desde cero: muestras, pruebas y definición con el proveedor"},
                    {"valor":"modificacion","etiqueta":"Modificación","ayuda":"Se cambia algo de un material que ya existe. Después se pregunta si es el arte o el dimensional"}]'::jsonb,
       actualizado_en = now(), actualizado_por = 'migración 169'
 WHERE clave = 'empaque_nuevo';

-- ─── 2. Las gemelas ───────────────────────────────────────────────────────

WITH origen AS (
    SELECT r.id, r.clave, r.item, r.efecto, r.dias, r.depende_de, r.empieza_con, r.prioridad
      FROM des_item_reglas r
     WHERE r.aplica
       AND r.clave NOT LIKE '%\_md'
       AND EXISTS (SELECT 1 FROM des_item_regla_condiciones c
                    WHERE c.regla = r.id
                      AND c.pregunta = 'empaque_nuevo' AND c.valor = 'nuevo')
), creadas AS (
    INSERT INTO des_item_reglas
        (clave, item, efecto, dias, depende_de, empieza_con, prioridad, nota,
         actualizado_en, actualizado_por)
    SELECT o.clave || '_md', o.item, o.efecto, o.dias, o.depende_de, o.empieza_con, o.prioridad,
           'Gemela de ' || o.clave || ' (169): la modificación de dimensional se trata como material nuevo.',
           now(), 'migración 169'
      FROM origen o
    ON CONFLICT (clave) DO NOTHING
    RETURNING id, clave
)
INSERT INTO des_item_regla_condiciones (regla, pregunta, valor)
SELECT n.id, c.pregunta,
       CASE WHEN c.pregunta = 'empaque_nuevo' THEN 'modificacion' ELSE c.valor END
  FROM creadas n
  JOIN origen o ON o.clave || '_md' = n.clave
  JOIN des_item_regla_condiciones c ON c.regla = o.id
ON CONFLICT DO NOTHING;

-- Y la condición que las distingue: solo corren si lo que se modifica es el
-- dimensional. Va aparte porque no sale de copiar las condiciones viejas.
INSERT INTO des_item_regla_condiciones (regla, pregunta, valor)
SELECT r.id, 'empaque_modif', 'dimensional'
  FROM des_item_reglas r
 WHERE r.clave LIKE '%\_md'
   AND r.actualizado_por = 'migración 169'
ON CONFLICT DO NOTHING;

-- ─── 3. Que se note si salió mal ──────────────────────────────────────────
--
-- La 167 salió verde sin hacer nada. Acá, si el generador no encontró reglas o
-- alguna gemela quedó sin su condición, se dice en el log del arranque.

DO $$
DECLARE n INTEGER; sin_cond INTEGER;
BEGIN
    SELECT count(*) INTO n FROM des_item_reglas
     WHERE clave LIKE '%\_md' AND actualizado_por = 'migración 169';
    IF n = 0 THEN
        RAISE WARNING '169: no se generó ninguna regla gemela. ¿Cambió el nombre de empaque_nuevo?';
    END IF;

    SELECT count(*) INTO sin_cond
      FROM des_item_reglas r
     WHERE r.clave LIKE '%\_md' AND r.actualizado_por = 'migración 169'
       AND NOT EXISTS (SELECT 1 FROM des_item_regla_condiciones c
                        WHERE c.regla = r.id AND c.pregunta = 'empaque_modif');
    IF sin_cond > 0 THEN
        RAISE WARNING '169: % gemelas quedaron sin la condición empaque_modif. Entrarían en cualquier modificación.', sin_cond;
    END IF;

    RAISE NOTICE '169: % reglas gemelas para la modificación de dimensional.', n;
END $$;
