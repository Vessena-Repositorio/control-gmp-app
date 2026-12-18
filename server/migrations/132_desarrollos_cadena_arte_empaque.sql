-- ─── La cadena de arte y empaque, en el orden que lleva ────────────────────
--
-- Claudia numero a mano el carril sobre el Gantt impreso (18/12/2026) y
-- despues aclaro: "es el bloque solo de arte y empaque nada mas". El orden que
-- marco es:
--
--   1  Diseño del arte  ‖  Solicitud de muestras de material de empaque
--   2  Pruebas en máquina en Vessena   ‖  3  Pruebas de empaque
--   4  Arte de Vessena
--   5  Compra de material de empaque
--   6  Producción del empaque
--   7  Embarque
--
-- Los paralelos 1, 2 y 3 ya los dejo la 130. Falta la cola, que hoy esta dada
-- vuelta: la produccion del empaque arranca el dia 16 y el embarque el 61
-- --antes de que exista el arte y antes de que lleguen las muestras-- mientras
-- que la compra del material queda para el dia 316, casi al final.
--
-- El motivo es que la produccion colgaba SOLO del clise, y el clise existe
-- unicamente cuando la etiqueta lo lleva aparte. En un flexible importado no
-- hay clise, la dependencia se poda por no existir, y la produccion se queda
-- sin nada adelante: el motor la arranca el primer dia del tramo. No era una
-- regla, era un hueco.
--
-- El orden que marco Claudia es ademas el unico que se sostiene solo: se
-- aprueba el arte, se compra el material, se produce el empaque, se embarca.
--
-- Las dependencias se escriben nombrando TODAS las variantes posibles --el
-- arte de Vessena y el del cliente, la compra y el clise-- porque itemsDe poda
-- sola la que no entro en el caso. Asi la cadena vale igual cuando el arte lo
-- trae el cliente o cuando la etiqueta lleva clise, sin una regla por caso.

-- 1 · El diseño del arte abre el bloque.
--
-- Hoy tiene empieza_con = 'Pruebas sensoriales', que lo manda al dia 106 y
-- arrastra con el a la solicitud de muestras, que la 130 ato al arte. El arte
-- no necesita esperar a las sensoriales: es lo primero del carril.
UPDATE des_items
   SET empieza_con = NULL,
       actualizado_en = now(), actualizado_por = 'migración 132'
 WHERE etapa = 'Diseño del arte';

-- 4 · El arte de Vessena se cierra con las pruebas hechas.
--    Se le deja la dependencia del costeo, que ya tenia y nadie pidio sacar.
UPDATE des_items
   SET depende_de = ARRAY['Costeo', 'Dimensional de Vessena',
                          'Pruebas de empaque', 'Diseño del arte'],
       actualizado_en = now(), actualizado_por = 'migración 132'
 WHERE etapa = 'Arte de Vessena';

UPDATE des_items
   SET depende_de = ARRAY['Costeo', 'Dimensional de Vessena',
                          'Pruebas de empaque', 'Diseño del arte'],
       actualizado_en = now(), actualizado_por = 'migración 132'
 WHERE etapa = 'Arte del cliente';

-- 5 · Con el arte aprobado se compra el material.
UPDATE des_items
   SET depende_de = ARRAY['Arte de Vessena', 'Arte del cliente'],
       actualizado_en = now(), actualizado_por = 'migración 132'
 WHERE etapa = 'Compra de material de empaque';

-- 6 · Con el material comprado se produce el empaque. El clise sigue contando
--     cuando existe.
UPDATE des_items
   SET depende_de = ARRAY['Compra de material de empaque', 'Clisé'],
       actualizado_en = now(), actualizado_por = 'migración 132'
 WHERE etapa = 'Producción del empaque';

-- 7 · El embarque ya colgaba de la produccion. Queda dicho igual, para que la
--     cadena se lea entera en un solo lugar.
UPDATE des_items
   SET depende_de = ARRAY['Producción del empaque'],
       actualizado_en = now(), actualizado_por = 'migración 132'
 WHERE etapa = 'Embarque';

-- ─── La compra tiene que estar en el mismo tramo que la cadena ─────────────
--
-- Sin esto nada de lo de arriba funciona, y cuesta de ver: "Compra de material
-- de empaque" vivia en el bloque 3 y todo el resto del carril en el 1.
--
-- Los desfases se resuelven DENTRO de un bloque --conDesfaseResuelto solo
-- conoce las etapas de su tramo-- asi que una dependencia que apunta a otro
-- bloque no es que se respete de mas: no se ve. La produccion colgada de la
-- compra seguia arrancando el primer dia del tramo como si no dependiera de
-- nada, y la compra quedaba sola al final, nueve meses despues de haberse
-- definido el material.
--
-- Entra al bloque 1, que es donde corre la cadena. El orden se acomoda para
-- que el carril se lea en el orden que lleva.
UPDATE des_items
   SET bloque = 1, orden = 406,
       actualizado_en = now(), actualizado_por = 'migración 132'
 WHERE etapa = 'Compra de material de empaque';

UPDATE des_items SET orden = 407, actualizado_en = now(), actualizado_por = 'migración 132'
 WHERE etapa = 'Producción del empaque';
UPDATE des_items SET orden = 408, actualizado_en = now(), actualizado_por = 'migración 132'
 WHERE etapa = 'Embarque';
