-- ─── Una modificación también se produce ──────────────────────────────────
--
-- Claudia, 28/12/2026, mirando el Gantt de un doypack al que se le cambia el
-- arte: "lo que no está acá es la producción del empaque primario, que son 45
-- días. Empieza cuando termina la compra del material del empaque primario".
--
-- Cómo quedó el motor hasta ahora, en una modificación:
--
--   la COMPRA del material entra con cualquier modificación
--   todo lo demás --muestras, pruebas, dimensional, definición de material y
--   la PRODUCCIÓN-- entra solo si lo que se modifica es el dimensional (169)
--
-- Así que al cambiar el arte se compraba el material y nunca se producía. El
-- plan terminaba catorce días después de la compra, con el alta de producción
-- colgando de un material que nadie había fabricado.
--
-- La regla que faltaba es la que empareja la producción con la compra: si hay
-- material que comprar, hay material que producir. Van las dos mitades, con
-- las mismas condiciones que las dos reglas de compra y sin mirar QUÉ se
-- modifica, porque un arte nuevo también hay que imprimirlo.
--
-- Las gemelas _md de la 169 quedan: dicen lo mismo para el caso del
-- dimensional y no estorban, porque dos reglas 'entra' sobre el mismo tema
-- escriben lo mismo.

INSERT INTO des_item_reglas (clave, item, efecto, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('emp_produccion_modif', 'Producción del empaque primario', 'entra', 0,
  'Si hay material del primario que comprar, hay material que producir: también cuando lo que cambia es el arte.',
  now(), 'migración 176'),
 ('emp_sec_produccion_modif', 'Producción del empaque secundario', 'entra', 0,
  'La otra mitad: lo mismo para el secundario.',
  now(), 'migración 176')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, r.clave, c.pregunta, c.valor
  FROM (VALUES
   ('emp_produccion_modif',     'empaque_nuevo',          'modificacion'),
   ('emp_produccion_modif',     'empaque_hay_primario',   'si'),
   ('emp_sec_produccion_modif', 'empaque_nuevo',          'modificacion'),
   ('emp_sec_produccion_modif', 'empaque_hay_secundario', 'si')
  ) AS c(regla_clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = c.regla_clave
ON CONFLICT DO NOTHING;
