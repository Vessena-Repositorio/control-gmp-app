-- ─── El molde también puede venir de la tapa ───────────────────────────────
--
-- Claudia, 18/12/2026: "si la botella se fabrica en vessena pero no requiere
-- molde y la tapa se fabrica en vessena y requiere molde el esquema ahora no
-- respeta el molde, deberia de esperar las pruebas a que el molde de la tapa
-- este hecho".
--
-- Es un agujero de la 138. Ahi las reglas quedaron condicionadas a
-- envase_molde = 'si', porque el caso que estabamos mirando tenia el molde en
-- la botella. Pero desde la 137 el molde puede venir de cualquiera de las dos
-- ramas, y "Moldes y matricería" es UN solo tema del plan: lo trae el envase o
-- lo trae la tapa, y en los dos casos no hay nada que probar hasta que este.
--
-- La dependencia es la misma; lo unico que cambia es desde donde se dispara.
-- Como una regla es un Y de condiciones, el "o" va como reglas separadas: dos
-- mas, iguales a las de la 138 pero mirando tapa_molde.

INSERT INTO des_item_reglas (clave, item, efecto, depende_de, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('pruebas_tras_molde_tapa_empaque', 'Pruebas de empaque', 'depende',
  ARRAY['Solicitud de muestras de material de empaque', 'Moldes y matricería'], 10,
  'Igual que con el molde del envase (138): el molde lo puede traer la tapa.',
  now(), 'migración 139'),
 ('pruebas_tras_molde_tapa_maquina', 'Pruebas en máquina en Vessena', 'depende',
  ARRAY['Solicitud de muestras de material de empaque', 'Moldes y matricería'], 10,
  'La otra mitad del par. Van juntas.',
  now(), 'migración 139')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('pruebas_tras_molde_tapa_empaque', 'tapa_molde', 'si'),
    ('pruebas_tras_molde_tapa_maquina', 'tapa_molde', 'si')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT DO NOTHING;
