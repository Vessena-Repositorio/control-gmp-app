-- ============================================================================
-- DESARROLLOS E INNOVACIONES — seguimiento de proyectos de producto nuevo
-- ============================================================================
--
-- Sale del Comite del 20/11/2026 y del panel de tiempos y responsabilidades
-- (Z:\15-DESARROLLO 2026). El diagnostico fue que de 18 proyectos ingresados
-- en 2026 hubo 100 reprogramaciones, y que ningun desvio vino del desarrollo
-- tecnico: vinieron de compra, arte, linea de envasado y definiciones
-- comerciales.
--
-- La causa de fondo: cuatro de las seis combinaciones de tipo y origen tenian
-- un plazo total MENOR que el lead time de la etiqueta. No se podian cumplir
-- ni con ejecucion perfecta. Por eso acá la fecha objetivo no se carga a mano:
-- se calcula desde la clasificacion, y querer otra fecha obliga a escribir una
-- justificacion que queda guardada como excepcion desde el dia uno.
--
-- Las reglas del calculo -plazos, cadenas, hitos, tareas por fase- viven en
-- server/lib/desarrollos-reglas.js, no acá: son politica del proceso y tienen
-- que poder revisarse en un diff. La base guarda lo que paso, no como se
-- calcula.

-- ─── Proyectos ──────────────────────────────────────────────────────────────
--
-- `fecha_objetivo` es la que salio del calculo el dia de la apertura y no se
-- toca nunca mas: es contra ella que se mide el cumplimiento. `fecha_objetivo_actual`
-- es la vigente, la que se mueve con cada reprogramacion. Tener las dos es lo
-- que permite decir "se lanzo en 4,1 meses contra un plan de 3" en vez de
-- "se lanzo en fecha", que es lo que pasaba cuando la fecha se reescribia.
CREATE TABLE IF NOT EXISTS des_proyectos (
    id                BIGSERIAL PRIMARY KEY,
    nombre            TEXT NOT NULL,
    marca             TEXT,

    -- Clasificacion: de acá sale el plazo y con el la fecha objetivo.
    tipo              TEXT CHECK (tipo IN ('Complejo', 'Estandar', 'Simple')),
    origen            TEXT CHECK (origen IN ('local', 'importado')),
    maquila           BOOLEAN NOT NULL DEFAULT false,   -- el arte lo da el cliente
    varia_activo      BOOLEAN NOT NULL DEFAULT false,   -- Estandar: ¿lleva estabilidad?

    fecha_ingreso     DATE,
    fecha_objetivo    DATE,          -- calculada en la apertura, no se toca
    fecha_objetivo_actual DATE,      -- la vigente, se mueve con las reprogramaciones
    excepcion_motivo  TEXT,          -- si la fecha no es la calculada, por que

    linea             TEXT,
    estado            TEXT NOT NULL DEFAULT 'Solicitud'
                      CHECK (estado IN ('Solicitud', 'Desarrollo', 'Lanzamiento',
                                        'Cumplido', 'En pausa', 'En carpeta',
                                        'Discontinuado')),
    fecha_lanzamiento DATE,          -- cuando se cumplio de verdad

    -- Requisito de apertura: sin esto Comercial no definio contra que se
    -- trabaja, y el proyecto no recibe fecha. Cuatro proyectos de 2026
    -- llegaron hasta sensoriales sin precio definido.
    precio_posicion   TEXT,
    costo_objetivo    TEXT,
    forecast          TEXT,

    notas             TEXT,
    creado_en         TIMESTAMPTZ NOT NULL DEFAULT now(),
    creado_por        TEXT,
    creado_por_id     BIGINT REFERENCES usuarios (id),
    actualizado_en    TIMESTAMPTZ NOT NULL DEFAULT now(),
    actualizado_por   TEXT
);

-- La lista se ordena por fecha objetivo vigente, y la carga por linea agrupa
-- los activos de cada linea.
CREATE INDEX IF NOT EXISTS des_proyectos_fecha_idx ON des_proyectos (fecha_objetivo_actual);
CREATE INDEX IF NOT EXISTS des_proyectos_linea_idx ON des_proyectos (linea, fecha_objetivo_actual);
CREATE INDEX IF NOT EXISTS des_proyectos_estado_idx ON des_proyectos (estado);

