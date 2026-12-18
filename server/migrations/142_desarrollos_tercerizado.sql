-- ─── El bloque del tercerizado ─────────────────────────────────────────────
--
-- Claudia, 18/12/2026: "si la linea es tercerizado necesito que pregunte es un
-- proveedor existente? es nuevo? hay contrato? que parte realiza fabricacion,
-- envasado, pack? y esto es posterior a la estabilidad de formula y es
-- independiente es como otro bloque que se prende solo si la linea es
-- tercerizado".
--
-- Las preguntas cuelgan de `linea_tercerizado`, que NO es una pregunta: es la
-- línea de envasado del formulario, que la pantalla manda como una respuesta
-- más. El motor sabe leerla desde esta migración (RESPUESTAS_EXTERNAS). La
-- alternativa era preguntar otra vez "¿es tercerizado?" teniendo el dato al
-- lado, y es justo lo que venimos sacando.
--
-- "Qué parte realiza" va como TRES preguntas de sí o no y no como una de
-- marcar varias. El tercero puede hacer una, dos o las tres, y una respuesta
-- de este motor es un solo valor: tres preguntas cubren las ocho
-- combinaciones sin tocar cómo se guardan las respuestas.
--
-- FALTA LA MITAD. Esto deja las preguntas; los temas del plan que se prenden
-- con ellas --y cuántos días lleva cada uno-- todavía no están: hay que
-- preguntárselos a Claudia. Un tema con un plazo inventado se convierte en una
-- fecha comprometida con Comercial.

INSERT INTO des_preguntas
    (clave, si_lleva, titulo, ayuda, opciones, orden,
     abre_si_pregunta, abre_si_valores, actualizado_en, actualizado_por)
VALUES
 ('terc_proveedor', NULL,
  '¿El tercero es un proveedor que ya trabaja con nosotros?',
  'Un proveedor nuevo hay que evaluarlo y habilitarlo antes de producir.',
  '[{"valor":"existente","etiqueta":"Ya trabajamos con él"},
    {"valor":"nuevo","etiqueta":"Es nuevo"}]'::jsonb,
  50, 'linea_tercerizado', ARRAY['si'], now(), 'migración 142'),

 ('terc_contrato', NULL,
  '¿Hay contrato con el tercero?',
  NULL,
  '[{"valor":"si","etiqueta":"Sí, está firmado"},
    {"valor":"no","etiqueta":"No, hay que hacerlo"}]'::jsonb,
  51, 'linea_tercerizado', ARRAY['si'], now(), 'migración 142'),

 ('terc_fabricacion', NULL,
  '¿El tercero hace la fabricación?',
  'Las tres se contestan por separado: puede hacer una, dos o las tres.',
  '[{"valor":"si","etiqueta":"Sí"},
    {"valor":"no","etiqueta":"No"}]'::jsonb,
  52, 'linea_tercerizado', ARRAY['si'], now(), 'migración 142'),

 ('terc_envasado', NULL,
  '¿El tercero hace el envasado?',
  NULL,
  '[{"valor":"si","etiqueta":"Sí"},
    {"valor":"no","etiqueta":"No"}]'::jsonb,
  53, 'linea_tercerizado', ARRAY['si'], now(), 'migración 142'),

 ('terc_pack', NULL,
  '¿El tercero hace el pack?',
  NULL,
  '[{"valor":"si","etiqueta":"Sí"},
    {"valor":"no","etiqueta":"No"}]'::jsonb,
  54, 'linea_tercerizado', ARRAY['si'], now(), 'migración 142')
ON CONFLICT (clave) DO NOTHING;
