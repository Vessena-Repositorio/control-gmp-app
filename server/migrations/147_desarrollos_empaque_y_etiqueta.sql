-- ─── El empaque deja de ser primario O secundario, y la etiqueta espera el molde ──
--
-- Claudia, 21/12/2026, despues de que ella y Gloria corrieran el protocolo:
-- "la solicitud de material de etiqueta es posterior a que se finaliza el
-- molde en caso de que sea la respuesta si para un primario que lleva molde
-- nuevo y etiqueta nueva".
--
-- Eso chocaba con dos cosas a la vez.
--
-- UNA: ese caso no se podia ni plantear. "¿Es empaque primario o secundario?"
-- era una sola respuesta y las dos ramas se excluian, asi que un desarrollo
-- con primario nuevo Y etiqueta nueva no tenia como contestarse. Es lo mismo
-- que Claudia habia marcado en el caso F ("no esta claro si el material de
-- empaque y el dimensional es de primario o secundario como ser una
-- etiqueta"). Claudia confirmo que un desarrollo puede llevar las dos cosas.
--
-- OTRA: hay un solo "Solicitud de muestras de material de empaque", y la 141
-- hizo que "Moldes y matriceria" dependa de el. Si ademas la solicitud de la
-- etiqueta dependiera de ese mismo item, el molde esperaria a la solicitud y
-- la solicitud al molde. Por eso la etiqueta se lleva su propio item.
--
-- El motor es de una respuesta por pregunta, asi que "las dos cosas" se dice
-- con dos preguntas de si o no, como ya se hizo con terc_fabricacion /
-- terc_envasado / terc_pack en la 142.

-- ─── 1. Las dos preguntas que reemplazan a la excluyente ───────────────────

INSERT INTO des_preguntas
    (clave, si_lleva, titulo, ayuda, opciones, orden,
     abre_si_pregunta, abre_si_valores, actualizado_en, actualizado_por)
VALUES
 ('empaque_hay_primario', NULL,
  '¿Lleva empaque primario nuevo?',
  'El envase que toca el producto. Se contesta aparte del secundario: un desarrollo puede llevar los dos.',
  '[{"valor":"si","etiqueta":"Sí"},
    {"valor":"no","etiqueta":"No"}]'::jsonb,
  22, 'empaque_nuevo', ARRAY['nuevo'], now(), 'migración 147'),

 ('empaque_hay_secundario', NULL,
  '¿Lleva empaque secundario nuevo?',
  'La etiqueta y lo que va sobre el envase. Se contesta aparte del primario: un desarrollo puede llevar los dos.',
  '[{"valor":"si","etiqueta":"Sí"},
    {"valor":"no","etiqueta":"No"}]'::jsonb,
  34, 'empaque_nuevo', ARRAY['nuevo'], now(), 'migración 147')
ON CONFLICT (clave) DO NOTHING;

-- ─── 2. Las dos ramas pasan a colgar de su propia pregunta ─────────────────

UPDATE des_preguntas
   SET abre_si_pregunta = 'empaque_hay_primario', abre_si_valores = ARRAY['si'],
       actualizado_en = now(), actualizado_por = 'migración 147'
 WHERE clave = 'empaque_primario';

UPDATE des_preguntas
   SET abre_si_pregunta = 'empaque_hay_secundario', abre_si_valores = ARRAY['si'],
       orden = 35,
       actualizado_en = now(), actualizado_por = 'migración 147'
 WHERE clave = 'empaque_secundario';

-- ─── 3. La pregunta excluyente se retira ───────────────────────────────────
--
-- No se borra: los proyectos que ya la contestaron conservan su respuesta, y
-- ninguna regla la usa como condicion, asi que retirarla no apaga nada.

UPDATE des_preguntas
   SET aplica = false,
       actualizado_en = now(), actualizado_por = 'migración 147'
 WHERE clave = 'empaque_nivel';

-- ─── 4. La solicitud del material de etiqueta ──────────────────────────────
--
-- Espera a que el molde este terminado, porque la etiqueta se especifica
-- contra el envase y el envase recien existe cuando el molde esta hecho.
--
-- Si el desarrollo no lleva molde, itemsDe poda esa dependencia y el item se
-- quedaria sin ninguna: arrancaria el primer dia del tramo. Por eso lleva
-- `empieza_con` de la solicitud general, que entra siempre que el empaque es
-- nuevo, y es el piso correcto para una etiqueta sin molde.
--
-- LOS 30 DIAS SON LOS DE LA SOLICITUD GENERAL, NO UN PLAZO QUE HAYA DADO
-- CLAUDIA. Hay que confirmarselo.

INSERT INTO des_items (etapa, bloque, dias, orden, carril, depende_de,
                       empieza_con, nota, actualizado_en, actualizado_por)
VALUES
 ('Solicitud de material de etiqueta', 1, 30, 4, 'Arte y empaque',
  ARRAY['Moldes y matricería'],
  'Solicitud de muestras de material de empaque',
  'La etiqueta se especifica contra el envase, asi que su material se pide cuando el molde esta terminado.',
  now(), 'migración 147')
ON CONFLICT (etapa) DO NOTHING;

-- ─── 5. Cuando entra ───────────────────────────────────────────────────────
--
-- Solo con etiqueta adhesiva, que es la que el catalogo ya trata como
-- etiqueta ("Etiqueta autoadhesiva (clise incluido)" entra con la misma
-- condicion). SI EL SLEEVE Y EL TERMOCONTRAIBLE TAMBIEN PIDEN SU MATERIAL
-- DESPUES DEL MOLDE, HAY QUE AGREGARLES SU REGLA: no lo decidio nadie.

INSERT INTO des_item_reglas (clave, item, efecto, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('etiqueta_solicitud', 'Solicitud de material de etiqueta', 'entra', 1,
  NULL, now(), 'migración 147')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('etiqueta_solicitud', 'empaque_secundario', 'adhesiva')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT DO NOTHING;
