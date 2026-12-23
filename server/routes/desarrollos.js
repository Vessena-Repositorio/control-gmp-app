/**
 * Desarrollos e Innovaciones — seguimiento de proyectos de producto nuevo.
 *
 * El modulo nace del Comite del 20/11/2026. De los 18 proyectos ingresados en
 * 2026 hubo 100 reprogramaciones y ningun desvio vino del desarrollo tecnico:
 * vinieron de compra, arte, linea de envasado y definiciones comerciales.
 *
 * Tres cosas que hace esta app y que la planilla no hacia:
 *
 *   1. La fecha objetivo no se carga: se calcula desde la clasificacion. Antes
 *      se ponia a criterio, y cuatro de las seis combinaciones de tipo y
 *      origen tenian un plazo menor que el lead time de la etiqueta.
 *   2. El motivo de cada reprogramacion sale de una lista cerrada, asi que al
 *      final del año se puede contestar que es lo que nos atrasa.
 *   3. Las decisiones pendientes y los componentes compartidos son registros
 *      propios: el molde de envase frenaba tres proyectos y aparecia como tres
 *      problemas distintos.
 *
 * Todo el calculo -- plazos, hitos, semaforo -- vive en lib/desarrollos-reglas.js
 * y lo hace el servidor. La pantalla recibe las fechas resueltas y las dibuja.
 */
import { Router } from 'express';
import { consultar, enTransaccion } from '../db.js';
import { exigirPermiso } from '../lib/acceso.js';
import { puede } from '../lib/permisos.js';
import { relojLocal, comoDia } from '../lib/tareas.js';
import { visiblesDe, fijadasDe, caminoDe, faltanDe, itemsDe, RESPUESTAS_EXTERNAS } from '../lib/desarrollos-flujo.js';
import { exigirTokenSync } from '../lib/auth.js';
import {
    PLAZOS, DESCUENTO_MAQUILA, TIPOS, ORIGENES, ESTADOS, ESTADOS_ACTIVOS,
    CADENAS, LINEAS, LINEAS_EXIGIDAS, MESES_AVISO_LINEA, MOTIVOS_REPROGRAMACION,
    TIPOS_DECISION, FASES, CARRILES, TOPES_PROPIOS, ARTE_MESES, tareasDe, plazoDe, fechaObjetivoCalculada,
    hitosDe, hitosDeEtapas, semaforoDe, avisoLinea, diasEntre, mesDe,
    bloquesDe, duracionDe, etapasConFecha, sumarDias, conCadenaDeEmpaque, conDesfaseResuelto,
    conAjustesDelProyecto,
} from '../lib/desarrollos-reglas.js';

export const rutasDesarrollos = Router();

const RECURSO = 'desarrollos';
const leer = exigirPermiso(RECURSO, 'ver');
const cargar = exigirPermiso(RECURSO, 'cargar');
const administrar = exigirPermiso(RECURSO, 'administrar');

const texto = (v, max = 2000) => {
    const t = String(v ?? '').trim();
    return t ? t.slice(0, max) : null;
};
const aFecha = (v) => {
    const t = String(v ?? '').trim().slice(0, 10);
    return /^\d{4}-\d{2}-\d{2}$/.test(t) ? t : null;
};
const booleano = (v) => v === true || v === 'true' || v === 1 || v === '1' || v === 'si';

function fallo(status, mensaje) {
    const e = new Error(mensaje);
    e.status = status;
    return e;
}

const quien = (req) => req.usuario?.nombre || req.usuario?.usuario || '—';

async function anotar(req, proyectoId, accion, detalle) {
    await consultar(
        `INSERT INTO des_actividad (proyecto_id, accion, detalle, usuario, usuario_id)
         VALUES ($1, $2, $3, $4, $5)`,
        [proyectoId, accion, detalle || null, quien(req), req.usuario?.id || null]
    );
}

/** Las fechas llegan del driver como Date; la app las quiere como texto. */
function aPantalla(p) {
    return {
        ...p,
        fecha_ingreso: comoDia(p.fecha_ingreso) || null,
        fecha_objetivo: comoDia(p.fecha_objetivo) || null,
        fecha_objetivo_actual: comoDia(p.fecha_objetivo_actual) || null,
        fecha_lanzamiento: comoDia(p.fecha_lanzamiento) || null,
        fecha_tope_arte: comoDia(p.fecha_tope_arte) || null,
        fecha_tope_oc: comoDia(p.fecha_tope_oc) || null,
    };
}

/**
 * Lo que hace falta para abrir un proyecto. Sin esto queda en Solicitud, sin
 * fecha y fuera del tablero activo: Comercial no definio contra que se
 * trabaja, asi que Calidad no puede elegir material ni formular. En 2026
 * cuatro proyectos llegaron hasta sensoriales sin precio definido.
 */
function loQueFaltaParaAbrir(p, reglasEt) {
    const falta = [];
    /* Si el camino exige etiqueta y todavia no se eligio, el proyecto no se
       abre: la cadena del empaque es la que manda la fecha en la mitad de los
       caminos (123). No se rechaza al guardar -- un proyecto puede quedar en
       Solicitud a medio llenar -- pero no pasa a Desarrollo. */
    /* En el motor de flujo (127) el empaque no se elige con un tipo "simple" o
       "complejo": sale del arbol, que pregunta si es primario o secundario,
       rigido o flexible, y si lleva molde. Esa exigencia es del motor viejo, y
       aplicarsela a un proyecto del arbol lo dejaria en Solicitud para siempre. */
    const r = (p.motor !== 'flujo') && reglasEt && p.tipo && p.origen
        ? reglasEt[p.tipo + '|' + p.origen] : null;
    if (r && r.exige && !p.empaque_tipo) falta.push('material de empaque');
    if (!p.precio_posicion && !p.costo_objetivo && !p.forecast) {
        falta.push('posicionamiento de precio, costo objetivo y forecast');
    }
    if (!p.tipo) falta.push('tipo de desarrollo');
    if (!p.origen) falta.push('origen local o importado');
    if (!p.linea) falta.push('línea de envasado');
    if (!p.fecha_ingreso) falta.push('fecha de ingreso');
    return falta;
}

/**
 * Las etapas de la plantilla de un camino, en orden.
 *
 * La plantilla es tipo x origen x CLASE desde la 112: adentro del Estandar y
 * del Simple hay desarrollos que casi no comparten nada. Sin clase se toma la
 * primera del tipo, que es lo que pasa con un proyecto abierto antes de la 112
 * y con la vista previa mientras todavia no se eligio.
 */
async function plantillaDe(tipo, origen, cliente, clase) {
    const q = cliente ? cliente.query.bind(cliente) : consultar;
    const { rows } = await q(
        `SELECT orden, bloque, etapa, dias, aplica, rol, offset_dias, es_empaque, depende_de, opcional, carril, termina_con, empieza_con, pronto_para, clase, retrabajos_max
           FROM des_plantillas
          WHERE tipo = $1 AND origen = $2 AND aplica
            AND clase = COALESCE($3, (SELECT c.clase FROM des_clases c
                                       WHERE c.tipo = $1 AND c.aplica
                                       ORDER BY c.orden LIMIT 1))
          ORDER BY bloque, orden`,
        [tipo, origen, clase || null]
    );
    return rows;
}

/**
 * La clase que eligio el proyecto, validada contra el catalogo de su tipo.
 *
 * Vacia se acepta: un proyecto puede quedar en Solicitud sin clasificar, igual
 * que hoy pasa con el tipo y el origen. Lo que no se acepta es una clase que
 * no existe para ese tipo.
 */
async function claseValida(tipo, clase) {
    const c = texto(clase, 80);
    if (!c) return null;
    if (!tipo) throw fallo(400, 'Para elegir la clase de desarrollo hay que decir primero el tipo.');
    const { rows } = await consultar(
        `SELECT 1 FROM des_clases WHERE tipo = $1 AND clase = $2 AND aplica`, [tipo, c]);
    if (!rows.length) {
        const { rows: hay } = await consultar(
            `SELECT clase FROM des_clases WHERE tipo = $1 AND aplica ORDER BY orden`, [tipo]);
        throw fallo(400, 'Un ' + tipo + ' no puede ser "' + c + '". Las clases son: ' +
            hay.map((x) => x.clase).join(', ') + '.');
    }
    return c;
}

/**
 * La etiqueta, validada contra lo que admite el camino (112).
 *
 * Devuelve [tipo, origen] ya limpios. Si el camino no elige etiqueta, los dos
 * vuelven null aunque el pedido traiga algo: no se guarda una eleccion que
 * despues se va a ignorar.
 */
async function etiquetaValida(tipo, origen, empaqueTipo, empaqueOrigen) {
    if (!tipo || !origen) return [null, null];
    const { rows } = await consultar(
        `SELECT permite, exige, nota FROM des_etiquetas_camino WHERE tipo = $1 AND origen = $2`,
        [tipo, origen]);
    const r = rows[0];
    if (!r) return [null, null];
    const permite = r.permite || [];
    /* Exigir etiqueta sin admitir ninguna es decir que la combinacion no
       existe. Asi se retiro el Complejo importado (123): la regla escrita es
       "un Complejo siempre elige etiqueta", y que el importado se caiga es la
       consecuencia, no una marca aparte. Se bloquea al crear, no se avisa
       despues. */
    if (r.exige && !permite.length)
        throw fallo(400, 'Un ' + tipo + ' ' + origen + ' no es una combinación que se pueda abrir.' +
            (r.nota ? ' ' + r.nota : ''));
    if (!permite.length) return [null, null];
    const et = permite.includes(empaqueTipo) ? empaqueTipo : null;
    const eo = ORIGENES.includes(empaqueOrigen) ? empaqueOrigen : null;
    if (empaqueTipo && !et)
        throw fallo(400, 'Un ' + tipo + ' ' + origen + ' no lleva etiqueta "' + empaqueTipo +
            '". Admite: ' + permite.join(' o ') + '.' + (r.nota ? ' ' + r.nota : ''));
    return [et, et ? eo : null];
}

/**
 * Las clases de desarrollo de cada tipo, para ofrecerlas al abrir el proyecto.
 */
async function clasesDe() {
    const { rows } = await consultar(
        `SELECT tipo, clase, ayuda FROM des_clases WHERE aplica ORDER BY tipo, orden`);
    const m = {};
    for (const r of rows) (m[r.tipo] = m[r.tipo] || []).push({ clase: r.clase, ayuda: r.ayuda });
    return m;
}

/**
 * Un producto de verdad por combinacion (125), para mostrarlo al elegir.
 *
 * Se manda la lista entera a la pantalla y ella elige cual: son trece filas y
 * el que abre el proyecto va cambiando de opcion mientras mira. Pedirlo al
 * servidor en cada click seria una consulta por tecla.
 */
async function ejemplosDe() {
    const { rows } = await consultar(
        `SELECT tipo, origen, clase, empaque_tipo, empaque_origen, variante, ejemplo
           FROM des_ejemplos WHERE aplica
          ORDER BY tipo, origen, clase`);
    return rows;
}

/**
 * Las reglas de etiqueta, guardadas un minuto.
 *
 * Son seis filas que no cambian casi nunca y que ahora se miran en CADA ficha
 * de la lista, para saber si al proyecto le falta elegir etiqueta (123). Sin
 * esto serian seis consultas iguales por pantalla.
 */
let cacheEtiquetas = { en: 0, mapa: null };
async function reglasEtiqueta() {
    if (cacheEtiquetas.mapa && Date.now() - cacheEtiquetas.en < 60000) return cacheEtiquetas.mapa;
    cacheEtiquetas = { en: Date.now(), mapa: await etiquetasPorCamino() };
    return cacheEtiquetas.mapa;
}

/**
 * Que etiqueta admite cada camino (112).
 *
 * Antes esto estaba escrito en el codigo -- "solo los locales eligen" -- y eso
 * dejaba crear un Estandar local sin etiqueta, que no existe, y no dejaba
 * crear un Estandar importado con etiqueta, que si.
 */
async function etiquetasPorCamino() {
    const { rows } = await consultar(
        `SELECT tipo, origen, permite, exige, nota FROM des_etiquetas_camino
          ORDER BY tipo, origen`);
    const m = {};
    for (const r of rows)
        m[r.tipo + '|' + r.origen] = { permite: r.permite || [], exige: r.exige, nota: r.nota };
    return m;
}

/**
 * Los temas opcionales de cada camino: los que el proyecto decide si lleva.
 * Equipamiento y moldes no van en todos los desarrollos (Claudia, 03/12/2026).
 *
 * Se lee del catalogo y no de una lista en el codigo: marcar otro tema como
 * opcional es un UPDATE, no un deploy.
 */
async function temasOpcionales() {
    const { rows } = await consultar(
        `SELECT tipo, origen, etapa FROM des_plantillas
          WHERE opcional AND aplica ORDER BY tipo, origen, bloque, orden`);
    const m = {};
    for (const r of rows) {
        const k = r.tipo + '|' + r.origen;
        (m[k] = m[k] || []).push(r.etapa);
    }
    return m;
}

/**
 * Los temas que este proyecto NO lleva, limpios: solo los que la plantilla
 * marca como opcionales. Asi nadie saca del plan un tema obligatorio pasando
 * su nombre por el cuerpo del pedido.
 */
function excluidosValidos(lista, etapasPlantilla) {
    const opcionales = new Set((etapasPlantilla || []).filter((e) => e.opcional).map((e) => e.etapa));
    return [...new Set((Array.isArray(lista) ? lista : [])
        .map((x) => texto(x, 200))
        .filter((x) => x && opcionales.has(x)))];
}

/** La cadena del material de empaque de una variante. */
/**
 * La cadena de etiqueta de una variante, para un tipo de producto (117).
 *
 * Una misma etiqueta no se arma igual en todos los caminos: en el Complejo el
 * arte vive ADENTRO de la cadena, y en el Simple es un tema aparte -- lo hace
 * el cliente o Vessena -- y la cadena arranca despues. Por eso una cadena
 * puede declarar para que tipo de producto es; las que no lo declaran valen
 * para cualquiera, que es como quedan las cuatro del Complejo.
 *
 * Se prefiere la cadena propia del tipo sobre la general, y entre las de la
 * misma familia manda el formato de etiqueta que eligio el proyecto.
 */
async function cadenaEmpaqueDe(tipo, origen, cliente, tipoProducto, variante) {
    if (!tipo || !origen) return [];
    const q = cliente ? cliente.query.bind(cliente) : consultar;
    const { rows } = await q(
        `SELECT orden, etapa, dias, aplica, depende_de, carril, termina_con,
                empieza_con, pronto_para, tipo_producto, variante, retrabajos_max
           FROM des_plantillas_empaque
          WHERE tipo = $1 AND origen = $2 AND aplica
            AND (tipo_producto IS NULL OR tipo_producto = $3)
          ORDER BY orden`,
        [tipo, origen, tipoProducto || null]
    );
    if (!rows.length) return [];
    /* Si hay cadena propia del tipo de producto, la general no se usa. */
    const propias = rows.filter((r) => r.tipo_producto);
    const familia = propias.length ? propias : rows;
    /* Y entre las de la familia, la del formato elegido. Con un solo formato
       -- o con ninguno declarado -- se toma el que haya. */
    const formatos = [...new Set(familia.map((r) => r.variante).filter(Boolean))];
    if (!formatos.length) return familia;
    const elegido = formatos.includes(variante) ? variante : formatos[0];
    return familia.filter((r) => r.variante === elegido);
}

/** Los formatos de etiqueta que ofrece una cadena, para preguntarlos (117). */
async function formatosDeEtiqueta() {
    const { rows } = await consultar(
        `SELECT DISTINCT tipo, origen, COALESCE(tipo_producto, '') AS para, variante
           FROM des_plantillas_empaque
          WHERE aplica AND variante IS NOT NULL
          ORDER BY tipo, origen, variante`);
    const m = {};
    for (const r of rows) {
        const k = r.tipo + '|' + r.origen + '|' + r.para;
        (m[k] = m[k] || []).push(r.variante);
    }
    return m;
}