-- ─── Tareas ─────────────────────────────────────────────────────────────────
--
-- Se crean solas al abrir el proyecto, segun el tipo: un Simple no lleva
-- desarrollo de formula, estabilidad ni molde, y un Estandar lleva estabilidad
-- solo si varia el activo.
--
-- `clave` identifica a la tarea dentro del catalogo de reglas, asi que si
-- mañana se agrega un entregable al proceso, los proyectos viejos no se
-- rompen: les falta esa clave y nada mas.
--
-- Los responsables se guardan como claves de ROL, no como nombres de persona:
-- cuando alguien cambia de puesto no hay que reescribir la historia de todos
-- los proyectos. Que persona ocupa cada rol vive en des_roles.
CREATE TABLE IF NOT EXISTS des_tareas (
    id            BIGSERIAL PRIMARY KEY,
    proyecto_id   BIGINT NOT NULL REFERENCES des_proyectos (id) ON DELETE CASCADE,
    clave         TEXT NOT NULL,
    fase          TEXT NOT NULL,
    orden         INTEGER NOT NULL DEFAULT 0,
    titulo        TEXT NOT NULL,
    responsables  TEXT[] NOT NULL DEFAULT '{}',   -- claves de rol que ejecutan (R)
    aprobadores   TEXT[] NOT NULL DEFAULT '{}',   -- claves de rol que aprueban (A)
    estado        TEXT NOT NULL DEFAULT 'pendiente'
                  CHECK (estado IN ('pendiente', 'hecha', 'no_aplica')),
    fecha_limite  DATE,
    fecha_hecha   DATE,
    comentario    TEXT,
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT,
    UNIQUE (proyecto_id, clave)
);

CREATE INDEX IF NOT EXISTS des_tareas_proyecto_idx ON des_tareas (proyecto_id, orden);
-- "Por responsable" pide todas las pendientes de un rol, de todos los proyectos.
CREATE INDEX IF NOT EXISTS des_tareas_resp_idx ON des_tareas USING GIN (responsables);

