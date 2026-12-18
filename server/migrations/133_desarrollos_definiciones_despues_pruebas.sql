-- ─── Las definiciones van DESPUÉS de las pruebas ───────────────────────────
--
-- Claudia, 18/12/2026: "Definicion de material de empaque y definicion del
-- dimensional son numero 3 ambos en paralelo, corre el actual de 3 para 4 y
-- asi sucesivamente".
--
-- El carril queda:
--
--   1  Diseño del arte  ‖  Solicitud de muestras de material de empaque
--   2  Pruebas en máquina en Vessena  ‖  Pruebas de empaque
--   3  Definición de Material de empaque  ‖  Definición de dimensional
--   4  Arte de Vessena
--   5  Compra de material de empaque
--   6  Producción del empaque
--   7  Embarque
--
-- Hasta aca las dos definiciones arrancaban el primer dia del tramo, sin
-- depender de nada: el plan decia que se definia el material NOVENTA dias
-- antes de haber probado una muestra. Son la decision que sale de las pruebas,
-- no algo que se resuelva en paralelo con ellas.
--
-- No llevan `empieza_con` entre si. Dependen de las mismas dos pruebas, asi
-- que arrancan el mismo dia solas, y atarlas una a la otra seria un ciclo --A
-- empieza con B y B empieza con A-- que el motor corta devolviendo cero.

UPDATE des_items
   SET depende_de = ARRAY['Pruebas de empaque', 'Pruebas en máquina en Vessena'],
       actualizado_en = now(), actualizado_por = 'migración 133'
 WHERE etapa IN ('Definición de Material de empaque', 'Definición de dimensional');

-- El arte de Vessena ahora espera a las definiciones, que son el 3.
UPDATE des_items
   SET depende_de = ARRAY['Costeo', 'Dimensional de Vessena',
                          'Definición de Material de empaque', 'Definición de dimensional'],
       actualizado_en = now(), actualizado_por = 'migración 133'
 WHERE etapa IN ('Arte de Vessena', 'Arte del cliente');

-- El orden de lectura del carril, para que el Gantt se lea 1-2-3-4-5-6-7.
UPDATE des_items SET orden = 401 WHERE etapa = 'Diseño del arte';
UPDATE des_items SET orden = 402 WHERE etapa = 'Solicitud de muestras de material de empaque';
UPDATE des_items SET orden = 403 WHERE etapa = 'Pruebas en máquina en Vessena';
UPDATE des_items SET orden = 404 WHERE etapa = 'Pruebas de empaque';
UPDATE des_items SET orden = 405 WHERE etapa = 'Definición de Material de empaque';
UPDATE des_items SET orden = 406 WHERE etapa = 'Definición de dimensional';
UPDATE des_items SET orden = 407 WHERE etapa = 'Arte de Vessena';
UPDATE des_items SET orden = 408 WHERE etapa = 'Arte del cliente';
UPDATE des_items SET orden = 409 WHERE etapa = 'Compra de material de empaque';
UPDATE des_items SET orden = 410 WHERE etapa = 'Producción del empaque';
UPDATE des_items SET orden = 411 WHERE etapa = 'Embarque';
