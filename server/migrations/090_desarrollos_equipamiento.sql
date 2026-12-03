-- ============================================================================
-- Equipamiento, moldes y pruebas de empaque: tres temas, no uno
-- ============================================================================
--
-- Claudia, 02/12/2026: "separar equipamiento, moldes y pruebas de empaque
-- porque son temas diferentes".
--
-- Es la ultima etapa compuesta que quedaba del camino del producto. Esta solo
-- en el Complejo -- local e importado -- con 120 dias en el bloque 1, y junta
-- tres cosas que no las hace la misma gente ni se resuelven al mismo tiempo:
-- comprar equipamiento, fabricar el molde o la matriz, y probar el envase que
-- sale de ese molde.
--
-- Ojo que estas "pruebas de empaque" no son las "Pruebas en máquina en
-- Vessena" de la cadena de la etiqueta (migracion 088): aquellas prueban el
-- material impreso, estas el envase que salio del molde nuevo.
--
-- Mismo patron que la 087, y por la misma razon: se separa EN EL LUGAR, las
-- filas de origen se toman por id antes de renombrarlas, y los temas nuevos
-- copian dias y bloque. El total de cada camino no se mueve.

DO $$
DECLARE
    r    RECORD;
    src  RECORD;
    tema TEXT;
BEGIN
    FOR r IN
        SELECT * FROM (VALUES
            ('Equipamiento, moldes y pruebas empaque',
                ARRAY['Equipamiento', 'Moldes y matricería', 'Pruebas de empaque'])
        ) AS v(compuesto, temas)
    LOOP
        FOR src IN
            SELECT id, tipo, origen, dias, bloque
              FROM des_plantillas WHERE etapa = r.compuesto
        LOOP
            UPDATE des_plantillas SET etapa = r.temas[1] WHERE id = src.id;

            FOREACH tema IN ARRAY r.temas[2:array_length(r.temas, 1)]
            LOOP
                INSERT INTO des_plantillas (tipo, origen, orden, etapa, dias, bloque,
                                            actualizado_en, actualizado_por)
                SELECT src.tipo, src.origen,
                       (SELECT max(q.orden) + 1 FROM des_plantillas q
                         WHERE q.tipo = src.tipo AND q.origen = src.origen),
                       tema, src.dias, src.bloque, now(), 'migración 090'
                 WHERE NOT EXISTS (
                     SELECT 1 FROM des_plantillas x
                      WHERE x.tipo = src.tipo AND x.origen = src.origen AND x.etapa = tema);
            END LOOP;
        END LOOP;
    END LOOP;
END $$;
