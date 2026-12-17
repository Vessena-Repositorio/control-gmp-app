-- ============================================================================
-- El árbol de preguntas y las reglas que deducen el camino
-- ============================================================================
--
-- Claudia, 17/12/2026: "vamos a cambiar la app para que refleje los caminos y
-- las preguntas, espero que cuando abra nuevo proyecto vea preguntas para poder
-- definir el camino".
--
-- Esto carga el flujograma del 17/12 como datos: las preguntas, en qué orden se
-- abren, y la matriz que dice a qué camino lleva cada combinación. Todavía no
-- arma el plan ítem por ítem -- eso es el paso siguiente -- pero ya alcanza
-- para que el alta de un proyecto sea un cuestionario y el camino salga solo.
--
-- ─── Un arreglo a la 127, de un día ────────────────────────────────────────
--
-- La 127 dejó abre_si_valor como un solo TEXT. No alcanza: "¿nuevo o
-- modificación?" tiene que abrirse tanto si el material es local como si es
-- importado, y eso son dos valores. Se agrega abre_si_valores, que es una
-- lista, y abre_si_valor queda sin uso. No se borra la columna porque un DROP
-- COLUMN frena el deploy, y total está vacía.

ALTER TABLE des_preguntas
    ADD COLUMN IF NOT EXISTS abre_si_valores TEXT[];

COMMENT ON COLUMN des_preguntas.abre_si_valor IS
    'SIN USO desde la migración 128. Quedó chica: usar abre_si_valores.';
COMMENT ON COLUMN des_preguntas.abre_si_valores IS
    'Los valores de abre_si_pregunta con los que esta pregunta se muestra. '
    'Cualquiera de ellos alcanza (es un O).';

-- El check de la 127 ata abre_si_pregunta a abre_si_valor, que quedó sin uso.
-- Si no se saca, cada fila del árbol lo viola: trae la pregunta padre pero no
-- el valor viejo. Sacar un CHECK no borra datos ni frena el deploy.
ALTER TABLE des_preguntas DROP CONSTRAINT IF EXISTS des_preguntas_abre_si_entero;

DO $$
BEGIN
    ALTER TABLE des_preguntas
        ADD CONSTRAINT des_preguntas_abre_si_entero
        CHECK ((abre_si_pregunta IS NULL) = (abre_si_valores IS NULL));
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

-- si_lleva nació NOT NULL en la 126, cuando toda pregunta colgaba de que el
-- plan trajera tal tema. Las del árbol no cuelgan de ningún tema: cuando se
-- preguntan todavía no hay plan.
ALTER TABLE des_preguntas ALTER COLUMN si_lleva DROP NOT NULL;

-- ─── Las preguntas del árbol ───────────────────────────────────────────────
--
-- `orden` es el orden en que se muestran, no el de las dependencias: una
-- pregunta solo aparece cuando su padre está contestado con el valor que la
-- abre, así que el cuestionario se va desplegando a medida que se contesta.
--
-- Ninguna lleva por_defecto. En los condicionales de la 126 el valor por
-- defecto tenía sentido porque el plan ya existía y la pregunta solo lo
-- ajustaba; acá la respuesta DEFINE el proyecto, y preseleccionar una es
-- ponerle palabras en la boca a quien lo abre.

