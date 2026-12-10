-- ============================================================================
-- Un ejemplo real al lado de cada camino
-- ============================================================================
--
-- Claudia, 09/12/2026, punto E del pedido de ajustes: "Mostrarlo como ayuda al
-- elegir el camino", con los trece escritos uno por uno.
--
-- La ayuda que hay hoy explica la REGLA -- qué es un Complejo, qué es una
-- etiqueta simple -- y eso no alcanza para elegir: quien abre el proyecto sabe
-- que está haciendo un Shower Gel, no si eso es "Complejo local con etiqueta
-- simple local". El ejemplo va al revés y por eso sirve.
--
-- ─── Por qué una tabla y no una columna más ────────────────────────────────
--
-- El ejemplo no es del tipo, ni de la clase, ni de la etiqueta: es del cruce
-- de los tres. Los cuatro caminos del Complejo local comparten tipo, origen y
-- clase, y son cuatro productos distintos -- potes de cosmética, wrap around,
-- film doypack, Shower Gel -- porque lo que los separa es la etiqueta. Y en el
-- Simple local lo que los separa es el FORMATO de la etiqueta: Alberto Deter
-- es autoadhesiva y Alberto Hipoclorito es wrap around.
--
-- NULL quiere decir "cualquiera", así que un ejemplo puede valer para todo un
-- camino o para una sola combinación. Se busca de lo más específico a lo más
-- general.

CREATE TABLE IF NOT EXISTS des_ejemplos (
    id      BIGSERIAL PRIMARY KEY,
    tipo    TEXT NOT NULL CHECK (tipo IN ('Complejo', 'Estandar', 'Simple')),
    origen  TEXT NOT NULL CHECK (origen IN ('local', 'importado')),
    clase   TEXT,
    empaque_tipo    TEXT CHECK (empaque_tipo IN ('simple', 'complejo')),
    empaque_origen  TEXT CHECK (empaque_origen IN ('local', 'importado')),
    variante        TEXT,
    ejemplo TEXT NOT NULL,
    aplica  BOOLEAN NOT NULL DEFAULT true,
    actualizado_en  TIMESTAMPTZ,
    actualizado_por TEXT
);

COMMENT ON TABLE des_ejemplos IS
    'Un producto de verdad por combinación, para mostrarlo al elegir el camino. NULL en una columna = vale para cualquier valor de esa columna.';

CREATE INDEX IF NOT EXISTS des_ejemplos_camino_idx
    ON des_ejemplos (tipo, origen, clase);

INSERT INTO des_ejemplos
    (tipo, origen, clase, empaque_tipo, empaque_origen, variante, ejemplo,
     actualizado_en, actualizado_por) VALUES

 -- Los cuatro del Complejo local: lo que cambia es la etiqueta.
 ('Complejo','local','Desarrollo completo','complejo','importado',NULL,
  'Potes de cosmética, full body termocontraíble', now(),'migración 125'),
 ('Complejo','local','Desarrollo completo','complejo','local',NULL,
  'Wrap around; línea existente o maquila a tercero', now(),'migración 125'),
 ('Complejo','local','Desarrollo completo','simple','importado',NULL,
  'Film doypack', now(),'migración 125'),
 ('Complejo','local','Desarrollo completo','simple','local',NULL,
  'Shower Gel', now(),'migración 125'),

 -- El Estándar: acá lo que separa es la clase, no la etiqueta.
 ('Estandar','local','Producto terminado nuevo',NULL,NULL,NULL,
  'Vanish', now(),'migración 125'),
 ('Estandar','local','Cambio de activo de la fórmula',NULL,NULL,NULL,
  'Optimización de costos', now(),'migración 125'),
 ('Estandar','importado','Producto terminado nuevo',NULL,NULL,NULL,
  'Cápsulas nuevas', now(),'migración 125'),
 ('Estandar','importado','Cambio de activo de la fórmula',NULL,NULL,NULL,
  'Cápsulas', now(),'migración 125'),

 -- El Simple local, nueva marca: lo que separa es el FORMATO de la etiqueta.
 ('Simple','local','Incorporación de nueva marca','simple','local','Autoadhesiva',
  'Alberto Deter', now(),'migración 125'),
 ('Simple','local','Incorporación de nueva marca','simple','local','Wrap around',
  'Alberto Hipoclorito', now(),'migración 125'),
 ('Simple','local','Incorporación de nueva marca','simple','importado',NULL,
  'Doypack Alberto', now(),'migración 125'),

 ('Simple','local','Cambio de color o fragancia',NULL,NULL,NULL,
  'Cristal Lavanda', now(),'migración 125'),
 ('Simple','importado','Cambio de presentación',NULL,NULL,NULL,
  'Cápsulas, nueva presentación 60 g', now(),'migración 125')

ON CONFLICT DO NOTHING;
