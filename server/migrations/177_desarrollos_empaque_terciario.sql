-- ─── El empaque terciario ─────────────────────────────────────────────────
--
-- Claudia, 28/12/2026, dibujando cómo tendría que preguntar la app cuando el
-- material es una modificación. Hasta hoy el empaque tenía dos niveles --el
-- primario y el secundario-- y el terciario no existía en ninguna parte.
--
-- Su definición, textual: "el terciario es caja de carton o funda. La pregunta
-- es caja o funda, dimensional o gramaje y tanto en el dimensional como en el
-- cambio de gramaje pide muestras locales 15 dias, prueba en maquina 30 dias,
-- y shipping test 30 dias todo local. El costo del insumo al momento de
-- entrega de las muestras para testeo, y el resto es todo igual en la parte
-- de comun".
--
-- O sea: los dos cambios posibles --dimensional y gramaje-- abren exactamente
-- los mismos tres temas. Las dos preguntas del terciario quedan registradas
-- para que figure en la ficha qué se cambió y sobre qué, pero hoy ninguna de
-- las dos mueve el plan. Si más adelante el gramaje pide algo distinto, el
-- lugar donde colgarlo ya está.
--
-- Las muestras son locales y duran 15 días; la prueba en máquina y el
-- shipping test duran 30 cada una y las dos se hacen SOBRE esas muestras, así
-- que las dos dependen de la solicitud y corren en paralelo: el terciario
-- entero son 45 días.
--
-- El costeo: "el costo del insumo al momento de entrega de las muestras para
-- testeo". Lo leí como que en Común el Costeo no puede cerrarse hasta que las
-- muestras del terciario estén entregadas, porque recién ahí se sabe lo que
-- cuesta el insumo. Por eso la regla de abajo le agrega esa dependencia al
-- Costeo, SIN sacarle la que ya tenía (una regla pisa el depende_de del tema
-- entero, así que hay que repetir 'Desarrollo de fórmula'). El resto de Común
-- queda igual.

-- ── Las preguntas ─────────────────────────────────────────────────────────

INSERT INTO des_preguntas
    (clave, si_lleva, titulo, ayuda, opciones, orden,
     abre_si_pregunta, abre_si_valores, actualizado_en, actualizado_por)
VALUES
 ('empaque_hay_terciario', NULL,
  '¿Se modifica el empaque terciario?',
  'El terciario es lo que agrupa el producto para transportarlo: la caja de cartón o la funda. Tocarlo obliga a pedir muestras, a probarlo en la máquina y a hacer el shipping test.',
  '[{"valor":"si","etiqueta":"Sí","ayuda":"Se cambia la caja o la funda"},
    {"valor":"no","etiqueta":"No","ayuda":"La caja o la funda queda como está"}]'::jsonb,
  37, 'empaque_nuevo', ARRAY['modificacion'], now(), 'migración 177'),

 ('terciario_tipo', NULL,
  '¿Es caja de cartón o funda?',
  'Queda registrado sobre qué se hizo el cambio. Los dos abren los mismos temas.',
  '[{"valor":"caja","etiqueta":"Caja de cartón","ayuda":"La caja corrugada"},
    {"valor":"funda","etiqueta":"Funda","ayuda":"La funda termocontraíble"}]'::jsonb,
  38, 'empaque_hay_terciario', ARRAY['si'], now(), 'migración 177'),

 ('terciario_modif', NULL,
  '¿Qué se modifica del terciario?',
  'Los dos cambios piden lo mismo: muestras, prueba en máquina y shipping test. La respuesta queda registrada para saber de qué cambio se trató.',
  '[{"valor":"dimensional","etiqueta":"El dimensional","ayuda":"Cambia la medida o la forma de la caja o la funda"},
    {"valor":"gramaje","etiqueta":"El gramaje","ayuda":"Cambia el espesor o el gramaje del material"}]'::jsonb,
  39, 'empaque_hay_terciario', ARRAY['si'], now(), 'migración 177')
ON CONFLICT (clave) DO NOTHING;

-- ── Los tres temas ────────────────────────────────────────────────────────

INSERT INTO des_items (etapa, bloque, dias, orden, carril, depende_de, nota,
                       actualizado_en, actualizado_por)
SELECT v.etapa, i.bloque, v.dias, v.orden, i.carril, v.dep, v.nota, now(), 'migración 177'
  FROM (VALUES
   ('Solicitud de muestras del empaque terciario', 15, 402,
    ARRAY[]::text[],
    'Pedirle al proveedor las muestras de la caja o la funda. Local: 15 días.'),
   ('Prueba en máquina del empaque terciario', 30, 404,
    ARRAY['Solicitud de muestras del empaque terciario'],
    'Probar la caja o la funda en la máquina, sobre las muestras.'),
   ('Shipping test del empaque terciario', 30, 404,
    ARRAY['Solicitud de muestras del empaque terciario'],
    'El ensayo de transporte sobre las muestras. Corre en paralelo con la prueba en máquina.')
  ) AS v(etapa, dias, orden, dep, nota)
  CROSS JOIN (SELECT bloque, carril FROM des_items
               WHERE etapa = 'Solicitud de muestras del empaque primario') AS i
ON CONFLICT (etapa) DO NOTHING;

-- ── Las reglas: entran con una modificación que toca el terciario ─────────

-- Ojo con el depende_de: la tabla tiene CHECK (efecto <> 'depende' OR
-- depende_de IS NOT NULL), asi que una regla 'depende' tiene que nacer con su
-- lista puesta. Ponerla en un UPDATE posterior hace fallar el INSERT.

INSERT INTO des_item_reglas (clave, item, efecto, prioridad, depende_de, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('terc_muestras', 'Solicitud de muestras del empaque terciario', 'entra', 0, NULL,
  'El terciario se modifica: hay que pedir muestras.', now(), 'migración 177'),
 ('terc_maquina', 'Prueba en máquina del empaque terciario', 'entra', 0, NULL,
  'Probar la caja o la funda en la máquina.', now(), 'migración 177'),
 ('terc_shipping', 'Shipping test del empaque terciario', 'entra', 0, NULL,
  'El shipping test de la caja o la funda.', now(), 'migración 177'),
 ('terc_costeo_tras_muestras', 'Costeo', 'depende', 2,
  ARRAY['Desarrollo de fórmula', 'Solicitud de muestras del empaque terciario'],
  'El costo del insumo se sabe cuando llegan las muestras del terciario. Repite Desarrollo de fórmula porque una regla pisa el depende_de entero.',
  now(), 'migración 177')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, r.clave, c.pregunta, c.valor
  FROM (VALUES
   ('terc_muestras',             'empaque_nuevo',        'modificacion'),
   ('terc_muestras',             'empaque_hay_terciario', 'si'),
   ('terc_maquina',              'empaque_nuevo',        'modificacion'),
   ('terc_maquina',              'empaque_hay_terciario', 'si'),
   ('terc_shipping',             'empaque_nuevo',        'modificacion'),
   ('terc_shipping',             'empaque_hay_terciario', 'si'),
   ('terc_costeo_tras_muestras', 'empaque_nuevo',        'modificacion'),
   ('terc_costeo_tras_muestras', 'empaque_hay_terciario', 'si')
  ) AS c(regla_clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = c.regla_clave
ON CONFLICT DO NOTHING;
