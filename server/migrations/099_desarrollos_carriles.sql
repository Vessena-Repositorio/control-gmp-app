-- ============================================================================
-- Dos carriles: lo que es fórmula y lo que es arte y empaque
-- ============================================================================
--
-- Claudia, 04/12/2026, mirando el plan:
--
--   "esta como entreverado, osea todo lo que es formula es formula: muestras
--    de mp y fragancia, sensorial, estabilidad, msp, especificaciones. Todo lo
--    que es arte es dimensional, diseño, pruebas de material de empaque. Se
--    entiende la logica"
--
-- Y tiene razon: entreverado es exactamente la palabra. El plan se agrupaba
-- por TRAMO, que es una cosa del calculo -- "esto corre junto con aquello" --
-- y no una cosa del proceso. Adentro del tramo 1 de un Complejo conviven trece
-- temas de dos trabajos distintos, ordenados por fecha de arranque, asi que la
-- formula y el arte quedan intercalados renglon por renglon. Para leerlo hay
-- que ir separandolos con la vista, que es justo lo que una pantalla tendria
-- que ahorrar.
--
-- El carril no cambia NINGUNA fecha: es una etiqueta para agrupar. El calculo
-- sigue siendo el de siempre (tramos en serie, temas en paralelo adentro, y
-- las dependencias resolviendo el desfase).
--
-- ─── Lo que Claudia nombro y lo que puse yo ────────────────────────────────
--
-- De FORMULA ella nombro: muestras de MP, muestras de fragancia, sensorial,
-- estabilidad, MSP y especificaciones. Agrego por leer sus mismas palabras en
-- los caminos que no son el Complejo: 'Estabilidad de materia prima' y
-- 'Registro MSP' del Simple son esa estabilidad y ese MSP con otro nombre.
--
-- De ARTE Y EMPAQUE nombro: dimensional, diseño y pruebas de material de
-- empaque. Agrego la cadena entera de la seccion de empaque -- muestras,
-- pruebas en maquina, clise, produccion, embarque -- porque es el mismo
-- trabajo partido en pasos, y las dos compras de material de empaque, que
-- dicen en el nombre lo que son.
--
-- Todo lo demas queda en COMUN, que es el default de la columna, y ahi es
-- donde hace falta que ella mire. Son: la solicitud al Comite, el equipamiento
-- y los moldes, el alta Idempiere, las cotizaciones, el costeo, la compra de
-- materia prima, la compra de producto terminado, el alta del plan de
-- produccion, la liberacion y los datos logisticos. Ninguno de esos lo nombro,
-- y varios podrian ser de un tercer carril -- el envase y el equipamiento no
-- son ni formula ni arte -- pero inventarselo seria yo.

ALTER TABLE des_plantillas
    ADD COLUMN IF NOT EXISTS carril TEXT NOT NULL DEFAULT 'Común';
ALTER TABLE des_plantillas_empaque
    ADD COLUMN IF NOT EXISTS carril TEXT NOT NULL DEFAULT 'Común';
ALTER TABLE des_proyecto_etapas
    ADD COLUMN IF NOT EXISTS carril TEXT NOT NULL DEFAULT 'Común';

COMMENT ON COLUMN des_plantillas.carril IS
    'De qué trabajo es el tema: Fórmula, Arte y empaque, Común. Solo agrupa; no entra en el cálculo de fechas.';

-- ─── El tema que mezclaba dos carriles en una sola fila ────────────────────
--
-- 'Ensayos, especificaciones y datos logísticos' (Complejo) junta las
-- especificaciones -- que Claudia puso en formula -- con los datos logisticos,
-- que no son ni una cosa ni la otra. Se parte igual que las compuestas de la
-- 087: la fila existente se queda con lo primero y lo demas entra como fila
-- nueva del mismo bloque, copiando los dias.
--
-- Copiar los 90 dias a las dos es a proposito y NO cambia ninguna fecha: el
-- bloque dura lo que su etapa mas larga y las dos quedan iguales. Cuanto lleva
-- cada una por separado no lo sabe nadie todavia; repartirlo a ojo seria
-- inventar. Se corrige desde la pantalla Plantillas.

