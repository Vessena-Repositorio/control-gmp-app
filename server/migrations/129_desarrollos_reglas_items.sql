-- ============================================================================
-- Las reglas: qué respuesta enciende cada ítem
-- ============================================================================
--
-- Claudia, 17/12/2026: "segui con el plan". Esta es la parte del motor de flujo
-- que faltaba. La 127 hizo el catálogo, la 128 el árbol de preguntas y la
-- matriz del camino; acá se dice, ítem por ítem, qué respuesta lo mete en el
-- plan.
--
-- ─── De dónde salen estas reglas ────────────────────────────────────────────
--
-- No de las migraciones: son cuarenta con sesenta UPDATE encima y reconstruir
-- el estado replicándolas da los temas agrupados que migraciones posteriores
-- partieron. Salen del catálogo REAL, leído el 17/12/2026 por
-- /api/desarrollos/catalogo: 46 ítems y 161 filas de plantilla repartidas en
-- nueve caminos. Para cada ítem se miró en qué caminos vive hoy y se buscó qué
-- respuesta del árbol describe esa pertenencia.
--
-- Donde la correspondencia era directa, la regla es fiel. Donde no --porque un
-- ítem vive en caminos que el árbol ya no distingue--, está marcado en la nota
-- de la regla con la palabra DEDUCIDO. Esas son las que Claudia tiene que
-- mirar: no son errores, son interpretaciones mías que pueden estar mal.
--
-- Los días no se repiten acá salvo que cambien: cada ítem ya trae los suyos en
-- des_items, sembrados del Complejo local, que en el modelo nuevo ES la rama
-- local. Una regla con efecto 'dias' solo aparece donde el valor difiere.

-- ─── Una clave para poder sembrar ───────────────────────────────────────────
--
-- La 127 le puso un BIGSERIAL a des_item_reglas. Sembrar condiciones contra un
-- serial obliga a un CTE por regla y a mirar la tabla cruzada para entender qué
-- es cada fila. Una clave de texto hace la siembra idempotente y la tabla
-- legible, igual que en des_camino_reglas.

ALTER TABLE des_item_reglas
    ADD COLUMN IF NOT EXISTS clave TEXT;

DO $$
BEGIN
    ALTER TABLE des_item_reglas ADD CONSTRAINT des_item_reglas_clave_unica UNIQUE (clave);
EXCEPTION WHEN duplicate_object OR duplicate_table THEN NULL;
END $$;

ALTER TABLE des_item_regla_condiciones
    ADD COLUMN IF NOT EXISTS regla_clave TEXT;

-- ─── Las reglas ─────────────────────────────────────────────────────────────

