-- ============================================================================
-- Temas que no siempre aplican, muestras de fragancia, y un nombre repetido
-- ============================================================================
--
-- Claudia, 03/12/2026:
--
--   · "tenemos que pedir tambien muestras de fragancia para formula, ese es
--      otro plazo"
--   · "no siempre aplica molde y no siempre aplica equipamiento"
--
-- Tres cosas, una migracion.
--
-- ─── 1. El nombre que se repetia ────────────────────────────────────────────
--
-- En el plan de un Complejo habia DOS temas llamados 'Solicitud de muestras':
-- el del material de empaque (que viene de la cadena de empaque, tabla
-- des_plantillas_empaque) y el que salio de partir 'Gestión muestras +
-- Cotizaciones MP/COMP', que son muestras de materia prima y componentes.
-- Mismo nombre, dos cosas distintas.
--
-- No es solo cosmetico: las dependencias se resuelven POR NOMBRE dentro del
-- bloque. Hoy funcionan porque los dos temas caen en bloques distintos, pero
-- es una trampa esperando a que alguien mueva uno de bloque.
--
-- Se renombra el de MP y componentes, identificado por donde esta -- el mismo
-- bloque que las cotizaciones de MP, que es su pareja de la fila compuesta --
-- y no por tipo y origen a mano. El de la cadena de empaque no se toca: vive
-- en otra tabla y ese nombre esta bien ahi.

ALTER TABLE des_plantillas
    ADD COLUMN IF NOT EXISTS opcional BOOLEAN NOT NULL DEFAULT false;

ALTER TABLE des_proyectos
    ADD COLUMN IF NOT EXISTS temas_excluidos TEXT[] NOT NULL DEFAULT '{}';

COMMENT ON COLUMN des_plantillas.opcional IS
    'El proyecto decide si lleva este tema. Se pregunta al abrirlo; si no lo lleva, no entra en el plan ni en la fecha.';
COMMENT ON COLUMN des_proyectos.temas_excluidos IS
    'Temas opcionales que este proyecto NO lleva. Se restan de la plantilla antes de calcular las fechas.';

UPDATE des_plantillas p
   SET etapa = 'Solicitud de muestras de MP y componentes',
       actualizado_en = now(),
       actualizado_por = 'migración 096'
 WHERE p.etapa = 'Solicitud de muestras'
   AND EXISTS (
       SELECT 1 FROM des_plantillas x
        WHERE x.tipo = p.tipo AND x.origen = p.origen AND x.bloque = p.bloque
          AND x.etapa = 'Cotizaciones de MP y componentes');

-- ─── 2. Equipamiento y moldes: opcionales ───────────────────────────────────
--
-- Hasta acá todo proyecto de su tipo nacia con los dos temas, y el unico
-- remedio era marcarlos "No aplica" despues, en la ficha: eso saca el tema del
-- semaforo pero no de la fecha, porque las fechas se escriben el dia de la
-- apertura. Si el tema no va, no tiene que estar.
--
-- Son opcionales, no borrados: la plantilla los sigue teniendo y cada proyecto
-- dice si los lleva. Un Complejo con envase nuevo lleva molde; el mismo
-- Complejo en un envase que ya existe, no.
--
-- 'Pruebas de empaque' NO entra acá: esa ya la maneja la seccion de material
-- de empaque (es_empaque, migraciones 092 y 094).

UPDATE des_plantillas
   SET opcional = true,
       actualizado_en = now(),
       actualizado_por = 'migración 096'
 WHERE etapa IN ('Equipamiento', 'Moldes y matricería')
   AND NOT opcional;

-- ─── 3. Muestras de fragancia ───────────────────────────────────────────────
--
-- Tema propio, con su plazo, donde hay formula que desarrollar: los dos
-- Complejos. El Estandar y el Simple no tienen 'Desarrollo de fórmula' -- el
-- Estandar parte de una formula que ya existe y el Simple es un cambio de
-- presentacion -- asi que no les corresponde.
--
-- OJO CON LOS 30 DIAS: es un numero que puse yo, no uno que vino de Claudia.
-- Ella dijo que la fragancia "es otro plazo" pero no cual. Treinta dias deja
-- el tema a la vista y no mueve la fecha de ningun proyecto (el bloque 1 del
-- Complejo dura 210 por la cadena formula → estabilidad → MSP, bastante mas
-- que esto), asi que es seguro ponerlo y corregirlo desde Plantillas.
--
-- Y arranca CON el tramo, sin esperar a nadie. Que el desarrollo de la formula
-- espere las muestras de fragancia seria lo logico, pero eso lo estaria
-- deduciendo yo, y encadenarlo le suma el plazo entero a todos los Complejos.
-- Si la formula las espera, se agrega la dependencia y se ve en el acto.

INSERT INTO des_plantillas (tipo, origen, orden, etapa, dias, bloque,
                            actualizado_en, actualizado_por)
SELECT f.tipo, f.origen,
       (SELECT max(q.orden) + 1 FROM des_plantillas q
         WHERE q.tipo = f.tipo AND q.origen = f.origen),
       'Solicitud de muestras de fragancia', 30, f.bloque, now(), 'migración 096'
  FROM des_plantillas f
 WHERE f.etapa = 'Desarrollo de fórmula'
   AND NOT EXISTS (
       SELECT 1 FROM des_plantillas x
        WHERE x.tipo = f.tipo AND x.origen = f.origen
          AND x.etapa = 'Solicitud de muestras de fragancia');

-- Los proyectos ya abiertos no se tocan: se llevaron su copia de etapas el dia
-- de la apertura y su fecha es un compromiso. Los que se abran de ahora en
-- adelante nacen con el tema de fragancia y con la pregunta de molde y
-- equipamiento.
