-- ============================================================================
-- Las muestras son hitos del desarrollo de fórmula, y la fórmula las espera
-- ============================================================================
--
-- Claudia, 04/12/2026:
--
--   "solicitud de muestras de materias primas esta atado a desarrollo de
--    formulas, osea que debemos poner por lo menos 15 dias para entrega de
--    muestras. En solicitud de muestras de fragancia va tambien en desarrollo
--    de formula y es 1 mes. Una vez que se tiene todo se comienza con la
--    formula, osea son hitos en la parte de desarrollo de formula."
--
-- Tres datos y una estructura:
--
--   · las muestras de MP y componentes llevan 15 dias (eran 7)
--   · las de fragancia llevan 1 mes -- los 30 de la 096 quedaron bien
--   · las dos son hitos DEL desarrollo de formula, no de la gestion de
--     compras: van en el tramo de la formula y la formula no arranca hasta
--     tenerlas
--
-- ─── Lo que se mueve de lugar ───────────────────────────────────────────────
--
-- 'Solicitud de muestras de MP y componentes' estaba en el tramo 2, donde la
-- habia dejado la 087 al partir 'Gestión muestras + Cotizaciones MP/COMP'.
-- Esa fila compuesta mezclaba dos cosas que ahora se ve que no van juntas: las
-- muestras son para formular y las cotizaciones son para costear. Las muestras
-- pasan al tramo de la formula; las cotizaciones se quedan donde estan, con
-- sus 7 dias (local) y 21 (importado), alimentando el Costeo del tramo 3.
--
-- Solo el Complejo. El Estandar parte de una formula que ya existe y el Simple
-- es un cambio de presentacion: ninguno de los dos desarrolla formula, asi que
-- lo que Claudia describio no les aplica. El 'Solicitud de muestras' del
-- Estandar es otro tema, en su tramo 1, y no se toca. El del Simple sigue en
-- el tramo 2 junto a sus cotizaciones. Si las muestras de MP tambien hacen
-- falta para la estabilidad de materia prima del Simple, eso lo diria Claudia;
-- deducirlo seria yo.
--
-- ─── Y ACA ESTA LO QUE HAY QUE MIRAR: el Complejo local se alarga un mes ───
--
-- Encadenando la formula detras de las muestras, la cadena del tramo 1 queda:
--
--   muestras de fragancia  30 d  ─┐
--   muestras de MP         15 d  ─┴→ desarrollo de formula  60 d
--                                    → estabilidad  90 d → MSP  60 d
--
-- La formula arranca con la ultima que llega, o sea a los 30, y la cadena pasa
-- de 210 a 240 dias. Pero el tramo dura lo que su cadena mas larga, y ahi los
-- dos origenes se comportan distinto:
--
--   · Complejo LOCAL: el tramo 1 lo mandaba la formula (210, contra 135 de la
--     cadena de empaque y 120 del molde y el equipamiento). Pasa a 240, y el
--     camino completo de 346 a 376 dias.
--   · Complejo IMPORTADO: su tramo 1 ya duraba 285 dias por la cadena de
--     empaque -- arte, material, muestras, pruebas, produccion y los 120 del
--     embarque. Los 240 de la formula entran adentro de esa espera, asi que el
--     tramo sigue en 285 y el camino completo sigue en 481 dias: no se mueve.
--
-- El Estandar y el Simple tampoco se mueven.
--
-- Los 210 eran un numero de Claudia: en su planilla el tramo entero
-- ("Desarrollo fórmula + estabilidad + MSP + empaque") eran 7 meses. Los 60
-- del desarrollo propio de la formula, en cambio, los calcule yo en la 093
-- restando: 210 - 90 de estabilidad - 60 de MSP = 60.
--
-- Entonces hay dos lecturas, y la diferencia es un mes en el Complejo local:
--
--   a) los 7 meses NO incluian la espera de las muestras → la cadena son 240 y
--      el Complejo local se alarga un mes. Es lo que queda cargado.
--   b) los 7 meses YA incluian esa espera → el trabajo propio de la formula
--      son 30 dias y no 60, y todo vuelve a donde estaba.
--
-- Dejo (a) porque es lo que Claudia pidio literalmente -- "por lo menos 15
-- dias", "una vez que se tiene todo se comienza" -- y porque un plan corto
-- promete fechas que no se cumplen, mientras uno largo se ve y se corrige. Si
-- la lectura buena es (b), son los dias del 'Desarrollo de fórmula' en la
-- pantalla Plantillas: 60 → 30, y la pantalla muestra el total de la cadena.

UPDATE des_plantillas p
   SET bloque = (SELECT f.bloque FROM des_plantillas f
                  WHERE f.tipo = p.tipo AND f.origen = p.origen
                    AND f.etapa = 'Desarrollo de fórmula'),
       dias = 15,
       actualizado_en = now(),
       actualizado_por = 'migración 097'
 WHERE p.etapa = 'Solicitud de muestras de MP y componentes'
   AND EXISTS (SELECT 1 FROM des_plantillas f
                WHERE f.tipo = p.tipo AND f.origen = p.origen
                  AND f.etapa = 'Desarrollo de fórmula');

-- La formula espera a las dos. Son del mismo tramo, que es donde valen las
-- dependencias, y la que manda es la que termina ultimo: el desfase se calcula
-- solo, asi que corregir los 15 o los 30 no obliga a recalcular nada a mano.
UPDATE des_plantillas
   SET depende_de = ARRAY['Solicitud de muestras de MP y componentes',
                          'Solicitud de muestras de fragancia'],
       offset_dias = 0,
       actualizado_en = now(),
       actualizado_por = 'migración 097'
 WHERE etapa = 'Desarrollo de fórmula';

-- Los proyectos ya abiertos no se tocan: se llevaron su copia de etapas el dia
-- de la apertura y su fecha es un compromiso.

-- ─── De paso: una dependencia que apuntaba a un tema inexistente ────────────
--
-- La 095 le puso al 'Clisé' las dependencias ARRAY['Diseño del arte', 'Tipo de
-- material y dimensional'] sin filtrar por tipo, y la cadena del empaque
-- SIMPLE no tiene 'Tipo de material y dimensional' -- son tres etapas: arte,
-- clise y produccion. Esa dependencia quedo colgada.
--
-- No cambia ninguna fecha: una dependencia que no existe en el tramo se
-- ignora, asi que el clise del simple ya arrancaba al terminar el arte, que es
-- lo correcto. Pero si algun dia alguien agrega ese tema a la cadena simple,
-- la dependencia muerta volveria a la vida sin que nadie lo haya pedido. Se
-- limpia ahora, que es gratis.

UPDATE des_plantillas_empaque
   SET depende_de = ARRAY['Diseño del arte']
 WHERE etapa = 'Clisé' AND tipo = 'simple'
   AND 'Tipo de material y dimensional' = ANY (depende_de);
