-- ─── Con fórmula nueva también se pregunta si las MP son nuevas ────────────
--
-- Claudia, sobre el caso A: "algo raro es que no pide si las materias primas
-- son nuevas o existentes, corregir". Tiene razon: esa pregunta existe pero
-- cuelga de formula_modif = ahorro_costo, asi que con formula NUEVA no
-- aparece nunca.
--
-- El motor deja una sola pregunta padre por pregunta, asi que no se puede
-- colgar la misma de dos lados. Va una hermana, como ya se hizo con
-- empaque_hay_primario / empaque_hay_secundario en la 147 y con
-- molde_envase / molde_tapa en la 137. Las dos nunca se muestran juntas:
-- una pide formula = nueva y la otra formula = modificacion.
--
-- OJO CON EL SENTIDO DE LAS REGLAS. Con formula = nueva los dos temas YA
-- entran siempre, por mp_nuevas_por_formula_nueva y mp_cotiz_por_formula_nueva.
-- Asi que lo que falta no es prenderlos con "nuevas": es poder APAGARLOS con
-- "existentes". Lo vi corriendo el motor: con una regla de 'entra' el caso de
-- materias primas existentes seguia trayendo la cotizacion.

INSERT INTO des_preguntas
    (clave, si_lleva, titulo, ayuda, opciones, orden,
     abre_si_pregunta, abre_si_valores, actualizado_en, actualizado_por)
VALUES
 ('mp_formula_nueva', NULL,
  '¿Las materias primas son nuevas o existentes?',
  'Con materias primas nuevas corren la solicitud de muestras y el costeo. Con las que ya usamos, no corre ninguno de los dos.',
  '[{"valor":"nuevas","etiqueta":"Nuevas","ayuda":"Hay que pedir muestras y cotizarlas"},
    {"valor":"existentes","etiqueta":"Existentes","ayuda":"Ya las usamos: no hay que pedir muestras ni cotizar"}]'::jsonb,
  13, 'formula', ARRAY['nueva'], now(), 'migración 150')
ON CONFLICT (clave) DO NOTHING;

-- ─── Las dos reglas, las dos de apagar ────────────────────────────────────
--
-- En itemsDe el 'no_entra' no compite por prioridad: se junta en un conjunto
-- aparte y se borra despues de recorrer todas las reglas, asi que gana sobre
-- cualquier 'entra', venga de donde venga. La condicion de formula = nueva es
-- redundante --mp_formula_nueva solo se pregunta ahi-- pero deja escrito el
-- alcance y evita que un cambio futuro del arbol las deje apagando de mas.

INSERT INTO des_item_reglas (clave, item, efecto, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('mp_sin_muestras_formula_nueva', 'Solicitud de muestras de MP', 'no_entra', 1,
  'Formula nueva pero con materias primas que ya usamos: no hay muestras que pedir.',
  now(), 'migración 150'),
 ('mp_sin_cotiz_formula_nueva', 'Cotización de materia prima', 'no_entra', 1,
  'Lo mismo con el costeo: si ya las usamos, ya estan cotizadas.',
  now(), 'migración 150')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('mp_sin_muestras_formula_nueva', 'formula',          'nueva'),
    ('mp_sin_muestras_formula_nueva', 'mp_formula_nueva', 'existentes'),
    ('mp_sin_cotiz_formula_nueva',    'formula',          'nueva'),
    ('mp_sin_cotiz_formula_nueva',    'mp_formula_nueva', 'existentes')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT DO NOTHING;

-- ─── Lo que NO entra en esta migración ─────────────────────────────────────
--
-- Claudia pidio tambien que, si la materia prima es importada, los tiempos
-- sean otros. La pregunta del origen ya existe y se hace siempre
-- (mp_origen: local, importada, esencia), pero NINGUNA REGLA LA USA: hoy se
-- contesta y no cambia nada, aunque su propia ayuda diga que cambia cuanto
-- tardan las muestras.
--
-- Falta el numero: cuantos dias lleva la solicitud de muestras cuando la
-- materia prima es importada. Hoy son 30 para todas. Es un plazo que tiene
-- que dar Claudia, no yo.
