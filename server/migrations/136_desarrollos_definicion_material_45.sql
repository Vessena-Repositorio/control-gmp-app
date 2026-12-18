-- ─── Definir el material lleva 45 días, no 90 ──────────────────────────────
--
-- Claudia, 18/12/2026: "definicion de material de empaque son 45 dias".
--
-- Los 90 venian del tema viejo que se llamaba "Material de empaque" y que
-- mezclaba dos cosas: definir cual va y conseguirlo. Desde la 132 conseguirlo
-- es un tema aparte --"Compra de material de empaque", 30 dias, el 5 del
-- carril-- asi que los 90 contaban la compra dos veces.

UPDATE des_items
   SET dias = 45,
       actualizado_en = now(), actualizado_por = 'migración 136'
 WHERE etapa = 'Definición de Material de empaque';