/**
 * Las reglas que valen solo para una variante de empaque (107).
 *
 * La plantilla del camino es una por tipo x origen del PRODUCTO, y la variante
 * del EMPAQUE la elige cada proyecto. Dos Complejos locales con etiquetas
 * distintas comparten plantilla y pueden tener que costear en momentos
 * distintos, asi que la regla no cabe en la plantilla: vive aparte y se aplica
 * encima.
 */
async function variantesDe(tipo, origen, empaqueTipo, empaqueOrigen, cliente, respuestas) {
    if (!tipo || !origen) return [];
    const q = cliente ? cliente.query.bind(cliente) : consultar;
    /* Una regla declara hasta dos condiciones y las dos son opcionales (111):
       la etiqueta que eligio el proyecto y un tema opcional que lleve. Las que
       estan en NULL no condicionan. La de `si_lleva` no se filtra aca sino en
       conVariante(), que es quien tiene la lista de temas ya sin los
       excluidos: ahi "lo lleva" es simplemente "el tema esta en el plan". */
    const { rows } = await q(
        `SELECT etapa, dias, bloque, offset_dias, depende_de, empieza_con,
                termina_con, pronto_para, si_lleva, pregunta, respuesta, nota
           FROM des_plantillas_variante
          WHERE tipo = $1 AND origen = $2
            AND (empaque_tipo   IS NULL OR empaque_tipo   = $3)
            AND (empaque_origen IS NULL OR empaque_origen = $4)`,
        [tipo, origen, empaqueTipo || null, empaqueOrigen || null]
    );
    /* La tercera condicion (126): lo que contesto el proyecto. Se filtra aca
       -- y no en conVariante, como `si_lleva` -- porque no depende de los
       temas del plan sino de las respuestas, que viajan aparte. Una regla con
       pregunta cuya respuesta no coincide no existe para este proyecto. */
    const dichas = respuestas || new Map();
    return rows.filter((r) => !r.pregunta || dichas.get(r.pregunta) === r.respuesta);
}

/**
 * Las preguntas que se le hacen a un proyecto, segun lo que lleve su plan (126).
 *
 * Se filtra por camino en la consulta y por TEMA en memoria: la pregunta se
 * hace solo si el plan tiene el tema que nombra `si_lleva`, asi que depende de
 * los opcionales que el proyecto lleve y de la cadena de empaque que haya
 * elegido. Por eso recibe las etapas ya armadas y no las vuelve a calcular.
 */
async function preguntasDe(p, etapas, cliente) {
    if (!p.tipo || !p.origen) return [];
    const q = cliente ? cliente.query.bind(cliente) : consultar;
    const { rows } = await q(
        `SELECT clave, si_lleva, titulo, ayuda, opciones, por_defecto, orden
           FROM des_preguntas
          WHERE aplica
            AND (tipo   IS NULL OR tipo   = $1)
            AND (origen IS NULL OR origen = $2)
            AND (clase  IS NULL OR clase  = $3)
          ORDER BY orden, clave`,
        [p.tipo, p.origen, p.clase || null]);
    const temas = new Set((etapas || []).map((e) => e.etapa));
    return rows.filter((r) => temas.has(r.si_lleva));
}

/** Lo que contesto un proyecto, por clave. */
async function respuestasDe(proyectoId, cliente) {
    const q = cliente ? cliente.query.bind(cliente) : consultar;
    const { rows } = await q(
        `SELECT pregunta, valor FROM des_proyecto_respuestas WHERE proyecto_id = $1`,
        [proyectoId]);
    return new Map(rows.map((r) => [r.pregunta, r.valor]));
}

/**
 * Las respuestas que llegan en un pedido, limpias contra el catalogo.
 *
 * Un valor que no esta entre las opciones de su pregunta se descarta: la
 * pantalla manda lo que mostro, pero el plan no se calcula con un valor que
 * nadie declaro.
 */
async function respuestasValidas(crudas, cliente) {
    const m = new Map();
    if (!crudas || typeof crudas !== 'object') return m;
    const q = cliente ? cliente.query.bind(cliente) : consultar;
    const { rows } = await q(`SELECT clave, opciones FROM des_preguntas WHERE aplica`);
    for (const r of rows) {
        const v = texto(crudas[r.clave], 60);
        if (!v) continue;
        const vale = (r.opciones || []).some((o) => o.valor === v);
        if (vale) m.set(r.clave, v);
    }
    /* Las que no son preguntas sino campos del formulario (142). No estan en
       des_preguntas, asi que el bucle de arriba no las ve, pero el arbol
       cuelga ramas de ellas. Se validan igual: solo si o no. */
    for (const clave of RESPUESTAS_EXTERNAS) {
        const v = texto(crudas[clave], 60);
        if (v === 'si' || v === 'no') m.set(clave, v);
    }
    return m;
}

/* ───────── El motor de flujo (127 y 128) ───────── */

/**
 * El arbol de preguntas del flujo.
 *
 * Son las del 128, no los condicionales del 126. Se distinguen porque las del
 * arbol no cuelgan de un tema del plan: cuando se preguntan todavia no hay
 * plan. `caja` cae de los dos lados -- tiene si_lleva viejo y enganche nuevo --
 * y por eso la condicion mira las dos cosas.
 */
async function arbolFlujo(cliente) {
    const q = cliente ? cliente.query.bind(cliente) : consultar;
    const { rows } = await q(
        /* Las puertas como reglas (172) viajan con cada pregunta, con sus
           condiciones adentro: el motor las necesita juntas para resolver el
           árbol de una pasada. */
        `SELECT q.clave, q.titulo, q.ayuda, q.opciones, q.orden,
                q.abre_si_pregunta, q.abre_si_valores,
                q.cierra_si_pregunta, q.cierra_si_valores,
                q.fija_si_pregunta, q.fija_si_valores, q.fija_valor,
                COALESCE((
                    SELECT jsonb_agg(jsonb_build_object(
                               'clave', g.clave, 'tipo', g.tipo, 'valor', g.valor,
                               'prioridad', g.prioridad, 'aplica', g.aplica,
                               'condiciones', COALESCE((
                                   SELECT jsonb_agg(jsonb_build_object(
                                              'pregunta', c.pregunta, 'valor', c.valor))
                                     FROM des_pregunta_puerta_condiciones c
                                    WHERE c.puerta = g.clave), '[]'::jsonb)))
                      FROM des_pregunta_puertas g
                     WHERE g.pregunta = q.clave AND g.aplica), '[]'::jsonb) AS puertas
           FROM des_preguntas q
          WHERE q.aplica
            AND (q.si_lleva IS NULL OR q.abre_si_pregunta IS NOT NULL)
          ORDER BY q.orden, q.clave`);
    return rows;
}

/** Las reglas que deducen el camino, cada una con sus condiciones. */
async function reglasCamino(cliente) {
    const q = cliente ? cliente.query.bind(cliente) : consultar;
    const { rows } = await q(
        `SELECT r.clave, r.camino, r.prioridad, r.nota,
                COALESCE(
                    jsonb_agg(jsonb_build_object('pregunta', c.pregunta, 'valor', c.valor))
                        FILTER (WHERE c.regla IS NOT NULL),
                    '[]'::jsonb) AS condiciones
           FROM des_camino_reglas r
           LEFT JOIN des_camino_regla_condiciones c ON c.regla = r.clave
          WHERE r.aplica
          GROUP BY r.clave, r.camino, r.prioridad, r.nota`);
    return rows;
}

/**
 * La plantilla con las reglas de la variante encima.
 *
 * Una columna en NULL no cambia nada. `depende_de` vacio SI cambia -- borra las
 * dependencias -- y es el caso que hacia falta: el costeo con etiqueta simple
 * importada tiene que arrancar ANTES de lo que decia su dependencia, y de dos
 * fechas el motor se queda con la mas tardia. Sin borrarla, agregar
 * `empieza_con` no adelantaria nada.
 */
function conVariante(etapas, variantes) {
    if (!variantes || !variantes.length) return etapas;
    /* `si_lleva` nombra un tema opcional: la regla vale solo si el proyecto lo
       lleva, y eso es exactamente que el tema este en esta lista, que ya viene
       sin los excluidos. Si no esta, la regla no se aplica -- igual que una
       dependencia colgada, que el motor ignora sola. */
    const hay = new Set(etapas.map((e) => e.etapa));
    const aplican = variantes.filter((v) => !v.si_lleva || hay.has(v.si_lleva));
    const porEtapa = new Map(aplican.map((v) => [v.etapa, v]));
    return etapas.map((e) => {
        const v = porEtapa.get(e.etapa);
        if (!v) return e;
        const puesto = { ...e };
        for (const c of ['dias', 'bloque', 'offset_dias', 'empieza_con',
                         'termina_con', 'pronto_para']) {
            if (v[c] !== null && v[c] !== undefined) puesto[c] = v[c];
        }
        if (v.depende_de !== null && v.depende_de !== undefined) {
            puesto.depende_de = v.depende_de;
            // Sin dependencias el desfase vuelve a ser el cargado a mano, que
            // para un tema mudado al tramo de la formula (102) es 0.
            if (!v.depende_de.length && (v.offset_dias === null || v.offset_dias === undefined))
                puesto.offset_dias = 0;
        }
        return puesto;
    });
}

/**
 * El tema con el que otro se cierra (`termina_con`, 101) o arranca
 * (`empieza_con`, 102), validado contra sus hermanos.
 *
 * Tiene que ser un nombre que el motor pueda resolver: otro tema del MISMO
 * camino (o de la misma cadena), o cualquier tema de la OTRA tabla. Lo segundo
 * hace falta de verdad: la cotizacion de componentes arranca con la solicitud
 * de muestras del material de empaque, que vive en la cadena y entra al tramo
 * del camino cuando el proyecto elige variante (103).
 *
 * Ese medio no se puede acotar mas. Cual de las cuatro cadenas entra lo decide
 * cada proyecto al abrirse, asi que desde la plantilla no hay forma de saber si
 * el nombre va a estar: si no esta, el motor lo ignora solo, como cualquier
 * relacion colgada.
 *
 * Lo que si se corta es la falta de ortografia -- un nombre que no existe en
 * ninguna de las dos tablas no estiraria ni correria nada y no se notaria, que
 * es el silencio que hubo que limpiar en la 097. Vacio borra la relacion.
 *
 * Devuelve null cuando el pedido no trae el campo; quien llama mira
 * `b[campo] !== undefined` para saber si tiene que escribir.
 */
async function temaHermano(b, id, tabla, campo) {
    if (b[campo] === undefined) return null;
    const otra = { des_plantillas: 'des_plantillas_empaque',
                   des_plantillas_empaque: 'des_plantillas' }[tabla];
    if (!otra) throw fallo(500, 'Tabla desconocida.');
    const nombre = texto(b[campo], 200);
    if (!nombre) return null;
    const { rows } = await consultar(
        `SELECT 1 FROM ${tabla} f
          WHERE f.id = $1
            AND (EXISTS (SELECT 1 FROM ${tabla} h
                          WHERE h.tipo = f.tipo AND h.origen = f.origen
                            AND h.id <> f.id AND h.etapa = $2)
              OR EXISTS (SELECT 1 FROM ${otra} o WHERE o.etapa = $2))`,
        [id, nombre]);
    if (!rows.length)
        throw fallo(400, 'No existe ningún tema "' + nombre + '". ' +
                         'Tiene que ser otro tema del mismo camino o uno de la cadena del empaque.');
    return nombre;
}

/**
 * Cuanto dura el proyecto segun su plantilla, en dias, y la fecha objetivo que
 * sale de eso. Null si todavia no esta clasificado o no hay plantilla.
 *
 * Si el proyecto eligio variante de empaque, el tema "Material de empaque" se
 * cambia por la cadena de esa variante. El producto terminado importado no
 * elige: el manufacturador se encarga del empaque.
 */
async function porPlantilla(p, cliente, ajustes, respuestas) {
    if (!p.tipo || !p.origen) return { dias: null, fecha: null, etapas: [], excluidos: [] };
    /* Lo que contesto el proyecto (126). Si no se pasan, se buscan: asi
       cualquier lugar que ya recalculaba un proyecto guardado toma las
       respuestas sin tener que acordarse de pedirlas. La vista previa, que
       todavia no tiene proyecto, las manda. */
    const dichas = respuestas || (p.id ? await respuestasDe(p.id, cliente) : new Map());
    const todas = await plantillaDe(p.tipo, p.origen, cliente, p.clase);
    /* Los temas opcionales que este proyecto no lleva se restan ANTES de
       calcular: si el molde no va, no tiene que ocupar un renglon del plan ni
       empujar la fecha. Una dependencia que apunte a un tema sacado se ignora
       sola -- conDesfaseResuelto no inventa fechas con lo que no existe. */
    const excluidos = excluidosValidos(p.temas_excluidos, todas);
    const base = excluidos.length ? todas.filter((e) => !excluidos.includes(e.etapa)) : todas;
    /* Que el camino admita etiqueta ya no es "ser local" sino lo que diga
       des_etiquetas_camino (112): el Estandar importado tambien elige. */
    const { rows: reglaEt } = await (cliente ? cliente.query.bind(cliente) : consultar)(
        `SELECT permite FROM des_etiquetas_camino WHERE tipo = $1 AND origen = $2`,
        [p.tipo, p.origen]);
    const admite = (reglaEt[0] && reglaEt[0].permite) || [];
    const cadena = admite.includes(p.empaque_tipo)
        ? await cadenaEmpaqueDe(p.empaque_tipo, p.empaque_origen, cliente,
                                p.tipo, p.empaque_variante) : [];
    /* Las reglas que valen solo para esta variante de empaque (107) se aplican
       ANTES de meter la cadena: son del camino del producto, y lo que cambian
       -- cuando arranca el costeo, por ejemplo -- tiene que estar resuelto para
       cuando se calculen los desfases. */
    /* Las reglas se piden SIEMPRE, no solo cuando hay etiqueta: desde la 111
       una regla puede depender de un tema opcional y no de la etiqueta, y el
       producto terminado importado no elige etiqueta pero igual lleva o no
       lleva fragancia. */
    const variantes = await variantesDe(p.tipo, p.origen,
        cadena.length ? p.empaque_tipo : null,
        cadena.length ? p.empaque_origen : null, cliente, dichas);
    /* Lo que este proyecto tiene distinto de su plantilla -- retrabajos y
       duraciones puestas a mano -- se aplica al final, sobre el plan ya
       armado, y por eso alcanza con recalcular para que el Gantt entero se
       corra solo (124, A.1 y A.2). */
    const etapas = conAjustesDelProyecto(
        conCadenaDeEmpaque(conVariante(base, variantes), cadena), ajustes);
    const dias = duracionDe(etapas);
    return {
        dias,
        fecha: (dias !== null && p.fecha_ingreso) ? sumarDias(p.fecha_ingreso, dias) : null,
        etapas,
        excluidos,
        /* Las preguntas salen del plan ya armado: dependen de los temas que
           quedaron, y por eso se piden acá y no al elegir el camino. */
        preguntas: await preguntasDe(p, etapas, cliente),
        respuestas: Object.fromEntries(dichas),
    };
}

/** El catalogo de temas del motor de flujo (127). */
async function catalogoItems(cliente) {
    const q = cliente ? cliente.query.bind(cliente) : consultar;
    const { rows } = await q(`SELECT * FROM des_items WHERE aplica ORDER BY bloque, orden, etapa`);
    return rows;
}

