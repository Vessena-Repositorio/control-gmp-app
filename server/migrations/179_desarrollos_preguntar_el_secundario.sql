-- ─── En una modificación hay que preguntar si la etiqueta se toca ─────────
--
-- Claudia, 28/12/2026, probando el caso E del protocolo 6: "dice que se
-- modifica el empaque primario y es rígido, o sea que el secundario es
-- etiqueta, NO PREGUNTA si se cambia el secundario y luego pregunta qué se
-- cambia en el secundario".
--
-- Tenía razón y es una contradicción: la app nunca preguntaba SI la etiqueta
-- cambiaba, pero después preguntaba QUÉ se le cambiaba.
--
-- De dónde salía. La 158 le puso a empaque_hay_secundario, como columna, un
-- "si el primario es rígido, el secundario va sí". Eso lo pidió ella misma el
-- 23/12 y para MATERIAL NUEVO está bien: no se puede vender un producto con
-- envase rígido y sin etiqueta.
--
-- Pero una MODIFICACIÓN es otra cosa. Cambiarle la medida a la botella no
-- obliga a tocar la etiqueta: puede quedar la misma. Ahí la pregunta tiene
-- que hacerse, y la 178 --que dejó elegir los niveles-- no pudo hacerla
-- porque esta columna seguía contestándola sola.
--
-- La columna no alcanza para distinguir los dos casos: fija_si_pregunta es
-- una sola. Así que la condición se muda a una puerta de la 172, que admite
-- varias: rígido Y material nuevo.
--
-- Qué NO se toca: el "cierra" cuando el primario es flexible. Un doypack
-- lleva el arte impreso encima y no tiene etiqueta, ni nuevo ni modificado.
-- Y si en una modificación solo se toca el secundario, el primario queda sin
-- contestar, la puerta no corre y la pregunta se hace igual.

-- ── 1. Sacar la condición de la columna ───────────────────────────────────

UPDATE des_preguntas
   SET fija_si_pregunta = NULL,
       fija_si_valores  = NULL,
       fija_valor       = NULL,
       actualizado_en = now(), actualizado_por = 'migración 179'
 WHERE clave = 'empaque_hay_secundario';

-- ── 2. Ponerla como puerta, con las dos condiciones ───────────────────────

INSERT INTO des_pregunta_puertas (clave, pregunta, tipo, valor, prioridad, nota,
                                  actualizado_en, actualizado_por)
VALUES
 ('sec_rigido_nuevo', 'empaque_hay_secundario', 'fija', 'si', 1,
  'La regla de la 158, acotada: un envase rígido NUEVO lleva etiqueta sí o sí. En una modificación se pregunta, porque la etiqueta puede quedar como está.',
  now(), 'migración 179')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_pregunta_puerta_condiciones (puerta, pregunta, valor)
VALUES
 ('sec_rigido_nuevo', 'empaque_primario', 'rigido'),
 ('sec_rigido_nuevo', 'empaque_nuevo',    'nuevo')
ON CONFLICT DO NOTHING;