INSERT INTO des_item_reglas (clave, item, efecto, prioridad, nota, actualizado_en, actualizado_por) VALUES

 -- ══ Lo que lleva cualquier proyecto ══
 -- Los cuatro que están en nueve o en ocho de los nueve caminos de hoy.
 ('base_solicitud',   'Solicitud / Justificación', 'entra', 1,
  'En los nueve caminos. Es la apertura.', now(), 'migración 129'),
 ('base_liberacion',  'Liberación al mercado', 'entra', 1,
  'En los nueve caminos. Es el cierre.', now(), 'migración 129'),
 ('base_costeo',      'Costeo', 'entra', 1,
  'En ocho de los nueve. Falta solo en el Estándar local de cambio de activo, que parece un olvido.', now(), 'migración 129'),
 ('base_idempiere',   'Alta Idempiere', 'entra', 1,
  'En ocho de los nueve: todo producto se da de alta.', now(), 'migración 129'),
 ('base_logisticos',  'Datos logísticos', 'entra', 1,
  'DEDUCIDO. Hoy está en cinco de nueve y falta en los Estándar, pero todo producto nuevo necesita sus datos logísticos. Si en los Estándar se omite a propósito, esta regla sobra.', now(), 'migración 129'),
 ('base_registro',    'Habilitación MSP + Registro', 'entra', 1,
  'Claudia, 17/12: "todos los productos se deben registrar porque sino no se pueden vender en el mercado local".', now(), 'migración 129'),

 -- ══ Lo que se fabrica acá ══
 ('loc_plan_prod',    'Alta plan de producción y envasado', 'entra', 1,
  'Hoy está en los cinco caminos locales y en ninguno importado: es el alta de la línea que lo va a envasar.', now(), 'migración 129'),
 ('loc_sensoriales',  'Pruebas sensoriales', 'entra', 1,
  'DEDUCIDO. Hoy está en seis caminos, sin un corte limpio. Lo ato a fabricar acá, que es cuando hay producto propio para evaluar.', now(), 'migración 129'),

 -- ══ Bloque fórmula ══
 -- Claudia, 17/12: "en formula nueva se abre en materias primas nuevas o
 -- existentes" y "cambio en formulas nuevas siempre va a pedir materias primas
 -- nuevas". Los cuatro temas de fórmula entran con que la fórmula se toque,
 -- sea nueva o modificación.
 ('form_nueva_desarrollo',  'Desarrollo de fórmula', 'entra', 1, NULL, now(), 'migración 129'),
 ('form_modif_desarrollo',  'Desarrollo de fórmula', 'entra', 1, NULL, now(), 'migración 129'),
 ('form_nueva_estabilidad', 'Estabilidad de fórmula', 'entra', 1, NULL, now(), 'migración 129'),
 ('form_modif_estabilidad', 'Estabilidad de fórmula', 'entra', 1, NULL, now(), 'migración 129'),
 ('form_nueva_ensayos',     'Ensayos y especificaciones', 'entra', 1, NULL, now(), 'migración 129'),
 ('form_modif_ensayos',     'Ensayos y especificaciones', 'entra', 1, NULL, now(), 'migración 129'),
 ('form_nueva_compra_mp',   'Compra de materia prima', 'entra', 1, NULL, now(), 'migración 129'),
 ('form_modif_compra_mp',   'Compra de materia prima', 'entra', 1, NULL, now(), 'migración 129'),

 -- Materias primas nuevas. Claudia, 17/12: "en todos los casos que sea materias
 -- primas nuevas tengo que pedir muestras a proveedores y ahi corren los
 -- tiempos de traer materias primas para hacer los ensayos. Si son las
 -- existentes entonces esos tiempos de solicitud y arribo no corre." Y: "tb
 -- tomar en cuenta el tema costos de materias primas nuevas que debe estar
 -- conectado a esto".
 --
 -- Hay tres caminos a materias primas nuevas: fórmula nueva (siempre las pide),
 -- modificación por fragancia o color (siempre las pide), y modificación por
 -- costo cuando se contesta que son nuevas.
 ('mp_nuevas_por_formula_nueva', 'Solicitud de muestras de MP', 'entra', 1, NULL, now(), 'migración 129'),
 ('mp_nuevas_por_fragancia',     'Solicitud de muestras de MP', 'entra', 1, NULL, now(), 'migración 129'),
 ('mp_nuevas_por_costo',         'Solicitud de muestras de MP', 'entra', 1, NULL, now(), 'migración 129'),
 ('mp_cotiz_por_formula_nueva',  'Cotización de materia prima', 'entra', 1,
  'El costo de la MP nueva va con la muestra: llega la muestra, llega el precio.', now(), 'migración 129'),
 ('mp_cotiz_por_fragancia',      'Cotización de materia prima', 'entra', 1, NULL, now(), 'migración 129'),
 ('mp_cotiz_por_costo',          'Cotización de materia prima', 'entra', 1, NULL, now(), 'migración 129'),

 -- Fragancia y color. Claudia, 17/12: "si la modificacion es nueva fragancia o
 -- color entonces siempre va a pedir materias primas nuevas".
 ('frag_solicitud', 'Solicitud de muestras de fragancia', 'entra', 1, NULL, now(), 'migración 129'),
 ('frag_compra',    'Compra de fragancia', 'entra', 1, NULL, now(), 'migración 129'),
 ('frag_costeo',    'Costeo de nueva fragancia', 'entra', 1, NULL, now(), 'migración 129'),
 ('color_solicitud','Solicitud de muestras de colorante', 'entra', 1,
  'DEDUCIDO. La pregunta junta fragancia y color en una sola opción, así que el colorante entra con la misma respuesta que la fragancia. Si conviene separarlos, hay que partir la opción en dos.', now(), 'migración 129'),
 ('color_compra',   'Compra de colorante', 'entra', 1,
  'DEDUCIDO, por lo mismo que la solicitud de colorante.', now(), 'migración 129'),

 -- ══ Bloque material de empaque ══
 -- Claudia, 17/12: "si es nuevo entonces tenemos que pedir la muestra,
 -- desarrollar el diseño, hacer el dimensional, probar en vessena etc tiempos y
 -- costos". Y: "las modificaciones de material de empaque son aquellas en las
 -- que cambia solo el diseño no cambia dimensional. Todo el resto es un
 -- material de empaque nuevo".
 ('emp_nuevo_material',    'Material de empaque', 'entra', 1, NULL, now(), 'migración 129'),
 ('emp_nuevo_dimensional', 'Tipo de material y dimensional', 'entra', 1, NULL, now(), 'migración 129'),
 ('emp_nuevo_muestras',    'Solicitud de muestras de material de empaque', 'entra', 1, NULL, now(), 'migración 129'),
 ('emp_nuevo_pruebas',     'Pruebas de empaque', 'entra', 1, NULL, now(), 'migración 129'),
 ('emp_nuevo_produccion',  'Producción del empaque', 'entra', 1, NULL, now(), 'migración 129'),
 ('emp_nuevo_cotiz',       'Cotización de componentes', 'entra', 1,
  'El costo del material de empaque nuevo, igual que el de la MP nueva: llega la muestra, llega el precio.', now(), 'migración 129'),
 ('emp_nuevo_maquina',     'Pruebas en máquina en Vessena', 'entra', 1,
  'Solo si además se fabrica acá: probar en máquina en Vessena no tiene sentido si lo envasa un tercero.', now(), 'migración 129'),

 -- El dimensional lo hace quien tiene el material a mano.
 ('emp_dim_vessena',   'Dimensional de Vessena', 'entra', 1, NULL, now(), 'migración 129'),
 ('emp_dim_proveedor', 'Dimensional del proveedor', 'entra', 1, NULL, now(), 'migración 129'),

 -- El arte y la compra van con que el empaque se toque, sea nuevo o solo arte.
 ('emp_arte_nuevo',  'Diseño del arte', 'entra', 1, NULL, now(), 'migración 129'),
 ('emp_arte_modif',  'Diseño del arte', 'entra', 1, NULL, now(), 'migración 129'),
 ('emp_compra_nuevo','Compra de material de empaque', 'entra', 1, NULL, now(), 'migración 129'),
 ('emp_compra_modif','Compra de material de empaque', 'entra', 1, NULL, now(), 'migración 129'),
 ('emp_arte_vessena','Arte de Vessena', 'entra', 1,
  'DEDUCIDO. El arte lo hace Vessena salvo que lo ponga el cliente, y eso hoy es una casilla del formulario que el árbol todavía no pregunta.', now(), 'migración 129'),

 -- El clisé depende del formato, no del material. La autoadhesiva lo trae
 -- incluido (117); los demás formatos lo llevan aparte.
 ('emp_clise_wrap',  'Clisé', 'entra', 1, NULL, now(), 'migración 129'),
 ('emp_clise_termo', 'Clisé', 'entra', 1, NULL, now(), 'migración 129'),
 ('emp_clise_sleeve','Clisé', 'entra', 1, NULL, now(), 'migración 129'),
 ('emp_clise_faja',  'Clisé', 'entra', 1, NULL, now(), 'migración 129'),
 ('emp_autoadhesiva','Etiqueta autoadhesiva (clisé incluido)', 'entra', 1,
  'La autoadhesiva trae el clisé adentro, así que no lleva el ítem de clisé.', now(), 'migración 129'),

 -- El embarque es lo que cuesta traerlo. Claudia, 17/12: "si es importado va
 -- con los tiempos de importado, si es local va con los tiempos definidos de
 -- local".
 ('emp_embarque', 'Embarque', 'entra', 1, NULL, now(), 'migración 129'),

 -- ══ Moldes y máquinas ══
 -- Claudia, 17/12: "si lleva molde entonces corren los tiempos de moldes" y
 -- "si se requiere maquinaria nueva y ahi si es no queda ahi, si es si entonces
 -- corren los tiempos de maquinaria".
 ('molde_si',       'Moldes y matricería', 'entra', 1, NULL, now(), 'migración 129'),
 ('maquinaria_si',  'Equipamiento', 'entra', 1, NULL, now(), 'migración 129'),

 -- ══ Importado ══
 -- Claudia, 17/12: "el importado marca vessena siempre pide muestra es un item
 -- a agregar", y la muestra va en paralelo con el arte.
 ('imp_compra_pt',   'Compra de producto terminado', 'entra', 1, NULL, now(), 'migración 129'),
 ('imp_envio_pt',    'Envío del producto terminado', 'entra', 1, NULL, now(), 'migración 129'),
 ('imp_muestra',     'Envío de muestras a Uruguay', 'entra', 1,
  'La muestra del importado con marca Vessena. No bloquea el arte: van en paralelo (Claudia, 17/12).', now(), 'migración 129'),
 ('imp_arte',        'Diseño del arte', 'entra', 1,
  'El importado con marca Vessena lleva el arte de la etiqueta. La representación no lleva arte ninguno.', now(), 'migración 129'),

 -- ══ Proveedor externo local ══
 -- Claudia, 17/12: "ahora local proveedor externo: es solo creacion de empaque
 -- secundario y solo etiqueta".
 ('ext_produccion', 'Producción en el proveedor', 'entra', 1, NULL, now(), 'migración 129'),
 ('ext_arte',       'Diseño del arte', 'entra', 1,
  'Al proveedor externo solo se le desarrolla el arte de la etiqueta.', now(), 'migración 129')

