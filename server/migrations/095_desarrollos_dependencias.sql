-- ============================================================================
-- Dependencias: cada tema dice de cuáles depende, y el desfase se calcula
-- ============================================================================
--
-- Claudia, 03/12/2026, enumerando el encadenado real:
--
--   · la estabilidad es posterior al desarrollo de la formula
--   · la habilitacion MSP es luego de terminar estabilidad
--   · la solicitud de muestras del material de empaque es luego de definir el
--     material de empaque
--   · las pruebas en maquina son despues de que llegaron las muestras
--   · el clise es luego de haber definido el material de empaque, dimensional
--     y arte -- "lo que ocurra posterior"
--
-- Ese ultimo es el que no entra en un desfase escrito a mano. "Lo que ocurra
-- posterior" no es un numero: es el maximo entre dos cosas que pueden cambiar
-- de duracion. Con offsets fijos, corregir los dias del arte dejaba el clise
-- arrancando antes de que el arte terminara, en silencio.
--
-- Entonces el dato pasa a ser la DEPENDENCIA y el desfase se calcula. Quien
-- edite un plazo no tiene que recalcular nada a mano: el resto se acomoda.
--
-- Las dependencias valen dentro de un mismo bloque. Entre bloques ya hay un
-- orden -- el siguiente empieza cuando cierra el anterior -- asi que ahi no
-- hacen falta.
--
-- ─── Lo que esto CAMBIA en los plazos, y hay que mirarlo ───────────────────
--
-- La cadena del empaque estaba cargada como una fila india: cada etapa detras
-- de la anterior. Con las dependencias reales, varias corren en paralelo -- el
-- arte junto con el tipo de material, el clise sin esperar las muestras -- y
-- el complejo local pasa de 210 dias a 135.
--
-- Los 210 eran un numero de Claudia (7 meses) y el reparto entre etapas lo
-- hice yo. Si el total tiene que seguir siendo 7 meses, lo que esta corto son
-- las DURACIONES, no las dependencias: se corrigen en la pantalla Plantillas,
-- que muestra el total de cada cadena.

ALTER TABLE des_plantillas
    ADD COLUMN IF NOT EXISTS depende_de TEXT[] NOT NULL DEFAULT '{}';
ALTER TABLE des_plantillas_empaque
    ADD COLUMN IF NOT EXISTS depende_de TEXT[] NOT NULL DEFAULT '{}';

COMMENT ON COLUMN des_plantillas.depende_de IS
    'Etapas del mismo bloque que tienen que terminar antes. El desfase se calcula de acá.';

-- ─── Camino del producto ────────────────────────────────────────────────────
UPDATE des_plantillas SET depende_de = ARRAY['Desarrollo de fórmula'], offset_dias = 0
 WHERE etapa = 'Estabilidad de fórmula';

UPDATE des_plantillas SET depende_de = ARRAY['Estabilidad de fórmula'], offset_dias = 0
 WHERE etapa = 'Habilitación MSP' AND tipo = 'Complejo';

-- ─── Cadena del material de empaque ─────────────────────────────────────────
UPDATE des_plantillas_empaque SET depende_de = ARRAY['Tipo de material y dimensional']
 WHERE etapa = 'Solicitud de muestras';

UPDATE des_plantillas_empaque SET depende_de = ARRAY['Solicitud de muestras']
 WHERE etapa = 'Pruebas en máquina en Vessena';

-- El clise espera al arte Y al dimensional: arranca con el que termine ultimo.
UPDATE des_plantillas_empaque
   SET depende_de = ARRAY['Diseño del arte', 'Tipo de material y dimensional']
 WHERE etapa = 'Clisé';

-- La produccion va despues del clise donde hay clise, y donde no -- el
-- importado -- despues del arte y del dimensional. En los dos casos espera
-- tambien las pruebas en maquina: no se manda a imprimir la tirada entera
-- antes de probar el material. Esto ultimo lo deduje; si la tirada puede salir
-- sin esperar las pruebas, se saca de acá.
UPDATE des_plantillas_empaque
   SET depende_de = ARRAY['Clisé', 'Pruebas en máquina en Vessena']
 WHERE etapa = 'Producción del empaque' AND tipo = 'complejo' AND origen = 'local';

UPDATE des_plantillas_empaque
   SET depende_de = ARRAY['Diseño del arte', 'Tipo de material y dimensional',
                          'Pruebas en máquina en Vessena']
 WHERE etapa = 'Producción del empaque' AND tipo = 'complejo' AND origen = 'importado';

UPDATE des_plantillas_empaque SET depende_de = ARRAY['Clisé']
 WHERE etapa = 'Producción del empaque' AND tipo = 'simple' AND origen = 'local';

UPDATE des_plantillas_empaque SET depende_de = ARRAY['Diseño del arte']
 WHERE etapa = 'Producción del empaque' AND tipo = 'simple' AND origen = 'importado';

UPDATE des_plantillas_empaque SET depende_de = ARRAY['Producción del empaque']
 WHERE etapa = 'Embarque';
