-- ============================================================================
-- El motor de flujo: un catálogo de ítems y reglas que los encienden
-- ============================================================================
--
-- Claudia, 17/12/2026, después de dibujar el flujograma completo: "vamos con B".
--
-- Hasta hoy la plantilla es una LISTA FIJA por camino. Hay trece caminos y cada
-- uno trae su lista entera de temas, con sus días. Elegir el camino es la
-- entrada del sistema: se elige tipo, origen y clase, y de ahí sale el plan.
--
-- El flujograma que armamos el 17/12 lo plantea al revés. No se elige un camino:
-- se contesta un árbol de preguntas -- dónde se fabrica, qué pasa con la
-- fórmula, qué pasa con el empaque, qué pasa con las máquinas -- y el plan se
-- arma encendiendo y apagando temas según lo contestado. El camino (complejo,
-- estándar o simple) deja de ser una entrada y pasa a ser un RESULTADO.
--
-- Esta migración no cambia el comportamiento de nada. Solo crea el modelo de
-- datos y lo siembra desde lo que ya está cargado, para poder mirarlo. El
-- armador, las reglas y la pantalla vienen después.
--
-- ─── Por qué los proyectos cargados no corren riesgo ────────────────────────
--
-- El plan de cada proyecto vive materializado en des_proyecto_etapas. No se
-- recalcula solo: recalcularEtapas() corre únicamente cuando alguien toca ese
-- proyecto (responde un condicional, cambia un ajuste, marca un retrabajo), y
-- ninguna migración recalcula en masa. Aun así, un proyecto viejo que alguien
-- toque mañana no tiene por qué pasar al motor nuevo, así que lleva una marca
-- que dice con qué motor se armó. Los que ya existen quedan en 'plantilla' y
-- siguen exactamente como hoy.

-- ─── 1. La marca de motor ───────────────────────────────────────────────────

ALTER TABLE des_proyectos
    ADD COLUMN IF NOT EXISTS motor TEXT NOT NULL DEFAULT 'plantilla';

DO $$
BEGIN
    ALTER TABLE des_proyectos
        ADD CONSTRAINT des_proyectos_motor_valido
        CHECK (motor IN ('plantilla', 'flujo'));
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

COMMENT ON COLUMN des_proyectos.motor IS
    'Con qué motor se armó el plan: "plantilla" es el de los trece caminos, '
    '"flujo" es el del árbol de preguntas (migración 127). Los proyectos '
    'anteriores al 17/12/2026 quedan todos en plantilla y no se tocan.';

-- ─── 2. El catálogo de ítems ────────────────────────────────────────────────
--
-- Un tema, una fila. Sin tipo, sin origen, sin clase: el mismo "Estabilidad de
-- fórmula" es un solo ítem, y que dure 90 o 120 días lo dicen las reglas.
--
-- La clave es el NOMBRE del tema, no un id. Es feo como clave primaria, pero
-- es lo que ya usan depende_de, termina_con, empieza_con y pronto_para en todo
-- el modelo viejo: inventar un id obligaría a traducir esas referencias en
-- cuatro lugares y a mantener las dos formas en paralelo.

CREATE TABLE IF NOT EXISTS des_items (
    etapa           TEXT PRIMARY KEY,
    -- El tramo. Los ítems del mismo tramo corren en paralelo; el tramo dura lo
    -- que su ítem más largo, y el siguiente espera a que termine.
    bloque          INTEGER NOT NULL DEFAULT 1,
    -- Los días que vale el ítem cuando ninguna regla dice otra cosa.
    dias            INTEGER NOT NULL DEFAULT 0 CHECK (dias >= 0),
    -- Para ordenar adentro del tramo. No afecta el cálculo.
    orden           INTEGER NOT NULL DEFAULT 1,
    carril          TEXT NOT NULL DEFAULT 'Común',
    rol             TEXT,
    depende_de      TEXT[],
    termina_con     TEXT,
    empieza_con     TEXT,
    pronto_para     TEXT,
    offset_dias     INTEGER NOT NULL DEFAULT 0,
    retrabajos_max  INTEGER NOT NULL DEFAULT 0,
    -- Un ítem retirado no se borra: deja de aplicar. Los proyectos que lo
    -- tienen cargado lo conservan.
    aplica          BOOLEAN NOT NULL DEFAULT true,
    nota            TEXT,
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT
);