/** Las reglas que encienden cada tema (129), con sus condiciones. */
async function reglasItem(cliente) {
    const q = cliente ? cliente.query.bind(cliente) : consultar;
    const { rows } = await q(
        `SELECT r.id, r.clave, r.item, r.efecto, r.dias, r.depende_de, r.empieza_con, r.prioridad,
                COALESCE(
                    jsonb_agg(jsonb_build_object('pregunta', c.pregunta, 'valor', c.valor))
                        FILTER (WHERE c.regla IS NOT NULL),
                    '[]'::jsonb) AS condiciones
           FROM des_item_reglas r
           LEFT JOIN des_item_regla_condiciones c ON c.regla = r.id
          WHERE r.aplica
          GROUP BY r.id, r.clave, r.item, r.efecto, r.dias, r.depende_de, r.empieza_con, r.prioridad`);
    return rows;
}

/**
 * El plan armado por el motor de flujo (127 a 129).
 *
 * Devuelve lo mismo que porPlantilla para que todo lo que ya existe --las
 * fechas, el Gantt, los avisos, los ajustes del proyecto-- siga funcionando
 * sin enterarse de cual de los dos motores armo el plan. La diferencia esta
 * solo en de donde salen las etapas: alla se copia la lista del camino, aca se
 * encienden temas sueltos segun lo contestado.
 *
 * Los ajustes del proyecto y los temas excluidos se aplican igual que alla, y
 * por las mismas razones: un tema sacado no tiene que ocupar un renglon ni
 * empujar la fecha, y lo que se toco a mano sobre el plan ya armado manda sobre
 * lo que diga el catalogo.
 */
async function porFlujo(p, cliente, ajustes, respuestas) {
    const dichas = respuestas || (p.id ? await respuestasDe(p.id, cliente) : new Map());

    const [arbol, reglasCam, items, reglasIt] = await Promise.all([
        arbolFlujo(cliente), reglasCamino(cliente), catalogoItems(cliente), reglasItem(cliente),
    ]);

    /* Solo pesan las respuestas de preguntas visibles, por lo mismo que en la
       ruta /flujo: una rama abandonada no tiene que armar plan. */
    const visibles = visiblesDe(arbol, dichas);
    const vistas = new Map();
    for (const q of visibles) {
        if (dichas.has(q.clave)) vistas.set(q.clave, dichas.get(q.clave));
    }
    /* Las que vienen del formulario y no del arbol (142) no estan en
       `visibles`, asi que el bucle de arriba no las copia. Van aparte: sin
       esto, una regla condicionada a la linea de envasado no se dispara nunca
       y el bloque del tercerizado no entra en el plan. */
    for (const clave of RESPUESTAS_EXTERNAS) {
        if (dichas.has(clave)) vistas.set(clave, dichas.get(clave));
    }
    /* Las que el motor da por sentadas (157): no se preguntan, asi que no estan
       en `visibles`, pero pesan. Van al final a proposito: una respuesta fijada
       pisa lo que hubiera contestado de antes. */
    for (const [clave, valor] of fijadasDe(arbol, dichas)) vistas.set(clave, valor);

    const base = itemsDe(items, reglasIt, vistas);
    const excluidos = excluidosValidos(p.temas_excluidos, base);
    const quedan = excluidos.length ? base.filter((e) => !excluidos.includes(e.etapa)) : base;
    /* El orden se renumera corrido. En des_items `orden` ordena ADENTRO del
       tramo, asi que dos temas de tramos distintos pueden compartirlo sin que
       eso sea un error. Las etapas del proyecto, en cambio, llevan UNIQUE
       (proyecto_id, orden) y crearEtapas inserta con ON CONFLICT DO NOTHING:
       sin renumerar, el segundo tema con el mismo orden no se escribiria y el
       plan quedaria incompleto sin avisar. */
    const etapas = conAjustesDelProyecto(quedan, ajustes)
        .map((e, i) => ({ ...e, orden: i + 1 }));
    const dias = duracionDe(etapas);
    const { camino } = caminoDe(reglasCam, vistas);

    return {
        dias,
        fecha: (dias !== null && p.fecha_ingreso) ? sumarDias(p.fecha_ingreso, dias) : null,
        etapas,
        excluidos,
        camino,
        /* Vacio a proposito. El motor viejo devolvia aca las preguntas
           condicionales (126) y la pantalla las dibujaba en su propio bloque.
           En el flujo las preguntas ya las pide y las dibuja /flujo, arriba:
           devolverlas tambien aca las mostraba DOS VECES, cada copia con su
           memoria, y la de abajo --que no sabia lo contestado en el arbol-- era
           la que pisaba al mandar. Claudia, 18/12: "seleccione maquinaria no y
           aparecio que si". */
        preguntas: [],
        /* Las del arbol, aparte, para quien las necesite sin volver a pedirlas. */
        preguntas_flujo: visibles,
        respuestas: Object.fromEntries(vistas),
    };
}

/**
 * El plan de un proyecto, lo arme el motor que lo arme.
 *
 * Los proyectos abiertos antes del 17/12/2026 llevan motor = 'plantilla' y
 * siguen con el de los trece caminos: su plan ya esta materializado en
 * des_proyecto_etapas y no hay por que rearmarlo con otras reglas. Los nuevos,
 * los que se abren contestando el arbol, llevan 'flujo'.
 */
async function planDe(p, cliente, ajustes, respuestas) {
    return (p && p.motor === 'flujo')
        ? porFlujo(p, cliente, ajustes, respuestas)
        : porPlantilla(p, cliente, ajustes, respuestas);
}

/** Copia la plantilla al proyecto, con las fechas ya resueltas. */
async function crearEtapas(cliente, proyecto, etapasPlantilla) {
    const conFecha = etapasConFecha(proyecto.fecha_ingreso, etapasPlantilla);
    for (const e of conFecha) {
        await cliente.query(
            `INSERT INTO des_proyecto_etapas (proyecto_id, orden, bloque, etapa, dias, fecha_inicio, fecha_fin, offset_dias, carril, pronto_para, retrabajos_max)
             VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)
             ON CONFLICT (proyecto_id, orden) DO NOTHING`,
            /* El compromiso se guarda con la etapa (106). La holgura NO: sale
               de las dos fechas guardadas cada vez que se lee, asi que si
               alguien corre una etapa a mano el aviso se entera. */
            [proyecto.id, e.orden, e.bloque, e.etapa, e.dias, e.fecha_inicio, e.fecha_fin,
             e.offset_dias || 0, e.carril || 'Común', e.pronto_para || null,
             /* El tope de retrabajos se copia el dia de la apertura (124): si
                manana la plantilla le saca el boton a un tema, el proyecto que
                ya lo estaba usando no se queda a mitad de camino. */
             e.retrabajos_max || 0]
        );
    }
    return conFecha.length;
}

/**
 * Lo que este proyecto tiene distinto de su plantilla, por nombre de tema.
 *
 * Se busca por NOMBRE y no por `orden` a proposito: el orden se renumera cada
 * vez que se arma el plan -- la cadena de empaque entra con decimales y
 * despues se renumera todo -- asi que un tema puede cambiar de numero sin que
 * nadie lo haya tocado. El nombre, dentro de un plan, es unico.
 */
async function ajustesDe(proyectoId, cliente) {
    const q = cliente ? cliente.query.bind(cliente) : consultar;
    const { rows } = await q(
        `SELECT etapa, retrabajos, dias_manual FROM des_proyecto_etapas
          WHERE proyecto_id = $1 AND (retrabajos > 0 OR dias_manual IS NOT NULL)`,
        [proyectoId]);
    const m = new Map();
    for (const r of rows) m.set(r.etapa, { retrabajos: r.retrabajos, dias_manual: r.dias_manual });
    return m;
}

/**
 * Vuelve a correr el calendario del proyecto y reescribe sus etapas (A.1).
 *
 * "Cualquier modificacion en un item -- cambiar su duracion, activar un boton
 * de retrabajo o responder un condicional -- tiene que redibujar el Gantt del
 * proyecto automaticamente" (Claudia, 09/12/2026).
 *
 * El plan se arma de nuevo desde la plantilla y se le aplican los ajustes del
 * proyecto; lo que ya estaba cargado a mano en cada etapa -- estado, fecha en
 * que se hizo, comentario -- NO se toca: solo se reescriben las fechas, los
 * dias y el lugar en el plan.
 *
 * Lo que tampoco se toca es `fecha_objetivo_actual`, que es el compromiso. Un
 * retrabajo corre la liberacion que sale del calculo y eso se ve en el acto;
 * mover el compromiso sigue siendo una reprogramacion, con su motivo, que es
 * de lo que vive el modulo.
 */
async function recalcularEtapas(cliente, proyecto) {
    const ajustes = await ajustesDe(proyecto.id, cliente);
    const plan = await planDe(proyecto, cliente, ajustes);
    if (!plan.etapas.length || !proyecto.fecha_ingreso) return null;
    const conFecha = etapasConFecha(proyecto.fecha_ingreso, plan.etapas);
    for (const e of conFecha) {
        const { rowCount } = await cliente.query(
            `UPDATE des_proyecto_etapas
                SET orden = $3, bloque = $4, dias = $5, fecha_inicio = $6, fecha_fin = $7,
                    offset_dias = $8, carril = $9, pronto_para = $10,
                    actualizado_en = now()
              WHERE proyecto_id = $1 AND etapa = $2`,
            [proyecto.id, e.etapa, e.orden, e.bloque, e.dias, e.fecha_inicio, e.fecha_fin,
             e.offset_dias || 0, e.carril || 'Común', e.pronto_para || null]);
        /* Un tema que antes no estaba -- porque se agrego a la plantilla o
           porque el proyecto empezo a llevar un opcional -- entra ahora. */
        if (!rowCount) {
            await cliente.query(
                `INSERT INTO des_proyecto_etapas (proyecto_id, orden, bloque, etapa, dias,
                        fecha_inicio, fecha_fin, offset_dias, carril, pronto_para, retrabajos_max)
                 VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)
                 ON CONFLICT (proyecto_id, orden) DO NOTHING`,
                [proyecto.id, e.orden, e.bloque, e.etapa, e.dias, e.fecha_inicio, e.fecha_fin,
                 e.offset_dias || 0, e.carril || 'Común', e.pronto_para || null,
                 e.retrabajos_max || 0]);
        }
    }
    return { dias: plan.dias, liberacion: conFecha.reduce(
        (a, x) => (x.fecha_fin > a ? x.fecha_fin : a), '') || null };
}

/** Crea los entregables que le tocan al proyecto segun su clasificacion. */
async function crearTareas(cliente, proyecto) {
    const tareas = tareasDe(proyecto);
    for (const t of tareas) {
        await cliente.query(
            `INSERT INTO des_tareas (proyecto_id, clave, fase, orden, titulo, responsables, aprobadores)
             VALUES ($1, $2, $3, $4, $5, $6, $7)
             ON CONFLICT (proyecto_id, clave) DO NOTHING`,
            [proyecto.id, t.clave, t.fase, t.orden, t.titulo, t.responsables, t.aprobadores]
        );
    }
    return tareas.length;
}

/** Tareas, decisiones y componentes de varios proyectos, en tres consultas. */
async function contexto(ids) {
    if (!ids.length) return { tareas: new Map(), decisiones: new Map(), componentes: new Map(), etapas: new Map() };
    const [t, d, c, e] = await Promise.all([
        consultar(`SELECT * FROM des_tareas WHERE proyecto_id = ANY($1) ORDER BY orden`, [ids]),
        consultar(
            `SELECT d.*, dp.proyecto_id
               FROM des_decisiones d
               JOIN des_decision_proyectos dp ON dp.decision_id = d.id
              WHERE dp.proyecto_id = ANY($1)`, [ids]),
        consultar(
            `SELECT c.*, cp.proyecto_id
               FROM des_componentes c
               JOIN des_componente_proyectos cp ON cp.componente_id = c.id
              WHERE cp.proyecto_id = ANY($1)`, [ids]),
        consultar(`SELECT * FROM des_proyecto_etapas WHERE proyecto_id = ANY($1)
                    ORDER BY bloque, orden`, [ids]),
    ]);
    const agrupar = (filas) => {
        const m = new Map();
        for (const f of filas) {
            if (!m.has(f.proyecto_id)) m.set(f.proyecto_id, []);
            m.get(f.proyecto_id).push(f);
        }
        return m;
    };
    const etapasPlanas = e.rows.map((x) => ({ ...x,
        fecha_inicio: comoDia(x.fecha_inicio) || null,
        fecha_fin: comoDia(x.fecha_fin) || null,
        fecha_hecha: comoDia(x.fecha_hecha) || null }));
    /* La holgura de los compromisos «pronto para» (106), calculada con las
       fechas que tiene GUARDADAS este proyecto y no con la plantilla: el plan
       de un proyecto abierto es su compromiso, y si alguien corrio una etapa el
       aviso tiene que salir de lo que quedo, no de lo que decia la plantilla.
       Null cuando el otro tema no esta en el plan -- un proyecto sin variante
       de empaque no tiene pruebas en maquina con que comparar -- y ahi no se
       inventa un veredicto. */
    const porProyectoYNombre = new Map();
    for (const x of etapasPlanas) porProyectoYNombre.set(x.proyecto_id + '|' + x.etapa, x);
    const etapas = agrupar(etapasPlanas.map((x) => {
        const meta = x.pronto_para
            ? porProyectoYNombre.get(x.proyecto_id + '|' + x.pronto_para) : null;
        const holgura = (meta && meta !== x && x.fecha_fin && meta.fecha_inicio)
            ? Math.round((Date.parse(meta.fecha_inicio + 'T00:00:00Z')
                        - Date.parse(x.fecha_fin + 'T00:00:00Z')) / 86400000)
            : null;
        return { ...x, holgura_dias: holgura,
                 a_tiempo: holgura === null ? null : holgura >= 0,
                 fecha_limite: meta ? meta.fecha_inicio : null };
    }));
    return { tareas: agrupar(t.rows), decisiones: agrupar(d.rows),
             componentes: agrupar(c.rows), etapas };
}

/** Le agrega a un proyecto lo que se calcula: hitos, semaforo, proximo hito. */
function resolver(p, tareas, decisiones, componentes, hoy, etapas, reglasEt) {
    /* Los proyectos abiertos desde la 086 corren por plantilla: sus hitos son
       los bloques, con estado propio. Los anteriores no tienen etapas, asi que
       siguen con los hitos de la cadena de empaque. Convivir es a proposito:
       reescribirle el plan a un proyecto en curso seria cambiarle el
       compromiso por un calculo nuevo. */
    const hitos = (etapas && etapas.length) ? hitosDeEtapas(p, etapas) : hitosDe(p, tareas);
    const dec = (decisiones || []).map((d) => ({ ...d, fecha_tope: comoDia(d.fecha_tope) }));
    const semaforo = semaforoDe(p, hitos, dec, hoy);
    const pendientes = hitos.filter((h) => !h.cumplido && h.fecha);
    const proximo = pendientes.sort((a, b) => a.fecha.localeCompare(b.fecha))[0] || null;
    const objetivo = p.fecha_objetivo_actual || p.fecha_objetivo;

    const diasPlantilla = (etapas && etapas.length)
        ? Math.max(0, ...etapas.map((e) => diasEntre(p.fecha_ingreso, e.fecha_fin) ?? 0))
        : null;
    const plazoPanel = plazoDe(p);

    return {
        ...p,
        plazo_meses: plazoPanel,
        // Lo que dura segun su plantilla, y cuanto se aparta del plazo del
        // Comite. Las dos cifras a la vista: ninguna manda sobre la otra en
        // silencio.
        dias_plantilla: diasPlantilla,
        meses_plantilla: diasPlantilla === null ? null : Math.round(diasPlantilla / 30.44 * 10) / 10,
        difiere_del_panel: (diasPlantilla !== null && plazoPanel !== null)
            ? Math.round((diasPlantilla / 30.44 - plazoPanel) * 10) / 10 : null,
        por_plantilla: !!(etapas && etapas.length),
        hitos,
        semaforo: semaforo.color,
        porque: semaforo.porque,
        proximo_hito: proximo ? { titulo: proximo.titulo, fecha: proximo.fecha,
                                  dias: diasEntre(hoy, proximo.fecha) } : null,
        dias_restantes: objetivo ? diasEntre(hoy, objetivo) : null,
        tareas_pendientes: (tareas || []).filter((t) => t.estado === 'pendiente').length,
        tareas_total: (tareas || []).filter((t) => t.estado !== 'no_aplica').length,
        decisiones: dec.map((d) => ({ id: d.id, que: d.que, tipo: d.tipo,
                                      fecha_tope: d.fecha_tope, estado: d.estado })),
        componentes: (componentes || []).map((c) => ({ id: c.id, nombre: c.nombre,
                                                       estado: c.estado })),
        aviso_linea: avisoLinea(p, hoy),
        falta_para_abrir: loQueFaltaParaAbrir(p, reglasEt),
    };
}

