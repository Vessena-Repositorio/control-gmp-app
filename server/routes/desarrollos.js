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
import {
    PLAZOS, DESCUENTO_MAQUILA, TIPOS, ORIGENES, ESTADOS, ESTADOS_ACTIVOS,
    CADENAS, LINEAS, LINEAS_EXIGIDAS, MESES_AVISO_LINEA, MOTIVOS_REPROGRAMACION,
    TIPOS_DECISION, FASES, TOPES_PROPIOS, ARTE_MESES, tareasDe, plazoDe, fechaObjetivoCalculada,
    hitosDe, semaforoDe, avisoLinea, diasEntre, mesDe,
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
function loQueFaltaParaAbrir(p) {
    const falta = [];
    if (!p.precio_posicion && !p.costo_objetivo && !p.forecast) {
        falta.push('posicionamiento de precio, costo objetivo y forecast');
    }
    if (!p.tipo) falta.push('tipo de desarrollo');
    if (!p.origen) falta.push('origen local o importado');
    if (!p.linea) falta.push('línea de envasado');
    if (!p.fecha_ingreso) falta.push('fecha de ingreso');
    return falta;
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
    if (!ids.length) return { tareas: new Map(), decisiones: new Map(), componentes: new Map() };
    const [t, d, c] = await Promise.all([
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
    ]);
    const agrupar = (filas) => {
        const m = new Map();
        for (const f of filas) {
            if (!m.has(f.proyecto_id)) m.set(f.proyecto_id, []);
            m.get(f.proyecto_id).push(f);
        }
        return m;
    };
    return { tareas: agrupar(t.rows), decisiones: agrupar(d.rows), componentes: agrupar(c.rows) };
}

/** Le agrega a un proyecto lo que se calcula: hitos, semaforo, proximo hito. */
function resolver(p, tareas, decisiones, componentes, hoy) {
    const hitos = hitosDe(p, tareas);
    const dec = (decisiones || []).map((d) => ({ ...d, fecha_tope: comoDia(d.fecha_tope) }));
    const semaforo = semaforoDe(p, hitos, dec, hoy);
    const pendientes = hitos.filter((h) => !h.cumplido && h.fecha);
    const proximo = pendientes.sort((a, b) => a.fecha.localeCompare(b.fecha))[0] || null;
    const objetivo = p.fecha_objetivo_actual || p.fecha_objetivo;

    return {
        ...p,
        plazo_meses: plazoDe(p),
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
        falta_para_abrir: loQueFaltaParaAbrir(p),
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
                roles,
            },
        });
    } catch (err) { next(err); }
});

/** Que fecha saldria con esta clasificacion, para mostrarla mientras se carga. */
rutasDesarrollos.post('/simular', leer, (req, res) => {
    const p = {
        tipo: texto(req.body?.tipo, 20),
        origen: texto(req.body?.origen, 20),
        maquila: booleano(req.body?.maquila),
        fecha_ingreso: aFecha(req.body?.fecha_ingreso),
    };
    res.json({
        ok: true,
        plazo_meses: plazoDe(p),
        fecha_objetivo: fechaObjetivoCalculada(p),
        hitos: hitosDe({ ...p, fecha_objetivo_actual: fechaObjetivoCalculada(p) }, []),
    });
});

// ─── Proyectos ──────────────────────────────────────────────────────────────

