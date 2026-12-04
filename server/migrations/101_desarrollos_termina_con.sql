-- ============================================================================
-- Un tema que no termina cuando se le acaban los días, sino con otro tema
-- ============================================================================
--
-- Claudia, 04/12/2026, dos frases seguidas:
--
--   "el diseño del arte, cuando el tipo de empaque es complejo, termina cuando
--    termina las pruebas en maquina en vessena"
--   "cuando termina el arte recien empieza el clise"
--
-- La primera no se puede escribir con lo que habia. El motor sabe decir "este
-- tema EMPIEZA cuando termina aquel" -- eso es `depende_de` -- pero no "este
-- tema TERMINA cuando termina aquel". Y es otra cosa: el arte arranca el dia
-- uno de la cadena, al mismo tiempo que el tipo de material, y no se cierra
-- hasta que la prueba en maquina dice que la etiqueta corre bien en la linea.
-- El arte no son 60 dias de trabajo y listo: son 60 dias de trabajo y despues
-- queda abierto hasta que se valida.
--
-- Por eso una columna nueva, `termina_con`, y no un numero mas grande a mano:
-- si manana alguien corrige los dias de las muestras, las pruebas se corren y
-- el arte se tiene que correr con ellas. Un 75 escrito a mano no se corre: se
-- queda viejo en silencio, que es exactamente lo que paso con los offsets
-- antes de la 095.
--
-- ─── La segunda frase, y lo que esto mueve ─────────────────────────────────
--
-- El clise ya esperaba al arte desde la 095. Lo que cambia es QUE es "el fin
-- del arte": ahora es el fin de las pruebas. Entonces la cadena del empaque
-- complejo LOCAL se alarga de 135 a 150 dias:
--
--   arte            0 → 75   (60 propios, estirado hasta las pruebas)
--   tipo y dimens.  0 → 30
--   muestras       30 → 60
--   pruebas        60 → 75
--   clise          75 → 105  (antes 60 → 90)
--   produccion    105 → 150  (antes 90 → 135)
--
-- El IMPORTADO no se mueve: ahi las pruebas cierran el dia 135 y la produccion
-- ya esperaba a las pruebas, asi que el arte se estira hasta un dia que ya
-- mandaba. Sigue en 285.
--
-- Esos 150 van en la direccion de los 210 (7 meses) que Claudia dio para el
-- empaque complejo; faltan 60. No los reparto yo: el que falta es un numero de
-- duracion, y el reparto entre las etapas ya lo habia inventado yo una vez
-- (088) y salio mal.
--
-- ─── Como se lee la columna ────────────────────────────────────────────────
--
-- El tema dura lo MAS LARGO entre sus propios dias y lo que falta para que
-- cierre el otro. Nunca lo acorta: si manana las pruebas cerraran antes que
-- los 60 dias de arte, el arte igual lleva sus 60. "Termina cuando termina
-- aquel" en el proceso quiere decir "no se da por cerrado antes", no "se
-- cierra aunque no este hecho".

ALTER TABLE des_plantillas
    ADD COLUMN IF NOT EXISTS termina_con TEXT;
ALTER TABLE des_plantillas_empaque
    ADD COLUMN IF NOT EXISTS termina_con TEXT;

COMMENT ON COLUMN des_plantillas_empaque.termina_con IS
    'Nombre de otro tema de la misma cadena: este no se cierra antes que aquel. Se estira; nunca se acorta.';

UPDATE des_plantillas_empaque
   SET termina_con = 'Pruebas en máquina en Vessena',
       actualizado_en = now(), actualizado_por = 'migración 101'
 WHERE tipo = 'complejo' AND etapa = 'Diseño del arte';

-- El empaque simple no lleva pruebas en maquina -- "solo es arte, porque el
-- dimensional ya esta" -- asi que ahi no hay con que estirarlo y no se toca.