// ─── Sesion y catalogos ─────────────────────────────────────────────────────

rutasDesarrollos.get('/sesion', leer, async (req, res, next) => {
    try {
        const { rows: roles } = await consultar(
            `SELECT r.clave, r.titulo, r.orden, r.usuario_id,
                    COALESCE(r.nombre, u.nombre, u.usuario) AS persona
               FROM des_roles r
               LEFT JOIN usuarios u ON u.id = r.usuario_id
              ORDER BY r.orden`
        );
        res.json({
            ok: true,
            nombre: quien(req),
            rol: req.rol,
            permisos: ['ver', 'cargar', 'revisar', 'aprobar', 'administrar'].filter((a) => puede(req.rol, a)),
            catalogos: {
                tipos: TIPOS, origenes: ORIGENES, estados: ESTADOS,
                estadosActivos: ESTADOS_ACTIVOS, fases: FASES,
                lineas: LINEAS, lineasExigidas: LINEAS_EXIGIDAS,
                mesesAvisoLinea: MESES_AVISO_LINEA, topesPropios: TOPES_PROPIOS,
                motivos: MOTIVOS_REPROGRAMACION, tiposDecision: TIPOS_DECISION,
                plazos: PLAZOS, descuentoMaquila: DESCUENTO_MAQUILA, cadenas: CADENAS,
                arteMeses: ARTE_MESES,
                /* Los temas que cada camino pregunta si el proyecto lleva --
                   hoy el equipamiento y el molde. Sale del catalogo, asi que
                   marcar otro tema como opcional no necesita tocar la
                   pantalla. */
                opcionales: await temasOpcionales(),
                carriles: CARRILES,
                /* La cuarta pregunta al abrir un proyecto (112): que clase de
                   desarrollo es. Sale del catalogo, con su ayuda, asi que
                   agregar una clase no necesita tocar la pantalla. */
                clases: await clasesDe(),
                /* Los formatos de etiqueta -- autoadhesiva, wrap around -- que
                   ofrece cada cadena (117). Solo se pregunta donde hay mas de
                   uno. */
                formatos: await formatosDeEtiqueta(),
                /* Y que etiqueta admite cada camino, para no ofrecer lo que no
                   existe ni esconder lo que si. */
                etiquetas: await etiquetasPorCamino(),
                /* Un producto conocido por combinacion (125): la regla sola no
                   alcanza para elegir el camino, el ejemplo si. */
                ejemplos: await ejemplosDe(),
                roles,
            },
        });
    } catch (err) { next(err); }
});

/** Que fecha saldria con esta clasificacion, para mostrarla mientras se carga. */
rutasDesarrollos.post('/simular', leer, async (req, res, next) => {
    try {
        const p = {
            tipo: texto(req.body?.tipo, 20),
            origen: texto(req.body?.origen, 20),
            clase: texto(req.body?.clase, 80) || null,
            empaque_variante: texto(req.body?.empaque_variante, 60) || null,
            maquila: booleano(req.body?.maquila),
            fecha_ingreso: aFecha(req.body?.fecha_ingreso),
            empaque_tipo: ['simple', 'complejo'].includes(req.body?.empaque_tipo) ? req.body.empaque_tipo : null,
            empaque_origen: ORIGENES.includes(req.body?.empaque_origen) ? req.body.empaque_origen : null,
            temas_excluidos: req.body?.temas_excluidos,
            motor: req.body?.motor === 'flujo' ? 'flujo' : 'plantilla',
        };
        // Lo contestado viaja en el pedido: el proyecto todavía no existe (126).
        const dichas = await respuestasValidas(req.body?.respuestas);
        const plan = await planDe(p, null, null, dichas);
        const panel = plazoDe(p);

        /* Las fechas de la vista previa salen de etapasConFecha, la MISMA
           funcion que escribe las etapas del proyecto cuando se abre. Antes
           esta ruta las recalculaba por su cuenta -- `desde + dias` -- y se
           comia el desfase: todo el tramo arrancaba el dia que se acepta la
           solicitud, asi que la cadena no se veia. El formulario mostraba una
           cosa y el proyecto quedaba con otra. Una sola fuente. */
        const conFecha = p.fecha_ingreso ? etapasConFecha(p.fecha_ingreso, plan.etapas) : [];
        const fechasPorOrden = new Map(conFecha.map((e) => [e.orden, e]));

        res.json({
            ok: true,
            dias: plan.dias,
            meses: plan.dias === null ? null : Math.round(plan.dias / 30.44 * 10) / 10,
            fecha_objetivo: plan.fecha,
            // Cada tema con su fecha, aunque comparta el tramo con los otros.
            bloques: bloquesDe(plan.etapas).map((b) => ({
                bloque: b.bloque, dias: b.dias,
                desde: p.fecha_ingreso ? sumarDias(p.fecha_ingreso, b.desde) : null,
                hasta: p.fecha_ingreso ? sumarDias(p.fecha_ingreso, b.hasta) : null,
                etapas: b.etapas.map((e) => {
                    const f = fechasPorOrden.get(e.orden) || {};
                    return {
                        etapa: e.etapa, dias: e.dias,
                        depende_de: e.depende_de || [],
                        carril: e.carril || 'Común',
                        // Las otras dos relaciones (101, 102), para que la
                        // vista previa diga por qué un tema cae donde cae.
                        termina_con: e.termina_con || null,
                        empieza_con: e.empieza_con || null,
                        // El compromiso y si se cumple (106).
                        pronto_para: e.pronto_para || null,
                        holgura_dias: f.holgura_dias ?? null,
                        a_tiempo: f.a_tiempo ?? null,
                        fecha_limite: f.fecha_limite || null,
                        desfase: Number(e.offset_dias) || 0,
                        fecha_inicio: f.fecha_inicio || null,
                        // `fecha` es el fin del tema: lo que se muestra como su
                        // fecha tope.
                        fecha: f.fecha_fin || null,
                    };
                }),
            })),
            // El plazo del Comite, al lado, para que la diferencia se vea al
            // momento de abrir y no tres meses despues.
            panel_meses: panel ?? null,
            difiere: (plan.dias !== null && panel != null)
                ? Math.round((plan.dias / 30.44 - panel) * 10) / 10 : null,
            // Los temas opcionales que quedaron afuera, para decirlo en la
            // misma caja donde se muestra la fecha.
            excluidos: plan.excluidos,
            // Las preguntas que corresponden a ESTE plan (126): se hacen en el
            // mismo formulario donde se ve la fecha, porque la cambian.
            preguntas: plan.preguntas,
            respuestas: plan.respuestas,
        });
    } catch (err) { next(err); }
});

// ─── Proyectos ──────────────────────────────────────────────────────────────

/**
 * Que preguntar y que camino sale. No guarda nada.
 *
 * La pantalla del alta la llama cada vez que se contesta algo: manda todo lo
 * contestado hasta ese momento y recibe que preguntas corresponde mostrar
 * ahora y que camino salio. Asi la matriz del flujograma vive en un solo lugar
 * -- aca -- y no escrita de nuevo en la pagina, que es como dos reglas iguales
 * empiezan a separarse.
 *
 * Solo cuentan las respuestas de preguntas VISIBLES. Sin eso una rama
 * abandonada decidiria el camino: quien contesta "local", dice que la formula
 * es nueva y despues se pasa a "importado" tendria un importado clasificado
 * como complejo por una respuesta que ya no se le pregunta. Las respuestas de
 * la rama abandonada no se borran -- si vuelve, estan -- pero no pesan.
 */
/**
 * El catalogo entero, tal como esta cargado. Solo lectura.
 *
 * Existe porque el motor de flujo (127) necesita escribirse contra lo que HAY,
 * no contra lo que dicen las migraciones. Son cuarenta migraciones con sesenta
 * UPDATE encima: al reconstruir el estado desde los archivos, los caminos
 * complejos aparecen con los temas agrupados que migraciones posteriores
 * partieron, y escribir sesenta reglas sobre eso seria adivinar.
 *
 * Va con el token de sync y no con sesion porque se lee desde afuera, igual que
 * /api/correo/estado. No devuelve nada de nadie: nombres de temas, dias y
 * dependencias.
 *
 * Cada tabla se consulta por separado y SELECT *. La primera version nombraba
 * las columnas y devolvio un 500 que desde afuera no se podia diagnosticar: sin
 * acceso al log del contenedor, un error unico para seis consultas no dice cual
 * fallo. Asi, una tabla que no este o que no se pueda leer sale como un error
 * propio y las otras cinco llegan igual.
 */
/**
 * Correr el motor de flujo sin sesion, para ver que devuelve y que falla.
 *
 * Existe porque el 18/12 el alta devolvio "error interno del servidor" al
 * calcular la fecha y no habia forma de ver el error: el log del contenedor no
 * se alcanza desde aca, y la ruta /simular contesta un 500 pelado. Leer el
 * codigo no alcanzo. Va con el token de sincronizacion, como /catalogo, porque
 * no hay sesion de por medio.
 *
 * Las respuestas van en la query, separadas por coma:
 *   /flujo-prueba?r=donde_pt:local,quien_fabrica:maquila_vessena,formula:nueva
 */
rutasDesarrollos.get('/flujo-prueba', exigirTokenSync, async (req, res) => {
    const resp = new Map();
    for (const par of String(req.query.r || '').split(',')) {
        const corte = par.indexOf(':');
        if (corte > 0) resp.set(par.slice(0, corte).trim(), par.slice(corte + 1).trim());
    }
    const p = { fecha_ingreso: '2026-12-18', motor: 'flujo' };
    try {
        const plan = await porFlujo(p, null, null, resp);
        res.json({
            ok: true,
            camino: plan.camino,
            dias: plan.dias,
            fecha: plan.fecha,
            cuantos: plan.etapas.length,
            etapas: plan.etapas.map((e) => e.bloque + '/' + e.orden + ' ' + e.etapa + ' (' + e.dias + 'd)'),
        });
    } catch (e) {
        res.json({ ok: false, error: e.message, donde: String(e.stack || '').split('\n').slice(0, 5) });
    }
});

rutasDesarrollos.get('/catalogo', exigirTokenSync, async (_req, res) => {
    const tablas = {
        items: 'SELECT * FROM des_items',
        plantillas: 'SELECT * FROM des_plantillas',
        empaque: 'SELECT * FROM des_plantillas_empaque',
        variantes: 'SELECT * FROM des_plantillas_variante',
        preguntas: 'SELECT * FROM des_preguntas',
        camino_reglas: 'SELECT * FROM des_camino_reglas',
        camino_condiciones: 'SELECT * FROM des_camino_regla_condiciones',
        item_reglas: 'SELECT * FROM des_item_reglas',
        item_condiciones: 'SELECT * FROM des_item_regla_condiciones',
        /* Las puertas del árbol (172). Sin esto el volcado no alcanza para
           reproducir lo que la app pregunta: las condiciones que cierran o dan
           por contestada una pregunta quedaban afuera, y medir contra el
           volcado daba un árbol distinto del que corre. */
        pregunta_puertas: 'SELECT * FROM des_pregunta_puertas',
        pregunta_puerta_condiciones: 'SELECT * FROM des_pregunta_puerta_condiciones',
    };
    const salida = {};
    for (const [nombre, sql] of Object.entries(tablas)) {
        try {
            const { rows } = await consultar(sql);
            salida[nombre] = rows;
        } catch (e) {
            salida[nombre] = { error: e.message };
        }
    }
    res.json(salida);
});

rutasDesarrollos.post('/flujo', leer, async (req, res, next) => {
    try {
        const [arbol, reglas] = await Promise.all([arbolFlujo(), reglasCamino()]);
        const dadas = await respuestasValidas(req.body && req.body.respuestas);
        const visibles = visiblesDe(arbol, dadas);

        const vistas = new Map();
        for (const p of visibles) {
            if (dadas.has(p.clave)) vistas.set(p.clave, dadas.get(p.clave));
        }
        /* Igual que en porFlujo: las fijadas pesan aunque no se pregunten, y
           pisan lo contestado de antes. */
        for (const [clave, valor] of fijadasDe(arbol, dadas)) vistas.set(clave, valor);

        const { camino, regla } = caminoDe(reglas, vistas);
        const falta = faltanDe(visibles, vistas);

        res.json({
            preguntas: visibles,
            respuestas: Object.fromEntries(vistas),
            camino,
            /* Por que dio ese camino. La pantalla lo muestra: Claudia tiene que
               poder discutir la clasificacion, y para eso necesita ver la regla
               que la produjo y no solo el resultado. */
            regla,
            nota: (reglas.find((r) => r.clave === regla) || {}).nota || null,
            falta,
            /* El origen no se pregunta dos veces: sale de la primera respuesta
               del arbol y la pantalla lo escribe en el campo de siempre. */
            origen: vistas.get('donde_pt') || null,
            completo: !falta.length && !!camino,
        });
    } catch (e) { next(e); }
});

rutasDesarrollos.get('/proyectos', leer, async (_req, res, next) => {
    try {
        const reloj = await relojLocal();
        const hoy = comoDia(reloj.hoy);
        const { rows } = await consultar(`SELECT * FROM des_proyectos ORDER BY id`);
        const proyectos = rows.map(aPantalla);
        const ctx = await contexto(proyectos.map((p) => p.id));
        const reglasEt = await reglasEtiqueta();
        res.json({
            ok: true,
            hoy,
            proyectos: proyectos.map((p) => resolver(
                p, ctx.tareas.get(p.id), ctx.decisiones.get(p.id), ctx.componentes.get(p.id), hoy, ctx.etapas.get(p.id), reglasEt)),
        });
    } catch (err) { next(err); }
});

rutasDesarrollos.get('/proyectos/:id', leer, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const reloj = await relojLocal();
        const hoy = comoDia(reloj.hoy);
        const { rows } = await consultar(`SELECT * FROM des_proyectos WHERE id = $1`, [id]);
        if (!rows.length) throw fallo(404, 'No existe ese proyecto.');
        const p = aPantalla(rows[0]);
        const ctx = await contexto([id]);
        const tareas = (ctx.tareas.get(id) || []).map((t) => ({
            ...t, fecha_limite: comoDia(t.fecha_limite) || null, fecha_hecha: comoDia(t.fecha_hecha) || null,
        }));
        const [reprog, actividad] = await Promise.all([
            consultar(`SELECT * FROM des_reprogramaciones WHERE proyecto_id = $1
                       ORDER BY creado_en DESC`, [id]),
            consultar(`SELECT * FROM des_actividad WHERE proyecto_id = $1
                       ORDER BY creado_en DESC LIMIT 100`, [id]),
        ]);
        res.json({
            ok: true, hoy,
            proyecto: resolver(p, tareas, ctx.decisiones.get(id), ctx.componentes.get(id), hoy, ctx.etapas.get(id), await reglasEtiqueta()),
            /* Los condicionales de este proyecto (126). Las preguntas salen de
               los temas que REALMENTE tiene cargados, no de un recálculo: si
               el tema no está en su plan, la pregunta no le corresponde. */
            preguntas: await preguntasDe(p, ctx.etapas.get(id) || []),
            respuestas: Object.fromEntries(await respuestasDe(id)),
            etapas: ctx.etapas.get(id) || [],
            tareas,
            reprogramaciones: reprog.rows.map((r) => ({
                ...r, fecha_anterior: comoDia(r.fecha_anterior) || null,
                fecha_nueva: comoDia(r.fecha_nueva) || null,
            })),
            actividad: actividad.rows,
        });
    } catch (err) { next(err); }
});

