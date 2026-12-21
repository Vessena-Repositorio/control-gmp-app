-- ─── "Dimensional de Vessena" pasa a llamarse "Dimensional preliminar" ─────
--
-- Claudia, mirando el caso A del protocolo: "este ciclo esta bien, solo que
-- deberia decir DIMENSIONAL PRELIMINAR". El ciclo no se toca: es el nombre.
--
-- PARECE UN RENOMBRE Y ES SEIS. El nombre es la clave primaria de des_items,
-- pero solo des_item_reglas.item lo referencia de verdad (ON UPDATE CASCADE).
-- En todo el resto el tema se nombra como texto suelto, sin clave foranea, y
-- el cascade no lo toca. Barrido del catalogo, el nombre viejo aparece en:
--
--   des_items.etapa           1   el renombre
--   des_item_reglas.item      3   cascadea solo
--   des_items.depende_de      2   "Definicion del arte" y "Arte del cliente"
--   des_plantillas.etapa      1   el motor viejo
--   des_plantillas.depende_de 2   idem
--   des_proyecto_etapas.etapa ?   los planes ya materializados
--
-- Las dos de des_items.depende_de son las importantes: ahi el arte espera al
-- dimensional. Si se renombra sin arreglarlas, itemsDe poda la dependencia
-- --el nombre ya no coincide con ningun tema-- y el arte arranca antes, sin
-- que nada falle ni avise.

UPDATE des_items
   SET etapa = 'Dimensional preliminar',
       actualizado_en = now(), actualizado_por = 'migración 149'
 WHERE etapa = 'Dimensional de Vessena';

-- Los temas que lo esperan. array_replace cambia solo esa entrada y deja las
-- otras dependencias como estaban.
UPDATE des_items
   SET depende_de = array_replace(depende_de,
                                  'Dimensional de Vessena',
                                  'Dimensional preliminar'),
       actualizado_en = now(), actualizado_por = 'migración 149'
 WHERE 'Dimensional de Vessena' = ANY (depende_de);

-- ─── El motor viejo ────────────────────────────────────────────────────────
--
-- Los proyectos con motor = 'plantilla' arman su plan desde des_plantillas.
-- Si no se renombra aca, los dos motores llaman distinto al mismo tema.

UPDATE des_plantillas
   SET etapa = 'Dimensional preliminar'
 WHERE etapa = 'Dimensional de Vessena';

UPDATE des_plantillas
   SET depende_de = array_replace(depende_de,
                                  'Dimensional de Vessena',
                                  'Dimensional preliminar')
 WHERE 'Dimensional de Vessena' = ANY (depende_de);

-- ─── Y los planes que ya estan cargados ────────────────────────────────────
--
-- Es solo la etiqueta: no se toca el estado, ni la fecha, ni el comentario, ni
-- se saca ninguna etapa de ningun proyecto.

UPDATE des_proyecto_etapas
   SET etapa = 'Dimensional preliminar',
       actualizado_en = now(), actualizado_por = 'migración 149'
 WHERE etapa = 'Dimensional de Vessena';

-- ─── Una ayuda que quedo mintiendo desde la 137 ───────────────────────────
--
-- "¿El envase se sopla o se inyecta?" decia "Aca es donde se define si hace
-- falta molde". Era cierto cuando el molde colgaba de sopla_inyecta, pero la
-- 137 retiro esa pregunta y ahora el molde lo define la de al lado. Asi como
-- esta, manda a buscar el molde donde no esta.

UPDATE des_preguntas
   SET ayuda = 'Define el tipo de molde, no si hace falta: eso se pregunta aparte, acá abajo.',
       actualizado_en = now(), actualizado_por = 'migración 149'
 WHERE clave = 'envase_material';

-- ─── Para mas adelante ─────────────────────────────────────────────────────
--
-- Si una migracion futura inserta "Dimensional de Vessena" con
-- ON CONFLICT (etapa) DO NOTHING, no va a chocar con nada y va a crear un tema
-- duplicado. El nombre viejo ya no existe en ninguna tabla.
