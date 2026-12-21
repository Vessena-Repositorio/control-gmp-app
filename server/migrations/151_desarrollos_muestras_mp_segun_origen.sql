-- ─── La solicitud de muestras de MP dura segun de donde venga ──────────────
--
-- Claudia, 21/12/2026: "la solicitud de muestras local es de 15 dias, cuando
-- es importada son 30 dias totales". Hoy el tema vale 30 para todas, asi que
-- lo que cambia es la LOCAL: pasa de 30 a 15. La importada ya estaba bien.
--
-- Con esto mp_origen deja de ser una pregunta decorativa. Se hace desde la
-- raiz, se contesta siempre, y hasta hoy no la usaba ninguna regla aunque su
-- propia ayuda dijera que cambia cuanto tardan las muestras.
--
-- ─── POR QUE SON TRES REGLAS Y NO UNA ─────────────────────────────────────
--
-- En itemsDe, una regla de 'dias' TAMBIEN mete el tema en el plan: el
-- dentro.set(r.item, actual) del final corre para cualquier efecto que no sea
-- 'no_entra'. Asi que una sola regla con la condicion [mp_origen = local]
-- meteria la solicitud de muestras en TODOS los proyectos con materia prima
-- local, incluidos los que no tienen que llevarla: un producto importado, o
-- una formula sin cambios.
--
-- Como las condiciones de una regla se cumplen todas juntas, cada regla de
-- dias repite la condicion de la regla que prende el tema. Son las tres
-- maneras de que entre hoy:
--
--   mp_nuevas_por_formula_nueva   [formula = nueva]
--   mp_nuevas_por_fragancia       [formula_modif = fragancia_color]
--   mp_nuevas_por_costo           [mp = nuevas]
--
-- Asi la regla de dias nunca llega sola: siempre viaja con la que prende.

INSERT INTO des_item_reglas (clave, item, efecto, dias, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('mp_dias_local_formula_nueva', 'Solicitud de muestras de MP', 'dias', 15, 1,
  'Materia prima local con formula nueva: 15 dias en vez de 30.',
  now(), 'migración 151'),
 ('mp_dias_local_fragancia', 'Solicitud de muestras de MP', 'dias', 15, 1,
  'Lo mismo cuando el cambio es de fragancia o color.',
  now(), 'migración 151'),
 ('mp_dias_local_costo', 'Solicitud de muestras de MP', 'dias', 15, 1,
  'Lo mismo en la modificacion por ahorro de costo.',
  now(), 'migración 151')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('mp_dias_local_formula_nueva', 'formula',       'nueva'),
    ('mp_dias_local_formula_nueva', 'mp_origen',     'local'),

    ('mp_dias_local_fragancia',     'formula_modif', 'fragancia_color'),
    ('mp_dias_local_fragancia',     'mp_origen',     'local'),

    ('mp_dias_local_costo',         'mp',            'nuevas'),
    ('mp_dias_local_costo',         'mp_origen',     'local')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT DO NOTHING;

-- ─── Lo que queda sin decidir ──────────────────────────────────────────────
--
-- mp_origen tiene una tercera opcion, "esencia", y Claudia no dijo cuanto
-- lleva. Se queda en los 30 del tema, que es lo que vale hoy, asi que esos
-- proyectos no cambian. Su propia ayuda dice que una esencia tarda lo mismo
-- venga de donde venga, y ademas hay un tema aparte para las muestras de
-- fragancia, de 45 dias. HAY QUE PREGUNTARLE si la esencia son 30, son 45, o
-- son otra cosa.
--
-- Sin contestar el origen el tema sigue valiendo 30, igual que hoy.