-- ─── Reprogramaciones ───────────────────────────────────────────────────────
--
-- El motivo es obligatorio y sale de una lista cerrada. Con texto libre, las
-- 100 reprogramaciones de 2026 no se pudieron agrupar por causa, que era
-- justamente la pregunta: ¿que es lo que nos atrasa?
--
-- Solo se inserta. Una reprogramacion corregida despues seria reescribir la
-- historia, que es lo que este registro viene a impedir.
CREATE TABLE IF NOT EXISTS des_reprogramaciones (
    id             BIGSERIAL PRIMARY KEY,
    proyecto_id    BIGINT NOT NULL REFERENCES des_proyectos (id) ON DELETE CASCADE,
    fecha_anterior DATE,
    fecha_nueva    DATE NOT NULL,
    dias           INTEGER,
    motivo         TEXT NOT NULL,
    detalle        TEXT,
    usuario        TEXT,
    usuario_id     BIGINT REFERENCES usuarios (id),
    creado_en      TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS des_reprog_proyecto_idx ON des_reprogramaciones (proyecto_id, creado_en DESC);
CREATE INDEX IF NOT EXISTS des_reprog_motivo_idx ON des_reprogramaciones (motivo);

-- ─── Decisiones ─────────────────────────────────────────────────────────────
--
-- Registro aparte de los proyectos, porque los atrasos no vienen solo de
-- trabajo sin hacer sino de decisiones sin tomar. Una decision puede trabar a
-- varios proyectos a la vez -- el molde de envase trabo tres -- y por eso el
-- vinculo es una tabla aparte y no una columna.
--
-- Sin fecha tope una decision se arrastra de reunion en reunion, asi que la
-- columna es NOT NULL.
CREATE TABLE IF NOT EXISTS des_decisiones (
    id              BIGSERIAL PRIMARY KEY,
    que             TEXT NOT NULL,
    tipo            TEXT NOT NULL,
    quien_decide    TEXT NOT NULL,
    pendiente_desde DATE NOT NULL,
    fecha_tope      DATE NOT NULL,
    estado          TEXT NOT NULL DEFAULT 'pendiente'
                    CHECK (estado IN ('pendiente', 'tomada', 'escalada')),
    resultado       TEXT,
    resuelta_en     DATE,
    creado_en       TIMESTAMPTZ NOT NULL DEFAULT now(),
    creado_por      TEXT,
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT
);

CREATE INDEX IF NOT EXISTS des_decisiones_tope_idx ON des_decisiones (estado, fecha_tope);

CREATE TABLE IF NOT EXISTS des_decision_proyectos (
    decision_id BIGINT NOT NULL REFERENCES des_decisiones (id) ON DELETE CASCADE,
    proyecto_id BIGINT NOT NULL REFERENCES des_proyectos (id) ON DELETE CASCADE,
    PRIMARY KEY (decision_id, proyecto_id)
);

CREATE INDEX IF NOT EXISTS des_decision_proy_idx ON des_decision_proyectos (proyecto_id);

-- ─── Componentes compartidos ────────────────────────────────────────────────
--
-- El molde de envase frenaba tres proyectos y cada uno reportaba su atraso por
-- separado, asi que una causa aparecia como tres problemas distintos. Acá la
-- causa es una fila con un responsable y una fecha, y los proyectos cuelgan de
-- ella.
CREATE TABLE IF NOT EXISTS des_componentes (
    id            BIGSERIAL PRIMARY KEY,
    nombre        TEXT NOT NULL,
    descripcion   TEXT,
    responsable   TEXT,                      -- clave de rol
    fecha_compromiso DATE,
    estado        TEXT NOT NULL DEFAULT 'pendiente'
                  CHECK (estado IN ('pendiente', 'resuelto')),
    creado_en     TIMESTAMPTZ NOT NULL DEFAULT now(),
    creado_por    TEXT
);

CREATE TABLE IF NOT EXISTS des_componente_proyectos (
    componente_id BIGINT NOT NULL REFERENCES des_componentes (id) ON DELETE CASCADE,
    proyecto_id   BIGINT NOT NULL REFERENCES des_proyectos (id) ON DELETE CASCADE,
    PRIMARY KEY (componente_id, proyecto_id)
);

CREATE INDEX IF NOT EXISTS des_componente_proy_idx ON des_componente_proyectos (proyecto_id);

-- ─── Roles ──────────────────────────────────────────────────────────────────
--
-- Que persona ocupa cada rol del proceso. Va en la base y no en el codigo por
-- dos razones: la gente cambia de puesto sin que haya que desplegar, y el
-- repositorio es publico, asi que los nombres del personal no se escriben acá.
--
-- Las tareas guardan la clave del rol; esta tabla dice quien es hoy. Si el rol
-- no tiene usuario asignado la app igual funciona: muestra el titulo del rol.
CREATE TABLE IF NOT EXISTS des_roles (
    clave      TEXT PRIMARY KEY,
    titulo     TEXT NOT NULL,
    orden      INTEGER NOT NULL DEFAULT 0,
    usuario_id BIGINT REFERENCES usuarios (id),
    nombre     TEXT          -- por si la persona no tiene usuario en el portal
);

INSERT INTO des_roles (clave, titulo, orden) VALUES
    ('lider_desarrollo', 'Líder de Desarrollo', 1),
    ('comercial',        'Gerencia de Ventas', 2),
    ('calidad',          'Gerencia de Calidad', 3),
    ('control_calidad',  'Control de Calidad', 4),
    ('aseguramiento',    'Aseguramiento de Calidad', 5),
    ('compras',          'Jefatura de Compras', 6),
    ('finanzas',         'Gerencia de Finanzas', 7),
    ('ingenieria',       'Gerencia de Ingeniería y Producción', 8),
    ('operaciones',      'Gerencia de Operaciones', 9),
    ('planificacion',    'Jefatura de Planificación', 10)
ON CONFLICT (clave) DO NOTHING;

-- ─── Actividad ──────────────────────────────────────────────────────────────
-- Quien hizo que y cuando. Lo mismo que tienen los demas modulos.
CREATE TABLE IF NOT EXISTS des_actividad (
    id          BIGSERIAL PRIMARY KEY,
    proyecto_id BIGINT REFERENCES des_proyectos (id) ON DELETE CASCADE,
    accion      TEXT NOT NULL,
    detalle     TEXT,
    usuario     TEXT,
    usuario_id  BIGINT REFERENCES usuarios (id),
    creado_en   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS des_actividad_proyecto_idx ON des_actividad (proyecto_id, creado_en DESC);
