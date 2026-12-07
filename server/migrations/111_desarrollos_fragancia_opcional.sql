-- ============================================================================
-- La fragancia: un tema que no todos llevan, y que encarece la compra de MP
-- ============================================================================
--
-- Claudia, 07/12/2026: "la compra de materias primas, si hay fragancia
-- involucrada, son 90 dias".
--
-- Esa frase pide dos cosas que no estaban.
--
-- ─── 1. Que la fragancia sea una pregunta ──────────────────────────────────
--
-- 'Solicitud de muestras de fragancia' lo agregue yo en la 096 a los dos
-- Complejos, y lo deje OBLIGATORIO: todo Complejo nacia con el tema. Si la
-- compra cambia "si hay fragancia involucrada", entonces hay Complejos que no
-- la llevan, y eso hoy no se puede decir. Pasa a ser OPCIONAL, como el
-- equipamiento y los moldes: se pregunta al abrir el proyecto y, si no va, no
-- entra en el plan ni en la fecha.
--
-- OJO con lo que eso arrastra: la formula espera las muestras de fragancia
-- (097). Un Complejo SIN fragancia deja esa dependencia colgada, el motor la
-- ignora sola, y la formula pasa a esperar solo las muestras de materia prima
-- -- que son 15 dias en vez de 30. El desarrollo de formula arranca quince
-- dias antes. Es correcto y es la consecuencia de lo que ella dijo, pero
-- conviene verlo escrito.
--
-- ─── 2. Una regla que depende de un tema, no de la etiqueta ────────────────
--
-- La 107 trajo `des_plantillas_variante` para las reglas que dependen de la
-- VARIANTE DE EMPAQUE. Esta depende de otra cosa: de si el proyecto LLEVA un
-- tema opcional. Mismo problema -- la plantilla es una sola por tipo y origen,
-- y la respuesta la da cada proyecto -- asi que en vez de una tabla nueva se
-- le agrega una columna a la que ya hay.
--
-- Una regla se aplica cuando se cumplen las dos condiciones que declara, y las
-- dos son opcionales:
--
--   empaque_tipo + empaque_origen   el proyecto eligio esa etiqueta
--   si_lleva                        el proyecto lleva ese tema opcional
--
-- Con las dos en NULL la regla valdria siempre, que no tiene sentido: para eso
-- esta la plantilla. Por eso el CHECK pide al menos una.
--
-- ─── Lo que mueve ──────────────────────────────────────────────────────────
--
-- La compra de materia prima del Complejo LOCAL pasa de 30 a 90 dias cuando el
-- proyecto lleva fragancia. En el importado ya son 90, asi que no cambia.
--
-- No mueve la fecha de ningun camino: la compra entra holgada en el tramo de
-- la formula. Lo que si cambia es CUANDO cierra, y de eso cuelga el alta del
-- plan de envasado (110) -- aunque hoy ahi manda el equipamiento con sus 300
-- dias, no la compra.

-- ─── La fragancia, opcional ────────────────────────────────────────────────

UPDATE des_plantillas
   SET opcional = true,
       actualizado_en = now(), actualizado_por = 'migración 111'
 WHERE etapa = 'Solicitud de muestras de fragancia'
   AND NOT opcional;

-- ─── La condición nueva en la tabla de reglas ──────────────────────────────

ALTER TABLE des_plantillas_variante
    ADD COLUMN IF NOT EXISTS si_lleva TEXT;

COMMENT ON COLUMN des_plantillas_variante.si_lleva IS
    'Nombre de un tema opcional: la regla se aplica solo si el proyecto lo lleva. NULL = no depende de ningún tema.';

-- La etiqueta deja de ser obligatoria: una regla puede depender solo del tema.
ALTER TABLE des_plantillas_variante
    ALTER COLUMN empaque_tipo   DROP NOT NULL,
    ALTER COLUMN empaque_origen DROP NOT NULL;

-- Una regla sin ninguna condicion valdria siempre, y para eso esta la
-- plantilla: se pide al menos una.
ALTER TABLE des_plantillas_variante
    DROP CONSTRAINT IF EXISTS des_plantillas_variante_con_condicion;
ALTER TABLE des_plantillas_variante
    ADD CONSTRAINT des_plantillas_variante_con_condicion
    CHECK (si_lleva IS NOT NULL
           OR (empaque_tipo IS NOT NULL AND empaque_origen IS NOT NULL));

-- El UNIQUE que ya hay lleva las dos columnas de empaque, y en Postgres dos
-- NULL no chocan: no sirve para las reglas que no dependen de la etiqueta. Se
-- le agrega un indice al lado que trata los NULL como iguales y suma la
-- condicion nueva. El UNIQUE viejo se deja donde esta -- sigue cuidando las
-- reglas por etiqueta y borrarlo pide saber el nombre exacto que le puso
-- Postgres, que viene truncado a 63 caracteres.
CREATE UNIQUE INDEX IF NOT EXISTS des_plantillas_variante_regla_idx
    ON des_plantillas_variante
       (tipo, origen, COALESCE(empaque_tipo, ''), COALESCE(empaque_origen, ''),
        COALESCE(si_lleva, ''), etapa);

-- ─── La regla ──────────────────────────────────────────────────────────────

INSERT INTO des_plantillas_variante
    (tipo, origen, empaque_tipo, empaque_origen, si_lleva, etapa, dias, nota,
     actualizado_en, actualizado_por)
SELECT 'Complejo', g, NULL, NULL, 'Solicitud de muestras de fragancia',
       'Compra de materia prima', 90,
       'Con fragancia involucrada la compra de materia prima son 90 días (Claudia, 07/12/2026).',
       now(), 'migración 111'
  FROM (VALUES ('local'), ('importado')) AS v(g)
 WHERE NOT EXISTS (
       SELECT 1 FROM des_plantillas_variante x
        WHERE x.tipo = 'Complejo' AND x.origen = v.g
          AND x.si_lleva = 'Solicitud de muestras de fragancia'
          AND x.etapa = 'Compra de materia prima');
