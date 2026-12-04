-- ============================================================================
-- Los datos logísticos son 15 días, y las muestras son solo de materia prima
-- ============================================================================
--
-- Claudia, 04/12/2026:
--
--   "datos logisticos demora 15 dias, solicitud de muestras de MP y
--    componentes es solo solicitud de muestras de MP"
--
-- ─── 1. Los 90 dias que faltaba confirmar ──────────────────────────────────
--
-- 'Datos logísticos' tenia 90 dias y nadie habia dicho que valia. Venian de la
-- compuesta 'Ensayos, especificaciones y datos logísticos' de la planilla
-- (086), que valia 90 enteros; al partirla (099) copie los 90 a las dos
-- mitades a proposito, porque repartirlos a ojo era inventar. Despues las
-- especificaciones bajaron a 15 (100) y los 90 quedaron solos sosteniendo el
-- tramo 2 del Complejo. Ahora se sabe: son 15 tambien.
--
-- Y eso ACORTA EL COMPLEJO 75 DIAS, que es lo que hay que mirar:
--
--   Complejo local      360 → 285 dias   (9,4 meses; el Comite dice 11)
--   Complejo importado  405 → 330 dias   (10,8 meses; el Comite dice 13)
--
-- El tramo 2 duraba 90 porque lo mandaban estos datos logisticos. Sin ellos,
-- lo mas largo que le queda son las especificaciones y el alta Idempiere: 15.
-- Los otros caminos no tienen el tema -- la compuesta era solo del Complejo --
-- asi que no se mueven.
--
-- Los dos numeros nuevos se apartan del plazo del Comite mas de un mes, y la
-- pantalla lo va a decir en vez de elegir uno por su cuenta. Es la misma
-- conversacion que abrio la 102, ahora con mas distancia.
--
-- ─── 2. El nombre, que decia mas de lo que era ─────────────────────────────
--
-- 'Solicitud de muestras de MP y componentes' salio de partir 'Gestión
-- muestras + Cotizaciones MP/COMP' (087) y de desambiguar un nombre repetido
-- (096). El "y componentes" lo puse yo, por simetria con la cotizacion que
-- venia en la misma compuesta. No era: las muestras son solo de materia prima.
-- Las de los componentes son las del material de empaque, que ya tienen su
-- tema en la cadena con ese nombre desde la 103.
--
-- Es solo el nombre: ni los dias ni el tramo ni las relaciones cambian. Se
-- renombra tambien la dependencia del desarrollo de formula, que la apunta.
--
-- Los proyectos ya abiertos se quedan con el nombre que tenian: su plan es una
-- copia del dia de la apertura y no se reescribe. Es la misma regla de siempre.

-- ─── Los datos logísticos ───────────────────────────────────────────────────

UPDATE des_plantillas
   SET dias = 15,
       actualizado_en = now(), actualizado_por = 'migración 104'
 WHERE etapa = 'Datos logísticos'
   AND dias <> 15;

-- ─── Las muestras ───────────────────────────────────────────────────────────

UPDATE des_plantillas
   SET etapa = 'Solicitud de muestras de MP',
       actualizado_en = now(), actualizado_por = 'migración 104'
 WHERE etapa = 'Solicitud de muestras de MP y componentes';

UPDATE des_plantillas
   SET depende_de = array_replace(depende_de, 'Solicitud de muestras de MP y componentes',
                                  'Solicitud de muestras de MP'),
       actualizado_en = now(), actualizado_por = 'migración 104'
 WHERE 'Solicitud de muestras de MP y componentes' = ANY (depende_de);

UPDATE des_plantillas
   SET empieza_con = 'Solicitud de muestras de MP',
       actualizado_en = now(), actualizado_por = 'migración 104'
 WHERE empieza_con = 'Solicitud de muestras de MP y componentes';

UPDATE des_plantillas
   SET termina_con = 'Solicitud de muestras de MP',
       actualizado_en = now(), actualizado_por = 'migración 104'
 WHERE termina_con = 'Solicitud de muestras de MP y componentes';
