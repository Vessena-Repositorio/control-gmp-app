-- ─── El 4 es una definición, no un arte ────────────────────────────────────
--
-- Claudia, 18/12/2026: "4 ahora se llama arte de vessena y deberia de llamarse
-- definicion del arte".
--
-- Es la tercera del mismo tipo, despues de la 131: los temas que son una
-- decision tienen que decirlo en el nombre. El carril queda leyendose solo:
--
--   1  Diseño del arte            <- se dibuja
--   ...
--   4  Definición del arte        <- se aprueba
--
-- SOLO se renombra "Arte de Vessena". Existe tambien "Arte del cliente", que
-- es el mismo lugar del carril cuando el arte lo trae el cliente (la maquila),
-- y no se puede llamar igual: el nombre es la clave primaria. Queda como esta
-- hasta que Claudia diga como quiere llamarlo.
--
-- Las referencias por texto se reescriben a mano, por lo mismo que en la 131:
-- depende_de, termina_con y empieza_con nombran por texto y no son clave
-- foranea. Dos las apuntan: "Compra de material de empaque" (132) y "Etiqueta
-- autoadhesiva (clisé incluido)".

UPDATE des_items
   SET etapa = 'Definición del arte',
       actualizado_en = now(), actualizado_por = 'migración 134'
 WHERE etapa = 'Arte de Vessena';

DO $$
DECLARE
    v_viejo CONSTANT TEXT := 'Arte de Vessena';
    v_nuevo CONSTANT TEXT := 'Definición del arte';
BEGIN
    UPDATE des_items
       SET depende_de = array_replace(depende_de, v_viejo, v_nuevo)
     WHERE depende_de @> ARRAY[v_viejo];

    UPDATE des_items SET termina_con = v_nuevo WHERE termina_con = v_viejo;
    UPDATE des_items SET empieza_con = v_nuevo WHERE empieza_con = v_viejo;
    UPDATE des_items SET pronto_para = v_nuevo WHERE pronto_para = v_viejo;

    UPDATE des_item_reglas
       SET depende_de = array_replace(depende_de, v_viejo, v_nuevo)
     WHERE depende_de @> ARRAY[v_viejo];
END $$;
