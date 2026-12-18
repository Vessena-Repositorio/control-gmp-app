-- ─── El molde espera la muestra de lo importado, venga de donde venga ──────
--
-- Claudia, 18/12/2026, preguntada si el caso espejo valia: "si ambos se
-- esperan entre si siempre necesito una muestra de importado".
--
-- La 138 cargo una sola direccion --tapa importada, molde en la botella--
-- porque era el caso que estabamos mirando. Falta la otra: envase comprado
-- importado y tapa fabricada aca con molde. Por el mismo motivo, el molde de
-- la tapa no se puede cortar sin la botella en la mano: no sabes contra que
-- boca lo estas haciendo.
--
-- Las dos combinaciones posibles son estas dos y no cuatro. Lo comprado no
-- lleva molde propio y lo fabricado aca no tiene origen, asi que "importado
-- con molde en la misma rama" no existe.
--
-- La condicion lleva tapa_molde = 'si' por lo mismo que en la 138: una regla
-- 'depende' sobre un tema que no entro igual lo mete en el plan.

INSERT INTO des_item_reglas (clave, item, efecto, depende_de, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('molde_tras_muestra_envase', 'Moldes y matricería', 'depende',
  ARRAY['Solicitud de muestras de material de empaque'], 10,
  'El espejo de molde_tras_muestra_tapa: el molde de la tapa espera la muestra del envase importado.',
  now(), 'migración 140')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('molde_tras_muestra_envase', 'envase_origen', 'importado'),
    ('molde_tras_muestra_envase', 'tapa_molde',    'si')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT DO NOTHING;
