-- ─── Las muestras del empaque, cuando el material es local ────────────────
--
-- Claudia, 23/12/2026, sobre el caso B del protocolo 3:
--
--   "caso B si es local todo entonces la solicitud de etiquetas y primario
--    es de 15 dias"
--
-- y, en los dos mensajes siguientes:
--
--   "definicion del empaque primario son 15 dias. en el esquema del B todo
--    local" / "idem empaque secundario"
--
-- Cuatro temas que creó la 159 duraban lo mismo viniera el material de donde
-- viniera. Es el mismo patrón que ya tiene la materia prima desde la 151:
-- local corto, importado largo.
--
--   Solicitud de muestras del empaque primario / secundario    30 -> 15
--   Definición del material del empaque primario / secundario   45 -> 15
--   Compra del material del empaque primario / secundario       30 -> 10
--
-- Lo que tenían queda como está para el importado, así que no hace falta
-- regla: lo único que se escribe es el descuento del local.
--
-- Qué pregunta manda en cada nivel. Desde que la 153 le dio al secundario su
-- propia pregunta de origen, la pregunta general --"¿El material de empaque es
-- local o importado?"-- quedó siendo, de hecho, la del primario. Así que cada
-- mitad mira la suya:
--
--   primario   -> empaque_origen
--   secundario -> empaque_sec_origen
--
-- `envase_origen` y `tapa_origen` no se usan acá a propósito: esas dicen de
-- dónde viene la pieza comprada y mandan el embarque y el dimensional, no el
-- material del que se piden muestras.

-- ─── La trampa de este motor, otra vez ────────────────────────────────────
--
-- Una regla 'dias' TAMBIÉN mete el tema en el plan: en itemsDe el
-- `dentro.set(r.item, actual)` corre para cualquier efecto salvo 'no_entra'.
-- Así que cada una de estas repite entera la condición de entrada del tema
-- --empaque_nuevo y el nivel-- y no solo el origen. Sin eso, contestar "local"
-- metería las muestras del primario en un proyecto que solo cambia la etiqueta.

INSERT INTO des_item_reglas (clave, item, efecto, dias, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('emp_muestras_prim_local', 'Solicitud de muestras del empaque primario', 'dias', 15, 0,
  'Material local: las muestras del primario tardan 15 días, no 30.',
  now(), 'migración 160'),
 ('emp_muestras_sec_local',  'Solicitud de muestras del empaque secundario', 'dias', 15, 0,
  'Material local: las muestras del secundario tardan 15 días, no 30.',
  now(), 'migración 160'),
 ('emp_material_prim_local', 'Definición del material del empaque primario', 'dias', 15, 0,
  'Material local: definir el material del primario lleva 15 días, no 45.',
  now(), 'migración 160'),
 ('emp_material_sec_local',  'Definición del material del empaque secundario', 'dias', 15, 0,
  'Material local: definir el material del secundario lleva 15 días, no 45.',
  now(), 'migración 160'),
 ('emp_compra_prim_local', 'Compra del material del empaque primario', 'dias', 10, 0,
  'Material local: la compra del primario lleva 10 días, no 30.',
  now(), 'migración 160'),
 ('emp_compra_sec_local',  'Compra del material del empaque secundario', 'dias', 10, 0,
  'Material local: la compra del secundario lleva 10 días, no 30.',
  now(), 'migración 160')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, r.clave, c.pregunta, c.valor
  FROM (VALUES
   ('emp_muestras_prim_local', 'empaque_nuevo',          'nuevo'),
   ('emp_muestras_prim_local', 'empaque_hay_primario',   'si'),
   ('emp_muestras_prim_local', 'empaque_origen',         'local'),
   ('emp_muestras_sec_local',  'empaque_nuevo',          'nuevo'),
   ('emp_muestras_sec_local',  'empaque_hay_secundario', 'si'),
   ('emp_muestras_sec_local',  'empaque_sec_origen',     'local'),
   ('emp_material_prim_local', 'empaque_nuevo',          'nuevo'),
   ('emp_material_prim_local', 'empaque_hay_primario',   'si'),
   ('emp_material_prim_local', 'empaque_origen',         'local'),
   ('emp_material_sec_local',  'empaque_nuevo',          'nuevo'),
   ('emp_material_sec_local',  'empaque_hay_secundario', 'si'),
   ('emp_material_sec_local',  'empaque_sec_origen',     'local'),
   ('emp_compra_prim_local',   'empaque_nuevo',          'nuevo'),
   ('emp_compra_prim_local',   'empaque_hay_primario',   'si'),
   ('emp_compra_prim_local',   'empaque_origen',         'local'),
   ('emp_compra_sec_local',    'empaque_nuevo',          'nuevo'),
   ('emp_compra_sec_local',    'empaque_hay_secundario', 'si'),
   ('emp_compra_sec_local',    'empaque_sec_origen',     'local')
  ) AS c(regla_clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = c.regla_clave
ON CONFLICT DO NOTHING;
