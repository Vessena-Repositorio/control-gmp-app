-- ============================================================================
-- La cotización son dos: la materia prima y los componentes
-- ============================================================================
--
-- Claudia, 04/12/2026:
--
--   "separar cotizacion de MP de cotizacion de componentes. Tiempos:
--    cotizacion de mp empieza cuando empieza la formula, cotizacion de
--    componentes empieza cuando empieza solicitud de muestras de material de
--    empaque (aclarar que es materia de empaque)"
--
-- 'Cotizaciones de MP y componentes' venia de partir la compuesta 'Gestión
-- muestras + Cotizaciones MP/COMP' de la planilla (087). Junta dos pedidos que
-- arrancan en momentos distintos: la materia prima se cotiza cuando hay
-- formula, y los componentes cuando se piden las muestras del material
-- impreso. Mientras fueran una sola fila, una de las dos fechas tenia que
-- estar mal.
--
-- Se parte como todas las compuestas: la fila que existe se queda con lo
-- primero y lo demas entra como fila nueva del mismo tramo, copiando los dias.
-- Cuanto lleva cada una por separado no lo dijo nadie; repartirlo a ojo seria
-- inventar. Se corrige desde Plantillas.
--
-- ─── La aclaración, que ademas arregla un choque de nombres ─────────────────
--
-- 'Solicitud de muestras' de la cadena del empaque pasa a llamarse 'Solicitud
-- de muestras de material de empaque'. Es la aclaracion que pidio ella, y
-- resuelve algo que estaba roto en silencio:
--
-- El Estandar tiene su propio tema 'Solicitud de muestras', que salio de
-- partir "Material empaque + Habilitación MSP + Solicitud muestras" y del que
-- todavia no se sabe si son muestras de materia prima o de empaque. El
-- Estandar tambien tiene 'Material de empaque', asi que un Estandar LOCAL que
-- elija variante de empaque recibe la cadena adentro del mismo tramo -- y ahi
-- quedaban DOS temas con el mismo nombre en el mismo tramo. El motor los
-- indexa por nombre, asi que uno tapaba al otro y las dependencias podian
-- resolverse contra el equivocado. Con el nombre nuevo no se pisan.
--
-- Queda igual la pregunta de que son las muestras del Estandar: hoy su tema
-- sigue llamandose 'Solicitud de muestras' y con carril 'Arte y empaque' por
-- el nombre. Eso lo tiene que decir Claudia.
--
-- ─── Lo que mueve ──────────────────────────────────────────────────────────
--
-- Ninguna fecha objetivo. En el Complejo las dos cotizaciones caen adentro del
-- tramo 1, que sigue durando lo mismo (240 local, 285 importado) porque lo
-- manda la formula y la cadena del empaque. Lo que cambia es CUANDO se pide
-- cada una, que es justo lo que no se podia leer antes.
--
-- En el Simple no cambia nada: no desarrolla formula y su cadena de empaque es
-- simple -- "solo es arte, porque el dimensional ya esta" -- asi que no tiene
-- ni formula ni solicitud de muestras de empaque con que arrancar. Las dos
-- cotizaciones se quedan donde estaban, sin relacion. Si alguna vez hace falta,
-- se les pone desde Plantillas.

-- ─── 1. El nombre claro ────────────────────────────────────────────────────

UPDATE des_plantillas_empaque
   SET etapa = 'Solicitud de muestras de material de empaque',
       actualizado_en = now(), actualizado_por = 'migración 103'
 WHERE etapa = 'Solicitud de muestras';

-- Lo que la apuntaba por el nombre viejo, en la misma cadena.
UPDATE des_plantillas_empaque
   SET depende_de = array_replace(depende_de, 'Solicitud de muestras',
                                  'Solicitud de muestras de material de empaque'),
       actualizado_en = now(), actualizado_por = 'migración 103'
 WHERE 'Solicitud de muestras' = ANY (depende_de);

UPDATE des_plantillas_empaque
   SET termina_con = 'Solicitud de muestras de material de empaque',
       actualizado_en = now(), actualizado_por = 'migración 103'
 WHERE termina_con = 'Solicitud de muestras';

UPDATE des_plantillas_empaque
   SET empieza_con = 'Solicitud de muestras de material de empaque',
       actualizado_en = now(), actualizado_por = 'migración 103'
 WHERE empieza_con = 'Solicitud de muestras';

-- ─── 2. La cotización, partida en dos ──────────────────────────────────────

UPDATE des_plantillas
   SET etapa = 'Cotización de materia prima',
       actualizado_en = now(), actualizado_por = 'migración 103'
 WHERE etapa = 'Cotizaciones de MP y componentes';

INSERT INTO des_plantillas (tipo, origen, orden, etapa, dias, bloque, carril,
                            empieza_con, actualizado_en, actualizado_por)
SELECT f.tipo, f.origen,
       (SELECT max(q.orden) + 1 FROM des_plantillas q
         WHERE q.tipo = f.tipo AND q.origen = f.origen),
       'Cotización de componentes', f.dias, f.bloque, f.carril,
       'Solicitud de muestras de material de empaque', now(), 'migración 103'
  FROM des_plantillas f
 WHERE f.etapa = 'Cotización de materia prima'
   AND NOT EXISTS (SELECT 1 FROM des_plantillas x
                    WHERE x.tipo = f.tipo AND x.origen = f.origen
                      AND x.etapa = 'Cotización de componentes');

-- La de materia prima arranca con la fórmula. En el Complejo ya lo traia de la
-- 102 y el rename se lo lleva; se escribe igual para que la regla quede dicha
-- en un solo lugar y no dependa de que una migracion anterior la haya puesto.
UPDATE des_plantillas p
   SET empieza_con = 'Desarrollo de fórmula',
       actualizado_en = now(), actualizado_por = 'migración 103'
 WHERE p.etapa = 'Cotización de materia prima'
   AND EXISTS (SELECT 1 FROM des_plantillas f
                WHERE f.tipo = p.tipo AND f.origen = p.origen
                  AND f.etapa = 'Desarrollo de fórmula');
