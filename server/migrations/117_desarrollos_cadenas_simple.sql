-- ============================================================================
-- Las cadenas de etiqueta del Simple, que no son las del Complejo
-- ============================================================================
--
-- Claudia, 07/12/2026, confirmando: "sí, la cadena de arte arranca al cerrar
-- el arte". Y sobre el Simple local con etiqueta compleja, que ella misma
-- habia marcado como existente: "no existe en realidad".
--
-- Mirando su hoja de Etiquetas se ve por que el Simple necesita cadenas
-- propias: NINGUNA de las tres que describio arranca con 'Diseño del arte'.
--
--   simple local · autoadhesiva   etiqueta autoadhesiva, clise incluido   45
--   simple local · wrap around    clise 30 → produccion 45
--   simple importada              produccion 45 → embarque 120
--
-- En el Complejo el arte vive ADENTRO de la cadena. En el Simple el arte es un
-- tema aparte -- lo hace el cliente o lo hace Vessena -- y la cadena empieza
-- despues. No es una subdivision de las que ya hay: son otras.
--
-- ─── Dos columnas, y cada una dice una cosa ────────────────────────────────
--
--   tipo_producto  para que tipo de producto es esta cadena. NULL = para
--                  cualquiera, que es como quedan las cuatro del Complejo.
--   variante       el formato de la etiqueta: autoadhesiva o wrap around. Solo
--                  tiene sentido en las locales, que es donde los tiempos
--                  cambian.
--
-- Al elegir la cadena se prefiere la que coincide con el tipo de producto, y
-- si no hay, la que vale para cualquiera. Asi el Complejo sigue tomando las
-- suyas sin que nada lo toque, que es lo que Claudia pidio.
--
-- Los `orden` nuevos arrancan en 101 para no chocar con el UNIQUE viejo, que
-- lleva (tipo, origen, orden) y no se puede borrar sin saber el nombre exacto
-- que le puso Postgres.

ALTER TABLE des_plantillas_empaque
    ADD COLUMN IF NOT EXISTS tipo_producto TEXT,
    ADD COLUMN IF NOT EXISTS variante TEXT;
ALTER TABLE des_proyectos
    ADD COLUMN IF NOT EXISTS empaque_variante TEXT;

COMMENT ON COLUMN des_plantillas_empaque.tipo_producto IS
    'Para qué tipo de producto es esta cadena. NULL = para cualquiera (las del Complejo).';
COMMENT ON COLUMN des_plantillas_empaque.variante IS
    'Formato de la etiqueta: autoadhesiva o wrap around. Solo en las locales, que es donde los tiempos cambian.';
COMMENT ON COLUMN des_proyectos.empaque_variante IS
    'Formato de etiqueta que eligió el proyecto, cuando su cadena ofrece más de uno.';

CREATE UNIQUE INDEX IF NOT EXISTS des_plant_empaque_cadena_idx
    ON des_plantillas_empaque
       (tipo, origen, COALESCE(tipo_producto, ''), COALESCE(variante, ''), orden);

-- ─── Las tres cadenas del Simple ───────────────────────────────────────────
--
-- Cada una arranca al cerrar el arte. Se nombran los dos artes posibles -- el
-- del cliente y el de Vessena -- y el que no exista en el plan se ignora solo.

INSERT INTO des_plantillas_empaque
    (tipo, origen, tipo_producto, variante, orden, etapa, dias, depende_de, carril,
     actualizado_en, actualizado_por) VALUES
 ('simple','local','Simple','Autoadhesiva',101,'Etiqueta autoadhesiva (clisé incluido)',45,
  ARRAY['Arte del cliente','Arte de Vessena'],'Arte y empaque', now(),'migración 117'),

 ('simple','local','Simple','Wrap around',101,'Clisé',30,
  ARRAY['Arte del cliente','Arte de Vessena'],'Arte y empaque', now(),'migración 117'),
 ('simple','local','Simple','Wrap around',102,'Producción del empaque',45,
  ARRAY['Clisé'],'Arte y empaque', now(),'migración 117'),

 ('simple','importado','Simple',NULL,101,'Producción del empaque',45,
  ARRAY['Arte del cliente','Arte de Vessena'],'Arte y empaque', now(),'migración 117'),
 ('simple','importado','Simple',NULL,102,'Embarque',120,
  ARRAY['Producción del empaque'],'Arte y empaque', now(),'migración 117')
ON CONFLICT DO NOTHING;

-- ─── El Simple local no lleva etiqueta compleja ────────────────────────────
--
-- Ella la habia marcado como existente en la hoja «Combinaciones» y despues lo
-- corrigio: "no existe en realidad". Un Simple es un cambio de presentacion,
-- de marca o de color: no estrena material de empaque.

UPDATE des_etiquetas_camino
   SET permite = ARRAY['simple'],
       nota = 'Solo simple. La compleja la marcó como existente y después la corrigió: «no existe en realidad».',
       actualizado_en = now(), actualizado_por = 'migración 117'
 WHERE tipo = 'Simple' AND origen = 'local';
