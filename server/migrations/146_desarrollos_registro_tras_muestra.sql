-- ─── El importado con marca Vessena: el registro espera la muestra ─────────
--
-- Claudia, 18/12/2026: "para un importado con marca vessena la habilitacion y
-- registro msp empieza luego de que termine el envio de muestra".
--
-- "Habilitación MSP + Registro" cuelga hoy de la estabilidad de formula, que
-- es lo correcto para un producto que se desarrolla aca. Un importado no tiene
-- desarrollo ni estabilidad: esos temas no entran al plan, itemsDe poda la
-- dependencia y el registro arrancaba con el tramo, el primer dia.
--
-- Lo que lo habilita de verdad es tener la muestra en Uruguay para presentarla
-- al MSP. De ahi la dependencia de "Envío de muestras a Uruguay".
--
-- Las dos condiciones son las mismas que prenden la muestra (imp_muestra, en
-- la 129): importado Y marca Vessena. Una representacion no lleva muestra ni
-- arte, asi que no corresponde atarle el registro a algo que no existe.
--
-- Va como regla y no en des_items porque la dependencia vale solo en ese caso:
-- el producto que se desarrolla aca sigue esperando la estabilidad.

INSERT INTO des_item_reglas (clave, item, efecto, depende_de, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('registro_tras_muestra_importado', 'Habilitación MSP + Registro', 'depende',
  ARRAY['Envío de muestras a Uruguay'], 10,
  'Sin la muestra en Uruguay no hay nada que presentarle al MSP.',
  now(), 'migración 146')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('registro_tras_muestra_importado', 'donde_pt',        'importado'),
    ('registro_tras_muestra_importado', 'marca_importado', 'marca_vessena')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT DO NOTHING;

-- ─── Y la evaluación sensorial, que faltaba en el carril de fórmula ────────
--
-- Claudia, 18/12/2026, mirando el mismo caso: "en la parte de formula falta la
-- evaluacion sensorial empieza luego que termina el envio de muestra".
--
-- El tema ya existe y se llama "Pruebas sensoriales" --es el mismo que ella
-- nombra como evaluación sensorial, no se crea otro-- pero hasta aca lo
-- prendia una sola regla, `loc_sensoriales`, atada a quien_fabrica =
-- maquila_vessena. En un importado esa pregunta ni se hace, asi que el tema no
-- entraba nunca.
--
-- Tiene sentido: la muestra se trae justamente para probarla. Lo que no tiene
-- sentido es que el producto que compramos afuera no pase por el panel.
--
-- Van dos reglas y no una. Una regla de efecto 'depende' tambien mete el tema
-- en el plan, asi que la segunda sola alcanzaria, pero eso es un efecto de
-- borde del motor y no algo en lo que convenga apoyarse: si manana 'depende'
-- deja de insertar, el sensorial desaparece del importado sin que nadie toque
-- esta migracion.
--
-- El `depende_de` pisa el de des_items --Desarrollo de fórmula-- y esta bien:
-- un importado no tiene desarrollo.

INSERT INTO des_item_reglas (clave, item, efecto, depende_de, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('sensorial_importado', 'Pruebas sensoriales', 'entra', NULL, 1,
  'El importado con marca Vessena también pasa por el panel.',
  now(), 'migración 146'),
 ('sensorial_importado_tras_muestra', 'Pruebas sensoriales', 'depende',
  ARRAY['Envío de muestras a Uruguay'], 10,
  'La muestra se trae para probarla: antes de que llegue no hay nada que evaluar.',
  now(), 'migración 146')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('sensorial_importado',             'donde_pt',        'importado'),
    ('sensorial_importado',             'marca_importado', 'marca_vessena'),
    ('sensorial_importado_tras_muestra','donde_pt',        'importado'),
    ('sensorial_importado_tras_muestra','marca_importado', 'marca_vessena')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT DO NOTHING;

-- ─── Y la compra del producto terminado espera al panel ───────────────────
--
-- Claudia, 18/12/2026: "compra de producto terminado empieza cuando termina la
-- evaluacion sensorial".
--
-- Cierra la cadena del importado: llega la muestra, se evalua, y recien con el
-- panel aprobado se compra el producto. Antes la compra arrancaba el mismo dia
-- que el sensorial, o sea que se compraba sin saber si la muestra pasaba.
--
-- Va en des_items y no como regla: "Compra de producto terminado" solo entra
-- en un importado, asi que no hay otro caso donde esta dependencia moleste. En
-- una representacion el sensorial no entra --no lleva muestra-- y itemsDe poda
-- la dependencia sola.

UPDATE des_items
   SET depende_de = ARRAY['Pruebas sensoriales'],
       actualizado_en = now(), actualizado_por = 'migración 146'
 WHERE etapa = 'Compra de producto terminado';