CREATE INDEX IF NOT EXISTS des_items_tramo_idx ON des_items (bloque, orden);

COMMENT ON TABLE des_items IS
    'El catálogo único de temas del motor de flujo (127). Reemplaza a las '
    'listas por camino de des_plantillas y des_plantillas_empaque: acá cada '
    'tema aparece una sola vez y las reglas dicen cuándo entra y cuánto dura.';

-- ─── 3. Sembrar el catálogo desde lo que ya está cargado ────────────────────
--
-- No se inventa ningún tema: salen de las plantillas que ya existen. Cuando el
-- mismo tema aparece en varios caminos con días distintos, se toma el del
-- Complejo local, que es el camino más completo y el que tiene los números más
-- discutidos con Claudia. Los demás valores los van a corregir las reglas.
--
-- Se siembra con ON CONFLICT DO NOTHING para que la migración se pueda volver
-- a correr sin pisar lo que alguien haya editado después.

INSERT INTO des_items
    (etapa, bloque, dias, orden, carril, rol, depende_de, termina_con,
     empieza_con, pronto_para, offset_dias, retrabajos_max, nota,
     actualizado_en, actualizado_por)
SELECT DISTINCT ON (etapa)
       etapa, bloque, dias, orden, COALESCE(carril, 'Común'), rol,
       depende_de, termina_con, empieza_con, pronto_para,
       COALESCE(offset_dias, 0), COALESCE(retrabajos_max, 0),
       'sembrado de des_plantillas por la migración 127',
       now(), 'migración 127'
  FROM des_plantillas
 WHERE aplica
 ORDER BY etapa,
          -- El Complejo local manda; después el resto, por tipo y origen.
          (tipo = 'Complejo' AND origen = 'local') DESC,
          (tipo = 'Complejo') DESC,
          (origen = 'local') DESC,
          bloque, orden
    ON CONFLICT (etapa) DO NOTHING;

-- Las cadenas de material de empaque viven en otra tabla y también son ítems.
INSERT INTO des_items
    (etapa, bloque, dias, orden, carril, depende_de, nota,
     actualizado_en, actualizado_por)
SELECT DISTINCT ON (e.etapa)
       e.etapa, 1, e.dias, e.orden, COALESCE(e.carril, 'Arte y empaque'),
       e.depende_de,
       'sembrado de des_plantillas_empaque por la migración 127',
       now(), 'migración 127'
  FROM des_plantillas_empaque e
 ORDER BY e.etapa,
          (e.origen = 'local') DESC,
          e.orden
    ON CONFLICT (etapa) DO NOTHING;

-- ─── 4. El árbol de preguntas ───────────────────────────────────────────────
--
-- des_preguntas ya existe (126) y hoy se filtra por si_lleva: la pregunta
-- aparece cuando el plan trae tal tema. En el motor de flujo no hay plan
-- todavía cuando se pregunta, así que una pregunta se abre por la RESPUESTA de
-- otra: "¿rígido o flexible?" solo aparece si antes se contestó "primario".
--
-- Las dos columnas conviven con si_lleva. Las preguntas viejas siguen con el
-- filtro viejo; las del flujo usan el nuevo.

ALTER TABLE des_preguntas
    ADD COLUMN IF NOT EXISTS abre_si_pregunta TEXT,
    ADD COLUMN IF NOT EXISTS abre_si_valor    TEXT;

DO $$
BEGIN
    ALTER TABLE des_preguntas
        ADD CONSTRAINT des_preguntas_abre_si_entero
        CHECK ((abre_si_pregunta IS NULL) = (abre_si_valor IS NULL));
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

COMMENT ON COLUMN des_preguntas.abre_si_pregunta IS
    'La pregunta de la que cuelga esta otra en el árbol del flujo (127). '
    'NULL = es una pregunta de arranque, se hace siempre.';
COMMENT ON COLUMN des_preguntas.abre_si_valor IS
    'El valor que tiene que tener abre_si_pregunta para que esta se muestre.';

