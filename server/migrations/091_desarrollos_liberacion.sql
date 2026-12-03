-- ============================================================================
-- "Liberación al mercado" pasa a su propio bloque
-- ============================================================================
--
-- Claudia, 02/12/2026, eligiendo el tercero de los pendientes.
--
-- Lo destapo la separacion por temas. "Liberación al mercado" dura 1 dia y
-- comparte bloque con "Compra de materia prima", que dura 90: como las etapas
-- de un bloque arrancan juntas y cada una termina a sus propios dias, la
-- liberacion figuraba venciendo TRES MESES ANTES que la compra de la que
-- depende.
--
-- No era un error del calculo: dos temas que dependen uno del otro no pueden
-- estar en el mismo bloque. El bloque significa "esto corre en paralelo", y
-- liberar al mercado no corre en paralelo con comprar la materia prima.
--
-- Pasa a un bloque propio, el ultimo: arranca cuando termina todo lo demas.
-- Cada camino se alarga 1 dia, que es lo que de verdad dura la liberacion
-- despues de que llego todo.
--
-- Solo mueve las filas que HOY comparten bloque con otra etapa. Si alguien ya
-- la separo desde la pantalla, queda como esta -- y correr la migracion dos
-- veces no la empuja mas lejos.

UPDATE des_plantillas p
   SET bloque = (SELECT max(q.bloque) FROM des_plantillas q
                  WHERE q.tipo = p.tipo AND q.origen = p.origen) + 1,
       actualizado_en = now(),
       actualizado_por = 'migración 091'
 WHERE p.etapa = 'Liberación al mercado'
   AND EXISTS (
       SELECT 1 FROM des_plantillas x
        WHERE x.tipo = p.tipo AND x.origen = p.origen
          AND x.bloque = p.bloque AND x.id <> p.id);
