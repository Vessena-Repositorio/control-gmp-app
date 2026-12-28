-- ─── Un rígido sin etiqueta tocada no define arte ─────────────────────────
--
-- Claudia, 28/12/2026, sobre el caso G del protocolo 7: "dice que cambia solo
-- el material de empaque primario, en el gantt veo definición del arte, eso
-- no entraría en este caso porque no se cambia el secundario y el envase es
-- rígido".
--
-- Tiene razón, y es la misma lógica de siempre: el arte de un envase rígido
-- vive en la etiqueta. Si la etiqueta no se toca, no hay arte que definir.
--
-- De dónde salía. 'Definición del arte' entra con tres reglas:
--
--   emp_arte_vessena         material nuevo, siempre
--   emp_arte_vessena_md      modificación + el primario cambia de dimensional
--   emp_arte_vessena_md_gr   lo mismo con gramaje (180)
--   emp_arte_vessena_md_sec  modificación + el secundario cambia de dimensional
--
-- La segunda y la tercera no miran si el envase es rígido ni si hay etiqueta,
-- porque vienen de cuando el nivel no se elegía (169). En un FLEXIBLE están
-- bien: ahí el arte va impreso sobre el envase, así que cambiarle la medida
-- obliga a rehacerlo. El problema es solo el rígido sin etiqueta.
--
-- Por qué una regla que lo SACA y no una condición más en las que lo meten.
-- Acotar emp_arte_vessena_md a los flexibles también le sacaría el arte al
-- caso E --rígido de medida nueva con la etiqueta de arte nuevo--, donde sí
-- corresponde. La condición que ella describe no es "flexible", es "rígido Y
-- sin etiqueta tocada", y eso se dice entero en una sola regla.
--
-- 'no_entra' no compite por prioridad: itemsDe junta todo lo que sale y lo
-- descuenta al final, así que gana sobre cualquier 'entra'.

INSERT INTO des_item_reglas (clave, item, efecto, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('arte_no_va_sin_etiqueta', 'Definición del arte', 'no_entra', 0,
  'El arte de un envase rígido vive en la etiqueta: si la etiqueta no se toca, no hay arte que definir.',
  now(), 'migración 181')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, r.clave, c.pregunta, c.valor
  FROM (VALUES
   ('arte_no_va_sin_etiqueta', 'empaque_nuevo',          'modificacion'),
   ('arte_no_va_sin_etiqueta', 'empaque_primario_modif', 'rigido'),
   ('arte_no_va_sin_etiqueta', 'empaque_hay_secundario', 'no')
  ) AS c(regla_clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = c.regla_clave
ON CONFLICT DO NOTHING;

-- ── Y la compra tiene que esperar a que el material esté definido ─────────
--
-- Al medir el caso G con la regla de arriba apareció esto:
--
--     16- 25  Compra del material del empaque primario
--     26- 70  Producción del empaque primario
--     61- 75  Definición de material y dimensional del empaque primario
--
-- Se compraba el material el día 16, ANTES de haberlo definido, y se producía
-- antes de terminar de definirlo.
--
-- La causa no es la regla de arriba: es que 'Compra del material del empaque
-- primario' depende SOLO de temas de arte --Definición del arte, Arte del
-- cliente, Diseño del Arte del envase primario-- y de ninguno del material.
-- Quedaba ordenada de casualidad, porque el arte venía después del material y
-- arrastraba la compra con él. En cuanto el arte no entra, la compra se queda
-- sin ataduras y se va al principio del tramo.
--
-- Así que se le agrega la dependencia que le faltaba desde siempre. Donde la
-- definición del material no entra --por ejemplo un flexible al que solo se
-- le cambia el diseño-- la dependencia se poda sola y no molesta.

UPDATE des_items
   SET depende_de = depende_de || ARRAY['Definición de material y dimensional del empaque primario'],
       actualizado_en = now(), actualizado_por = 'migración 181'
 WHERE etapa = 'Compra del material del empaque primario'
   AND NOT ('Definición de material y dimensional del empaque primario' = ANY (depende_de));

UPDATE des_items
   SET depende_de = depende_de || ARRAY['Definición de material y dimensional del empaque secundario'],
       actualizado_en = now(), actualizado_por = 'migración 181'
 WHERE etapa = 'Compra del material del empaque secundario'
   AND NOT ('Definición de material y dimensional del empaque secundario' = ANY (depende_de));