/**
 * Alta. Si viene todo lo de la apertura el proyecto nace en Desarrollo, con su
 * fecha calculada y sus entregables creados. Si falta algo queda en Solicitud:
 * sin fecha y fuera del tablero activo, que es lo que el proceso pide.
 */
rutasDesarrollos.post('/proyectos', cargar, async (req, res, next) => {
    try {
        const b = req.body || {};
        const nombre = texto(b.nombre, 200);
        if (!nombre) throw fallo(400, 'El proyecto necesita un nombre.');
        const tipoPedido = TIPOS.includes(b.tipo) ? b.tipo : null;
        const origenPedido = ORIGENES.includes(b.origen) ? b.origen : null;
        const clasePedida = await claseValida(tipoPedido, b.clase);
        const [etTipo, etOrigen] = await etiquetaValida(
            tipoPedido, origenPedido, b.empaque_tipo, b.empaque_origen);

        const datos = {
            nombre,
            marca: texto(b.marca, 100),
            tipo: TIPOS.includes(b.tipo) ? b.tipo : null,
            origen: ORIGENES.includes(b.origen) ? b.origen : null,
            maquila: booleano(b.maquila),
            varia_activo: booleano(b.varia_activo),
            // Que clase de desarrollo es (112): decide que plantilla se copia.
            clase: clasePedida,
            // Que etiqueta admite el camino sale de des_etiquetas_camino, no de
            // "ser local": el Estandar importado tambien elige.
            empaque_tipo: etTipo,
            empaque_origen: etOrigen,
            empaque_variante: etTipo ? (texto(b.empaque_variante, 60) || null) : null,
            // Los temas opcionales que este proyecto no lleva. Se filtran
            // contra la plantilla, asi que lo que no sea opcional se ignora.
            temas_excluidos: b.temas_excluidos,
            fecha_ingreso: aFecha(b.fecha_ingreso),
            linea: texto(b.linea, 60),
            precio_posicion: texto(b.precio_posicion, 500),
            costo_objetivo: texto(b.costo_objetivo, 500),
            forecast: texto(b.forecast, 500),
            notas: texto(b.notas, 4000),
            /* Con que motor se arma el plan. Lo manda la pantalla: el alta que
               contesta el arbol dice "flujo", cualquier otra cosa sigue con la
               plantilla del camino. Los 41 proyectos abiertos antes del
               17/12/2026 quedan todos en plantilla. */
            motor: b.motor === 'flujo' ? 'flujo' : 'plantilla',
        };

        const falta = loQueFaltaParaAbrir(datos, await reglasEtiqueta());
        /* Lo que se contestó en el formulario (126). Se valida contra el
           catálogo antes de calcular nada: un valor que nadie declaró no
           puede mover una fecha. */
        const dichas = await respuestasValidas(b.respuestas);
        // La fecha sale de la plantilla: suma de bloques, con las etapas de
        // cada bloque corriendo en paralelo.
        const plan = falta.length ? { dias: null, fecha: null, etapas: [] }
                                  : await planDe(datos, null, null, dichas);
        const calculada = plan.fecha;

        // Una fecha distinta de la calculada no se rechaza: se acepta y queda
        // marcada como excepcion desde el dia uno, con su justificacion. Esa
        // era la propuesta del Comite -- que la excepcion se vea, no que se
        // prohiba.
        const pedida = aFecha(b.fecha_objetivo_pedida);
        const motivoExcepcion = texto(b.excepcion_motivo, 1000);
        if (pedida && pedida !== calculada && !motivoExcepcion) {
            throw fallo(400, 'La fecha pedida no es la que sale del cálculo. Escribí la justificación para que quede registrada como excepción.');
        }
        const objetivo = pedida && motivoExcepcion ? pedida : calculada;

        /* Los temas que no lleva se guardan incluso si el proyecto queda en
           Solicitud: la decision es del dia que se carga, y cuando despues se
           abra desde la ficha tiene que seguir valiendo. */
        const excluidos = plan.etapas.length
            ? plan.excluidos
            : ((datos.tipo && datos.origen)
                ? excluidosValidos(datos.temas_excluidos,
                                   await plantillaDe(datos.tipo, datos.origen, null, datos.clase))
                : []);

        const creado = await enTransaccion(async (cliente) => {
            const { rows } = await cliente.query(
                `INSERT INTO des_proyectos
                   (nombre, marca, tipo, origen, maquila, varia_activo, fecha_ingreso,
                    fecha_objetivo, fecha_objetivo_actual, excepcion_motivo, linea, estado,
                    precio_posicion, costo_objetivo, forecast, notas, creado_por, creado_por_id,
                    empaque_tipo, empaque_origen, temas_excluidos, clase, empaque_variante,
                    motor, camino_calculado)
                 VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21,$22,$23,$24)
                 RETURNING *`,
                [datos.nombre, datos.marca, datos.tipo, datos.origen, datos.maquila,
                 datos.varia_activo, datos.fecha_ingreso, objetivo,
                 pedida && pedida !== calculada ? motivoExcepcion : null,
                 datos.linea, falta.length ? 'Solicitud' : 'Desarrollo',
                 datos.precio_posicion, datos.costo_objetivo, datos.forecast, datos.notas,
                 quien(req), req.usuario?.id || null,
                 datos.empaque_tipo, datos.empaque_origen, excluidos, datos.clase,
                 datos.empaque_variante, datos.motor, plan.camino || null]
            );
            const p = rows[0];
            /* Las respuestas se guardan aunque el proyecto quede en Solicitud:
               son la decisión del día que se cargó, igual que los temas que no
               lleva, y cuando después se abra desde la ficha tienen que seguir
               valiendo. */
            for (const [clave, valor] of dichas) {
                await cliente.query(
                    `INSERT INTO des_proyecto_respuestas
                        (proyecto_id, pregunta, valor, actualizado_en, actualizado_por)
                     VALUES ($1,$2,$3,now(),$4)
                     ON CONFLICT (proyecto_id, pregunta)
                     DO UPDATE SET valor = EXCLUDED.valor, actualizado_en = now(),
                                   actualizado_por = EXCLUDED.actualizado_por`,
                    [p.id, clave, valor, quien(req)]);
            }
            if (!falta.length) {
                await crearTareas(cliente, p);
                await crearEtapas(cliente, aPantalla(p), plan.etapas);
            }
            return p;
        });

        await anotar(req, creado.id, 'alta',
            (falta.length ? 'Queda en Solicitud, falta: ' + falta.join(', ')
                          : 'Abierto con fecha objetivo ' + objetivo +
                            ' (' + plan.dias + ' días de plantilla)') +
            (excluidos.length ? ' · no lleva: ' + excluidos.join(', ') : ''));
        res.json({ ok: true, proyecto: aPantalla(creado), falta, dias_plantilla: plan.dias });
    } catch (err) { next(err); }
});

/**
 * Edicion. La fecha objetivo no se toca por acá: para moverla esta
 * /reprogramar, que exige motivo. Si cambia la clasificacion se recalcula la
 * fecha y se completan los entregables que ahora corresponden -- los que ya
 * estaban no se tocan, para no perder lo hecho.
 */
rutasDesarrollos.put('/proyectos/:id', cargar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const { rows } = await consultar(`SELECT * FROM des_proyectos WHERE id = $1`, [id]);
        if (!rows.length) throw fallo(404, 'No existe ese proyecto.');
        const antes = aPantalla(rows[0]);
        const b = req.body || {};

        const datos = {
            nombre: texto(b.nombre, 200) || antes.nombre,
            marca: b.marca === undefined ? antes.marca : texto(b.marca, 100),
            tipo: TIPOS.includes(b.tipo) ? b.tipo : antes.tipo,
            origen: ORIGENES.includes(b.origen) ? b.origen : antes.origen,
            maquila: b.maquila === undefined ? antes.maquila : booleano(b.maquila),
            varia_activo: b.varia_activo === undefined ? antes.varia_activo : booleano(b.varia_activo),
            clase: b.clase === undefined ? antes.clase : null,
            empaque_variante: b.empaque_variante === undefined
                ? antes.empaque_variante : (texto(b.empaque_variante, 60) || null),
            empaque_tipo: b.empaque_tipo === undefined ? antes.empaque_tipo
                : (['simple', 'complejo'].includes(b.empaque_tipo) ? b.empaque_tipo : null),
            empaque_origen: b.empaque_origen === undefined ? antes.empaque_origen
                : (ORIGENES.includes(b.empaque_origen) ? b.empaque_origen : null),
            temas_excluidos: b.temas_excluidos === undefined
                ? (antes.temas_excluidos || []) : b.temas_excluidos,
            fecha_ingreso: b.fecha_ingreso === undefined ? antes.fecha_ingreso : aFecha(b.fecha_ingreso),
            linea: b.linea === undefined ? antes.linea : texto(b.linea, 60),
            precio_posicion: b.precio_posicion === undefined ? antes.precio_posicion : texto(b.precio_posicion, 500),
            costo_objetivo: b.costo_objetivo === undefined ? antes.costo_objetivo : texto(b.costo_objetivo, 500),
            forecast: b.forecast === undefined ? antes.forecast : texto(b.forecast, 500),
            notas: b.notas === undefined ? antes.notas : texto(b.notas, 4000),
            migracion: b.migracion === undefined ? antes.migracion : booleano(b.migracion),
        };

        /* La clase y la etiqueta se validan contra el tipo y el origen que
           quedan despues del cambio, no contra los que habia (112). */
        datos.clase = b.clase === undefined
            ? (antes.clase || null)
            : await claseValida(datos.tipo, b.clase);
        {
            const [et, eo] = await etiquetaValida(datos.tipo, datos.origen,
                datos.empaque_tipo, datos.empaque_origen);
            datos.empaque_tipo = et;
            datos.empaque_origen = eo;
            if (!et) datos.empaque_variante = null;
        }

        /* La lista de temas que no lleva se limpia contra la plantilla ANTES de
           compararla con la que estaba. Si no, un nombre que no existe o que no
           es opcional haria creer que la clasificacion cambio, y el proyecto se
           recalcularia de gusto. */
        datos.temas_excluidos = excluidosValidos(
            datos.temas_excluidos,
            (datos.tipo && datos.origen)
                ? await plantillaDe(datos.tipo, datos.origen, null, datos.clase) : []);

        // La clasificacion manda sobre el plazo: si cambia, la fecha original
        // deja de ser la que corresponde. Se recalcula solo cuando el proyecto
        // nunca fue reprogramado; si ya se movio a mano, se avisa y no se pisa.
        const clasificacionCambio = datos.tipo !== antes.tipo || datos.origen !== antes.origen ||
            datos.maquila !== antes.maquila || datos.fecha_ingreso !== antes.fecha_ingreso ||
            // La variante de empaque es parte de la clasificacion: cambia la
            // cadena mas larga del proyecto y con ella la fecha.
            datos.empaque_tipo !== antes.empaque_tipo || datos.empaque_origen !== antes.empaque_origen ||
            // El formato de etiqueta elige otra cadena entera (117).
            datos.empaque_variante !== antes.empaque_variante ||
            // Y la clase decide QUE PLANTILLA se copia (112), asi que cambiarla
            // es el cambio de clasificacion mas grande que hay.
            datos.clase !== antes.clase ||
            // Sacar o poner un tema opcional -- el molde, el equipamiento --
            // cambia el plan y puede cambiar la fecha: es clasificacion.
            [...(datos.temas_excluidos || [])].sort().join('|') !==
                [...(antes.temas_excluidos || [])].sort().join('|');
        const { rows: cuantasReprog } = await consultar(
            `SELECT count(*)::int AS n FROM des_reprogramaciones WHERE proyecto_id = $1`, [id]);
        const recalcular = clasificacionCambio && cuantasReprog[0].n === 0 && !antes.excepcion_motivo;
        // Si la clasificacion cambia, cambia la plantilla y con ella la fecha.
        const planNuevo = recalcular ? await planDe(datos) : null;
        const nuevaObjetivo = recalcular ? planNuevo.fecha : antes.fecha_objetivo;
        const nuevaActual = recalcular ? nuevaObjetivo : antes.fecha_objetivo_actual;

        const actualizado = await enTransaccion(async (cliente) => {
            const { rows: r } = await cliente.query(
                `UPDATE des_proyectos SET
                    nombre = $2, marca = $3, tipo = $4, origen = $5, maquila = $6,
                    varia_activo = $7, fecha_ingreso = $8, linea = $9,
                    precio_posicion = $10, costo_objetivo = $11, forecast = $12, notas = $13,
                    fecha_objetivo = $14, fecha_objetivo_actual = $15, migracion = $17,
                    empaque_tipo = $18, empaque_origen = $19, temas_excluidos = $20,
                    clase = $21, empaque_variante = $22,
                    actualizado_en = now(), actualizado_por = $16
                  WHERE id = $1 RETURNING *`,
                [id, datos.nombre, datos.marca, datos.tipo, datos.origen, datos.maquila,
                 datos.varia_activo, datos.fecha_ingreso, datos.linea, datos.precio_posicion,
                 datos.costo_objetivo, datos.forecast, datos.notas,
                 nuevaObjetivo, nuevaActual, quien(req), datos.migracion,
                 datos.empaque_tipo, datos.empaque_origen, datos.temas_excluidos,
                 datos.clase, datos.empaque_variante]
            );
            const p = r[0];
            // Si la clasificacion ahora exige entregables que antes no -- un
            // Estandar que pasa a variar el activo y suma estabilidad -- se
            // agregan. Los que estaban quedan como estan.
            if (p.estado !== 'Solicitud') await crearTareas(cliente, p);
            /* Cambio de clasificacion = otra plantilla. Las etapas viejas ya
               no describen este proyecto, asi que se rehacen. Se pierde el
               estado de las que estaban hechas, y es correcto: eran las etapas
               de otro camino. */
            if (recalcular && planNuevo && planNuevo.etapas.length) {
                await cliente.query(`DELETE FROM des_proyecto_etapas WHERE proyecto_id = $1`, [id]);
                await crearEtapas(cliente, aPantalla(p), planNuevo.etapas);
            }
            return p;
        });

        await anotar(req, id, 'edicion',
            recalcular ? 'Cambió la clasificación: fecha objetivo recalculada a ' + nuevaObjetivo
                       : 'Datos actualizados');
        res.json({
            ok: true, proyecto: aPantalla(actualizado), recalculada: recalcular,
            aviso: clasificacionCambio && !recalcular
                ? 'Cambió la clasificación pero la fecha no se recalculó, porque este proyecto ya tiene reprogramaciones o una excepción. Si corresponde moverla, hacelo desde Reprogramar.'
                : null,
        });
    } catch (err) { next(err); }
});

/**
 * Completa la apertura de un proyecto que estaba en Solicitud: calcula la
 * fecha, crea los entregables y lo pone a correr.
 */
