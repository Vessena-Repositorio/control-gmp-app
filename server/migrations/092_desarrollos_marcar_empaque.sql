-- ============================================================================
-- Que etapas del camino las manda la seccion de material de empaque
-- ============================================================================
--
-- Claudia, 02/12/2026: "la parte de material de empaque de cada bloque debe
-- obedecer a lo que diga la seccion de material de empaque".
--
-- Hoy el empaque se cuenta DOS VECES. La cadena de la seccion (088) va de
-- punta a punta -- diseño, material, dimensional, muestras, pruebas, clise,
-- produccion y embarque -- pero el camino del producto ademas tiene su propia
-- "Compra de material de empaque" en el ultimo bloque, que es justamente la
-- produccion y el embarque otra vez.
--
-- Venia de como estaba armada la planilla original, donde el bloque 1 definia
-- el material y el bloque 3 lo compraba: dos fases, cada una con su plazo. La
-- cadena de empaque junta las dos, asi que la segunda sobra.
--
-- Se marcan las etapas que son "del empaque". Cuando el proyecto elige una
-- variante, la PRIMERA de esas etapas se reemplaza por la cadena completa y
-- las demas desaparecen: el plazo del empaque sale de un solo lugar.
--
-- Si el proyecto NO elige variante -- el producto terminado importado, donde
-- el manufacturador se encarga -- las etapas quedan como estan, con sus dias
-- propios. Por eso se marcan en vez de borrarlas.

ALTER TABLE des_plantillas
    ADD COLUMN IF NOT EXISTS es_empaque BOOLEAN NOT NULL DEFAULT false;

COMMENT ON COLUMN des_plantillas.es_empaque IS
    'La manda la seccion de material de empaque: si el proyecto elige variante, estas etapas se reemplazan por esa cadena.';

UPDATE des_plantillas
   SET es_empaque = true,
       actualizado_en = now(),
       actualizado_por = 'migración 092'
 WHERE etapa IN (
       -- Donde se define el material: es la que se cambia por la cadena.
       'Material de empaque',
       -- Donde se compra: la cadena ya trae produccion y embarque, asi que
       -- esta desaparece cuando hay variante elegida.
       'Compra de material de empaque',
       'Compras material empaque'
   );

-- "Pruebas de empaque" (migracion 090) NO se marca: esa prueba el envase que
-- salio del molde nuevo, no el material impreso. Las pruebas de la etiqueta
-- estan adentro de la cadena, con otro nombre -- "Pruebas en máquina en
-- Vessena" -- justamente para que no se confundan.
--
-- "Compras producto terminado" del Estandar tampoco: ahi lo que se compra es
-- el producto hecho por un tercero, no la etiqueta.
