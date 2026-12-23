-- ─── La definición del arte: 7 días, y después del material ───────────────
--
-- Claudia, 23/12/2026, sobre el caso B: "definicion del arte son 7 dias y
-- empieza cuando termina la definicion del empaque secundario".
--
-- OJO: ESTO REVIERTE LO QUE PIDIÓ GLORIA ESTA MISMA MAÑANA. En el caso B ella
-- anotó "definición del arte y del material de empaque deben correr en
-- paralelo", y la 157 los puso en paralelo dándoles la misma puerta de entrada.
-- Claudia dice lo contrario: el arte espera a que el material esté definido.
-- Se hace lo que dijo Claudia y queda anotado el choque.

-- ─── 1. Siete días ────────────────────────────────────────────────────────
--
-- Eran 30. "Arte del cliente", que es el gemelo del mismo paso cuando el arte
-- lo trae el cliente, NO se toca: ahí el plazo no lo pone Vessena.

UPDATE des_items
   SET dias = 7,
       actualizado_en = now(), actualizado_por = 'migración 162'
 WHERE etapa = 'Definición del arte';

-- ─── 2. Arranca cuando termina la definición del material ─────────────────
--
-- Claudia nombró el secundario, porque en el caso B el arte es el de la
-- etiqueta. Acá se nombran las dos mitades: en un proyecto sin secundario
-- --un doypack, que lleva el arte impreso encima-- nombrar solo el secundario
-- dejaría la dependencia podada y el arte arrancaría el primer día del tramo.
-- itemsDe poda la que no entró y espera a la que sí.
--
-- Las dependencias a las pruebas que agregó la 157 se van: eran para ponerlo
-- en paralelo con el material, y la definición del material ya espera a las
-- pruebas, así que nombrarlas de nuevo no agrega nada.

UPDATE des_items
   SET depende_de = ARRAY['Costeo',
                          'Dimensional preliminar del envase primario',
                          'Dimensional preliminar del secundario',
                          'Definición de dimensional del envase primario',
                          'Definición de dimensional del secundario',
                          'Definición del material del empaque primario',
                          'Definición del material del empaque secundario'],
       actualizado_en = now(), actualizado_por = 'migración 162'
 WHERE etapa = 'Definición del arte';