-- ─── 5. Las reglas ──────────────────────────────────────────────────────────
--
-- Qué le hace una respuesta a un ítem. Cuatro efectos, porque son los cuatro
-- que el flujograma necesita:
--
--   entra     el ítem entra en el plan. Es el caso normal: casi ningún ítem
--             entra por defecto, los enciende una respuesta.
--   no_entra  lo saca, aunque otra regla lo haya encendido. Gana sobre entra:
--             es lo que permite escribir "salvo que" sin reescribir el resto.
--   dias      entra y vale otros días. Es lo que hoy hace des_plantillas_variante.
--   depende   entra y además espera a que terminen otros ítems. Es la
--             diferencia entre el registro del cosmético, que frena la
--             importación, y el del domisanitario, que corre al lado.
--
-- Una regla puede exigir más de una respuesta: el registro que arranca con la
-- fabricación vale para el cosmético Y para el domisanitario, pero solo cuando
-- se fabrica acá. Por eso la condición es una lista de pares pregunta/valor y
-- no una sola columna.

CREATE TABLE IF NOT EXISTS des_item_reglas (
    id              BIGSERIAL PRIMARY KEY,
    item            TEXT NOT NULL REFERENCES des_items(etapa) ON UPDATE CASCADE,
    efecto          TEXT NOT NULL CHECK (efecto IN ('entra', 'no_entra', 'dias', 'depende')),
    -- Los días, cuando el efecto es 'dias'.
    dias            INTEGER CHECK (dias IS NULL OR dias >= 0),
    -- Los ítems a esperar, cuando el efecto es 'depende'.
    depende_de      TEXT[],
    -- Entre reglas que chocan sobre el mismo ítem, gana la de prioridad más
    -- alta. Sin esto el orden sería el de inserción, que no es una regla.
    prioridad       INTEGER NOT NULL DEFAULT 1,
    aplica          BOOLEAN NOT NULL DEFAULT true,
    nota            TEXT,
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT,
    CHECK (efecto <> 'dias'    OR dias IS NOT NULL),
    CHECK (efecto <> 'depende' OR depende_de IS NOT NULL)
);

CREATE INDEX IF NOT EXISTS des_item_reglas_item_idx ON des_item_reglas (item, aplica);

COMMENT ON TABLE des_item_reglas IS
    'Qué le hace cada respuesta a cada ítem del catálogo (127). La condición '
    'está en des_item_regla_condiciones: todas las condiciones de una regla '
    'tienen que cumplirse para que la regla corra.';

-- Las condiciones de cada regla. Todas tienen que darse (es un Y, no un O):
-- para un O se escriben dos reglas.
CREATE TABLE IF NOT EXISTS des_item_regla_condiciones (
    regla    BIGINT NOT NULL REFERENCES des_item_reglas(id) ON DELETE CASCADE,
    pregunta TEXT NOT NULL,
    valor    TEXT NOT NULL,
    PRIMARY KEY (regla, pregunta, valor)
);

COMMENT ON TABLE des_item_regla_condiciones IS
    'Las respuestas que tienen que estar dadas para que una regla corra. '
    'Todas juntas (Y). Para un O, dos reglas con el mismo efecto.';

-- ─── 6. El camino calculado ─────────────────────────────────────────────────
--
-- En el motor de flujo el camino no se elige: sale de la matriz del flujograma
-- (es complejo si la fórmula es nueva O el material de empaque es nuevo; es
-- estándar si se tocan dos cosas sin que ninguna sea nueva; es simple si se
-- toca una sola). Se guarda en el proyecto porque los informes y los
-- indicadores lo necesitan, y porque recalcularlo en cada consulta esconde el
-- día en que la regla cambió.

ALTER TABLE des_proyectos
    ADD COLUMN IF NOT EXISTS camino_calculado TEXT;

COMMENT ON COLUMN des_proyectos.camino_calculado IS
    'Complejo, Estandar o Simple, deducido de las respuestas por el motor de '
    'flujo (127). Solo lo usan los proyectos con motor = flujo; en los de '
    'plantilla el camino es des_proyectos.tipo, que se eligió a mano.';
