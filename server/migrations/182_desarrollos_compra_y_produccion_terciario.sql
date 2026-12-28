-- ─── La caja también se compra y se fabrica ───────────────────────────────
--
-- Claudia, 28/12/2026, sobre el caso H del protocolo 7 --la modificación que
-- toca solo el terciario--: "faltó la compra de la caja 10 días y la
-- fabricación de la caja 45 días, la fabricación va después que termina la
-- compra y la compra va luego que termina el shipping test".
--
-- La 177 trajo el terciario pero se quedó a mitad de camino: pedía muestras,
-- las probaba en máquina y les hacía el shipping test, y ahí el plan se
-- terminaba. Nunca se compraba ni se fabricaba la caja.
--
-- Los dos temas nuevos siguen el nombre de las otras dos mitades --'Compra
-- del material del empaque primario', 'Producción del empaque secundario'--
-- para que el Gantt se lea parejo, y van en el mismo orden (409 y 410).
--
-- SOBRE DE QUÉ DEPENDE LA COMPRA. Ella dijo "luego que termina el shipping
-- test". La até a las DOS pruebas, el shipping test y la de máquina, no solo
-- a una. Las dos arrancan juntas sobre las mismas muestras y duran 30 días,
-- así que hoy terminan el mismo día y da exactamente igual. Pero si alguna
-- cambia de duración, atarla a una sola dejaría la compra adelantándose a la
-- otra. Es el mismo descuido que la 181 tuvo que arreglar en la compra del
-- primario, que dependía solo de temas de arte y quedaba ordenada de
-- casualidad. Si prefiere que mire solo el shipping test, es una línea.

INSERT INTO des_items (etapa, bloque, dias, orden, carril, depende_de, nota,
                       actualizado_en, actualizado_por)
SELECT v.etapa, i.bloque, v.dias, v.orden, i.carril, v.dep, v.nota, now(), 'migración 182'
  FROM (VALUES
   ('Compra del material del empaque terciario', 10, 409,
    ARRAY['Shipping test del empaque terciario',
          'Prueba en máquina del empaque terciario'],
    'Emitir la compra de la caja o la funda, una vez que pasó las dos pruebas.'),
   ('Producción del empaque terciario', 45, 410,
    ARRAY['Compra del material del empaque terciario'],
    'El proveedor fabrica la caja o la funda.')
  ) AS v(etapa, dias, orden, dep, nota)
  CROSS JOIN (SELECT bloque, carril FROM des_items
               WHERE etapa = 'Solicitud de muestras del empaque terciario') AS i
ON CONFLICT (etapa) DO NOTHING;

INSERT INTO des_item_reglas (clave, item, efecto, prioridad, depende_de, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('terc_compra', 'Compra del material del empaque terciario', 'entra', 0, NULL,
  'Si el terciario se modifica, hay caja que comprar.', now(), 'migración 182'),
 ('terc_produccion', 'Producción del empaque terciario', 'entra', 0, NULL,
  'Y caja que fabricar.', now(), 'migración 182')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, r.clave, c.pregunta, c.valor
  FROM (VALUES
   ('terc_compra',     'empaque_nuevo',         'modificacion'),
   ('terc_compra',     'empaque_hay_terciario', 'si'),
   ('terc_produccion', 'empaque_nuevo',         'modificacion'),
   ('terc_produccion', 'empaque_hay_terciario', 'si')
  ) AS c(regla_clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = c.regla_clave
ON CONFLICT DO NOTHING;
