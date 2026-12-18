-- ─── Los temas del bloque del tercerizado ──────────────────────────────────
--
-- Claudia, 18/12/2026: "Busqueda de proveedor si es nuevo, 30 dias, firma de
-- contrato 45 dias, habilitacion MSP 4 meses. esto es un bloque nuevo solo
-- espera la estabilidad de formula".
--
-- Esto completa la 142, que dejo las preguntas sin temas.
--
-- VA EN EL TRAMO 1 Y NO EN UN TRAMO NUEVO, aunque Claudia diga "bloque
-- nuevo". En este motor un tramo arranca cuando TERMINA entero el anterior, y
-- lo que ella pidio es lo contrario: "solo espera la estabilidad de formula".
-- Un tramo nuevo lo haria esperar tambien el arte, el empaque y el registro.
-- Lo que lo hace un bloque aparte es el CARRIL: se muestra en su propia franja
-- y arranca colgado de la estabilidad, en paralelo con todo lo demas.
--
-- Van encadenados entre si, en el orden en que los dicto: primero se busca al
-- proveedor, despues se firma, y recien con el contrato se pide la
-- habilitacion al MSP. 30 + 45 + 120 = 195 dias desde que termina la
-- estabilidad, cuando el proveedor es nuevo.
--
-- La firma depende TAMBIEN de la estabilidad, no solo de la busqueda: con un
-- proveedor que ya trabaja con nosotros la busqueda no entra al plan, itemsDe
-- poda esa dependencia, y sin la segunda la firma arrancaria el dia 1.
-- Lo mismo entre la habilitacion y la firma.
--
-- Los dias del MSP son los 4 meses que dijo, contados como 120.
--
-- QUEDA UNA DUDA ANOTADA, abajo del todo.

INSERT INTO des_items (etapa, bloque, dias, orden, carril, depende_de, nota,
                       actualizado_en, actualizado_por)
VALUES
 ('Búsqueda de proveedor', 1, 30, 601, 'Tercerizado',
  ARRAY['Estabilidad de fórmula'],
  'Solo cuando el tercero es un proveedor nuevo.', now(), 'migración 143'),

 ('Firma de contrato', 1, 45, 602, 'Tercerizado',
  ARRAY['Estabilidad de fórmula', 'Búsqueda de proveedor'],
  NULL, now(), 'migración 143'),

 ('Habilitación MSP del tercero', 1, 120, 603, 'Tercerizado',
  ARRAY['Estabilidad de fórmula', 'Firma de contrato'],
  'Los 4 meses que lleva la habilitación del MSP.', now(), 'migración 143')
ON CONFLICT (etapa) DO NOTHING;

-- ─── Cuándo entra cada uno ─────────────────────────────────────────────────
--
-- La busqueda pide el proveedor nuevo; esa pregunta solo se muestra si la
-- linea es tercerizada, asi que no hace falta repetir la condicion. Las otras
-- dos cuelgan directo de la linea.

INSERT INTO des_item_reglas (clave, item, efecto, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('terc_busqueda', 'Búsqueda de proveedor', 'entra', 1,
  NULL, now(), 'migración 143'),
 ('terc_contrato_firma', 'Firma de contrato', 'entra', 1,
  NULL, now(), 'migración 143'),
 ('terc_habilitacion', 'Habilitación MSP del tercero', 'entra', 1,
  NULL, now(), 'migración 143')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, x.clave, x.pregunta, x.valor
  FROM (VALUES
    ('terc_busqueda',       'terc_proveedor',     'nuevo'),
    ('terc_contrato_firma', 'linea_tercerizado',  'si'),
    ('terc_habilitacion',   'linea_tercerizado',  'si')
  ) AS x(clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = x.clave
ON CONFLICT DO NOTHING;

-- ─── Por qué se llama "del tercero" ───────────────────────────────────────
--
-- Claudia dijo "habilitacion MSP", a secas, pero ese nombre YA ESTA USADO.
-- En des_items hay dos temas con MSP en el nombre, los dos sembrados de las
-- plantillas viejas por la 127:
--
--   · "Habilitación MSP + Registro" — 90 días, cuelga de la estabilidad, y es
--     el registro del PRODUCTO. Lo prenden las reglas registro_* de la 129.
--   · "Habilitación MSP" — 90 días, cuelga del diseño del arte.
--
-- La etapa es la clave primaria de des_items, asi que insertar con el nombre
-- pelado no habria creado nada: el ON CONFLICT DO NOTHING habria dejado el
-- tema viejo intacto, con sus 90 dias y su dependencia del arte, y la regla
-- terc_habilitacion habria metido ESE en el plan en vez del de Claudia. Un
-- tema con los dias y la cadena equivocados, sin un solo error a la vista.
--
-- Lo que pidio es otra cosa: habilitar la PLANTA DEL TERCERO ante el MSP, 4
-- meses. De ahi el nombre largo.
--
-- Queda para preguntarle: el "Habilitación MSP" viejo, el de los 90 dias
-- colgado del arte, no lo prende ninguna regla de la 129. Parece que quedo
-- suelto de las plantillas y no entra en ningun plan.

-- ─── Lo que falta preguntarle a Claudia ────────────────────────────────────
--
-- La firma de contrato entra SIEMPRE que la linea sea tercerizada, tal como lo
-- dicto. Pero entonces la pregunta "¿hay contrato?" de la 142 no hace nada:
-- se firma igual, haya contrato o no. Lo natural seria que entre solo cuando
-- la respuesta es "no, hay que hacerlo", y son 45 dias de diferencia.
--
-- Queda como lo dijo y preguntado, no adivinado: la diferencia es una fecha
-- comprometida con Comercial.
--
-- Igual con terc_fabricacion, terc_envasado y terc_pack: por ahora se guardan
-- como informacion del proyecto y no prenden ningun tema.
