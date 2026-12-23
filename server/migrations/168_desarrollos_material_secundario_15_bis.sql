-- ─── La 167 no hizo nada: el tema se llama distinto ───────────────────────
--
-- La 167 quiso poner en 15 días la definición de material y dimensional del
-- secundario, también cuando es importado, y escribió el WHERE contra
-- "Definición DEL material y dimensional del empaque secundario".
--
-- El tema se llama "Definición DE material y dimensional del empaque
-- secundario". La 163 lo renombró así y yo copié el nombre de la prosa del
-- protocolo en vez de sacarlo del catálogo. El UPDATE no tocó ninguna fila y
-- no falló: un UPDATE que no encuentra nada es un UPDATE exitoso de cero
-- filas. Salió verde y no hizo nada.
--
-- Es exactamente lo que ya nos pasó con la 149 y con la 151, y la causa es
-- siempre la misma: tomar un nombre de un texto en vez de tomarlo del
-- catálogo. La 151 también nació muerta.
--
-- Acá va la misma intención con el nombre que existe. El valor de base pasa de
-- 45 a 15, así que el importado queda igual que el local; la regla
-- emp_material_sec_local sigue fijando 15 para el local y ahora dice lo mismo
-- que la base, que no molesta.
--
-- Solo el secundario, como en la 167: el primario queda 15 local y 45
-- importado.

UPDATE des_items
   SET dias = 15,
       nota = 'Cerrar el material y el dimensional del secundario con el proveedor. 15 días venga de donde venga (168): a diferencia del primario, acá no hay molde de por medio.',
       actualizado_en = now(), actualizado_por = 'migración 168'
 WHERE etapa = 'Definición de material y dimensional del empaque secundario';

-- Si esto no devuelve una fila con 15, la migración volvió a errarle al
-- nombre. Queda como rastro en el log del arranque.
DO $$
DECLARE d INTEGER;
BEGIN
    SELECT dias INTO d FROM des_items
     WHERE etapa = 'Definición de material y dimensional del empaque secundario';
    IF d IS NULL THEN
        RAISE WARNING '168: no existe el tema que se quiso cambiar. Revisar el nombre contra el catálogo.';
    ELSIF d <> 15 THEN
        RAISE WARNING '168: el tema quedó en % días y tenían que ser 15.', d;
    END IF;
END $$;
