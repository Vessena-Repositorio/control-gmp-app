-- ============================================================================
-- Un tema por etapa: el empaque, el MSP y la materia prima dejan de ir juntos
-- ============================================================================
--
-- Claudia, 02/12/2026: "tengo que separar los temas, ejemplo empaque es un
-- tema, MSP es otro tema, materia prima es otro tema, solicitud de muestras es
-- otro tema, alta idempiere y pruebas sensoriales son separados, osea pueden
-- correr paralelo pero son temas diferentes con sus fechas".
--
-- La planilla venia con etapas compuestas: "Material empaque + Habilitación
-- MSP + Solicitud muestras" era UNA fila con UN plazo. Mientras el hito era el
-- bloque entero daba igual; ahora que cada tema tiene su fecha y su
-- responsable, juntarlos esconde cual es el que va tarde.
--
-- Se separan EN EL LUGAR, sin borrar nada: la fila existente se queda con el
-- primer tema y los demas entran como filas nuevas del MISMO bloque -- siguen
-- corriendo en paralelo -- copiando los dias de la original.
--
-- Copiar los dias es a proposito. Nadie sabe todavia cuanto lleva cada tema
-- por separado, y repartirlos a ojo seria inventar. Copiandolos, el total de
-- cada camino no se mueve ni un dia (el bloque dura lo que la etapa mas larga,
-- y todas quedan iguales), asi que esta migracion NO cambia ninguna fecha.
-- Cada tema se ajusta despues desde la pantalla Plantillas, que para eso esta.
--
-- Tampoco se borra y recarga la tabla: si alguien ya corrigio los 45 dias del
-- empaque del estandar a 210, esa correccion se conserva y se propaga a los
-- temas que salen de esa fila.

DO $$
DECLARE
    r    RECORD;
    tema TEXT;
BEGIN
    FOR r IN
        SELECT * FROM (VALUES
            ('Desarrollo fórmula + estabilidad + MSP + empaque',
                ARRAY['Desarrollo de fórmula', 'Estabilidad de fórmula',
                      'Habilitación MSP', 'Material de empaque']),
            ('Material empaque + Habilitación MSP + Solicitud muestras',
                ARRAY['Material de empaque', 'Habilitación MSP', 'Solicitud de muestras']),
            ('Registro MSP + Material empaque + Estabilidad MP',
                ARRAY['Material de empaque', 'Registro MSP', 'Estabilidad de materia prima']),
            ('Alta Idempiere + Pruebas sensoriales',
                ARRAY['Alta Idempiere', 'Pruebas sensoriales']),
            ('Gestión muestras + Cotizaciones MP/COMP',
                ARRAY['Solicitud de muestras', 'Cotizaciones de MP y componentes']),
            ('Compras (MP + material empaque)',
                ARRAY['Compra de material de empaque', 'Compra de materia prima'])
        ) AS v(compuesto, temas)
    LOOP
        -- La fila que estaba se queda con el primer tema: conserva su id, sus
        -- dias (editados o no) y su orden.
        UPDATE des_plantillas SET etapa = r.temas[1] WHERE etapa = r.compuesto;

        -- Los demas temas entran como filas nuevas del mismo bloque. Uno por
        -- sentencia, asi cada (tipo, origen) recibe exactamente una fila y el
        -- orden calculado no choca consigo mismo.
        FOREACH tema IN ARRAY r.temas[2:array_length(r.temas, 1)]
        LOOP
            INSERT INTO des_plantillas (tipo, origen, orden, etapa, dias, bloque,
                                        actualizado_en, actualizado_por)
            SELECT p.tipo, p.origen,
                   (SELECT max(q.orden) + 1 FROM des_plantillas q
                     WHERE q.tipo = p.tipo AND q.origen = p.origen),
                   tema, p.dias, p.bloque, now(), 'migración 087'
              FROM des_plantillas p
             WHERE p.etapa = r.temas[1]
               -- Idempotente: si la migracion ya corrio, no duplica.
               AND NOT EXISTS (
                   SELECT 1 FROM des_plantillas x
                    WHERE x.tipo = p.tipo AND x.origen = p.origen AND x.etapa = tema);
        END LOOP;
    END LOOP;
END $$;

-- Las etapas ya copiadas a un proyecto NO se tocan. Un proyecto abierto tiene
-- su plan comprometido; rehacerselo porque cambio el catalogo seria cambiarle
-- el compromiso por un calculo nuevo. Los proyectos que se abran de ahora en
-- adelante nacen con los temas separados.

-- Cada tema termina a sus propios dias, asi que la fecha de fin ya no es la
-- del bloque. Se guarda tambien cuando arranca, que es lo que permite ver el
-- tramo completo y no solo su final.
ALTER TABLE des_proyecto_etapas
    ADD COLUMN IF NOT EXISTS fecha_inicio DATE;

COMMENT ON COLUMN des_proyecto_etapas.fecha_inicio IS
    'Cuando arranca el tema: el fin del bloque anterior. Todas las etapas de un bloque comparten inicio, no fin.';