INSERT INTO des_preguntas
    (clave, si_lleva, titulo, ayuda, opciones, orden,
     abre_si_pregunta, abre_si_valores, actualizado_en, actualizado_por) VALUES

 ('donde_pt', NULL,
  '¿Dónde se hace el producto terminado?',
  'Es la primera decisión: de acá cuelga todo lo demás.',
  '[{"valor":"local","etiqueta":"Local","ayuda":"Se fabrica en el país"},
    {"valor":"importado","etiqueta":"Importado","ayuda":"Lo fabrica un tercero del exterior"}]'::jsonb,
  1, NULL, NULL, now(), 'migración 128'),

 ('quien_fabrica', NULL,
  '¿Quién lo fabrica?',
  'La maquila en Vessena es la única que abre los tres bloques: fórmula, empaque y máquinas.',
  '[{"valor":"maquila_vessena","etiqueta":"Maquila en Vessena","ayuda":"Lo fabricamos nosotros"},
    {"valor":"proveedor_externo","etiqueta":"Proveedor externo","ayuda":"Un tercero local. Solo se desarrolla el arte de la etiqueta"}]'::jsonb,
  2, 'donde_pt', ARRAY['local'], now(), 'migración 128'),

 ('marca_importado', NULL,
  '¿Con qué marca viene?',
  'La representación es producto de otro; con marca Vessena lo mandamos a hacer nosotros.',
  '[{"valor":"marca_vessena","etiqueta":"Con marca Vessena","ayuda":"Se desarrolla el arte de la etiqueta y se pide muestra"},
    {"valor":"representacion","etiqueta":"Representación","ayuda":"Se compra con la marca de otro. No hay arte"}]'::jsonb,
  2, 'donde_pt', ARRAY['importado'], now(), 'migración 128'),

 ('producto_clase', NULL,
  '¿Qué clase de producto es?',
  'Todos se registran, pero el registro no pesa igual: el cosmético frena la importación y el domisanitario corre al lado.',
  '[{"valor":"cosmetico","etiqueta":"Cosmético"},
    {"valor":"domisanitario","etiqueta":"Domisanitario"}]'::jsonb,
  3, NULL, NULL, now(), 'migración 128'),

 -- ── Bloque fórmula ──
 ('formula', NULL,
  '¿Qué pasa con la fórmula?',
  'Una fórmula nueva siempre pide materias primas nuevas.',
  '[{"valor":"nueva","etiqueta":"Es una fórmula nueva"},
    {"valor":"modificacion","etiqueta":"Se modifica una existente"},
    {"valor":"sin_cambios","etiqueta":"No se toca la fórmula"}]'::jsonb,
  10, 'quien_fabrica', ARRAY['maquila_vessena'], now(), 'migración 128'),

 ('formula_modif', NULL,
  '¿Qué tipo de modificación?',
  'La de fragancia o color siempre pide materias primas nuevas; la de costo puede no pedirlas.',
  '[{"valor":"fragancia_color","etiqueta":"Nueva fragancia o color"},
    {"valor":"ahorro_costo","etiqueta":"Ahorro de costo"}]'::jsonb,
  11, 'formula', ARRAY['modificacion'], now(), 'migración 128'),

 ('mp', NULL,
  '¿Las materias primas son nuevas o existentes?',
  'Con materias primas nuevas corren la solicitud de muestras, el arribo y el costeo. Con las existentes, no corre nada de eso.',
  '[{"valor":"nuevas","etiqueta":"Nuevas"},
    {"valor":"existentes","etiqueta":"Existentes"}]'::jsonb,
  12, 'formula_modif', ARRAY['ahorro_costo'], now(), 'migración 128'),

 -- ── Bloque material de empaque ──
 --
 -- La tercera opción, "no se toca", no está en el flujograma: ahí el bloque
 -- arranca preguntando local o importado, dando por hecho que algo se
 -- desarrolla. Pero la matriz de caminos tiene una columna "sin cambios", así
 -- que tiene que haber una manera de decirlo. Va acá, en la misma pregunta, en
 -- vez de sumar una pregunta aparte.
 ('empaque_origen', NULL,
  '¿El material de empaque es local o importado?',
  'Los ítems son los mismos en las dos ramas; lo que cambia son los plazos.',
  '[{"valor":"local","etiqueta":"Local"},
    {"valor":"importado","etiqueta":"Importado"},
    {"valor":"no_se_toca","etiqueta":"No se toca el empaque","ayuda":"El producto sale con el empaque que ya tiene"}]'::jsonb,
  20, 'quien_fabrica', ARRAY['maquila_vessena'], now(), 'migración 128'),

 ('empaque_nuevo', NULL,
  '¿El material es nuevo o es una modificación?',
  'Es modificación cuando cambia solo el diseño y no cambia el dimensional. Todo lo demás es material nuevo.',
  '[{"valor":"nuevo","etiqueta":"Material nuevo","ayuda":"Corre la cadena completa: muestra, diseño, dimensional y pruebas"},
    {"valor":"modificacion","etiqueta":"Modificación","ayuda":"Cambia solo el arte. No corre el dimensional"}]'::jsonb,
  21, 'empaque_origen', ARRAY['local','importado'], now(), 'migración 128'),

 ('empaque_nivel', NULL,
  '¿Es empaque primario o secundario?',
  NULL,
  '[{"valor":"primario","etiqueta":"Primario","ayuda":"El envase que toca el producto"},
    {"valor":"secundario","etiqueta":"Secundario","ayuda":"La etiqueta y lo que va sobre el envase"}]'::jsonb,
  22, 'empaque_nuevo', ARRAY['nuevo'], now(), 'migración 128'),

 ('empaque_secundario', NULL,
  '¿Qué tipo de empaque secundario?',
  NULL,
  '[{"valor":"wrap_around","etiqueta":"Wrap around"},
    {"valor":"adhesiva","etiqueta":"Adhesiva"},
    {"valor":"termocontraible","etiqueta":"Termocontraíble"},
    {"valor":"sleeve","etiqueta":"Sleeve"},
    {"valor":"faja_pack","etiqueta":"Faja de pack"}]'::jsonb,
  23, 'empaque_nivel', ARRAY['secundario'], now(), 'migración 128'),

 ('empaque_primario', NULL,
  '¿El primario es rígido o flexible?',
  NULL,
  '[{"valor":"rigido","etiqueta":"Rígido"},
    {"valor":"flexible","etiqueta":"Flexible"}]'::jsonb,
  24, 'empaque_nivel', ARRAY['primario'], now(), 'migración 128'),

 ('empaque_flexible', NULL,
  '¿Qué tipo de flexible?',
  NULL,
  '[{"valor":"doypack_preformado","etiqueta":"Doypack preformado"},
    {"valor":"film_doypack","etiqueta":"Film de doypack"}]'::jsonb,
  25, 'empaque_primario', ARRAY['flexible'], now(), 'migración 128'),

 ('empaque_rigido', NULL,
  '¿Qué tipo de rígido?',
  'Acá es donde se decide si hace falta molde.',
  '[{"valor":"pet","etiqueta":"PET"},
    {"valor":"pead","etiqueta":"PEAD"},
    {"valor":"tapa","etiqueta":"Tapa"}]'::jsonb,
  26, 'empaque_primario', ARRAY['rigido'], now(), 'migración 128'),

 ('tapa', NULL,
  '¿La tapa es comprada o se hace en Vessena?',
  NULL,
  '[{"valor":"comprada","etiqueta":"Comprada"},
    {"valor":"hecha_vessena","etiqueta":"Hecha en Vessena"}]'::jsonb,
  27, 'empaque_rigido', ARRAY['tapa'], now(), 'migración 128'),

 ('sopla_inyecta', NULL,
  '¿El material se sopla o se inyecta en Vessena?',
  'Si no se sopla ni se inyecta acá, no se pregunta por moldes.',
  '[{"valor":"si","etiqueta":"Sí"},
    {"valor":"no","etiqueta":"No"}]'::jsonb,
  28, 'empaque_rigido', ARRAY['pet','pead','tapa'], now(), 'migración 128'),

 ('molde', NULL,
  '¿Lleva molde o matricería?',
  NULL,
  '[{"valor":"si","etiqueta":"Sí"},
    {"valor":"no","etiqueta":"No"}]'::jsonb,
  29, 'sopla_inyecta', ARRAY['si'], now(), 'migración 128'),

 -- ── Bloque máquinas ──
 ('maquinaria', NULL,
  '¿Se requiere maquinaria nueva?',
  'Si no, no entra nada de equipamiento en el plan.',
  '[{"valor":"si","etiqueta":"Sí"},
    {"valor":"no","etiqueta":"No, se usa una línea existente"}]'::jsonb,
  40, 'quien_fabrica', ARRAY['maquila_vessena'], now(), 'migración 128')