ON CONFLICT (clave) DO NOTHING;

-- ─── Las condiciones de cada regla ──────────────────────────────────────────
--
-- Todas las de una regla tienen que darse a la vez. Para un O se escriben dos
-- reglas, que es por qué hay tres reglas de "Solicitud de muestras de MP": los
-- tres caminos que llevan a materias primas nuevas.

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    -- Lo que lleva cualquier proyecto: sin condiciones salvo que exista el
    -- proyecto. Se ata a la primera pregunta, que siempre se contesta.
    ('base_solicitud',   'donde_pt', 'local'),
    ('base_liberacion',  'donde_pt', 'local'),
    ('base_costeo',      'donde_pt', 'local'),
    ('base_idempiere',   'donde_pt', 'local'),
    ('base_logisticos',  'donde_pt', 'local'),
    ('base_registro',    'donde_pt', 'local'),

    ('loc_plan_prod',    'quien_fabrica', 'maquila_vessena'),
    ('loc_sensoriales',  'quien_fabrica', 'maquila_vessena'),

    -- Fórmula
    ('form_nueva_desarrollo',  'formula', 'nueva'),
    ('form_modif_desarrollo',  'formula', 'modificacion'),
    ('form_nueva_estabilidad', 'formula', 'nueva'),
    ('form_modif_estabilidad', 'formula', 'modificacion'),
    ('form_nueva_ensayos',     'formula', 'nueva'),
    ('form_modif_ensayos',     'formula', 'modificacion'),
    ('form_nueva_compra_mp',   'formula', 'nueva'),
    ('form_modif_compra_mp',   'formula', 'modificacion'),

    -- Materias primas nuevas, por los tres caminos
    ('mp_nuevas_por_formula_nueva', 'formula',       'nueva'),
    ('mp_nuevas_por_fragancia',     'formula_modif', 'fragancia_color'),
    ('mp_nuevas_por_costo',         'mp',            'nuevas'),
    ('mp_cotiz_por_formula_nueva',  'formula',       'nueva'),
    ('mp_cotiz_por_fragancia',      'formula_modif', 'fragancia_color'),
    ('mp_cotiz_por_costo',          'mp',            'nuevas'),

    -- Fragancia y color
    ('frag_solicitud',  'formula_modif', 'fragancia_color'),
    ('frag_compra',     'formula_modif', 'fragancia_color'),
    ('frag_costeo',     'formula_modif', 'fragancia_color'),
    ('color_solicitud', 'formula_modif', 'fragancia_color'),
    ('color_compra',    'formula_modif', 'fragancia_color'),

    -- Material de empaque nuevo
    ('emp_nuevo_material',    'empaque_nuevo', 'nuevo'),
    ('emp_nuevo_dimensional', 'empaque_nuevo', 'nuevo'),
    ('emp_nuevo_muestras',    'empaque_nuevo', 'nuevo'),
    ('emp_nuevo_pruebas',     'empaque_nuevo', 'nuevo'),
    ('emp_nuevo_produccion',  'empaque_nuevo', 'nuevo'),
    ('emp_nuevo_cotiz',       'empaque_nuevo', 'nuevo'),
    ('emp_nuevo_maquina',     'empaque_nuevo', 'nuevo'),
    ('emp_nuevo_maquina',     'quien_fabrica', 'maquila_vessena'),

    ('emp_dim_vessena',   'empaque_nuevo',  'nuevo'),
    ('emp_dim_vessena',   'empaque_origen', 'local'),
    ('emp_dim_proveedor', 'empaque_nuevo',  'nuevo'),
    ('emp_dim_proveedor', 'empaque_origen', 'importado'),

    ('emp_arte_nuevo',   'empaque_nuevo', 'nuevo'),
    ('emp_arte_modif',   'empaque_nuevo', 'modificacion'),
    ('emp_compra_nuevo', 'empaque_nuevo', 'nuevo'),
    ('emp_compra_modif', 'empaque_nuevo', 'modificacion'),
    ('emp_arte_vessena', 'empaque_nuevo', 'nuevo'),

    ('emp_clise_wrap',   'empaque_secundario', 'wrap_around'),
    ('emp_clise_termo',  'empaque_secundario', 'termocontraible'),
    ('emp_clise_sleeve', 'empaque_secundario', 'sleeve'),
    ('emp_clise_faja',   'empaque_secundario', 'faja_pack'),
    ('emp_autoadhesiva', 'empaque_secundario', 'adhesiva'),

    ('emp_embarque', 'empaque_origen', 'importado'),

    -- Moldes y máquinas
    ('molde_si',      'molde',      'si'),
    ('maquinaria_si', 'maquinaria', 'si'),

    -- Importado
    ('imp_compra_pt', 'donde_pt', 'importado'),
    ('imp_envio_pt',  'donde_pt', 'importado'),
    ('imp_muestra',   'marca_importado', 'marca_vessena'),
    ('imp_arte',      'marca_importado', 'marca_vessena'),

    -- Proveedor externo local
    ('ext_produccion', 'quien_fabrica', 'proveedor_externo'),
    ('ext_arte',       'quien_fabrica', 'proveedor_externo')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT (regla, pregunta, valor) DO NOTHING;

-- Lo que lleva cualquier proyecto vale también para el importado: las seis
-- reglas base se escribieron contra "local" porque una regla necesita al menos
-- una condición, así que se duplican para la otra rama.
INSERT INTO des_item_reglas (clave, item, efecto, prioridad, nota, actualizado_en, actualizado_por)
SELECT r.clave || '_imp', r.item, r.efecto, r.prioridad,
       'La misma regla base, para la rama importada.', now(), 'migración 129'
  FROM des_item_reglas r
 WHERE r.clave IN ('base_solicitud','base_liberacion','base_costeo',
                   'base_idempiere','base_logisticos','base_registro')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, r.clave, 'donde_pt', 'importado'
  FROM des_item_reglas r
 WHERE r.clave IN ('base_solicitud_imp','base_liberacion_imp','base_costeo_imp',
                   'base_idempiere_imp','base_logisticos_imp','base_registro_imp')
ON CONFLICT (regla, pregunta, valor) DO NOTHING;
