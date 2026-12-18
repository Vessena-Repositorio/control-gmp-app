-- ─── Arte y empaque: lo que va junto, junto ─────────────────────────────────
--
-- Claudia reviso el carril de Arte y empaque sobre el Gantt impreso y marco
-- tres cosas (18/12/2026):
--
--   "1 va en paralelo con diseño del arte. 2 y 3 son paralelos."
--
-- y tacho "Tipo de material y dimensional".
--
-- Hoy el carril esta encadenado donde deberia abrirse:
--
--   Solicitud de muestras de material  ->  depende de Tipo de material y
--                                          dimensional, que esta tachado
--   Pruebas de empaque                 ->  depende de Material de empaque,
--                                          que dura NOVENTA dias
--
-- La segunda es la que mas duele: las pruebas de empaque esperaban a que
-- estuviera definido el material, cuando en realidad se hacen sobre las
-- muestras que ya llegaron, igual que las pruebas en maquina. Una espera de
-- noventa dias que nadie necesitaba.
--
-- El paralelo no se escribe sacando dependencias y cruzando los dedos: se
-- escribe con `empieza_con`, que es la relacion que dice "arranca el mismo dia
-- que". Asi queda dicho en el catalogo y no depende de que los dos temas
-- caigan por casualidad al principio del tramo.
--
-- Esto toca SOLO des_items, que es el catalogo del motor de flujo. Los
-- proyectos que ya existen arman su plan con des_plantillas y no se enteran:
-- sus fechas estan comprometidas y no se tocan desde una migracion.

-- 1 · La solicitud de muestras arranca junto con el diseño del arte.
UPDATE des_items
   SET depende_de  = '{}',
       empieza_con = 'Diseño del arte',
       actualizado_en  = now(),
       actualizado_por = 'migración 130'
 WHERE etapa = 'Solicitud de muestras de material de empaque';

-- 2 y 3 · Las dos pruebas corren juntas, sobre las muestras que llegaron.
UPDATE des_items
   SET depende_de  = ARRAY['Solicitud de muestras de material de empaque'],
       empieza_con = 'Pruebas en máquina en Vessena',
       actualizado_en  = now(),
       actualizado_por = 'migración 130'
 WHERE etapa = 'Pruebas de empaque';

-- El tachado. No se borra el item: deja de entrar. Si manana resulta que si
-- va, se vuelve con una linea y sin perder como estaba cargado.
UPDATE des_item_reglas
   SET aplica = false,
       nota = COALESCE(nota, '') || ' — apagada en la 130: Claudia tachó el tema al revisar el Gantt el 18/12/2026',
       actualizado_en  = now(),
       actualizado_por = 'migración 130'
 WHERE clave = 'emp_nuevo_dimensional';
