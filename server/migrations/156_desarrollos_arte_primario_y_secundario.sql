-- ─── El arte deja de ser uno solo: del primario y del secundario ──────────
--
-- Claudia, 22/12/2026: "En Gantt necesito que no generalices (...) El primario
-- solo lleva arte si tenemos la opcion de flexible, debería de aparecer en el
-- Gantt como diseño del Arte del envase primario. (...) El secundario siempre
-- lleva arte. Entonces es 'Diseño del Arte del secundario'".
--
-- Y, sobre el doypack: "entra en contacto con el producto asi que es
-- primario". Un flexible lleva el arte impreso encima del envase mismo; un
-- rígido lo lleva en la etiqueta, que es secundario. Por eso un primario
-- rígido NO tiene arte propio: el arte de ese proyecto es el de su etiqueta.
--
-- ─── Quién lleva arte, después de esto ────────────────────────────────────
--
--   primario flexible          → Diseño del Arte del envase primario
--   lleva secundario           → Diseño del Arte del secundario
--   importado con marca propia → Diseño del Arte del secundario (la etiqueta)
--   proveedor externo          → Diseño del Arte del secundario (la etiqueta)
--
-- Los dos nunca conviven: el arte del primario pide `empaque_primario =
-- flexible`, y desde la 154 un primario flexible no lleva secundario. Eso
-- importa para las dependencias, más abajo.
--
-- Un rígido sin secundario queda sin arte, y está bien: no hay nada impreso
-- que diseñar.
--
-- ─── Por qué un renombre y no dos ítems nuevos ────────────────────────────
--
-- El secundario se queda con la identidad del viejo "Diseño del arte" en vez
-- de nacer de cero. Así las cuatro reglas que ya lo nombran siguen vivas por
-- el ON UPDATE CASCADE de des_item_reglas.item, y los proyectos abiertos --
-- que llevan su plan materializado en des_proyecto_etapas -- no se tocan.
--
-- Pero el nombre viaja suelto en otras tres columnas, que NO tienen cascade:
-- des_items.depende_de, .empieza_con y des_plantillas.etapa. Es lo que mordió
-- en la 149: el renombre parecía uno y eran seis lugares, e itemsDe poda en
-- silencio la dependencia que ya no coincide. Acá se arreglan las de
-- des_items; des_plantillas se deja como está, porque es el catálogo del motor
-- viejo y sus proyectos ya tienen el plan copiado.

UPDATE des_items
   SET etapa = 'Diseño del Arte del secundario',
       nota = 'La etiqueta, la faja, el sleeve. Era "Diseño del arte" hasta la 156, cuando el arte se partió en primario y secundario.',
       actualizado_en = now(), actualizado_por = 'migración 156'
 WHERE etapa = 'Diseño del arte';

-- Las referencias sueltas al nombre viejo.
UPDATE des_items
   SET depende_de = array_replace(depende_de, 'Diseño del arte', 'Diseño del Arte del secundario'),
       actualizado_en = now(), actualizado_por = 'migración 156'
 WHERE 'Diseño del arte' = ANY(depende_de);

UPDATE des_items
   SET empieza_con = 'Diseño del Arte del secundario',
       actualizado_en = now(), actualizado_por = 'migración 156'
 WHERE empieza_con = 'Diseño del arte';

-- ─── El arte del primario ─────────────────────────────────────────────────
--
-- Mismos 30 días y mismo tramo que el otro: es el mismo trabajo sobre otra
-- pieza. Va con orden 400, justo antes del secundario (401), para que en el
-- Gantt el primario quede arriba.

INSERT INTO des_items (etapa, bloque, dias, orden, carril, nota,
                       actualizado_en, actualizado_por)
VALUES
 ('Diseño del Arte del envase primario', 1, 30, 400, 'Arte y empaque',
  'Solo si el primario es flexible: el doypack lleva el arte impreso encima. Un rígido no tiene arte propio, lo lleva su etiqueta.',
  now(), 'migración 156')
ON CONFLICT (etapa) DO NOTHING;

-- ─── Las reglas de entrada ────────────────────────────────────────────────
--
-- Las dos viejas se retiran en vez de borrarse: `empaque_nuevo = nuevo` y
-- `= modificacion` metían el arte en todo proyecto con empaque, sin mirar qué
-- pieza era. Ahora quien decide es la pieza, y la 155 hizo que la pieza se
-- pregunte también cuando es una modificación.

UPDATE des_item_reglas
   SET aplica = false,
       nota = 'Retirada por la 156: el arte ya no entra por "hay empaque" sino por la pieza. La reemplazan emp_arte_primario y emp_arte_secundario.',
       actualizado_en = now(), actualizado_por = 'migración 156'
 WHERE clave IN ('emp_arte_nuevo', 'emp_arte_modif');