rutasDesarrollos.get('/proyectos', leer, async (_req, res, next) => {
    try {
        const reloj = await relojLocal();
        const hoy = comoDia(reloj.hoy);
        const { rows } = await consultar(`SELECT * FROM des_proyectos ORDER BY id`);
        const proyectos = rows.map(aPantalla);
        const ctx = await contexto(proyectos.map((p) => p.id));
        res.json({
            ok: true,
            hoy,
            proyectos: proyectos.map((p) => resolver(
                p, ctx.tareas.get(p.id), ctx.decisiones.get(p.id), ctx.componentes.get(p.id), hoy)),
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
            proyecto: resolver(p, tareas, ctx.decisiones.get(id), ctx.componentes.get(id), hoy),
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

        const datos = {
            nombre,
            marca: texto(b.marca, 100),
            tipo: TIPOS.includes(b.tipo) ? b.tipo : null,
            origen: ORIGENES.includes(b.origen) ? b.origen : null,
            maquila: booleano(b.maquila),
            varia_activo: booleano(b.varia_activo),
            fecha_ingreso: aFecha(b.fecha_ingreso),
            linea: texto(b.linea, 60),
            precio_posicion: texto(b.precio_posicion, 500),
            costo_objetivo: texto(b.costo_objetivo, 500),
            forecast: texto(b.forecast, 500),
            notas: texto(b.notas, 4000),
        };

        const falta = loQueFaltaParaAbrir(datos);
        const calculada = falta.length ? null : fechaObjetivoCalculada(datos);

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

        const creado = await enTransaccion(async (cliente) => {
            const { rows } = await cliente.query(
                `INSERT INTO des_proyectos
                   (nombre, marca, tipo, origen, maquila, varia_activo, fecha_ingreso,
                    fecha_objetivo, fecha_objetivo_actual, excepcion_motivo, linea, estado,
                    precio_posicion, costo_objetivo, forecast, notas, creado_por, creado_por_id)
                 VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17)
                 RETURNING *`,
                [datos.nombre, datos.marca, datos.tipo, datos.origen, datos.maquila,
                 datos.varia_activo, datos.fecha_ingreso, objetivo,
                 pedida && pedida !== calculada ? motivoExcepcion : null,
                 datos.linea, falta.length ? 'Solicitud' : 'Desarrollo',
                 datos.precio_posicion, datos.costo_objetivo, datos.forecast, datos.notas,
                 quien(req), req.usuario?.id || null]
            );
            const p = rows[0];
            if (!falta.length) await crearTareas(cliente, p);
            return p;
        });

        await anotar(req, creado.id, 'alta',
            falta.length ? 'Queda en Solicitud, falta: ' + falta.join(', ')
                         : 'Abierto con fecha objetivo ' + objetivo);
        res.json({ ok: true, proyecto: aPantalla(creado), falta });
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
            fecha_ingreso: b.fecha_ingreso === undefined ? antes.fecha_ingreso : aFecha(b.fecha_ingreso),
            linea: b.linea === undefined ? antes.linea : texto(b.linea, 60),
            precio_posicion: b.precio_posicion === undefined ? antes.precio_posicion : texto(b.precio_posicion, 500),
            costo_objetivo: b.costo_objetivo === undefined ? antes.costo_objetivo : texto(b.costo_objetivo, 500),
            forecast: b.forecast === undefined ? antes.forecast : texto(b.forecast, 500),
            notas: b.notas === undefined ? antes.notas : texto(b.notas, 4000),
        };

        // La clasificacion manda sobre el plazo: si cambia, la fecha original
        // deja de ser la que corresponde. Se recalcula solo cuando el proyecto
        // nunca fue reprogramado; si ya se movio a mano, se avisa y no se pisa.
        const clasificacionCambio = datos.tipo !== antes.tipo || datos.origen !== antes.origen ||
            datos.maquila !== antes.maquila || datos.fecha_ingreso !== antes.fecha_ingreso;
        const { rows: cuantasReprog } = await consultar(
            `SELECT count(*)::int AS n FROM des_reprogramaciones WHERE proyecto_id = $1`, [id]);
        const recalcular = clasificacionCambio && cuantasReprog[0].n === 0 && !antes.excepcion_motivo;
        const nuevaObjetivo = recalcular ? fechaObjetivoCalculada(datos) : antes.fecha_objetivo;
        const nuevaActual = recalcular ? nuevaObjetivo : antes.fecha_objetivo_actual;

        const actualizado = await enTransaccion(async (cliente) => {
            const { rows: r } = await cliente.query(
                `UPDATE des_proyectos SET
                    nombre = $2, marca = $3, tipo = $4, origen = $5, maquila = $6,
                    varia_activo = $7, fecha_ingreso = $8, linea = $9,
                    precio_posicion = $10, costo_objetivo = $11, forecast = $12, notas = $13,
                    fecha_objetivo = $14, fecha_objetivo_actual = $15,
                    actualizado_en = now(), actualizado_por = $16
                  WHERE id = $1 RETURNING *`,
                [id, datos.nombre, datos.marca, datos.tipo, datos.origen, datos.maquila,
                 datos.varia_activo, datos.fecha_ingreso, datos.linea, datos.precio_posicion,
                 datos.costo_objetivo, datos.forecast, datos.notas,
                 nuevaObjetivo, nuevaActual, quien(req)]
            );
            const p = r[0];
            // Si la clasificacion ahora exige entregables que antes no -- un
            // Estandar que pasa a variar el activo y suma estabilidad -- se
            // agregan. Los que estaban quedan como estan.
            if (p.estado !== 'Solicitud') await crearTareas(cliente, p);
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
        const falta = loQueFaltaParaAbrir(p);
        if (falta.length) throw fallo(400, 'Todavía falta: ' + falta.join(', ') + '.');

        const objetivo = fechaObjetivoCalculada(p);
        const resultado = await enTransaccion(async (cliente) => {
            const { rows: r } = await cliente.query(
                `UPDATE des_proyectos SET estado = 'Desarrollo', fecha_objetivo = $2,
                        fecha_objetivo_actual = $2, actualizado_en = now(), actualizado_por = $3
                  WHERE id = $1 RETURNING *`,
                [id, objetivo, quien(req)]
            );
            const cuantas = await crearTareas(cliente, r[0]);
            return { proyecto: r[0], cuantas };
        });

        await anotar(req, id, 'apertura',
            'Fecha objetivo ' + objetivo + ' (' + plazoDe(p) + ' meses) · ' +
            resultado.cuantas + ' entregables creados');
        res.json({ ok: true, proyecto: aPantalla(resultado.proyecto), tareas: resultado.cuantas });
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
