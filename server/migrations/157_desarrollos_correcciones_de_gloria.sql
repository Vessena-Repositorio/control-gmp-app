-- ─── Lo que encontró Gloria corriendo el protocolo 3 ───────────────────────
--
-- Cuatro casos (B, D, E, F) del 23/12/2026. Los dias y el camino coincidieron
-- en tres; el cuarto no era un error de la app (ver el final del archivo).
-- Lo que sigue son las correcciones de verdad.

-- ─── 1. Sin cambios en la fórmula no hay pruebas sensoriales ──────────────
--
-- Gloria lo marco en los CUATRO casos: "si no se toca formula no hay pruebas
-- sensoriales", "no aplica si no toca formula".
--
-- Hoy las prende loc_sensoriales con la sola condicion de que lo fabrique
-- Vessena, sin mirar la formula. Son 14 dias que se cargaban en todo proyecto
-- de maquila, incluido el que solo cambia una etiqueta.
--
-- Va un 'no_entra', que en itemsDe se junta aparte y se borra despues de
-- recorrer todas las reglas, asi que gana sobre loc_sensoriales. No toca el
-- caso importado, que tiene su propia regla (sensorial_importado): ahi la
-- pregunta de la formula ni se hace, asi que la condicion no se puede cumplir.

INSERT INTO des_item_reglas (clave, item, efecto, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('sensorial_sin_formula', 'Pruebas sensoriales', 'no_entra', 1,
  'Si no se toca la formula no hay nada que evaluar sensorialmente.',
  now(), 'migración 157')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, 'sensorial_sin_formula', 'formula', 'sin_cambios'
  FROM des_item_reglas r WHERE r.clave = 'sensorial_sin_formula'
ON CONFLICT DO NOTHING;

-- ─── 2. El arte y el material de empaque corren en paralelo ───────────────
--
-- Gloria: "definición del arte y del material de empaque deben correr en
-- paralelo". Hoy el arte espera al material: en el caso B el material iba del
-- dia 76 al 120 y el arte recien del 121 al 150.
--
-- "En paralelo" no es sacarle la dependencia y listo: asi el arte se adelantaba
-- al dia 31 y el material seguia en el 76, que no es paralelo, es otra cosa. Y
-- peor: la compra del material pasaba a terminar ANTES de que el material
-- estuviera definido. Lo vi corriendo el motor.
--
-- Para que arranquen juntos hay que darles la misma puerta de entrada. El
-- material espera a las pruebas de empaque, que es correcto, asi que el arte
-- espera a las pruebas tambien. "Arte del cliente" es el gemelo del mismo paso
-- y lleva lo mismo.

UPDATE des_items
   SET depende_de = array_remove(depende_de, 'Definición de Material de empaque')
                    || ARRAY['Pruebas de empaque', 'Pruebas en máquina en Vessena'],
       actualizado_en = now(), actualizado_por = 'migración 157'
 WHERE etapa IN ('Definición del arte', 'Arte del cliente');

-- ─── 3. El clisé arranca después de la definición del arte ────────────────
--
-- Gloria: "el clise no puede correr al mismo tiempo que el diseño del arte
-- secundario y la solicitud de muestra, este tiene que comenzar luego de la
-- definición del arte".
--
-- Hoy depende del DISEÑO del arte, que es el paso temprano. Tiene que esperar
-- a la DEFINICION, que es el que cierra el arte. Se nombran los dos gemelos y
-- itemsDe se queda con el que haya entrado.

UPDATE des_items
   SET depende_de = ARRAY['Definición del arte', 'Arte del cliente'],
       empieza_con = 'Diseño del Arte del secundario',
       actualizado_en = now(), actualizado_por = 'migración 157'
 WHERE etapa = 'Clisé';

-- ─── 4. No se compra material de empaque sin el arte terminado ────────────
--
-- Gloria, caso E: "no se puede emitir compra de material de empaque si el
-- diseño del arte no está terminado". Hoy depende de la definicion del arte
-- pero no del diseño, y en el caso F los dos corrian juntos del dia 16 al 45.
--
-- Se agregan los dos temas de diseño que dejo la 156. El que no entre se poda
-- solo.

UPDATE des_items
   SET depende_de = ARRAY['Definición del arte', 'Arte del cliente',
                          'Diseño del Arte del secundario',
                          'Diseño del Arte del envase primario'],
       actualizado_en = now(), actualizado_por = 'migración 157'
 WHERE etapa = 'Compra de material de empaque';

-- ─── 5. El alta de producción espera al material de empaque ───────────────
--
-- Gloria, caso E: "el alta de produccion se la da una vez llegue el material
-- de empaque". En el caso F el alta terminaba el dia 29 y la compra del
-- material recien el 45.
--
-- Se nombran los dos temas que representan tener el material: la compra y el
-- tema "Material de empaque". No se cual de los dos tenia en la cabeza, y
-- nombrar los dos no hace daño: itemsDe poda el que no entro y toma el que
-- termina mas tarde. Lo que ya estaba se conserva.

UPDATE des_items
   SET depende_de = depende_de
                    || ARRAY['Compra de material de empaque', 'Material de empaque'],
       actualizado_en = now(), actualizado_por = 'migración 157'
 WHERE etapa = 'Alta plan de producción y envasado'
   AND NOT ('Compra de material de empaque' = ANY (depende_de));

-- ─── Lo que NO era un error: el caso F ────────────────────────────────────
--
-- Gloria anoto "CASO F: DA 240 DIAS, no coincide con el protocolo", que decia
-- 61. Corri el caso con el motor y la app tiene razon:
--
--   caso F como lo pedia el protocolo (Modificación)  -> 11 temas,  61 dias
--   el mismo caso contestando "Material nuevo"        -> 19 temas, 240 dias
--
-- Los 240 son exactamente los del caso B. La culpa es de como quedo escrito
-- el protocolo 3: la tabla del caso F no repetia la fila "¿El material es
-- nuevo o es una modificación?", decia "igual que el caso E hasta
-- Modificación", y venia despues de dos casos donde esa respuesta era
-- "Material nuevo".
--
-- Por eso tampoco van las otras dos observaciones del caso F --que no
-- corresponden la solicitud de muestras de material de empaque ni las pruebas
-- de empaque--: con la respuesta correcta esos dos temas NO entran. Ya estaba
-- bien.