INSERT INTO des_item_reglas (clave, item, efecto, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('emp_arte_primario', 'Diseño del Arte del envase primario', 'entra', 1,
  'El flexible lleva el arte impreso sobre el envase. El rígido no: lo lleva la etiqueta.',
  now(), 'migración 156'),
 ('emp_arte_secundario', 'Diseño del Arte del secundario', 'entra', 1,
  'El secundario siempre lleva arte, sea etiqueta, faja, sleeve o termocontraíble.',
  now(), 'migración 156')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('emp_arte_primario',   'empaque_primario',       'flexible'),
    ('emp_arte_secundario', 'empaque_hay_secundario', 'si')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
 WHERE NOT EXISTS (SELECT 1 FROM des_item_regla_condiciones c
                    WHERE c.regla_clave = x.clave AND c.pregunta = x.pregunta);

-- ─── Lo que esperaba al arte ──────────────────────────────────────────────
--
-- Tres temas esperaban a "Diseño del arte". Con el renombre quedaron todos
-- esperando al del secundario, y eso está bien en todos los casos menos uno:
-- el proyecto de primario flexible, que no tiene secundario. Ahí la
-- dependencia apunta a un tema que no entró, itemsDe la poda, y el tema
-- arrancaría sin esperar al arte sin que nada avise.
--
--   · "Clisé" solo entra con secundario (wrap around, sleeve, termocontraíble,
--     faja). Nunca convive con un flexible, así que queda como está.
--
--   · "Habilitación MSP" no tiene ninguna regla de entrada, así que en el
--     motor de flujo no entra nunca; es un tema del catálogo viejo. Se deja.
--
--   · "Compra de materia prima" sí: entra con fórmula nueva o modificada, y
--     eso puede darse junto con un primario flexible. Lleva su regla.
--
-- La regla repite la condición de fórmula a propósito: en itemsDe una regla de
-- `depende` TAMBIÉN mete el tema en el plan (el `dentro.set` final corre para
-- cualquier efecto salvo `no_entra`). Sin repetirla, un flexible con la
-- fórmula sin cambios se traería la compra de materia prima de arrastre.

INSERT INTO des_item_reglas (clave, item, efecto, depende_de, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('form_nueva_compra_mp_flex', 'Compra de materia prima', 'depende',
  ARRAY['Estabilidad de fórmula', 'Diseño del Arte del envase primario'], 10,
  'Con primario flexible el arte del proyecto es el del envase: es a ese al que hay que esperar.',
  now(), 'migración 156'),
 ('form_modif_compra_mp_flex', 'Compra de materia prima', 'depende',
  ARRAY['Estabilidad de fórmula', 'Diseño del Arte del envase primario'], 10,
  'La otra mitad: lo mismo cuando la fórmula es una modificación.',
  now(), 'migración 156')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('form_nueva_compra_mp_flex', 'formula',          'nueva'),
    ('form_nueva_compra_mp_flex', 'empaque_primario', 'flexible'),
    ('form_modif_compra_mp_flex', 'formula',          'modificacion'),
    ('form_modif_compra_mp_flex', 'empaque_primario', 'flexible')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
 WHERE NOT EXISTS (SELECT 1 FROM des_item_regla_condiciones c
                    WHERE c.regla_clave = x.clave AND c.pregunta = x.pregunta);

-- ─── La solicitud de muestras arranca con el arte que haya ────────────────
--
-- "Solicitud de muestras de material de empaque" empieza el mismo día que
-- arranca el arte. Con el renombre quedó apuntando al del secundario, y en un
-- flexible eso se poda.
--
-- No alcanzaba con una regla: `empieza_con` no era un efecto posible. Ahora lo
-- es, al lado de `depende`, que es la misma idea para la otra relación.
--
-- La regla repite `empaque_nuevo = nuevo`, que es la condición con la que el
-- tema entra. Hace falta, por lo mismo que arriba: una regla de `empieza_con`
-- también mete el tema en el plan. Primero la escribí sin repetirla, razonando
-- que un primario flexible solo existe si hay empaque nuevo o modificado y que
-- entonces el tema ya iba a entrar igual -- y es falso: las muestras entran
-- solo con material NUEVO, y desde la 155 un flexible también puede venir de
-- una modificación. Así, una modificación de doypack se traía de arrastre la
-- solicitud de muestras, que no le corresponde. Lo encontró el test.

ALTER TABLE des_item_reglas
    ADD COLUMN IF NOT EXISTS empieza_con TEXT;

COMMENT ON COLUMN des_item_reglas.empieza_con IS
    'El tema con el que arranca, cuando el efecto es empieza_con (156). Lo mismo que depende_de para el efecto depende.';

ALTER TABLE des_item_reglas DROP CONSTRAINT IF EXISTS des_item_reglas_efecto_check;
ALTER TABLE des_item_reglas
    ADD CONSTRAINT des_item_reglas_efecto_check
    CHECK (efecto IN ('entra', 'no_entra', 'dias', 'depende', 'empieza_con'));

ALTER TABLE des_item_reglas DROP CONSTRAINT IF EXISTS des_item_reglas_empieza_con_check;
ALTER TABLE des_item_reglas
    ADD CONSTRAINT des_item_reglas_empieza_con_check
    CHECK (efecto <> 'empieza_con' OR empieza_con IS NOT NULL);

INSERT INTO des_item_reglas (clave, item, efecto, empieza_con, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('emp_muestras_arranca_flex', 'Solicitud de muestras de material de empaque',
  'empieza_con', 'Diseño del Arte del envase primario', 10,
  'Con primario flexible las muestras son del film o del doypack, y arrancan con su arte.',
  now(), 'migración 156')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('emp_muestras_arranca_flex', 'empaque_primario', 'flexible'),
    ('emp_muestras_arranca_flex', 'empaque_nuevo',    'nuevo')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
 WHERE NOT EXISTS (SELECT 1 FROM des_item_regla_condiciones c
                    WHERE c.regla_clave = x.clave AND c.pregunta = x.pregunta);