ON CONFLICT (clave) DO NOTHING;

-- El empaque terciario ya era una pregunta (126). Se le agrega el enganche del
-- árbol sin tocar su filtro viejo, así sigue sirviendo a los dos motores.
UPDATE des_preguntas
   SET abre_si_pregunta = 'quien_fabrica',
       abre_si_valores  = ARRAY['maquila_vessena'],
       orden = 30,
       actualizado_en = now(), actualizado_por = 'migración 128'
 WHERE clave = 'caja' AND abre_si_pregunta IS NULL;

-- ─── Las reglas del camino ─────────────────────────────────────────────────
--
-- La matriz del flujograma: es complejo si hay algo nuevo -- la fórmula o el
-- material de empaque --; es estándar si se tocan dos cosas sin que ninguna sea
-- nueva; es simple si se toca una sola.
--
-- La clave es un texto y no un serial para que sembrar sea idempotente y para
-- que al mirar la tabla se entienda qué es cada fila sin cruzar con nada.

CREATE TABLE IF NOT EXISTS des_camino_reglas (
    clave           TEXT PRIMARY KEY,
    camino          TEXT NOT NULL CHECK (camino IN ('Complejo', 'Estandar', 'Simple')),
    -- Entre reglas que se cumplen a la vez, gana la de prioridad más alta.
    -- Complejo 30, Estándar 20, Simple 10: "hay algo nuevo" le gana a todo.
    prioridad       INTEGER NOT NULL DEFAULT 10,
    aplica          BOOLEAN NOT NULL DEFAULT true,
    nota            TEXT,
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT
);

