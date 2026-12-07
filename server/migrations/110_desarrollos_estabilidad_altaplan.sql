-- ============================================================================
-- Los ensayos, el alta y el plan de envasado se cuelgan de lo que esperan
-- ============================================================================
--
-- Claudia, 07/12/2026, mirando el Gantt del Complejo local con etiqueta simple
-- importada:
--
--   "ensayos y especificaciones comienza cuando empieza la estabilidad. Alta
--    Idempiere y datos logisticos comienzan cuando termina estabilidad. Alta
--    del plan de envasado empieza luego de que se compraron los empaques y las
--    materias primas; en el caso de que lleve moldes o maquinaria,
--    contemplarlo"
--
-- Las tres son del camino del producto y no de la etiqueta: hablan de la
-- estabilidad y de las compras, no del material impreso. Por eso van en la
-- plantilla y no en la tabla de reglas por variante.
--
-- ─── La mudanza de tramo, otra vez ─────────────────────────────────────────
--
-- Las dependencias valen ADENTRO de un tramo. Los tres temas estaban en los
-- tramos 2 y 3 -- herencia de la planilla, donde el plazo era un numero por
-- fase y no una cadena de tareas -- y lo que esperan esta en el tramo 1. Asi
-- que se mudan, igual que las muestras de MP (097), el costeo y las compras
-- (102).
--
-- Y esto DEJA EL TRAMO 2 VACIO en el Complejo: sus tres unicos temas eran
-- estos. No es un problema; el tramo nunca fue otra cosa que una forma
-- gruesa de decir "esto va despues de aquello", y a medida que se escriben las
-- dependencias de verdad el tramo va sobrando.
--
-- ─── «En el caso de que lleve moldes o maquinaria, contemplarlo» ───────────
--
-- Eso sale solo, sin escribir ninguna condicion: el equipamiento y los moldes
-- son temas OPCIONALES (096), y un tema que el proyecto no lleva no entra en
-- el plan. Una dependencia que apunte a algo que no esta se ignora sola. Asi
-- que alcanza con nombrarlos: si van, el alta del plan los espera; si no van,
-- no existen y no empujan nada.
--
-- La compra del empaque se nombra por los tres nombres que puede tener segun
-- la etiqueta que elija el proyecto -- 'Producción del empaque' en las cuatro
-- cadenas y 'Embarque' en las dos importadas -- y el motor se queda con la que
-- ocurra despues. La que no exista se ignora.
--
-- ─── Lo que mueve ──────────────────────────────────────────────────────────
--
-- Acorta el Complejo. No porque nadie trabaje menos: porque tres temas que
-- esperaban el cierre de un tramo entero pasan a esperar solo lo que de verdad
-- necesitan. Los numeros estan en el comentario de la migracion 111 y en la
-- planilla de plazos; el test los comprueba camino por camino.
--
-- ─── Lo que NO se toca ─────────────────────────────────────────────────────
--
-- El alta del plan solo se muda en el Complejo LOCAL. En el importado la
-- compra del material de empaque es un tema del camino que vive en el tramo 3
-- junto con el alta del plan, y mudar uno sin el otro dejaria la dependencia
-- colgada. Ahi el orden de los tramos ya hace el trabajo. Que ademas convenga
-- mudar los dos es una pregunta, no una deduccion.
--
-- El Estandar no tiene 'Estabilidad de fórmula' ni 'Alta plan de producción y
-- envasado'; el Simple tiene el alta pero su compra es 'Compras material
-- empaque', que es otra cosa. Ninguno de los dos se toca.

-- ─── 1. Los ensayos arrancan con la estabilidad ────────────────────────────

UPDATE des_plantillas p
   SET bloque = (SELECT e.bloque FROM des_plantillas e
                  WHERE e.tipo = p.tipo AND e.origen = p.origen
                    AND e.etapa = 'Estabilidad de fórmula'),
       empieza_con = 'Estabilidad de fórmula',
       depende_de = '{}', offset_dias = 0,
       actualizado_en = now(), actualizado_por = 'migración 110'
 WHERE p.etapa = 'Ensayos y especificaciones'
   AND EXISTS (SELECT 1 FROM des_plantillas e
                WHERE e.tipo = p.tipo AND e.origen = p.origen
                  AND e.etapa = 'Estabilidad de fórmula');

-- ─── 2. El alta Idempiere y los datos logísticos, al cerrar la estabilidad ─

UPDATE des_plantillas p
   SET bloque = (SELECT e.bloque FROM des_plantillas e
                  WHERE e.tipo = p.tipo AND e.origen = p.origen
                    AND e.etapa = 'Estabilidad de fórmula'),
       depende_de = ARRAY['Estabilidad de fórmula'],
       empieza_con = NULL, offset_dias = 0,
       actualizado_en = now(), actualizado_por = 'migración 110'
 WHERE p.etapa IN ('Alta Idempiere', 'Datos logísticos')
   AND EXISTS (SELECT 1 FROM des_plantillas e
                WHERE e.tipo = p.tipo AND e.origen = p.origen
                  AND e.etapa = 'Estabilidad de fórmula');

-- ─── 3. El plan de envasado, cuando están las compras ──────────────────────

UPDATE des_plantillas p
   SET bloque = (SELECT e.bloque FROM des_plantillas e
                  WHERE e.tipo = p.tipo AND e.origen = p.origen
                    AND e.etapa = 'Estabilidad de fórmula'),
       depende_de = ARRAY['Compra de materia prima',
                          'Producción del empaque',
                          'Embarque',
                          'Equipamiento',
                          'Moldes y matricería'],
       empieza_con = NULL, offset_dias = 0,
       actualizado_en = now(), actualizado_por = 'migración 110'
 WHERE p.etapa = 'Alta plan de producción y envasado'
   AND p.tipo = 'Complejo' AND p.origen = 'local';
