-- ─── Las pruebas en máquina llevan 30 días ─────────────────────────────────
--
-- Claudia, 18/12/2026: "pruebas en maquina son 30 dias". Estaban cargadas con
-- 15, heredados de la plantilla vieja.
--
-- Quedan igual que las pruebas de empaque, que tambien son 30, y las dos
-- arrancan juntas el dia siguiente a la solicitud de muestras (130). Asi que
-- ahora ademas CIERRAN el mismo dia, sin necesidad de atarlas: salen de la
-- misma fecha y duran lo mismo.
--
-- No mueve la fecha del proyecto. Las dos definiciones esperan a las DOS
-- pruebas, y la que mandaba ya era la de empaque con sus 30 dias.

UPDATE des_items
   SET dias = 30,
       actualizado_en = now(), actualizado_por = 'migración 135'
 WHERE etapa = 'Pruebas en máquina en Vessena';
