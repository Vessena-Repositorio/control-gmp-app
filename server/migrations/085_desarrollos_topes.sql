-- ============================================================================
-- Fechas tope propias del proyecto: arte definido y emisión de la OC
-- ============================================================================
--
-- Los hitos se calculan hacia atrás desde la fecha objetivo, y por la cadena
-- de tiempos el arte y la OC caen el mismo dia: la orden sale el dia que el
-- arte cierra. Pero eso no es lo que pide el proceso.
--
-- La hoja 6 del panel dice: "cada proyecto fija su fecha tope de emision en la
-- apertura; al llegar esa fecha sin emitir, el caso va a la reunion de
-- Compras, Marianela y Paty". O sea que la fecha tope de la OC es una decision
-- del proyecto, no un numero que sale de la cadena -- y de hecho "fecha tope
-- de definicion de arte y de emision de OC" es uno de los entregables de
-- Apertura. Sin estas dos columnas ese entregable no tenia donde escribirse.
--
-- Las condiciones que frenan la OC -- presupuesto sin recibir, pago del
-- cliente sin acordar, minimo de compra sin alcanzar -- fueron la causa de
-- atraso que mas se repitio en 2026, y no figuraban como entregable de nadie.
-- Poner la fecha adelante de lo que dice la cadena es lo que da margen para
-- resolverlas antes de que el lead time del proveedor ni siquiera arranque.
--
-- NULL significa "usar la calculada". No se completan con la calculada al
-- crear el proyecto a proposito: asi se distingue la fecha que alguien
-- decidio de la que la app dedujo, que es lo que se quiere poder mirar
-- despues.

ALTER TABLE des_proyectos
    ADD COLUMN IF NOT EXISTS fecha_tope_arte DATE,
    ADD COLUMN IF NOT EXISTS fecha_tope_oc   DATE;

COMMENT ON COLUMN des_proyectos.fecha_tope_arte IS
    'Fecha tope de definicion del arte fijada en la apertura. NULL = la que sale de la cadena.';
COMMENT ON COLUMN des_proyectos.fecha_tope_oc IS
    'Fecha tope de emision de la OC de empaque fijada en la apertura. NULL = la que sale de la cadena.';
