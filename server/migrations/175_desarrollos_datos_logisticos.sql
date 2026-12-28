-- ─── Los datos logísticos esperan al material ─────────────────────────────
--
-- Claudia, 28/12/2026, mirando el Gantt de un doypack nuevo: "Datos logísticos
-- empieza luego que se termina definición de material y dimensional".
--
-- Hoy el tema depende solo de "Estabilidad de fórmula". Cuando la fórmula no
-- se toca --que es la mitad de los casos del protocolo-- esa dependencia se
-- poda y los datos logísticos arrancan el primer día del tramo, antes de que
-- exista el material que hay que describir.
--
-- Se agregan las dos mitades de la definición de material y dimensional, sin
-- sacar la estabilidad: en un proyecto con fórmula nueva hay que esperar las
-- dos cosas, y itemsDe se queda con la que termine más tarde. La mitad que no
-- entró se poda sola.

UPDATE des_items
   SET depende_de = depende_de
                    || ARRAY['Definición de material y dimensional del empaque primario',
                             'Definición de material y dimensional del empaque secundario'],
       actualizado_en = now(), actualizado_por = 'migración 175'
 WHERE etapa = 'Datos logísticos'
   AND NOT ('Definición de material y dimensional del empaque primario' = ANY (depende_de));
