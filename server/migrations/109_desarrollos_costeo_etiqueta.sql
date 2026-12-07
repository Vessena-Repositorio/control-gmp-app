-- ============================================================================
-- El costeo espera el costo de la etiqueta solo si la etiqueta es compleja
-- ============================================================================
--
-- Claudia, 04/12/2026, explicando por que no es lo mismo con cada etiqueta:
--
--   "la realidad es asi: si es una etiqueta que ya veniamos comprando, mismo
--    material, misma dimension etc, es solo una etiqueta nueva de lo mismo, ya
--    tenemos el costo, asi que no espera al costo de la etiqueta. Lo mismo que
--    simple local, es mas de lo mismo. Si son complejas necesitamos el costo de
--    la etiqueta para costear"
--
-- Es la regla que faltaba y es del TIPO de etiqueta, no del origen:
--
--   etiqueta SIMPLE     ya se compra ese material y esa dimension: el costo
--                       esta. El costeo no espera la cotizacion de componentes.
--   etiqueta COMPLEJA   es material nuevo: hay que cotizarlo para poder
--                       costear el producto.
--
-- Y el costo de la materia prima se espera siempre, en los cuatro casos: eso
-- no depende de la etiqueta.
--
-- ─── Por qué el costeo deja de esperar la fórmula ──────────────────────────
--
-- La plantilla tenia el costeo esperando 'Desarrollo de fórmula' (102), que es
-- como quedo su frase de ese dia. Pero el 04/12 dijo que la cotizacion de
-- materia prima es "LO POSTERIOR para terminar de armar el costo del
-- producto", y eso cierra la cuestion: si la formula tambien fuera un
-- requisito, lo posterior seria la formula -- cierra el dia 90 del tramo
-- contra el 37 de la cotizacion -- y no la cotizacion. Lo que traba el costeo
-- son los precios, y los precios los dan las cotizaciones.
--
-- Esto vale la pena decirlo claro: CON ESTA REGLA EL COSTEO ARRANCA MIENTRAS
-- LA FORMULA TODAVIA SE ESTA DESARROLLANDO. La formula corre del dia 30 al 90
-- y el costeo del 37 al 51. Es lo que sale de sus dos frases, pero si las
-- proporciones se mueven hasta el final, costear ahi es costear sobre algo que
-- va a cambiar. Se corrige desde Plantillas agregandole la formula a la regla.
--
-- ─── Lo que mueve ──────────────────────────────────────────────────────────
--
-- El costeo de un Complejo local pasa del 19 de marzo a:
--
--   etiqueta simple local        25 ene   (espera la cotizacion de MP)
--   etiqueta simple importada    25 ene   (igual; ya estaba desde la 108)
--   etiqueta compleja local      25 ene   (las dos cotizaciones cierran juntas)
--   etiqueta compleja importada  24 feb   (la de componentes espera las
--                                          muestras del material, que en esa
--                                          cadena arrancan el dia 60)
--
-- Ninguna fecha objetivo se mueve: son 14 dias adentro de un tramo de 300.
--
-- ─── Lo que NO se toca, y queda preguntado ─────────────────────────────────
--
-- · El Complejo local SIN etiqueta elegida se queda esperando la formula. Es el
--   caso de un proyecto que todavia no definio el empaque: sin etiqueta no se
--   sabe si hay costo que esperar, y la regla es de un cruce.
-- · El Complejo IMPORTADO no elige etiqueta -- el manufacturador se encarga del
--   empaque -- asi que no hay cotizacion de componentes que esperar. Su costeo
--   sigue esperando la formula. Puede estar bien o no; ella no lo dijo.
-- · El SIMPLE local tiene las dos cotizaciones y un costeo, y por la misma
--   logica le tocaria lo mismo. No se toca porque toda la conversacion fue
--   sobre el Complejo. El ESTANDAR no tiene cotizaciones: su compuesta no las
--   traia.

-- Las dos etiquetas SIMPLES: no se espera el costo de la etiqueta.
INSERT INTO des_plantillas_variante
    (tipo, origen, empaque_tipo, empaque_origen, etapa,
     depende_de, empieza_con, nota, actualizado_en, actualizado_por)
VALUES
    ('Complejo', 'local', 'simple', 'local', 'Costeo',
     ARRAY['Cotización de materia prima'], NULL,
     'Con etiqueta simple no se espera el costo de la etiqueta: es otra etiqueta del mismo material y la misma dimensión que ya se compra, así que el costo ya está. Solo se espera la cotización de materia prima (Claudia, 04/12/2026).',
     now(), 'migración 109'),
    ('Complejo', 'local', 'complejo', 'local', 'Costeo',
     ARRAY['Cotización de materia prima', 'Cotización de componentes'], NULL,
     'Con etiqueta compleja hace falta el costo de la etiqueta para costear el producto: el costeo espera las dos cotizaciones, la que ocurra después (Claudia, 04/12/2026).',
     now(), 'migración 109'),
    ('Complejo', 'local', 'complejo', 'importado', 'Costeo',
     ARRAY['Cotización de materia prima', 'Cotización de componentes'], NULL,
     'Con etiqueta compleja hace falta el costo de la etiqueta para costear el producto: el costeo espera las dos cotizaciones, la que ocurra después (Claudia, 04/12/2026).',
     now(), 'migración 109')
ON CONFLICT (tipo, origen, empaque_tipo, empaque_origen, etapa) DO UPDATE
    SET depende_de = EXCLUDED.depende_de,
        empieza_con = EXCLUDED.empieza_con,
        nota = EXCLUDED.nota,
        actualizado_en = now(), actualizado_por = 'migración 109';

-- La simple importada ya existia (108) esperando las DOS. Pasa a esperar solo
-- la de materia prima, por la misma razon: la etiqueta es mas de lo mismo.
UPDATE des_plantillas_variante
   SET depende_de = ARRAY['Cotización de materia prima'],
       empieza_con = NULL,
       nota = 'Con etiqueta simple no se espera el costo de la etiqueta: es otra etiqueta del mismo material y la misma dimensión que ya se compra, así que el costo ya está. Solo se espera la cotización de materia prima (Claudia, 04/12/2026).',
       actualizado_en = now(), actualizado_por = 'migración 109'
 WHERE tipo = 'Complejo' AND origen = 'local'
   AND empaque_tipo = 'simple' AND empaque_origen = 'importado'
   AND etapa = 'Costeo';
