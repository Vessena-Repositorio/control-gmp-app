-- ============================================================================
-- La compra de MP, la cotización y el costeo salen del final y se encadenan
-- ============================================================================
--
-- Claudia, 04/12/2026, tres reglas de una vez:
--
--   "compra de materias primas empieza cuando termina la estabilidad de la
--    formula y el diseño del arte esta pronto, lo que ocurra luego"
--   "la cotizacion de materias primas empieza cuando empieza el desarrollo de
--    formula"
--   "El costeo empieza cuando se termina el desarrollo de la formula"
--
-- Los tres estaban al final del plan por herencia de la planilla, que los
-- ponia en los tramos 2 y 3 porque no tenia con que decir "este arranca
-- cuando aquel". Con dependencias si se puede, pero las dependencias valen
-- ADENTRO de un tramo: para que la regla se cumpla, el tema tiene que estar en
-- el mismo tramo que aquello de lo que depende. Es la misma mudanza que hizo
-- la 097 con las muestras de materia prima.
--
-- ─── La relacion nueva: "empieza cuando empieza" ───────────────────────────
--
-- La cotizacion no espera a que la formula termine: se pide EL MISMO DIA que
-- la formula arranca. Eso no se podia escribir -- `depende_de` solo sabe decir
-- "cuando aquel termine" -- asi que entra una columna `empieza_con`. Es un
-- dato mas, editable desde Plantillas, no una regla en el codigo.
--
-- ─── Lo que esto mueve, y es mucho ─────────────────────────────────────────
--
-- El Complejo local se acorta de 376 a 360 dias, y el importado de 481 a 405.
-- No porque nadie trabaje menos, sino porque tres temas que estaban esperando
-- su turno al final pasan a correr en paralelo con la formula:
--
--   cotizacion de MP   tramo 2, dia 0    →  tramo 1, con el arranque de la fórmula
--   costeo             tramo 3, dia 0    →  tramo 1, al cerrar la fórmula
--   compra de MP       tramo 3, dia 0    →  tramo 1, al cerrar estabilidad y arte
--
-- Los 76 dias del importado son muchos y conviene entender de donde salen: su
-- tramo 3 duraba 90 porque la compra de materia prima del importado son 90
-- dias (la del local, 30). Al mudarse, el tramo 3 se queda con el alta del
-- plan de produccion -- 14 dias -- y eso solo son 76. La compra entra al tramo
-- 1 el dia 180 y cierra el 270, adentro de los 285 que ese tramo ya duraba por
-- la cadena del empaque, asi que no empuja nada.
--
-- En el local el tramo 3 pasa de 30 a 14 por lo mismo, y son 16.
--
-- CLAUDIA TIENE QUE MIRAR ESTO. No es un numero que yo haya inventado: sale de
-- sus tres reglas y de dias que ya estaban cargados. Pero acorta el Complejo
-- importado mas de dos meses contra el plazo del Comite, y eso es una
-- conversacion, no un detalle.
--
-- ─── Lo del arte, que es un detalle que importa ────────────────────────────
--
-- "lo que ocurra luego" entre la estabilidad y el arte: hoy gana siempre la
-- estabilidad (cierra el dia 180; el arte, el 75). Igual se cargan las dos:
-- es lo que ella dijo, y si manana se corrigen los dias del empaque -- que
-- estan cortos: 150 contra los 210 que dio -- la compra se corre sola. Un
-- desfase escrito a mano no se correria.
--
-- El 'Diseño del arte' vive en la CADENA del empaque, no acá, y entra al mismo
-- tramo que la formula cuando el proyecto elige variante. Si no elige -- el
-- producto terminado importado, donde el manufacturador se encarga -- no hay
-- arte y la dependencia se ignora sola: la compra espera solo la estabilidad.
-- Eso es correcto y no hay que escribir nada para que pase.
--
-- Solo se toca el Complejo: es el unico camino que tiene 'Desarrollo de
-- fórmula'. El Estandar y el Simple no desarrollan formula, asi que no hay con
-- que encadenar y se dejan como estan.

ALTER TABLE des_plantillas
    ADD COLUMN IF NOT EXISTS empieza_con TEXT;
ALTER TABLE des_plantillas_empaque
    ADD COLUMN IF NOT EXISTS empieza_con TEXT;

COMMENT ON COLUMN des_plantillas.empieza_con IS
    'Nombre de otro tema del mismo tramo: este arranca el mismo día que aquel, no cuando aquel termina.';

-- ─── Los tres temas se mudan al tramo de la fórmula ────────────────────────
--
-- Un solo UPDATE por tema, con el bloque leido de la propia fila de la
-- formula: asi vale para los dos origenes sin repetir el numero del tramo, que
-- manana puede ser otro.

UPDATE des_plantillas p
   SET bloque = (SELECT f.bloque FROM des_plantillas f
                  WHERE f.tipo = p.tipo AND f.origen = p.origen
                    AND f.etapa = 'Desarrollo de fórmula'),
       empieza_con = 'Desarrollo de fórmula',
       depende_de = '{}', offset_dias = 0,
       actualizado_en = now(), actualizado_por = 'migración 102'
 WHERE p.etapa = 'Cotizaciones de MP y componentes'
   AND EXISTS (SELECT 1 FROM des_plantillas f
                WHERE f.tipo = p.tipo AND f.origen = p.origen
                  AND f.etapa = 'Desarrollo de fórmula');

UPDATE des_plantillas p
   SET bloque = (SELECT f.bloque FROM des_plantillas f
                  WHERE f.tipo = p.tipo AND f.origen = p.origen
                    AND f.etapa = 'Desarrollo de fórmula'),
       depende_de = ARRAY['Desarrollo de fórmula'], offset_dias = 0,
       actualizado_en = now(), actualizado_por = 'migración 102'
 WHERE p.etapa = 'Costeo'
   AND EXISTS (SELECT 1 FROM des_plantillas f
                WHERE f.tipo = p.tipo AND f.origen = p.origen
                  AND f.etapa = 'Desarrollo de fórmula');

UPDATE des_plantillas p
   SET bloque = (SELECT f.bloque FROM des_plantillas f
                  WHERE f.tipo = p.tipo AND f.origen = p.origen
                    AND f.etapa = 'Desarrollo de fórmula'),
       depende_de = ARRAY['Estabilidad de fórmula', 'Diseño del arte'],
       offset_dias = 0,
       actualizado_en = now(), actualizado_por = 'migración 102'
 WHERE p.etapa = 'Compra de materia prima'
   AND EXISTS (SELECT 1 FROM des_plantillas f
                WHERE f.tipo = p.tipo AND f.origen = p.origen
                  AND f.etapa = 'Desarrollo de fórmula');
