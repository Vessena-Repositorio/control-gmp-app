-- ============================================================================
-- Reglas que dependen de la variante de empaque, no del tipo de producto
-- ============================================================================
--
-- Claudia, 04/12/2026:
--
--   "si el producto es local, el empaque es simple pero importado en un
--    producto complejo, el costeo debe iniciar cuando iniciamos el diseño del
--    arte"
--
-- Esta no entra en ningun lado de lo que hay. La plantilla del camino es una
-- por TIPO x ORIGEN del producto -- Complejo local es una sola fila por tema --
-- y la variante de empaque la elige CADA PROYECTO al abrirse. Dos Complejos
-- locales, uno con etiqueta simple importada y otro con etiqueta compleja
-- local, comparten la misma plantilla y tienen que costear en momentos
-- distintos.
--
-- Hoy el costeo arranca cuando cierra el desarrollo de formula (102), que en
-- un Complejo local es el dia 90 del tramo. Con etiqueta simple importada tiene
-- que arrancar con el diseño del arte, que es el dia 0: antes, no despues. Por
-- eso no alcanza con agregarle `empieza_con` -- de las dos fechas gana la mas
-- tardia, asi que el 90 seguiria mandando -- y hay que SACARLE la dependencia
-- de la formula en ese caso y solo en ese.
--
-- ─── Por qué una tabla y no un `if` ────────────────────────────────────────
--
-- Se podria escribir la condicion en el codigo: "si tipo Complejo y origen
-- local y empaque simple importado, entonces el costeo...". Serian seis lineas
-- y andaria hoy. Pero en una sola tarde entraron diez reglas de plazos, y cada
-- una que se escribio como dato -- los dias, los carriles, las tres relaciones
-- -- se corrige desde la pantalla, mientras que cada una que estuvo en un .js
-- hubo que desplegarla. Esta es la primera regla CONDICIONAL; no va a ser la
-- ultima.
--
-- La tabla dice: "cuando el empaque es esta variante, este tema del camino se
-- comporta asi". Las columnas en NULL no cambian nada; `depende_de = '{}'`
-- borra las dependencias, que es distinto de NULL (no tocar).
--
-- ─── Lo que mueve ──────────────────────────────────────────────────────────
--
-- Ninguna fecha objetivo. El costeo son 14 dias y pasa del dia 90 al dia 0 del
-- tramo 1, que dura 300 por el equipamiento: entra holgado en los dos casos. Lo
-- que cambia es CUANDO se hace, que es lo que ella pidio.
--
-- Y OJO: un Complejo local con etiqueta simple importada tampoco tiene
-- 'Pruebas en máquina en Vessena' -- la cadena simple "solo es arte, porque el
-- dimensional ya esta" -- asi que el compromiso del molde (106) se queda sin
-- con que compararse y la app lo va a mostrar "sin controlar". Es correcto: no
-- hay prueba en maquina que esperar.

CREATE TABLE IF NOT EXISTS des_plantillas_variante (
    id      BIGSERIAL PRIMARY KEY,
    -- El camino del producto al que se le aplica.
    tipo    TEXT NOT NULL CHECK (tipo IN ('Complejo', 'Estandar', 'Simple')),
    origen  TEXT NOT NULL CHECK (origen IN ('local', 'importado')),
    -- La variante de empaque que dispara la regla.
    empaque_tipo   TEXT NOT NULL CHECK (empaque_tipo IN ('simple', 'complejo')),
    empaque_origen TEXT NOT NULL CHECK (empaque_origen IN ('local', 'importado')),
    -- El tema del camino que cambia.
    etapa   TEXT NOT NULL,
    -- Lo que se le cambia. NULL = no se toca.
    dias        INTEGER CHECK (dias IS NULL OR dias >= 0),
    bloque      INTEGER CHECK (bloque IS NULL OR bloque >= 0),
    offset_dias INTEGER CHECK (offset_dias IS NULL OR offset_dias >= 0),
    -- '{}' borra las dependencias; NULL las deja como estan.
    depende_de  TEXT[],
    empieza_con TEXT,
    termina_con TEXT,
    pronto_para TEXT,
    -- Por qué, en palabras, para que se pueda leer en la pantalla.
    nota    TEXT,
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT,
    UNIQUE (tipo, origen, empaque_tipo, empaque_origen, etapa)
);

CREATE INDEX IF NOT EXISTS des_plant_variante_idx
    ON des_plantillas_variante (tipo, origen, empaque_tipo, empaque_origen);

COMMENT ON TABLE des_plantillas_variante IS
    'Reglas que dependen de la variante de empaque que eligió el proyecto, no del tipo de producto. Se aplican sobre la plantilla del camino antes de calcular las fechas.';

INSERT INTO des_plantillas_variante
    (tipo, origen, empaque_tipo, empaque_origen, etapa,
     depende_de, empieza_con, nota, actualizado_en, actualizado_por)
VALUES
    ('Complejo', 'local', 'simple', 'importado', 'Costeo',
     '{}', 'Diseño del arte',
     'Con etiqueta simple importada el costeo arranca con el diseño del arte y no cuando cierra la fórmula: hay que costear el empaque importado desde el principio (Claudia, 04/12/2026).',
     now(), 'migración 107')
ON CONFLICT (tipo, origen, empaque_tipo, empaque_origen, etapa) DO NOTHING;
