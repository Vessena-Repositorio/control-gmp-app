-- ─── La solicitud de la etiqueta estaba dos veces ─────────────────────────
--
-- Claudia, 23/12/2026, mirando el caso C: "dice solicitud del material de la
-- etiqueta y además dice solicitud de muestras de material de empaque
-- secundario, esto es lo mismo".
--
-- Tiene razón. "Solicitud de material de etiqueta" la creó la 147, cuando el
-- empaque era uno solo y no había forma de pedir el material del secundario.
-- La 159 partió la solicitud de muestras en primario y secundario, y desde ahí
-- el tema de la etiqueta quedó duplicando a la mitad del secundario.
--
-- Lo único propio que tenía era ESPERAR AL MOLDE, que fue el pedido original
-- de la 147: "la solicitud de material de etiqueta es posterior a que se
-- finaliza el molde en caso de que sea la respuesta sí para un primario que
-- lleva molde nuevo y etiqueta nueva". Eso no se pierde: pasa a la mitad del
-- secundario.

-- ─── 1. El tema de la etiqueta deja de entrar ─────────────────────────────
--
-- Se retira la regla, no el tema: los proyectos que ya lo tienen en su plan
-- lo conservan.

UPDATE des_item_reglas
   SET aplica = false,
       nota = 'Retirada por la 164: duplicaba a "Solicitud de muestras del empaque secundario", que creó la 159.',
       actualizado_en = now(), actualizado_por = 'migración 164'
 WHERE clave = 'etiqueta_solicitud';

-- ─── 2. La espera del molde pasa al secundario ────────────────────────────
--
-- Con molde nuevo no se puede pedir el material del secundario hasta que el
-- molde esté: hace falta la geometría final del envase para dimensionar la
-- etiqueta. Las dos reglas repiten entera la condición de entrada, porque una
-- regla 'depende' también mete el tema en el plan.

INSERT INTO des_item_reglas (clave, item, efecto, depende_de, prioridad, nota,
                             actualizado_en, actualizado_por)
VALUES
 ('emp_sec_muestras_tras_molde', 'Solicitud de muestras del empaque secundario', 'depende',
  ARRAY['Moldes y matricería'], 10,
  'Con molde nuevo el material del secundario se pide cuando el molde está: antes no hay geometría que dimensionar.',
  now(), 'migración 164'),
 ('emp_sec_muestras_tras_molde_tapa', 'Solicitud de muestras del empaque secundario', 'depende',
  ARRAY['Moldes y matricería'], 10,
  'La otra mitad del par: el molde de la tapa pide lo mismo.',
  now(), 'migración 164')
ON CONFLICT (clave) DO NOTHING;

INSERT INTO des_item_regla_condiciones (regla, regla_clave, pregunta, valor)
SELECT r.id, r.clave, c.pregunta, c.valor
  FROM (VALUES
   ('emp_sec_muestras_tras_molde',      'empaque_nuevo',          'nuevo'),
   ('emp_sec_muestras_tras_molde',      'empaque_hay_secundario', 'si'),
   ('emp_sec_muestras_tras_molde',      'envase_molde',           'si'),
   ('emp_sec_muestras_tras_molde_tapa', 'empaque_nuevo',          'nuevo'),
   ('emp_sec_muestras_tras_molde_tapa', 'empaque_hay_secundario', 'si'),
   ('emp_sec_muestras_tras_molde_tapa', 'tapa_molde',             'si')
  ) AS c(regla_clave, pregunta, valor)
  JOIN des_item_reglas r ON r.clave = c.regla_clave
ON CONFLICT DO NOTHING;

-- ─── 3. Lo que me quedó mal en la 159 ─────────────────────────────────────
--
-- En la 159 arreglé des_items.depende_de y me olvidé de que des_item_reglas
-- TAMBIÉN tiene su propia columna depende_de. Cuatro reglas del molde seguían
-- nombrando "Solicitud de muestras de material de empaque", que ya no existe.
--
-- No era inofensivo: esas reglas PISAN el depende_de del tema. Cuando el
-- envase lleva molde, las pruebas quedaban dependiendo solo del molde y
-- perdían la dependencia de las muestras, así que podían arrancar antes de que
-- las muestras llegaran. Solo se veía con envase fabricado en Vessena, que no
-- es ninguno de los casos que corrieron hoy.

UPDATE des_item_reglas
   SET depende_de = array_replace(depende_de, 'Solicitud de muestras de material de empaque',
                                  'Solicitud de muestras del empaque primario'),
       actualizado_en = now(), actualizado_por = 'migración 164'
 WHERE 'Solicitud de muestras de material de empaque' = ANY (depende_de);
