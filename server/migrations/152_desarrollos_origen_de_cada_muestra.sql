-- ─── El origen entra al árbol, y la fragancia y el colorante tienen el suyo ──
--
-- Claudia, 21/12/2026: "no veo la pregunta de si la materia prima es local o
-- importada". No la ve porque NO SE HACE. Y por eso la migracion 151, que puse
-- hoy, no estaba haciendo nada.
--
-- ─── POR QUE LA 151 ERA LETRA MUERTA ──────────────────────────────────────
--
-- mp_origen es la ultima pregunta del mecanismo viejo, el de la 126: se hacia
-- despues de tener el plan, solo si el plan llevaba el tema que nombra
-- si_lleva, y ademas solo en camino Complejo y productos locales.
--
-- arbolFlujo trae las preguntas con
--     WHERE aplica AND (si_lleva IS NULL OR abre_si_pregunta IS NOT NULL)
-- y mp_origen tiene si_lleva puesto y abre_si_pregunta en NULL, asi que queda
-- AFUERA del arbol. Y porFlujo arma las respuestas que ve el motor copiando
-- solo las de visiblesDe(arbol) mas RESPUESTAS_EXTERNAS, que es
-- linea_tercerizado y nada mas. O sea que aunque estuviera contestada, su
-- respuesta se descarta antes de llegar a itemsDe.
--
-- Mis tres reglas de la 151 miran mp_origen = local. Nunca se pueden cumplir.
-- Las medi con el harness pasandole la respuesta a mano, que es justo el
-- error que ya me habia costado el falso hallazgo del molde duplicado.
--
-- Se arregla moviendo la pregunta al arbol, y asi las reglas de la 151 pasan a
-- servir tal como estan. Cuelga de la formula con los dos valores que llevan
-- materia prima; preguntar de mas no molesta, porque las reglas de dias ya
-- viajan pegadas a la condicion que prende cada tema.

UPDATE des_preguntas
   SET si_lleva = NULL,
       tipo     = NULL,
       origen   = NULL,
       clase    = NULL,
       abre_si_pregunta = 'formula',
       abre_si_valores  = ARRAY['nueva', 'modificacion'],
       titulo   = '¿La materia prima es local o importada?',
       ayuda    = 'Cambia cuánto tarda la solicitud de muestras: 15 días la local, 30 la importada.',
       opciones = '[{"valor":"local","etiqueta":"Local","ayuda":"15 días de muestras"},
                    {"valor":"importada","etiqueta":"Importada","ayuda":"30 días de muestras"}]'::jsonb,
       orden    = 14,
       actualizado_en = now(), actualizado_por = 'migración 152'
 WHERE clave = 'mp_origen';

-- La opcion "esencia" se va. Mezclaba QUE es la materia prima con DE DONDE
-- viene, que es lo que Claudia marco: "si es fragancia o colorante como para
-- definir". La fragancia y el colorante pasan a tener su propia pregunta, con
-- sus propios plazos, acá abajo.

-- ─── El origen de la fragancia y el del colorante ─────────────────────────
--
-- Claudia: "fragancia importada: son 30 dias de muestras, colorante
-- importado: son 30 dias, fragancia local: 1 semana y colorante local: 1
-- semana. todo esto es solicitud de fragancia o colorante".
--
-- Los dos temas entran con formula_modif = fragancia_color, asi que las dos
-- preguntas cuelgan de ahi.

INSERT INTO des_preguntas
    (clave, si_lleva, titulo, ayuda, opciones, orden,
     abre_si_pregunta, abre_si_valores, actualizado_en, actualizado_por)
VALUES
 ('frag_origen', NULL,
  '¿La fragancia es local o importada?',
  'Una semana de muestras si es local, 30 días si es importada.',
  '[{"valor":"local","etiqueta":"Local","ayuda":"1 semana de muestras"},
    {"valor":"importada","etiqueta":"Importada","ayuda":"30 días de muestras"}]'::jsonb,
  15, 'formula_modif', ARRAY['fragancia_color'], now(), 'migración 152'),

 ('color_origen', NULL,
  '¿El colorante es local o importado?',
  'Una semana de muestras si es local, 30 días si es importado.',
  '[{"valor":"local","etiqueta":"Local","ayuda":"1 semana de muestras"},
    {"valor":"importado","etiqueta":"Importado","ayuda":"30 días de muestras"}]'::jsonb,
  16, 'formula_modif', ARRAY['fragancia_color'], now(), 'migración 152')
ON CONFLICT (clave) DO NOTHING;

-- ─── Los días ──────────────────────────────────────────────────────────────
--
-- Lo importado ya sale bien sin tocar nada: el colorante vale 30 de base, y la
-- fragancia la baja a 30 la regla dias_frag_solicitud, que ya existia. Asi que
-- solo hacen falta las dos de lo LOCAL.
--
-- Prioridad 10 porque dias_frag_solicitud tiene 5 y las reglas de dias se
-- aplican de menor a mayor: la ultima en escribir gana. Con la misma prioridad
-- el desempate seria alfabetico por clave, que no es una regla.
--
-- Y como siempre con el efecto 'dias', cada una repite la condicion que prende
-- el tema, para que la regla no meta el tema por su cuenta en un plan que no
-- lo lleva.

INSERT INTO des_item_reglas (clave, item, efecto, dias, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('frag_dias_local', 'Solicitud de muestras de fragancia', 'dias', 7, 10,
  'Fragancia local: una semana en vez de 30 días.', now(), 'migración 152'),
 ('color_dias_local', 'Solicitud de muestras de colorante', 'dias', 7, 10,
  'Colorante local: una semana en vez de 30 días.', now(), 'migración 152')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('frag_dias_local',  'formula_modif', 'fragancia_color'),
    ('frag_dias_local',  'frag_origen',   'local'),

    ('color_dias_local', 'formula_modif', 'fragancia_color'),
    ('color_dias_local', 'color_origen',  'local')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT DO NOTHING;

-- ─── Lo que esta migración deja andando ────────────────────────────────────
--
-- Con mp_origen adentro del arbol, las tres reglas de la 151 empiezan a
-- cumplirse de verdad y la materia prima local pasa a 15 dias. No hay que
-- tocarlas: estaban bien escritas, lo que faltaba era que la pregunta
-- existiera.
--
-- Despues de esta migracion no queda ninguna pregunta del mecanismo viejo:
-- mp_origen era la ultima con si_lleva y sin abre_si_pregunta.
