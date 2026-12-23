-- ─── La compra del material local son 10 días también en una modificación ─
--
-- Claudia, 23/12/2026: "la compra para un cambio de arte también son 10 días".
--
-- Los 10 días del material local los puso la 160 con dos reglas que repiten
-- `empaque_nuevo = nuevo` -- como repiten la condición de entrada todas las
-- reglas de días, porque si no arrastran el tema al plan. Por eso nunca se
-- aplicaron a una modificación, que seguía pagando los 30 de base aunque el
-- material fuera local.
--
-- La 169 ya lo arregló para la modificación de DIMENSIONAL, porque sus gemelas
-- copiaron la regla de los 10. Faltaba la de arte, que es la que se preguntó.
--
-- Acá va para la modificación entera, sin mirar qué se modifica: la compra de
-- un material local tarda lo mismo sea por un arte nuevo o por una medida
-- nueva. Eso deja la gemela de la 169 diciendo lo mismo que esta para el caso
-- del dimensional, lo cual no molesta: las dos ponen 10.
--
-- Las condiciones son las de la 160 con `nuevo` cambiado por `modificacion`,
-- incluida la del nivel: sin ella la regla metería la compra en el plan de un
-- proyecto que no lleva ese nivel.

INSERT INTO des_item_reglas (clave, item, efecto, dias, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('emp_compra_prim_local_modif', 'Compra del material del empaque primario',
  'dias', 10, 0,
  'Material local: la compra del primario lleva 10 días también si es una modificación.',
  now(), 'migración 170'),
 ('emp_compra_sec_local_modif', 'Compra del material del empaque secundario',
  'dias', 10, 0,
  'Material local: la compra del secundario lleva 10 días también si es una modificación.',
  now(), 'migración 170')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, pregunta, valor)
SELECT r.id, x.pregunta, x.valor
  FROM (VALUES
    ('emp_compra_prim_local_modif', 'empaque_origen',         'local'),
    ('emp_compra_prim_local_modif', 'empaque_hay_primario',   'si'),
    ('emp_compra_prim_local_modif', 'empaque_nuevo',          'modificacion'),
    ('emp_compra_sec_local_modif',  'empaque_sec_origen',     'local'),
    ('emp_compra_sec_local_modif',  'empaque_hay_secundario', 'si'),
    ('emp_compra_sec_local_modif',  'empaque_nuevo',          'modificacion')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT DO NOTHING;

DO $$
DECLARE n INTEGER;
BEGIN
    SELECT count(*) INTO n
      FROM des_item_reglas r
      JOIN des_item_regla_condiciones c ON c.regla = r.id
     WHERE r.clave IN ('emp_compra_prim_local_modif', 'emp_compra_sec_local_modif');
    IF n <> 6 THEN
        RAISE WARNING '170: quedaron % condiciones y tenían que ser 6.', n;
    END IF;
END $$;