CREATE TABLE IF NOT EXISTS des_camino_regla_condiciones (
    regla    TEXT NOT NULL REFERENCES des_camino_reglas(clave) ON DELETE CASCADE,
    pregunta TEXT NOT NULL,
    valor    TEXT NOT NULL,
    PRIMARY KEY (regla, pregunta, valor)
);

COMMENT ON TABLE des_camino_reglas IS
    'La matriz del flujograma del 17/12/2026: qué camino sale de cada '
    'combinación de respuestas. Gana la regla de prioridad más alta entre las '
    'que se cumplen enteras.';
COMMENT ON TABLE des_camino_regla_condiciones IS
    'Las respuestas que tiene que tener un proyecto para que la regla se '
    'cumpla. Todas juntas (Y). Para un O, dos reglas con el mismo camino.';

INSERT INTO des_camino_reglas (clave, camino, prioridad, nota, actualizado_en, actualizado_por) VALUES
 ('formula_nueva', 'Complejo', 30,
  'Una fórmula nueva es complejo, pase lo que pase con el empaque.', now(), 'migración 128'),
 ('empaque_nuevo', 'Complejo', 30,
  'Un material de empaque nuevo es complejo, aunque la fórmula no se toque.', now(), 'migración 128'),
 ('modif_y_arte', 'Estandar', 20,
  'Se modifica la fórmula y además se cambia el arte: dos cosas, ninguna nueva.', now(), 'migración 128'),
 ('modif_costo_solo', 'Estandar', 20,
  'Cambio de activo por costo, sin tocar el empaque.', now(), 'migración 128'),
 ('modif_fragancia_solo', 'Simple', 10,
  'Nueva fragancia o color, sin tocar el empaque: se toca una sola cosa.', now(), 'migración 128'),
 ('solo_arte', 'Simple', 10,
  'No se toca la fórmula y del empaque solo cambia el arte.', now(), 'migración 128'),
 ('proveedor_externo', 'Simple', 10,
  'Lo fabrica un tercero local: solo se le desarrolla el arte de la etiqueta.', now(), 'migración 128'),
 ('importado', 'Simple', 10,
  'Importado, con cualquiera de las dos marcas.', now(), 'migración 128')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_camino_regla_condiciones (regla, pregunta, valor) VALUES
 ('formula_nueva',        'formula',       'nueva'),

 ('empaque_nuevo',        'empaque_nuevo', 'nuevo'),

 ('modif_y_arte',         'formula',       'modificacion'),
 ('modif_y_arte',         'empaque_nuevo', 'modificacion'),

 ('modif_costo_solo',     'formula_modif', 'ahorro_costo'),
 ('modif_costo_solo',     'empaque_origen','no_se_toca'),

 ('modif_fragancia_solo', 'formula_modif', 'fragancia_color'),
 ('modif_fragancia_solo', 'empaque_origen','no_se_toca'),

 ('solo_arte',            'formula',       'sin_cambios'),
 ('solo_arte',            'empaque_nuevo', 'modificacion'),

 ('proveedor_externo',    'quien_fabrica', 'proveedor_externo'),

 ('importado',            'donde_pt',      'importado')
ON CONFLICT (regla, pregunta, valor) DO NOTHING;
