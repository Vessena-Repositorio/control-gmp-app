-- ─── La búsqueda del proveedor arranca con el desarrollo ───────────────────
--
-- Claudia, 18/12/2026: "me equivoque la busqueda del proveedor debe empezar
-- con el desarrollo de la formula".
--
-- En la 143 quedo colgada de la estabilidad, que es lo que ella habia dicho
-- del bloque entero. Buscar al proveedor no depende de que la formula este
-- probada: se puede ir buscando mientras se desarrolla.
--
-- Va como `empieza_con` y no como `depende_de`: no es que arranque CUANDO
-- TERMINA el desarrollo, es que arranca JUNTO con el. Los dos empiezan el
-- mismo dia y cada uno dura lo suyo.
--
-- Se le saca la dependencia de la estabilidad, que ahora la atrasaria.
--
-- La firma de contrato NO se toca: sigue esperando la estabilidad, como
-- Claudia dijo del bloque. Se puede buscar al proveedor con la formula a medio
-- hacer, pero firmar antes de saber si la formula es estable es otra cosa. Si
-- la intencion era correr la cadena entera para adelante, se corrige.

UPDATE des_items
   SET depende_de = '{}',
       empieza_con = 'Desarrollo de fórmula',
       actualizado_en = now(), actualizado_por = 'migración 144'
 WHERE etapa = 'Búsqueda de proveedor';