rutasDesarrollos.post('/proyectos/:id/abrir', cargar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const { rows } = await consultar(`SELECT * FROM des_proyectos WHERE id = $1`, [id]);
        if (!rows.length) throw fallo(404, 'No existe ese proyecto.');
        const p = aPantalla(rows[0]);
        const falta = loQueFaltaParaAbrir(p, await reglasEtiqueta());
        if (falta.length) throw fallo(400, 'Todavía falta: ' + falta.join(', ') + '.');

        const plan = await planDe(p);
        if (!plan.fecha) throw fallo(400, 'No hay plantilla cargada para ' + p.tipo + ' ' + p.origen + '.');
        const objetivo = plan.fecha;
        const resultado = await enTransaccion(async (cliente) => {
            const { rows: r } = await cliente.query(
                `UPDATE des_proyectos SET estado = 'Desarrollo', fecha_objetivo = $2,
                        fecha_objetivo_actual = $2, actualizado_en = now(), actualizado_por = $3
                  WHERE id = $1 RETURNING *`,
                [id, objetivo, quien(req)]
            );
            const cuantas = await crearTareas(cliente, r[0]);
            const etapas = await crearEtapas(cliente, aPantalla(r[0]), plan.etapas);
            return { proyecto: r[0], cuantas, etapas };
        });

        await anotar(req, id, 'apertura',
            'Fecha objetivo ' + objetivo + ' (' + plan.dias + ' días de plantilla) · ' +
            resultado.cuantas + ' entregables y ' + resultado.etapas + ' etapas creadas');
        res.json({ ok: true, proyecto: aPantalla(resultado.proyecto),
                   tareas: resultado.cuantas, etapas: resultado.etapas, dias_plantilla: plan.dias });
    } catch (err) { next(err); }
});

/**
 * Las fechas tope propias del proyecto: definicion del arte y emision de la OC.
 *
 * Es el entregable "Fecha tope de definicion de arte y de emision de OC" de la
 * Apertura, que hasta ahora no tenia donde escribirse. La cadena dice cuando
 * ALCANZA; esto dice cuando HACE FALTA, que es otra cosa: las condiciones que
 * frenan la OC -- presupuesto sin recibir, pago del cliente, minimo de compra --
 * fueron la causa de atraso mas repetida de 2026, y adelantar el tope es lo
 * que da margen para resolverlas.
 *
 * Vaciar el campo vuelve a la fecha calculada.
 */
rutasDesarrollos.post('/proyectos/:id/topes', cargar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const { rows } = await consultar(`SELECT * FROM des_proyectos WHERE id = $1`, [id]);
        if (!rows.length) throw fallo(404, 'No existe ese proyecto.');
        const p = aPantalla(rows[0]);

        // Se distingue "no lo mandaron" de "lo vaciaron": sin esto, guardar
        // solo uno de los dos borraria el otro en silencio.
        const arte = req.body?.fecha_tope_arte === undefined ? p.fecha_tope_arte : aFecha(req.body.fecha_tope_arte);
        const oc = req.body?.fecha_tope_oc === undefined ? p.fecha_tope_oc : aFecha(req.body.fecha_tope_oc);

        const objetivo = p.fecha_objetivo_actual || p.fecha_objetivo;
        if (objetivo && oc && oc > objetivo) {
            throw fallo(400, 'La OC no puede tener fecha tope posterior al lanzamiento: después de la orden todavía faltan 3 meses de proveedor (5 si es importado).');
        }
        if (objetivo && arte && arte > objetivo) {
            throw fallo(400, 'El arte no puede tener fecha tope posterior al lanzamiento.');
        }
        // La OC de empaque necesita el arte cerrado: el clise se hace sobre el
        // arte. Al reves no se puede emitir.
        if (arte && oc && arte > oc) {
            throw fallo(400, 'El arte tiene que estar definido antes de emitir la OC: el clisé se hace sobre el arte. Poné el tope del arte igual o anterior al de la OC.');
        }

        const { rows: r } = await consultar(
            `UPDATE des_proyectos SET fecha_tope_arte = $2, fecha_tope_oc = $3,
                    actualizado_en = now(), actualizado_por = $4
              WHERE id = $1 RETURNING *`,
            [id, arte, oc, quien(req)]
        );
        const dicho = [];
        if (arte !== p.fecha_tope_arte) dicho.push('arte ' + (arte || 'vuelve a la calculada'));
        if (oc !== p.fecha_tope_oc) dicho.push('OC ' + (oc || 'vuelve a la calculada'));
        if (dicho.length) await anotar(req, id, 'fechas tope', dicho.join(' · '));

        /* Adelantar solo la OC la deja antes de la fecha en que el arte cierra
           segun la cadena, y la OC de empaque necesita el arte: el clise se
           hace sobre el. No se rechaza -- la decision es de quien abre el
           proyecto -- pero se dice, porque si no el proyecto queda con una
           secuencia que no se puede cumplir y nadie se entera hasta que la
           orden no sale. */
        let avisoFecha = null;
        if (oc && !arte && !p.maquila) {
            const actualizado = aPantalla(r[0]);
            const hitoArte = hitosDe(actualizado, []).find((h) => h.clave === 'arte_definido');
            if (hitoArte && hitoArte.fecha && oc < hitoArte.fecha) {
                avisoFecha = 'La OC queda antes de que el arte cierre según la cadena (' +
                    hitoArte.fecha + '). El clisé se hace sobre el arte, así que si la orden ' +
                    'tiene que salir el ' + oc + ', ponele también esa fecha tope al arte.';
            }
        }
        res.json({ ok: true, proyecto: aPantalla(r[0]), aviso: avisoFecha });
    } catch (err) { next(err); }
});

