-- ============================================================================
-- Los moldes de envase: 60 días, y prontos para las pruebas en máquina
-- ============================================================================
--
-- Claudia, 04/12/2026:
--
--   "tengo un tema con moldes de envases para produccion local: la idea es que
--    este pronto para cuando se tiene que hacer las pruebas en maquina en
--    vessena. Los moldes, entre diseño y todo, son 60 dias"
--
-- Dos cosas, y la segunda es una forma de relacion que el motor no sabia decir.
--
-- ─── 1. Sesenta días, no ciento veinte ─────────────────────────────────────
--
-- 'Moldes y matricería' tenia 120 dias y eran mios: salieron de partir
-- 'Equipamiento, moldes y pruebas empaque' (090), que valia 120 enteros, y le
-- copie los 120 a cada una de las tres. Es el mismo error que ya se corrigio
-- con las especificaciones (100), los datos logisticos (104) y el equipamiento
-- (105): un total repartido a ojo entre sus partes.
--
-- Solo el LOCAL, que es lo que ella dijo. El importado se queda con mis 120 sin
-- confirmar.
--
-- ─── 2. "Pronto para", que no es ninguna de las tres que ya había ──────────
--
-- Las relaciones que el motor sabia:
--
--   depende_de   arranca cuando termina aquel
--   empieza_con  arranca cuando arranca aquel
--   termina_con  no cierra antes que aquel
--
-- Y lo que ella dijo no es ninguna: el molde tiene que estar PRONTO PARA
-- cuando empiezan las pruebas. Es una fecha tope, no un encadenado. Si se
-- escribiera como dependencia pasaria lo contrario de lo que hace falta --
-- las pruebas esperarian al molde -- y con `termina_con` el molde se estiraria
-- hasta que las pruebas CIERREN, que es tarde.
--
-- Se podria dejar en 60 dias y listo: hoy el molde va del dia 0 al 60 y las
-- pruebas arrancan el 60, asi que llega justo. Pero eso es una coincidencia
-- aritmetica, no un compromiso escrito: el dia que alguien corrija los dias de
-- la cadena, el molde deja de llegar y nadie se enteraria. Es exactamente el
-- silencio que hubo que arreglar con los desfases a mano (095) y con el arte
-- (101).
--
-- Entonces entra `pronto_para`, y es la unica relacion que NO MUEVE NINGUNA
-- FECHA. El tema arranca con su tramo y dura sus dias; de ahi sale una HOLGURA
-- contra el arranque del otro, y el plan la informa. Hoy la holgura del molde
-- local es 0 -- llega el mismo dia, sin margen -- y si manana se vuelve
-- negativa la app lo va a decir en vez de acomodar las fechas por su cuenta.
--
-- Adelantar el molde solo para que entre, o estirar la fecha del proyecto
-- hasta que entre, serian las dos maneras de tapar el problema. La tercera es
-- decirlo.
--
-- ─── Lo que mueve ──────────────────────────────────────────────────────────
--
-- Ninguna fecha objetivo. El tramo 1 del Complejo local dura 300 dias y lo
-- manda el equipamiento (105); el molde pasa de ocupar 120 dias a ocupar 60,
-- bien adentro. El Complejo local sigue en 345 con equipamiento y 285 sin.
--
-- Y OJO con la holgura cero: 'Pruebas en máquina en Vessena' esta en la CADENA
-- del empaque, asi que el compromiso solo se puede controlar en un proyecto
-- que haya elegido variante de empaque. Uno que no elija -- el producto
-- terminado importado -- no tiene con que comparar, y la app no inventa un
-- veredicto: muestra el compromiso sin cumplir ni incumplir.

ALTER TABLE des_plantillas
    ADD COLUMN IF NOT EXISTS pronto_para TEXT;
ALTER TABLE des_plantillas_empaque
    ADD COLUMN IF NOT EXISTS pronto_para TEXT;

COMMENT ON COLUMN des_plantillas.pronto_para IS
    'Nombre de otro tema: este tiene que estar cerrado para cuando aquel arranque. No mueve fechas; de acá sale la holgura y el aviso cuando no llega.';

UPDATE des_plantillas
   SET dias = 60,
       pronto_para = 'Pruebas en máquina en Vessena',
       actualizado_en = now(), actualizado_por = 'migración 106'
 WHERE etapa = 'Moldes y matricería' AND origen = 'local';

-- Los proyectos ya abiertos se llevan el compromiso igual que el carril: no les
-- mueve ninguna fecha, pero deja que su ficha avise si el molde no llega. La
-- holgura no se guarda -- sale de las dos fechas guardadas cada vez que se lee
-- -- asi que si alguien corre una etapa a mano el aviso se entera.
ALTER TABLE des_proyecto_etapas
    ADD COLUMN IF NOT EXISTS pronto_para TEXT;

UPDATE des_proyecto_etapas pe
   SET pronto_para = 'Pruebas en máquina en Vessena'
  FROM des_proyectos p
 WHERE pe.proyecto_id = p.id
   AND pe.etapa = 'Moldes y matricería'
   AND p.origen = 'local'
   AND pe.pronto_para IS NULL;
