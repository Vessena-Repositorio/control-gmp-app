-- ─── Los temas que son una definición, dicho en el nombre ───────────────────
--
-- Claudia, 18/12/2026: "material de empaque cambiar nombre a Definicion de
-- Material de empaque y Dimensional cambiar el nombre a Definicion de
-- dimensional".
--
-- Viene de lo que escribio a mano al revisar el Gantt: puso "definición" al
-- lado de estos temas. No son trabajos que se hacen, son decisiones que se
-- toman, y el nombre tiene que decirlo. "Material de empaque" leido en un
-- Gantt parece la compra o la llegada del material; son noventa dias esperando
-- que alguien defina cual va.
--
-- OJO con cual "dimensional". Hay dos: "Dimensional del proveedor" y
-- "Dimensional de Vessena". Se renombra EL DEL PROVEEDOR, que es el que estaba
-- en la lista que Claudia anoto. El de Vessena queda como esta, y ademas es el
-- que nombran "Arte de Vessena" y "Arte del cliente" como dependencia.
--
-- El nombre es la clave primaria de des_items, asi que el renombre arrastra
-- solo las referencias que son clave foranea --des_item_reglas.item, que tiene
-- ON UPDATE CASCADE--. Las otras tres relaciones (depende_de, termina_con,
-- empieza_con) nombran por TEXTO y no se enteran: hay que reescribirlas a
-- mano, y es lo que hace la segunda mitad de esta migracion.
--
-- Toca solo des_items. Los proyectos que ya existen guardan sus etapas en
-- des_proyecto_etapas, con su propia copia del nombre, y no se tocan.

-- ─── Los dos renombres ──────────────────────────────────────────────────────

UPDATE des_items
   SET etapa = 'Definición de Material de empaque',
       actualizado_en = now(), actualizado_por = 'migración 131'
 WHERE etapa = 'Material de empaque';

UPDATE des_items
   SET etapa = 'Definición de dimensional',
       actualizado_en = now(), actualizado_por = 'migración 131'
 WHERE etapa = 'Dimensional del proveedor';

-- ─── Las referencias por texto ──────────────────────────────────────────────
--
-- Se reescriben aunque hoy no quede ninguna apuntando: la 130 ya saco la unica
-- que habia (Pruebas de empaque colgaba de Material de empaque). Van igual
-- porque si manana alguien carga una y despues se renombra otra vez, esto es
-- lo que hay que acordarse de hacer, y conviene que quede escrito una vez.

DO $$
DECLARE
    v_viejo TEXT;
    v_nuevo TEXT;
    v_pares TEXT[][] := ARRAY[
        ARRAY['Material de empaque',        'Definición de Material de empaque'],
        ARRAY['Dimensional del proveedor',  'Definición de dimensional']
    ];
    i INTEGER;
BEGIN
    FOR i IN 1 .. array_length(v_pares, 1) LOOP
        v_viejo := v_pares[i][1];
        v_nuevo := v_pares[i][2];

        UPDATE des_items
           SET depende_de = array_replace(depende_de, v_viejo, v_nuevo)
         WHERE depende_de @> ARRAY[v_viejo];

        UPDATE des_items SET termina_con = v_nuevo WHERE termina_con = v_viejo;
        UPDATE des_items SET empieza_con = v_nuevo WHERE empieza_con = v_viejo;
        UPDATE des_items SET pronto_para = v_nuevo WHERE pronto_para = v_viejo;

        UPDATE des_item_reglas
           SET depende_de = array_replace(depende_de, v_viejo, v_nuevo)
         WHERE depende_de @> ARRAY[v_viejo];
    END LOOP;
END $$;