/** Reprogramacion. El motivo es obligatorio y sale de la lista cerrada. */
rutasDesarrollos.post('/proyectos/:id/reprogramar', cargar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const nueva = aFecha(req.body?.fecha_nueva);
        const motivo = texto(req.body?.motivo, 100);
        if (!nueva) throw fallo(400, 'Falta la fecha nueva.');
        if (!MOTIVOS_REPROGRAMACION.includes(motivo)) {
            throw fallo(400, 'El motivo tiene que salir de la lista. Sin motivo no se puede saber qué nos atrasa.');
        }
        const { rows } = await consultar(`SELECT * FROM des_proyectos WHERE id = $1`, [id]);
        if (!rows.length) throw fallo(404, 'No existe ese proyecto.');
        const p = aPantalla(rows[0]);
        const anterior = p.fecha_objetivo_actual || p.fecha_objetivo;
        if (anterior === nueva) throw fallo(400, 'Esa ya es la fecha vigente.');

        await enTransaccion(async (cliente) => {
            await cliente.query(
                `INSERT INTO des_reprogramaciones
                   (proyecto_id, fecha_anterior, fecha_nueva, dias, motivo, detalle, usuario, usuario_id)
                 VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
                [id, anterior, nueva, diasEntre(anterior, nueva), motivo,
                 texto(req.body?.detalle, 1000), quien(req), req.usuario?.id || null]
            );
            await cliente.query(
                `UPDATE des_proyectos SET fecha_objetivo_actual = $2,
                        actualizado_en = now(), actualizado_por = $3 WHERE id = $1`,
                [id, nueva, quien(req)]
            );
        });

        await anotar(req, id, 'reprogramacion',
            (anterior || '—') + ' → ' + nueva + ' · ' + motivo);
        res.json({ ok: true, fecha_nueva: nueva, dias: diasEntre(anterior, nueva) });
    } catch (err) { next(err); }
});

/** Cambio de estado. Cumplido pide la fecha real, que es lo que se compara. */
rutasDesarrollos.post('/proyectos/:id/estado', cargar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const estado = texto(req.body?.estado, 30);
        if (!ESTADOS.includes(estado)) throw fallo(400, 'Estado desconocido.');
        const lanzamiento = aFecha(req.body?.fecha_lanzamiento);
        if (estado === 'Cumplido' && !lanzamiento) {
            throw fallo(400, 'Para dar el proyecto por cumplido hace falta la fecha real de lanzamiento: es contra ella que se mide el desvío.');
        }
        const { rowCount } = await consultar(
            `UPDATE des_proyectos SET estado = $2,
                    fecha_lanzamiento = CASE WHEN $2 = 'Cumplido' THEN $3::date ELSE fecha_lanzamiento END,
                    actualizado_en = now(), actualizado_por = $4
              WHERE id = $1`,
            [id, estado, lanzamiento, quien(req)]
        );
        if (!rowCount) throw fallo(404, 'No existe ese proyecto.');
        await anotar(req, id, 'estado', estado + (lanzamiento ? ' · lanzado ' + lanzamiento : ''));
        res.json({ ok: true });
    } catch (err) { next(err); }
});

rutasDesarrollos.delete('/proyectos/:id', administrar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const { rowCount } = await consultar(`DELETE FROM des_proyectos WHERE id = $1`, [id]);
        if (!rowCount) throw fallo(404, 'No existe ese proyecto.');
        res.json({ ok: true });
    } catch (err) { next(err); }
});

// ─── Tareas ─────────────────────────────────────────────────────────────────

rutasDesarrollos.patch('/tareas/:id', cargar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const b = req.body || {};
        const estado = ['pendiente', 'hecha', 'no_aplica'].includes(b.estado) ? b.estado : null;
        if (!estado) throw fallo(400, 'Estado de tarea desconocido.');
        const reloj = await relojLocal();
        const hecha = estado === 'hecha' ? (aFecha(b.fecha_hecha) || comoDia(reloj.hoy)) : null;
        const { rows } = await consultar(
            `UPDATE des_tareas SET estado = $2, fecha_hecha = $3,
                    fecha_limite = COALESCE($4::date, fecha_limite),
                    comentario = COALESCE($5, comentario),
                    actualizado_en = now(), actualizado_por = $6
              WHERE id = $1 RETURNING *`,
            [id, estado, hecha, aFecha(b.fecha_limite), texto(b.comentario, 1000), quien(req)]
        );
        if (!rows.length) throw fallo(404, 'No existe esa tarea.');
        await anotar(req, rows[0].proyecto_id, 'tarea',
            rows[0].titulo + ' → ' + estado);
        res.json({ ok: true, tarea: rows[0] });
    } catch (err) { next(err); }
});

// ─── Etapas del proyecto ────────────────────────────────────────────────────

rutasDesarrollos.patch('/etapas/:id', cargar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const b = req.body || {};
        const estado = ['pendiente', 'hecha', 'no_aplica'].includes(b.estado) ? b.estado : null;
        if (!estado) throw fallo(400, 'Estado de etapa desconocido.');
        const reloj = await relojLocal();
        const hecha = estado === 'hecha' ? (aFecha(b.fecha_hecha) || comoDia(reloj.hoy)) : null;
        const { rows } = await consultar(
            `UPDATE des_proyecto_etapas SET estado = $2, fecha_hecha = $3,
                    comentario = COALESCE($4, comentario),
                    actualizado_en = now(), actualizado_por = $5
              WHERE id = $1 RETURNING *`,
            [id, estado, hecha, texto(b.comentario, 1000), quien(req)]
        );
        if (!rows.length) throw fallo(404, 'No existe esa etapa.');
        await anotar(req, rows[0].proyecto_id, 'etapa', rows[0].etapa + ' → ' + estado);
        res.json({ ok: true, etapa: rows[0] });
    } catch (err) { next(err); }
});

/**
 * Cambiar una respuesta de un proyecto ya abierto (126, A.1).
 *
 * "Responder un condicional tiene que redibujar el Gantt del proyecto
 * automaticamente." Es el mismo recalculo del retrabajo: se guarda la
 * respuesta y se vuelve a correr el calendario entero.
 */
rutasDesarrollos.put('/proyectos/:id/respuestas', cargar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const resultado = await enTransaccion(async (cliente) => {
            const { rows } = await cliente.query(
                `SELECT * FROM des_proyectos WHERE id = $1`, [id]);
            if (!rows.length) throw fallo(404, 'No existe ese proyecto.');
            const dichas = await respuestasValidas(req.body?.respuestas, cliente);
            if (!dichas.size) throw fallo(400, 'No vino ninguna respuesta que se pueda guardar.');
            for (const [clave, valor] of dichas) {
                await cliente.query(
                    `INSERT INTO des_proyecto_respuestas
                        (proyecto_id, pregunta, valor, actualizado_en, actualizado_por)
                     VALUES ($1,$2,$3,now(),$4)
                     ON CONFLICT (proyecto_id, pregunta)
                     DO UPDATE SET valor = EXCLUDED.valor, actualizado_en = now(),
                                   actualizado_por = EXCLUDED.actualizado_por`,
                    [id, clave, valor, quien(req)]);
            }
            const nuevo = await recalcularEtapas(cliente, aPantalla(rows[0]));
            return { dichas: [...dichas.entries()], plan: nuevo };
        });
        await anotar(req, id, 'condicional',
            resultado.dichas.map(([k, v]) => k + ' = ' + v).join(' · ') +
            (resultado.plan ? ' · liberación ' + resultado.plan.liberacion +
                              ' (' + resultado.plan.dias + ' días)' : ''));
        res.json({ ok: true, ...resultado });
    } catch (err) { next(err); }
});

/**
 * El boton de retrabajo (124, A.2 y B.3).
 *
 * "Al activarlo, el item vuelve a correr la misma cantidad de dias que tiene
 * asignada. No es un plazo aparte ni un porcentaje: se duplica la duracion y
 * se corre el Gantt."
 *
 * Suma uno -- o lo saca, con `deshacer`, porque alguien se va a equivocar de
 * boton -- y redibuja el proyecto entero.
 */
rutasDesarrollos.post('/etapas/:id/retrabajo', cargar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const deshacer = booleano((req.body || {}).deshacer);
        const resultado = await enTransaccion(async (cliente) => {
            const { rows } = await cliente.query(
                `SELECT * FROM des_proyecto_etapas WHERE id = $1 FOR UPDATE`, [id]);
            if (!rows.length) throw fallo(404, 'No existe esa etapa.');
            const e = rows[0];
            if (!deshacer && !e.retrabajos_max)
                throw fallo(400, '«' + e.etapa + '» no lleva retrabajo.');
            const antes = Number(e.retrabajos) || 0;
            const ahora = deshacer ? antes - 1 : antes + 1;
            if (ahora < 0) throw fallo(400, '«' + e.etapa + '» no tiene retrabajos para sacar.');
            if (!deshacer && ahora > e.retrabajos_max)
                throw fallo(400, '«' + e.etapa + '» se puede rehacer ' + e.retrabajos_max +
                    (e.retrabajos_max === 1 ? ' vez' : ' veces') + ', y ya va por ' + antes + '.');
            await cliente.query(
                `UPDATE des_proyecto_etapas SET retrabajos = $2,
                        actualizado_en = now(), actualizado_por = $3 WHERE id = $1`,
                [id, ahora, quien(req)]);

            const { rows: pr } = await cliente.query(
                `SELECT * FROM des_proyectos WHERE id = $1`, [e.proyecto_id]);
            const nuevo = await recalcularEtapas(cliente, aPantalla(pr[0]));
            return { etapa: e.etapa, proyecto_id: e.proyecto_id, antes, ahora, plan: nuevo };
        });
        await anotar(req, resultado.proyecto_id, 'retrabajo',
            resultado.etapa + ': ' + resultado.antes + ' → ' + resultado.ahora +
            (resultado.plan ? ' · liberación ' + resultado.plan.liberacion +
                              ' (' + resultado.plan.dias + ' días)' : ''));
        res.json({ ok: true, ...resultado });
    } catch (err) { next(err); }
});

/**
 * La duracion de un tema en ESTE proyecto (A.1).
 *
 * No toca la plantilla: solo este proyecto. Mandar null la devuelve a lo que
 * diga la plantilla. En las dos, se redibuja el Gantt.
 */
rutasDesarrollos.put('/etapas/:id/dias', cargar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const crudo = (req.body || {}).dias;
        const dias = (crudo === null || crudo === '' || crudo === undefined)
            ? null : Number(crudo);
        if (dias !== null && (!Number.isInteger(dias) || dias < 0 || dias > 3650))
            throw fallo(400, 'Los días tienen que ser un número entero de 0 a 3650.');
        const resultado = await enTransaccion(async (cliente) => {
            const { rows } = await cliente.query(
                `UPDATE des_proyecto_etapas SET dias_manual = $2,
                        actualizado_en = now(), actualizado_por = $3
                  WHERE id = $1 RETURNING *`, [id, dias, quien(req)]);
            if (!rows.length) throw fallo(404, 'No existe esa etapa.');
            const { rows: pr } = await cliente.query(
                `SELECT * FROM des_proyectos WHERE id = $1`, [rows[0].proyecto_id]);
            const nuevo = await recalcularEtapas(cliente, aPantalla(pr[0]));
            return { etapa: rows[0].etapa, proyecto_id: rows[0].proyecto_id, plan: nuevo };
        });
        await anotar(req, resultado.proyecto_id, 'etapa',
            resultado.etapa + ': duración ' + (dias === null ? 'vuelve a la plantilla' : dias + ' días') +
            (resultado.plan ? ' · liberación ' + resultado.plan.liberacion : ''));
        res.json({ ok: true, ...resultado });
    } catch (err) { next(err); }
});

// ─── Plantillas ─────────────────────────────────────────────────────────────
//
// Los tiempos son dato y se corrigen desde la pantalla. Cambiarlos NO mueve
// la fecha de los proyectos ya abiertos: cada uno se llevo su copia el dia de
// la apertura, y su fecha es un compromiso, no un calculo que se rehace.

rutasDesarrollos.get('/plantillas', leer, async (_req, res, next) => {
    try {
        const { rows } = await consultar(
            `SELECT * FROM des_plantillas ORDER BY tipo, origen, bloque, orden`);
        const caminos = [];
        for (const tipo of TIPOS) {
            for (const origen of ORIGENES) {
                const etapas = rows.filter((r) => r.tipo === tipo && r.origen === origen);
                if (!etapas.length) continue;
                const bloques = bloquesDe(etapas);
                const dias = duracionDe(etapas);
                const panel = PLAZOS[tipo] ? PLAZOS[tipo][origen] : null;
                caminos.push({
                    tipo, origen, etapas, bloques, dias,
                    meses: dias === null ? null : Math.round(dias / 30.44 * 10) / 10,
                    panel_meses: panel ?? null,
                    // La diferencia contra lo que fijo el Comite, dicha y no
                    // escondida: son dos fuentes sobre el mismo dato.
                    difiere: (dias !== null && panel != null)
                        ? Math.round((dias / 30.44 - panel) * 10) / 10 : null,
                });
            }
        }
        // Las cuatro cadenas del empaque, aparte: son otra pregunta -- cuanto
        // tarda esta etiqueta -- y por eso no son 24 plantillas sino 6 + 4.
        const { rows: emp } = await consultar(
            `SELECT * FROM des_plantillas_empaque
              ORDER BY tipo, origen, tipo_producto NULLS FIRST, variante NULLS FIRST, orden`);
        const empaques = [];
        /* Una misma etiqueta puede tener varias cadenas (117): la del Complejo,
           que lleva el arte adentro, y las del Simple, donde el arte es un tema
           aparte y ademas se parte en autoadhesiva y wrap around. Se agrupan
           por los cuatro datos que las distinguen. */
        const familias = [];
        for (const r of emp) {
            const k = [r.tipo, r.origen, r.tipo_producto || '', r.variante || ''].join('|');
            if (!familias.some((f) => f.k === k))
                familias.push({ k, tipo: r.tipo, origen: r.origen,
                                tipo_producto: r.tipo_producto, variante: r.variante });
        }
        for (const f of familias) {
            {
                const { tipo, origen } = f;
                const etapas = emp.filter((r) => r.tipo === tipo && r.origen === origen
                    && (r.tipo_producto || '') === (f.tipo_producto || '')
                    && (r.variante || '') === (f.variante || ''));
                if (!etapas.length) continue;
                /* La cadena ya no es una fila india: con las dependencias,
                   varias etapas corren juntas. Se resuelve como un bloque --
                   dura hasta que termina la ultima -- en vez de sumar. */
                const resuelta = conDesfaseResuelto(etapas.filter((e) => e.aplica));
                const dias = resuelta.length
                    ? Math.max(...resuelta.map((e) => e.offset_dias + e.dias)) : 0;
                empaques.push({ tipo, origen, dias,
                                tipo_producto: f.tipo_producto, variante: f.variante,
                                etapas: etapas.map((e) => {
                                    const r = resuelta.find((x) => x.etapa === e.etapa);
                                    /* `dias` es el cargado, que es el que se edita;
                                       `dias_ocupa` es el que el tema ocupa de verdad
                                       cuando `termina_con` lo estira (101). */
                                    return { ...e, offset_dias: r ? r.offset_dias : 0,
                                             dias_ocupa: r ? r.dias : (Number(e.dias) || 0) };
                                }),
                                meses: Math.round(dias / 30.44 * 10) / 10 });
            }
        }
        /* Las reglas por variante de empaque (107), aparte: no son de un camino
           ni de una cadena sino del cruce de los dos, y en la pantalla tienen
           que poder leerse sin tener que abrir un proyecto para descubrirlas. */
        const { rows: vars } = await consultar(
            `SELECT * FROM des_plantillas_variante
              ORDER BY tipo, origen, empaque_tipo, empaque_origen, etapa`);
        res.json({ ok: true, caminos, empaques, variantes: vars });
    } catch (err) { next(err); }
});

rutasDesarrollos.put('/plantillas-empaque/:id', administrar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const b = req.body || {};
        const dias = b.dias === undefined ? null : Math.max(0, Math.round(Number(b.dias) || 0));
        /* Cuantas veces se puede rehacer el tema de la cadena (124). Los dos
           que hoy llevan boton -- muestras de material y pruebas en maquina --
           viven en esta tabla, no en la del camino. */
        const retra = b.retrabajos_max === undefined ? null
            : Math.min(9, Math.max(0, Math.round(Number(b.retrabajos_max) || 0)));
        const termina = await temaHermano(b, id, 'des_plantillas_empaque', 'termina_con');
        const empieza = await temaHermano(b, id, 'des_plantillas_empaque', 'empieza_con');
        const pronto = await temaHermano(b, id, 'des_plantillas_empaque', 'pronto_para');
        const { rows } = await consultar(
            `UPDATE des_plantillas_empaque SET
                etapa = COALESCE($2, etapa), dias = COALESCE($3, dias),
                aplica = COALESCE($4, aplica),
                termina_con = CASE WHEN $6 THEN $7 ELSE termina_con END,
                empieza_con = CASE WHEN $8 THEN $9 ELSE empieza_con END,
                pronto_para = CASE WHEN $10 THEN $11 ELSE pronto_para END,
                retrabajos_max = COALESCE($12, retrabajos_max),
                actualizado_en = now(), actualizado_por = $5
              WHERE id = $1 RETURNING *`,
            [id, texto(b.etapa, 200), dias, b.aplica === undefined ? null : !!b.aplica, quien(req),
             b.termina_con !== undefined, termina, b.empieza_con !== undefined, empieza,
             b.pronto_para !== undefined, pronto, retra]
        );
        if (!rows.length) throw fallo(404, 'No existe esa etapa de empaque.');
        await anotar(req, null, 'plantilla de empaque',
            rows[0].tipo + ' ' + rows[0].origen + ' · ' + rows[0].etapa + ': ' + rows[0].dias + ' días');
        res.json({ ok: true, etapa: rows[0] });
    } catch (err) { next(err); }
});

rutasDesarrollos.put('/plantillas/:id', administrar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const b = req.body || {};
        const dias = b.dias === undefined ? null : Math.max(0, Math.round(Number(b.dias) || 0));
        const bloque = b.bloque === undefined ? null : Math.max(0, Math.round(Number(b.bloque) || 0));
        const off = b.offset_dias === undefined ? null : Math.max(0, Math.round(Number(b.offset_dias) || 0));
        /* Cuantas veces se puede rehacer el tema (124). Tambien es dato: el dia
           que las muestras de empaque se puedan pedir tres veces, se cambia
           aca. */
        const retra = b.retrabajos_max === undefined ? null
            : Math.min(9, Math.max(0, Math.round(Number(b.retrabajos_max) || 0)));
        /* El carril es dato, como todo lo demás de esta tabla: si un tema está
           en el grupo equivocado se corrige acá y no hace falta desplegar
           nada. Se acepta solo uno de los tres: un nombre libre llenaría la
           pantalla de grupos de a uno por una falta de ortografía. */
        const carril = b.carril === undefined ? null
            : (CARRILES.includes(texto(b.carril, 40)) ? texto(b.carril, 40) : null);
        if (b.carril !== undefined && !carril)
            throw fallo(400, 'Carril desconocido. Son: ' + CARRILES.join(', ') + '.');
        const termina = await temaHermano(b, id, 'des_plantillas', 'termina_con');
        const empieza = await temaHermano(b, id, 'des_plantillas', 'empieza_con');
        const pronto = await temaHermano(b, id, 'des_plantillas', 'pronto_para');
        const { rows } = await consultar(
            `UPDATE des_plantillas SET
                etapa = COALESCE($2, etapa),
                dias = COALESCE($3, dias),
                bloque = COALESCE($4, bloque),
                aplica = COALESCE($5, aplica),
                offset_dias = COALESCE($7, offset_dias),
                carril = COALESCE($8, carril),
                retrabajos_max = COALESCE($15, retrabajos_max),
                termina_con = CASE WHEN $9 THEN $10 ELSE termina_con END,
                empieza_con = CASE WHEN $11 THEN $12 ELSE empieza_con END,
                pronto_para = CASE WHEN $13 THEN $14 ELSE pronto_para END,
                actualizado_en = now(), actualizado_por = $6
              WHERE id = $1 RETURNING *`,
            [id, texto(b.etapa, 200), dias, bloque,
             b.aplica === undefined ? null : !!b.aplica, quien(req), off, carril,
             b.termina_con !== undefined, termina, b.empieza_con !== undefined, empieza,
             b.pronto_para !== undefined, pronto, retra]
        );
        if (!rows.length) throw fallo(404, 'No existe esa etapa de plantilla.');
        await anotar(req, null, 'plantilla',
            rows[0].tipo + ' ' + rows[0].origen + ' · ' + rows[0].etapa + ': ' +
            rows[0].dias + ' días, bloque ' + rows[0].bloque);
        res.json({ ok: true, etapa: rows[0] });
    } catch (err) { next(err); }
});

/**
 * Un nombre que la regla de variante puede apuntar.
 *
 * Aca si se puede acotar bien, al contrario que en las plantillas: la fila dice
 * de que camino y de que variante de empaque es, asi que se sabe exactamente
 * que temas van a estar en el plano. Se acepta un tema de ese camino o uno de
 * esa cadena, y nada mas.
 */
async function temaDeVariante(b, id, campo) {
    if (b[campo] === undefined) return null;
    const nombre = texto(b[campo], 200);
    if (!nombre) return null;
    const { rows } = await consultar(
        `SELECT 1 FROM des_plantillas_variante v
          WHERE v.id = $1
            AND (EXISTS (SELECT 1 FROM des_plantillas p
                          WHERE p.tipo = v.tipo AND p.origen = v.origen
                            AND p.etapa = $2)
              OR EXISTS (SELECT 1 FROM des_plantillas_empaque c
                          WHERE c.tipo = v.empaque_tipo AND c.origen = v.empaque_origen
                            AND c.etapa = $2))`,
        [id, nombre]);
    if (!rows.length)
        throw fallo(400, 'No existe ningún tema "' + nombre + '" en ese camino ni en esa cadena.');
    return nombre;
}

rutasDesarrollos.put('/plantillas-variante/:id', administrar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const b = req.body || {};
        /* Vacio o null = borrar el override y volver a los dias de la
           plantilla. Es distinto de no mandar el campo, que no lo toca. */
        const dias = (b.dias === undefined || b.dias === null || b.dias === '')
            ? null : Math.max(0, Math.round(Number(b.dias) || 0));
        const empieza = await temaDeVariante(b, id, 'empieza_con');
        const termina = await temaDeVariante(b, id, 'termina_con');
        const pronto = await temaDeVariante(b, id, 'pronto_para');
        const { rows } = await consultar(
            `UPDATE des_plantillas_variante SET
                dias = CASE WHEN $3 THEN $4 ELSE dias END,
                empieza_con = CASE WHEN $5 THEN $6 ELSE empieza_con END,
                termina_con = CASE WHEN $7 THEN $8 ELSE termina_con END,
                pronto_para = CASE WHEN $9 THEN $10 ELSE pronto_para END,
                actualizado_en = now(), actualizado_por = $2
              WHERE id = $1 RETURNING *`,
            [id, quien(req),
             b.dias !== undefined, dias,
             b.empieza_con !== undefined, empieza,
             b.termina_con !== undefined, termina,
             b.pronto_para !== undefined, pronto]
        );
        if (!rows.length) throw fallo(404, 'No existe esa regla de variante.');
        const r = rows[0];
        await anotar(req, null, 'regla de variante',
            r.tipo + ' ' + r.origen + ' con empaque ' + r.empaque_tipo + ' ' + r.empaque_origen +
            ' · ' + r.etapa);
        res.json({ ok: true, regla: r });
    } catch (err) { next(err); }
});

rutasDesarrollos.post('/plantillas', administrar, async (req, res, next) => {
    try {
        const b = req.body || {};
        if (!TIPOS.includes(b.tipo) || !ORIGENES.includes(b.origen)) throw fallo(400, 'Tipo u origen desconocido.');
        const etapa = texto(b.etapa, 200);
        if (!etapa) throw fallo(400, 'Falta el nombre de la etapa.');
        const { rows: ult } = await consultar(
            `SELECT COALESCE(max(orden), 0) AS n FROM des_plantillas WHERE tipo = $1 AND origen = $2`,
            [b.tipo, b.origen]);
        const { rows } = await consultar(
            `INSERT INTO des_plantillas (tipo, origen, orden, etapa, dias, bloque, actualizado_en, actualizado_por)
             VALUES ($1,$2,$3,$4,$5,$6, now(), $7) RETURNING *`,
            [b.tipo, b.origen, ult[0].n + 1, etapa,
             Math.max(0, Math.round(Number(b.dias) || 0)),
             Math.max(0, Math.round(Number(b.bloque) || 0)), quien(req)]
        );
        res.json({ ok: true, etapa: rows[0] });
    } catch (err) { next(err); }
});

rutasDesarrollos.delete('/plantillas/:id', administrar, async (req, res, next) => {
    try {
        const { rowCount } = await consultar(`DELETE FROM des_plantillas WHERE id = $1`, [Number(req.params.id)]);
        if (!rowCount) throw fallo(404, 'No existe esa etapa de plantilla.');
        res.json({ ok: true });
    } catch (err) { next(err); }
});

// ─── Decisiones ─────────────────────────────────────────────────────────────

rutasDesarrollos.get('/decisiones', leer, async (_req, res, next) => {
    try {
        const reloj = await relojLocal();
        const hoy = comoDia(reloj.hoy);
        const { rows } = await consultar(
            `SELECT d.*,
                    COALESCE(json_agg(json_build_object('id', p.id, 'nombre', p.nombre))
                             FILTER (WHERE p.id IS NOT NULL), '[]') AS proyectos
               FROM des_decisiones d
               LEFT JOIN des_decision_proyectos dp ON dp.decision_id = d.id
               LEFT JOIN des_proyectos p ON p.id = dp.proyecto_id
              GROUP BY d.id
              ORDER BY (d.estado = 'pendiente') DESC, d.fecha_tope`
        );
        res.json({
            ok: true, hoy,
            decisiones: rows.map((d) => ({
                ...d,
                pendiente_desde: comoDia(d.pendiente_desde),
                fecha_tope: comoDia(d.fecha_tope),
                resuelta_en: comoDia(d.resuelta_en) || null,
                dias: diasEntre(hoy, comoDia(d.fecha_tope)),
                vencida: d.estado === 'pendiente' && diasEntre(hoy, comoDia(d.fecha_tope)) < 0,
            })),
        });
    } catch (err) { next(err); }
});

rutasDesarrollos.post('/decisiones', cargar, async (req, res, next) => {
    try {
        const b = req.body || {};
        const que = texto(b.que, 500);
        const tipo = texto(b.tipo, 100);
        const tope = aFecha(b.fecha_tope);
        if (!que) throw fallo(400, 'Falta qué hay que decidir.');
        if (!TIPOS_DECISION.some((t) => t.tipo === tipo)) throw fallo(400, 'El tipo de decisión tiene que salir de la lista.');
        // Sin fecha tope la decision se arrastra de reunion en reunion, que es
        // exactamente lo que este registro viene a cortar.
        if (!tope) throw fallo(400, 'Toda decisión pendiente necesita fecha tope. Sin fecha no se decide: se arrastra.');

        const reloj = await relojLocal();
        const proyectos = Array.isArray(b.proyectos) ? b.proyectos.map(Number).filter(Boolean) : [];
        const creada = await enTransaccion(async (cliente) => {
            const { rows } = await cliente.query(
                `INSERT INTO des_decisiones (que, tipo, quien_decide, pendiente_desde, fecha_tope, creado_por)
                 VALUES ($1,$2,$3,$4,$5,$6) RETURNING *`,
                [que, tipo, texto(b.quien_decide, 200) || TIPOS_DECISION.find((t) => t.tipo === tipo).quien,
                 aFecha(b.pendiente_desde) || comoDia(reloj.hoy), tope, quien(req)]
            );
            for (const pid of proyectos) {
                await cliente.query(
                    `INSERT INTO des_decision_proyectos (decision_id, proyecto_id)
                     VALUES ($1,$2) ON CONFLICT DO NOTHING`, [rows[0].id, pid]);
            }
            return rows[0];
        });
        for (const pid of proyectos) await anotar(req, pid, 'decision', 'Pendiente: ' + que);
        res.json({ ok: true, decision: creada });
    } catch (err) { next(err); }
});

rutasDesarrollos.patch('/decisiones/:id', cargar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const b = req.body || {};
        const estado = ['pendiente', 'tomada', 'escalada'].includes(b.estado) ? b.estado : null;
        if (!estado) throw fallo(400, 'Estado de decisión desconocido.');
        const reloj = await relojLocal();
        const { rows } = await consultar(
            `UPDATE des_decisiones SET estado = $2,
                    resultado = COALESCE($3, resultado),
                    resuelta_en = CASE WHEN $2 = 'tomada' THEN $4::date ELSE NULL END,
                    fecha_tope = COALESCE($5::date, fecha_tope),
                    actualizado_en = now(), actualizado_por = $6
              WHERE id = $1 RETURNING *`,
            [id, estado, texto(b.resultado, 1000), comoDia(reloj.hoy), aFecha(b.fecha_tope), quien(req)]
        );
        if (!rows.length) throw fallo(404, 'No existe esa decisión.');
        res.json({ ok: true, decision: rows[0] });
    } catch (err) { next(err); }
});

// ─── Componentes compartidos ────────────────────────────────────────────────

rutasDesarrollos.get('/componentes', leer, async (_req, res, next) => {
    try {
        const { rows } = await consultar(
            `SELECT c.*,
                    COALESCE(json_agg(json_build_object('id', p.id, 'nombre', p.nombre,
                                                        'fecha', p.fecha_objetivo_actual))
                             FILTER (WHERE p.id IS NOT NULL), '[]') AS proyectos
               FROM des_componentes c
               LEFT JOIN des_componente_proyectos cp ON cp.componente_id = c.id
               LEFT JOIN des_proyectos p ON p.id = cp.proyecto_id
              GROUP BY c.id
              ORDER BY (c.estado = 'pendiente') DESC, c.fecha_compromiso NULLS LAST`
        );
        res.json({ ok: true, componentes: rows.map((c) => ({
            ...c, fecha_compromiso: comoDia(c.fecha_compromiso) || null })) });
    } catch (err) { next(err); }
});

rutasDesarrollos.post('/componentes', cargar, async (req, res, next) => {
    try {
        const b = req.body || {};
        const nombre = texto(b.nombre, 200);
        if (!nombre) throw fallo(400, 'Falta el nombre del componente.');
        const proyectos = Array.isArray(b.proyectos) ? b.proyectos.map(Number).filter(Boolean) : [];
        const creado = await enTransaccion(async (cliente) => {
            const { rows } = await cliente.query(
                `INSERT INTO des_componentes (nombre, descripcion, responsable, fecha_compromiso, creado_por)
                 VALUES ($1,$2,$3,$4,$5) RETURNING *`,
                [nombre, texto(b.descripcion, 1000), texto(b.responsable, 60),
                 aFecha(b.fecha_compromiso), quien(req)]
            );
            for (const pid of proyectos) {
                await cliente.query(
                    `INSERT INTO des_componente_proyectos (componente_id, proyecto_id)
                     VALUES ($1,$2) ON CONFLICT DO NOTHING`, [rows[0].id, pid]);
            }
            return rows[0];
        });
        res.json({ ok: true, componente: creado });
    } catch (err) { next(err); }
});

rutasDesarrollos.patch('/componentes/:id', cargar, async (req, res, next) => {
    try {
        const id = Number(req.params.id);
        const b = req.body || {};
        const estado = ['pendiente', 'resuelto'].includes(b.estado) ? b.estado : null;
        const { rows } = await consultar(
            `UPDATE des_componentes SET
                estado = COALESCE($2, estado),
                fecha_compromiso = COALESCE($3::date, fecha_compromiso),
                responsable = COALESCE($4, responsable)
              WHERE id = $1 RETURNING *`,
            [id, estado, aFecha(b.fecha_compromiso), texto(b.responsable, 60)]
        );
        if (!rows.length) throw fallo(404, 'No existe ese componente.');
        res.json({ ok: true, componente: rows[0] });
    } catch (err) { next(err); }
});

// ─── Pantallas que resumen ──────────────────────────────────────────────────

/**
 * Carga por linea. Dos lanzamientos de la misma linea en el mismo mes es un
 * choque: tres de los cuatro proyectos lanzados en 2026 se atrasaron por
 * disponibilidad de linea.
 */
rutasDesarrollos.get('/carga-linea', leer, async (_req, res, next) => {
    try {
        const reloj = await relojLocal();
        const hoy = comoDia(reloj.hoy);
        const { rows } = await consultar(
            `SELECT * FROM des_proyectos WHERE estado = ANY($1) ORDER BY fecha_objetivo_actual NULLS LAST`,
            [ESTADOS_ACTIVOS]
        );
        const activos = rows.map(aPantalla);
        const porLinea = new Map(LINEAS.map((l) => [l.nombre, { ...l, proyectos: [], conflictos: [] }]));
        for (const p of activos) {
            const linea = p.linea && porLinea.has(p.linea)
                ? porLinea.get(p.linea)
                : (porLinea.set(p.linea || '(sin línea)', { nombre: p.linea || '(sin línea)',
                     exigida: false, proyectos: [], conflictos: [] }),
                   porLinea.get(p.linea || '(sin línea)'));
            linea.proyectos.push({ id: p.id, nombre: p.nombre, marca: p.marca,
                                   fecha: p.fecha_objetivo_actual, tipo: p.tipo,
                                   aviso: avisoLinea(p, hoy) });
        }
        for (const l of porLinea.values()) {
            const meses = new Map();
            for (const p of l.proyectos) {
                const m = mesDe(p.fecha);
                if (!m) continue;
                if (!meses.has(m)) meses.set(m, []);
                meses.get(m).push(p.nombre);
            }
            l.conflictos = [...meses.entries()]
                .filter(([, nombres]) => nombres.length > 1)
                .map(([mes, nombres]) => ({ mes, nombres }));
        }
        res.json({ ok: true, hoy, lineas: [...porLinea.values()].filter((l) => l.proyectos.length || l.exigida) });
    } catch (err) { next(err); }
});

/** Pendientes agrupados por rol, para repartir antes de la reunion. */
rutasDesarrollos.get('/por-responsable', leer, async (_req, res, next) => {
    try {
        const reloj = await relojLocal();
        const hoy = comoDia(reloj.hoy);
        const [{ rows: roles }, { rows: tareas }, { rows: decisiones }] = await Promise.all([
            consultar(`SELECT r.clave, r.titulo, r.orden,
                              COALESCE(r.nombre, u.nombre, u.usuario) AS persona
                         FROM des_roles r LEFT JOIN usuarios u ON u.id = r.usuario_id
                        ORDER BY r.orden`),
            consultar(
                `SELECT t.id, t.clave, t.titulo, t.fase, t.responsables, t.aprobadores,
                        t.fecha_limite, p.id AS proyecto_id, p.nombre AS proyecto,
                        p.fecha_objetivo_actual, p.estado
                   FROM des_tareas t JOIN des_proyectos p ON p.id = t.proyecto_id
                  WHERE t.estado = 'pendiente' AND p.estado = ANY($1)
                  ORDER BY p.fecha_objetivo_actual NULLS LAST, t.orden`, [ESTADOS_ACTIVOS]),
            consultar(`SELECT * FROM des_decisiones WHERE estado = 'pendiente' ORDER BY fecha_tope`),
        ]);

        const porRol = roles.map((r) => ({
            ...r,
            ejecuta: tareas.filter((t) => (t.responsables || []).includes(r.clave))
                .map((t) => ({ id: t.id, titulo: t.titulo, fase: t.fase,
                               proyecto: t.proyecto, proyecto_id: t.proyecto_id,
                               fecha: comoDia(t.fecha_objetivo_actual) || null })),
            aprueba: tareas.filter((t) => (t.aprobadores || []).includes(r.clave))
                .map((t) => ({ id: t.id, titulo: t.titulo, fase: t.fase,
                               proyecto: t.proyecto, proyecto_id: t.proyecto_id,
                               fecha: comoDia(t.fecha_objetivo_actual) || null })),
        }));
        res.json({ ok: true, hoy, roles: porRol,
                   decisiones: decisiones.map((d) => ({ id: d.id, que: d.que, tipo: d.tipo,
                       quien_decide: d.quien_decide, fecha_tope: comoDia(d.fecha_tope),
                       vencida: diasEntre(hoy, comoDia(d.fecha_tope)) < 0 })) });
    } catch (err) { next(err); }
});

/**
 * Cumplimiento de los lanzados: cuanto se esperaba segun su tipo, cuanto
 * tardo de verdad, y cual fue el motivo que mas lo movio.
 */
rutasDesarrollos.get('/cumplimiento', leer, async (_req, res, next) => {
    try {
        const { rows } = await consultar(
            `SELECT p.*,
                    (SELECT json_agg(json_build_object('motivo', r.motivo, 'dias', r.dias))
                       FROM des_reprogramaciones r WHERE r.proyecto_id = p.id) AS reprogramaciones
               FROM des_proyectos p
              WHERE p.estado = 'Cumplido' AND p.fecha_lanzamiento IS NOT NULL
                AND NOT p.migracion
              ORDER BY p.fecha_lanzamiento DESC`
        );
        const lanzados = rows.map((row) => {
            const p = aPantalla(row);
            const reprog = row.reprogramaciones || [];
            // El motivo "principal" es el que mas dias movio, no el que mas se
            // repite: una reprogramacion de 80 dias pesa mas que cuatro de 5.
            const porMotivo = new Map();
            for (const r of reprog) {
                porMotivo.set(r.motivo, (porMotivo.get(r.motivo) || 0) + Math.max(0, r.dias || 0));
            }
            const principal = [...porMotivo.entries()].sort((a, b) => b[1] - a[1])[0] || null;
            const esperado = plazoDe(p);
            const dias = diasEntre(p.fecha_ingreso, p.fecha_lanzamiento);
            const realMeses = dias === null ? null : dias / 30.44;
            return {
                id: p.id, nombre: p.nombre, marca: p.marca, tipo: p.tipo, origen: p.origen,
                linea: p.linea, maquila: p.maquila,
                fecha_ingreso: p.fecha_ingreso, fecha_objetivo: p.fecha_objetivo,
                fecha_objetivo_actual: p.fecha_objetivo_actual,
                fecha_lanzamiento: p.fecha_lanzamiento,
                esperado_meses: esperado,
                real_meses: realMeses === null ? null : Math.round(realMeses * 10) / 10,
                desvio_meses: (esperado === null || realMeses === null)
                    ? null : Math.round((realMeses - esperado) * 10) / 10,
                reprogramaciones: reprog.length,
                motivo_principal: principal ? principal[0] : null,
                dias_del_motivo: principal ? principal[1] : null,
            };
        });
        const conDesvio = lanzados.filter((l) => l.desvio_meses !== null);
        res.json({
            ok: true, lanzados,
            resumen: {
                cuantos: lanzados.length,
                desvio_promedio: conDesvio.length
                    ? Math.round((conDesvio.reduce((s, l) => s + l.desvio_meses, 0) / conDesvio.length) * 10) / 10
                    : null,
                en_fecha: conDesvio.filter((l) => l.desvio_meses <= 0).length,
            },
        });
    } catch (err) { next(err); }
});

/** Historial de reprogramaciones, filtrable. Es la respuesta a "qué nos atrasa". */
rutasDesarrollos.get('/historial', leer, async (req, res, next) => {
    try {
        const motivo = texto(req.query?.motivo, 100);
        const proyecto = Number(req.query?.proyecto) || null;
        const desde = aFecha(req.query?.desde);
        const hasta = aFecha(req.query?.hasta);
        const { rows } = await consultar(
            `SELECT r.*, p.nombre AS proyecto, p.marca, p.tipo, p.origen, p.linea
               FROM des_reprogramaciones r
               JOIN des_proyectos p ON p.id = r.proyecto_id
              WHERE ($1::text IS NULL OR r.motivo = $1)
                AND ($2::bigint IS NULL OR r.proyecto_id = $2)
                AND ($3::date IS NULL OR r.creado_en >= $3::date)
                AND ($4::date IS NULL OR r.creado_en < ($4::date + 1))
              ORDER BY r.creado_en DESC`,
            [motivo, proyecto, desde, hasta]
        );
        const porMotivo = new Map();
        for (const r of rows) {
            if (!porMotivo.has(r.motivo)) porMotivo.set(r.motivo, { motivo: r.motivo, veces: 0, dias: 0 });
            const m = porMotivo.get(r.motivo);
            m.veces++;
            m.dias += Math.max(0, r.dias || 0);
        }
        res.json({
            ok: true,
            reprogramaciones: rows.map((r) => ({
                ...r, fecha_anterior: comoDia(r.fecha_anterior) || null,
                fecha_nueva: comoDia(r.fecha_nueva) || null,
            })),
            porMotivo: [...porMotivo.values()].sort((a, b) => b.dias - a.dias || b.veces - a.veces),
        });
    } catch (err) { next(err); }
});

// ─── Roles ──────────────────────────────────────────────────────────────────

/** Quien ocupa cada rol del proceso. Se asigna una vez y queda. */
rutasDesarrollos.put('/roles/:clave', administrar, async (req, res, next) => {
    try {
        const clave = texto(req.params.clave, 40);
        const usuarioId = Number(req.body?.usuario_id) || null;
        const { rows } = await consultar(
            `UPDATE des_roles SET usuario_id = $2, nombre = $3 WHERE clave = $1 RETURNING *`,
            [clave, usuarioId, texto(req.body?.nombre, 120)]
        );
        if (!rows.length) throw fallo(404, 'No existe ese rol.');
        res.json({ ok: true, rol: rows[0] });
    } catch (err) { next(err); }
});

/** Los usuarios del portal, para asignarlos a los roles. */
rutasDesarrollos.get('/usuarios', administrar, async (_req, res, next) => {
    try {
        const { rows } = await consultar(
            `SELECT id, usuario, nombre FROM usuarios WHERE activo IS NOT false ORDER BY nombre, usuario`
        );
        res.json({ ok: true, usuarios: rows });
    } catch (err) { next(err); }
});