UPDATE des_plantillas
   SET etapa = 'Ensayos y especificaciones',
       actualizado_en = now(), actualizado_por = 'migración 099'
 WHERE etapa = 'Ensayos, especificaciones y datos logísticos';

INSERT INTO des_plantillas (tipo, origen, orden, etapa, dias, bloque,
                            actualizado_en, actualizado_por)
SELECT f.tipo, f.origen,
       (SELECT max(q.orden) + 1 FROM des_plantillas q
         WHERE q.tipo = f.tipo AND q.origen = f.origen),
       'Datos logísticos', f.dias, f.bloque, now(), 'migración 099'
  FROM des_plantillas f
 WHERE f.tipo = 'Complejo' AND f.etapa = 'Ensayos y especificaciones'
   AND NOT EXISTS (SELECT 1 FROM des_plantillas x
                    WHERE x.tipo = f.tipo AND x.origen = f.origen
                      AND x.etapa = 'Datos logísticos');

-- ─── Los carriles ───────────────────────────────────────────────────────────

DO $$
DECLARE
    formula TEXT[] := ARRAY[
        'Desarrollo de fórmula',
        'Solicitud de muestras de MP y componentes',
        'Solicitud de muestras de fragancia',
        'Pruebas sensoriales',
        'Estabilidad de fórmula',
        'Habilitación MSP',
        'Ensayos y especificaciones',
        'Ensayos, especificaciones e informe estabilidad',
        -- Los mismos temas del Simple, con otro nombre.
        'Estabilidad de materia prima',
        'Registro MSP'];
    arte TEXT[] := ARRAY[
        'Material de empaque',
        'Pruebas de empaque',
        'Compra de material de empaque',
        'Compras material empaque',
        -- La cadena de la seccion de empaque, que al abrir el proyecto se
        -- copia adentro de des_proyecto_etapas con estos mismos nombres.
        'Diseño del arte',
        'Tipo de material y dimensional',
        'Solicitud de muestras',
        'Pruebas en máquina en Vessena',
        'Clisé',
        'Producción del empaque',
        'Embarque'];
BEGIN
    UPDATE des_plantillas SET carril = 'Fórmula' WHERE etapa = ANY (formula);
    UPDATE des_plantillas SET carril = 'Arte y empaque' WHERE etapa = ANY (arte);

    -- La cadena entera es de empaque, tema por tema.
    UPDATE des_plantillas_empaque SET carril = 'Arte y empaque';

    -- Los proyectos ya abiertos: la etiqueta se les pone por nombre, que es lo
    -- unico que los liga a la plantilla. No les mueve ninguna fecha; solo hace
    -- que su plan se pueda leer agrupado igual que el de los nuevos.
    UPDATE des_proyecto_etapas SET carril = 'Fórmula' WHERE etapa = ANY (formula);
    UPDATE des_proyecto_etapas SET carril = 'Arte y empaque' WHERE etapa = ANY (arte);
END $$;

-- OJO con 'Solicitud de muestras': ese nombre lo usan DOS temas distintos. El
-- de la cadena de empaque (muestras del material impreso) y el del Estandar,
-- que salio de partir "Material empaque + Habilitación MSP + Solicitud
-- muestras" y no sabemos si son muestras de materia prima o de empaque. En el
-- Complejo el de materia prima ya se renombro (096), asi que ahi no hay lio;
-- en el Estandar este UPDATE lo manda a 'Arte y empaque' por el nombre. Si en
-- realidad es de materia prima, hay que renombrarlo y cambiarle el carril --
-- es una pregunta para Claudia, no algo que se deduzca.
