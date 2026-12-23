-- ─── Las puertas del árbol pasan a ser reglas con condiciones ─────────────
--
-- Claudia, 23/12/2026, probando el caso E: "respondo que es una modificación,
-- que se modifica el arte, y me vuelve a preguntar si el empaque primario es
-- nuevo... si ya dije que es modificación, ¿cómo va a ser nuevo? Tenemos que
-- preguntar antes si es flexible o rígido para que no pregunte si el primario
-- es nuevo".
--
-- Para deducir la pieza en una modificación hace falta mirar DOS respuestas a
-- la vez -- si es rígido o flexible, y qué se modifica -- y hoy no se puede:
-- `cierra_si` y `fija_si` son una regla por pregunta, con un solo padre. Y la
-- de `empaque_hay_secundario` ya está ocupada con la regla de la 158, la de
-- que un envase rígido siempre lleva etiqueta.
--
-- Así que las puertas dejan de ser columnas y pasan a ser reglas con
-- condiciones, igual que las de los temas: varias por pregunta, cada una con
-- varias condiciones que se cumplen todas juntas. Es el mismo patrón que ya se
-- lee en des_item_reglas, y por lo mismo: una pregunta puede tener dos motivos
-- distintos para cerrarse o para darse por contestada.
--
-- ─── Las columnas no se van ───────────────────────────────────────────────
--
-- Las tres puertas que ya existen (154, 158) siguen funcionando desde sus
-- columnas. El motor mira las dos cosas: la columna Y las reglas. Hacer las
-- dos cosas a la vez es lo que deja agregar lo nuevo sin reescribir lo que
-- anda, que en esta parte del árbol es lo que más caro sale.

CREATE TABLE IF NOT EXISTS des_pregunta_puertas (
    clave      TEXT PRIMARY KEY,
    pregunta   TEXT NOT NULL REFERENCES des_preguntas (clave) ON UPDATE CASCADE,
    -- 'cierra': no se muestra y no aporta respuesta.
    -- 'fija':   no se muestra y vale como contestada con `valor`.
    tipo       TEXT NOT NULL CHECK (tipo IN ('cierra', 'fija')),
    valor      TEXT,
    prioridad  INTEGER NOT NULL DEFAULT 1,
    aplica     BOOLEAN NOT NULL DEFAULT true,
    nota       TEXT,
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT,
    CHECK (tipo <> 'fija' OR valor IS NOT NULL)
);

COMMENT ON TABLE des_pregunta_puertas IS
    'Las puertas del arbol como reglas (172): varias por pregunta, cada una con varias condiciones. Generaliza cierra_si y fija_si, que son una sola y con un solo padre. Las columnas siguen valiendo: el motor mira las dos cosas.';

CREATE TABLE IF NOT EXISTS des_pregunta_puerta_condiciones (
    puerta   TEXT NOT NULL REFERENCES des_pregunta_puertas (clave) ON DELETE CASCADE ON UPDATE CASCADE,
    pregunta TEXT NOT NULL,
    valor    TEXT NOT NULL,
    PRIMARY KEY (puerta, pregunta, valor)
);

COMMENT ON TABLE des_pregunta_puerta_condiciones IS
    'Las respuestas que tienen que estar dadas para que la puerta corra. Todas juntas (Y). Para un O, dos puertas.';

CREATE INDEX IF NOT EXISTS des_pregunta_puertas_preg_idx
    ON des_pregunta_puertas (pregunta, aplica);
