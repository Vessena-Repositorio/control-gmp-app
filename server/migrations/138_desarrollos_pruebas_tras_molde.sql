-- ─── Con molde propio, las pruebas esperan al molde ────────────────────────
--
-- Claudia, 18/12/2026: "estoy en otro ejemplo donde la botella la vamos a
-- hacer en vessena entonces requiere molde (...) para la botella lleva molde y
-- las pruebas de empaque son posterior a la finalizacion del molde".
--
-- Es obvio dicho asi y el plan no lo sabia: si el envase lo fabricamos
-- nosotros con un molde nuevo, no hay envase que probar hasta que el molde
-- este. Hasta aca las pruebas colgaban solo de la solicitud de muestras, que
-- es lo correcto cuando el envase se COMPRA --llegan las muestras y se
-- prueban-- pero no cuando sale de un molde que todavia no existe.
--
-- Van las DOS pruebas, no solo la de empaque. Claudia nombro esa, pero el 18/12
-- habia pedido que corrieran en paralelo ("preuba de empaque (LCC) va paralelo
-- a prueba en maquina vessena"): mover una sola las separaria.
--
-- Se mantiene la solicitud de muestras entre las dependencias. El molde da el
-- envase; las muestras siguen haciendo falta para el material.
--
-- Es una regla de efecto 'depende', no un cambio en des_items: vale SOLO
-- cuando hay molde propio. El que compra el envase sigue probando apenas le
-- llegan las muestras, sin esperar nada.

INSERT INTO des_item_reglas (clave, item, efecto, depende_de, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('pruebas_tras_molde_empaque', 'Pruebas de empaque', 'depende',
  ARRAY['Solicitud de muestras de material de empaque', 'Moldes y matricería'], 10,
  'Con molde propio no hay envase que probar hasta que el molde esté.',
  now(), 'migración 138'),
 ('pruebas_tras_molde_maquina', 'Pruebas en máquina en Vessena', 'depende',
  ARRAY['Solicitud de muestras de material de empaque', 'Moldes y matricería'], 10,
  'La otra mitad del par. Van juntas, así que esperan lo mismo.',
  now(), 'migración 138')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('pruebas_tras_molde_empaque', 'envase_molde', 'si'),
    ('pruebas_tras_molde_maquina', 'envase_molde', 'si')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT DO NOTHING;

-- ─── Y el molde espera la muestra de la tapa importada ─────────────────────
--
-- Claudia, 18/12/2026: "si la tapa es importada la muestra de la tapa debe
-- estar en vessena para poder hacer el molde".
--
-- El molde de la botella tiene que calzar con la tapa que se compra, asi que
-- no se puede cortar hasta tener la tapa en la mano. Con la tapa importada eso
-- es la solicitud de muestras: pedirla y que llegue.
--
-- La condicion lleva TAMBIEN envase_molde = 'si'. No es por prolijidad: una
-- regla de efecto 'depende' sobre un tema que no entro igual lo mete en el
-- plan, asi que sin esa condicion un proyecto con la tapa importada y sin
-- molde se encontraria con un molde que nadie pidio.
--
-- Queda la cadena entera: se piden las muestras, llega la tapa, se hace el
-- molde, y recien ahi se prueba.

INSERT INTO des_item_reglas (clave, item, efecto, depende_de, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('molde_tras_muestra_tapa', 'Moldes y matricería', 'depende',
  ARRAY['Solicitud de muestras de material de empaque'], 10,
  'El molde de la botella tiene que calzar con la tapa comprada: no se corta hasta tenerla.',
  now(), 'migración 138')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('molde_tras_muestra_tapa', 'tapa_origen',  'importado'),
    ('molde_tras_muestra_tapa', 'envase_molde', 'si')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT DO NOTHING;
