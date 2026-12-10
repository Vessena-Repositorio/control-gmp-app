-- ============================================================================
-- El botón de retrabajo
-- ============================================================================
--
-- Claudia, 09/12/2026, puntos A.2 y B.3 del pedido de ajustes:
--
--   "Los ítems que pueden fallar y rehacerse llevan un botón de retrabajo. Al
--    activarlo, el ítem vuelve a correr la misma cantidad de días que tiene
--    asignada. No es un plazo aparte ni un porcentaje: se duplica la duración
--    y se corre el Gantt."
--
--   "Solicitud de muestras de fragancia -- se puede usar una vez.
--    Solicitud de muestras de material de empaque -- hasta dos veces.
--    Pruebas en máquina en Vessena -- una vez."
--
-- En la hoja escrita a mano dice al lado "si falló y se repite", que es
-- exactamente de lo que se trata: no es un atraso que haya que justificar con
-- un motivo de reprogramación, es que el ítem se volvió a hacer.
--
-- ─── Cuántas veces, y dónde ────────────────────────────────────────────────
--
-- El tope vive en la plantilla, no en el código: `retrabajos_max`. Cero
-- significa que ese ítem no lleva botón. El proyecto guarda cuántos lleva
-- usados, y el día que haya que permitir uno más se cambia el número desde
-- Plantillas.
--
-- Los dos ítems del empaque están en la CADENA, no en el camino, y solo en
-- las dos cadenas complejas (local e importada): la etiqueta simple no tiene
-- ni solicitud de muestras ni pruebas en máquina. Por eso el tope va también
-- en des_plantillas_empaque, y por eso B.3 aclara "que son los que tienen el
-- ítem".
--
-- ─── Lo que guarda el proyecto ─────────────────────────────────────────────
--
-- `retrabajos`     cuántas veces se rehizo: los días se multiplican por 1 + n.
-- `retrabajos_max` copiado de la plantilla al abrir, para que el botón sepa
--                  su tope sin volver a mirar la plantilla, y para que un
--                  cambio de plantilla no le saque el botón a un proyecto que
--                  ya lo estaba usando.
-- `dias_manual`    la duración puesta a mano (A.1, "cambiar su duración").
--                  NULL = la que dice la plantilla.
--
-- Las tres son del proyecto, no de la plantilla: dos proyectos del mismo
-- camino pueden tener uno un retrabajo y el otro no.

ALTER TABLE des_plantillas
    ADD COLUMN IF NOT EXISTS retrabajos_max INTEGER NOT NULL DEFAULT 0;
ALTER TABLE des_plantillas_empaque
    ADD COLUMN IF NOT EXISTS retrabajos_max INTEGER NOT NULL DEFAULT 0;
ALTER TABLE des_proyecto_etapas
    ADD COLUMN IF NOT EXISTS retrabajos     INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS retrabajos_max INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS dias_manual    INTEGER;

COMMENT ON COLUMN des_plantillas.retrabajos_max IS
    'Cuántas veces se puede rehacer este tema. 0 = no lleva botón de retrabajo. Cada retrabajo suma otra vez los días del tema.';
COMMENT ON COLUMN des_plantillas_empaque.retrabajos_max IS
    'Cuántas veces se puede rehacer este tema de la cadena de empaque. 0 = no lleva botón.';
COMMENT ON COLUMN des_proyecto_etapas.retrabajos IS
    'Cuántas veces se rehizo este tema en este proyecto. Los días valen dias × (1 + retrabajos).';
COMMENT ON COLUMN des_proyecto_etapas.retrabajos_max IS
    'El tope que tenía la plantilla el día que se abrió el proyecto.';
COMMENT ON COLUMN des_proyecto_etapas.dias_manual IS
    'Duración puesta a mano para este proyecto. NULL = la de la plantilla.';

-- ─── Los tres ítems que llevan botón ───────────────────────────────────────

UPDATE des_plantillas
   SET retrabajos_max = 1,
       actualizado_en = now(), actualizado_por = 'migración 124'
 WHERE tipo = 'Complejo' AND origen = 'local'
   AND etapa = 'Solicitud de muestras de fragancia';

UPDATE des_plantillas_empaque
   SET retrabajos_max = 2,
       actualizado_en = now(), actualizado_por = 'migración 124'
 WHERE tipo = 'complejo'
   AND etapa = 'Solicitud de muestras de material de empaque';

UPDATE des_plantillas_empaque
   SET retrabajos_max = 1,
       actualizado_en = now(), actualizado_por = 'migración 124'
 WHERE tipo = 'complejo'
   AND etapa = 'Pruebas en máquina en Vessena';
