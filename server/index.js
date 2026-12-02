import express from 'express';
import { dirname, resolve, sep } from 'node:path';
import { readdirSync, readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { pool, hayBase, consultar } from './db.js';
import { migrar } from './migrate.js';
import { estadoLectura } from './lib/lectura-planillas.js';
import { rutasEnvases } from './routes/envases.js';
import { rutasProceso } from './routes/proceso.js';
import { rutasSao001 } from './routes/sao001.js';
import { rutasFabuloso } from './routes/fabuloso.js';
import { rutasDocumentos } from './routes/documentos.js';
import { rutasDevoluciones } from './routes/devoluciones.js';
import { rutasNcDesvios } from './routes/nc-desvios.js';
import { rutasGraneles } from './routes/graneles.js';
import { rutasFabulosoCaptura } from './routes/fabuloso-captura.js';
import { rutasControlEnProceso } from './routes/control-en-proceso.js';
import { rutasSao001Carga } from './routes/sao001-carga.js';
import { rutasEstandares } from './routes/estandares.js';
import { rutasProductosEan } from './routes/productos-ean.js';
import { rutasAuditorias } from './routes/auditorias.js';
import { rutasControlDocumentos } from './routes/control-documentos.js';
import { rutasDatosLogisticos } from './routes/datos-logisticos.js';
import { rutasDesarrollos } from './routes/desarrollos.js';
import { rutasLecturaPublica } from './routes/lectura-publica.js';
import { hayCompresion } from './lib/comprimir-foto.js';
import { rutasCorreo } from './routes/correo.js';
import { rutasEstabilidad } from './routes/estabilidad.js';
import { rutasCapacitaciones } from './routes/capacitaciones.js';
import { rutasControlCambios } from './routes/control-cambios.js';
import { rutasEstado } from './routes/estado.js';
import { rutasUsuarios } from './routes/usuarios.js';
import { rutasAuth } from './routes/auth.js';
import { cargarSesion } from './lib/sesiones.js';
import { permitirArchivo } from './lib/acceso.js';
import { REPLICAS } from './lib/dominios.js';
import { revisarAvisosCapa } from './lib/avisos.js';
import { revisarVigenciasDocumentos, revisarTareasDocumentos, revisarVencimientosDocumentos, revisarResumenDocumentos } from './lib/avisos-documentos.js';
import { revisarVencimientosMSP } from './lib/avisos-datos-logisticos.js';
import { revisarAvisosEstabilidad } from './lib/avisos-estabilidad.js';
import { revisarAvisosControlCambios } from './lib/avisos-control-cambios.js';
import { revisarRecordatoriosPlan, revisarInduccionesPendientes } from './lib/avisos-capacitaciones.js';
import { revisarPendientesAprobacion } from './lib/avisos-envases.js';
import { revisarVencimientosEstandares, revisarResumenEstandares } from './lib/avisos-estandares.js';
import { revisarAccionesAuditoria, revisarAuditoriasDelMes, revisarInformesPendientes, revisarAutoinspecciones } from './lib/avisos-auditorias.js';
import { revisarGranelesPendientes, revisarGranelesResumen } from './lib/avisos-graneles.js';
import { revisarReporteFabuloso } from './lib/avisos-fabuloso.js';
import { revisarProcesoPendientes } from './lib/avisos-proceso.js';
import { revisarRotulosDelFinde } from './lib/rotulos.js';
import { revisarResumenAprobaciones } from './lib/resumen-aprobaciones.js';
import { revisarRecordatoriosLcc } from './lib/avisos-lcc-envases.js';
import { rutasEnvasesCaptura } from './routes/envases-captura.js';

const RAIZ = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const PUERTO = Number(process.env.PORT) || 3000;

// Huella de lo que este contenedor esta sirviendo: las paginas, el servidor y
// las migraciones. Todo lo que define su comportamiento.
//
// Nace de una tarde perdida: se arreglo algo, se subio, y en pantalla seguia el
// error. No habia forma de saber si el arreglo estaba mal o si lo desplegado
// era la version anterior, porque desde afuera el servidor redirige al login
// cualquier .html -exista o no- y un curl no distingue una version de otra.
//
// Cubre tambien server/ a proposito: si solo mirara los .html, un cambio de
// backend daria la misma huella que la version vieja y la verificacion del
// deploy pasaria contra el contenedor anterior, que es justo lo que se quiere
// evitar.
//
// Cada archivo aporta su ruta y su contenido. La ruta va incluida para que
// renombrar algo tambien mueva la huella. Los \r se sacan antes de hashear: el
// repo se clona con finales de linea distintos segun el sistema, y sin eso el
// mismo commit daria huellas distintas.
//
// El equivalente exacto en shell, desde la raiz del repo, esta en
// .github/scripts/huella.sh — si se cambia uno hay que cambiar el otro.
const HUELLA = (() => {
    try {
        const bajo = (dir, prefijo) => {
            const salida = [];
            for (const e of readdirSync(resolve(RAIZ, dir), { withFileTypes: true })) {
                const rel = prefijo + e.name;
                if (e.isDirectory()) salida.push(...bajo(dir + '/' + e.name, rel + '/'));
                else if (e.isFile()) salida.push(rel);
            }
            return salida;
        };

        const archivos = [
            ...readdirSync(RAIZ).filter((f) => f.toLowerCase().endsWith('.html')),
            'package.json',
            ...bajo('server', 'server/'),
        ].sort();

        const h = createHash('sha256');
        for (const f of archivos) {
            h.update(f + '\n');
            h.update(readFileSync(resolve(RAIZ, f), 'utf8').replace(/\r/g, ''));
        }
        return { huella: h.digest('hex').slice(0, 12), archivos: archivos.length };
    } catch (err) {
        return { huella: 'desconocida', archivos: 0, error: err.message };
    }
})();

/* Como terminaron las migraciones al arrancar. Una que falla deja el sitio en
 * pie pero sin avisos ni replicas, y solo se veia en el log del contenedor: el
 * 05/11/2026 el pedido de medidas de Datos Logisticos seguia sin destinatario
 * y desde afuera no habia forma de saber si la migracion se habia aplicado. */
let MIGRACIONES = 'pendientes';

const app = express();
app.disable('x-powered-by');
// 25mb y no 2: el snapshot mensual de devoluciones lleva el detalle por SKU, y
// el mes mas cargado lo supero en silencio -el resumen entraba, el snapshot no-,
// asi que en el historico faltaba un mes entero sin que nadie viera un error.
app.use(express.json({ limit: '25mb' }));

// La sesion se resuelve antes de cualquier ruta de API: varias necesitan saber
// quien pide, y hacerlo una sola vez evita repetir la consulta en cada una.
app.use('/api', cargarSesion);

// --- API ------------------------------------------------------------------
app.get('/api/salud', async (_req, res) => {
    // El sitio esta 'ok' aunque la base no: los .html se sirven igual. Lo que
    // este endpoint reporta es si la API puede responder datos.
    if (!hayBase) {
        return res.status(503).json({
            estado: 'sitio ok, api sin base',
            ...HUELLA,
            base: 'no configurada',
        });
    }
    try {
        await pool.query('SELECT 1');
        // 'fotos' dice si sharp esta disponible: sin el, las fotos se guardarian
        // sin comprimir y la base creceria al doble sin que nadie se entere.
        res.json({ estado: 'ok', base: 'conectada', fotos: hayCompresion() ? 'comprimidas' : 'sin comprimir',
            migraciones: MIGRACIONES, lectura: estadoLectura(), ...HUELLA });
    } catch (err) {
        res.status(503).json({
            estado: 'sitio ok, api degradada',
            ...HUELLA,
            base: 'sin conexion',
            error: err.message,
        });
    }
});

app.use('/api/envases', rutasEnvases);
app.use('/api/proceso', rutasProceso);
app.use('/api/sao001', rutasSao001);
app.use('/api/fabuloso', rutasFabuloso);
app.use('/api/documentos', rutasDocumentos);
app.use('/api/devoluciones', rutasDevoluciones);
app.use('/api/nc-desvios', rutasNcDesvios);
app.use('/api/graneles', rutasGraneles);
app.use('/api/fabuloso-captura', rutasFabulosoCaptura);
app.use('/api/control-en-proceso', rutasControlEnProceso);
app.use('/api/sao001-carga', rutasSao001Carga);
app.use('/api/estandares', rutasEstandares);
app.use('/api/productos-ean', rutasProductosEan);
app.use('/api/auditorias', rutasAuditorias);
app.use('/api/control-documentos', rutasControlDocumentos);
app.use('/api/datos-logisticos', rutasDatosLogisticos);
app.use('/api/desarrollos', rutasDesarrollos);
// Sin sesion: la usan los operarios desde el QR (el token es la llave).
app.use('/api/lectura', rutasLecturaPublica);
app.use('/api/envases-captura', rutasEnvasesCaptura);
app.use('/api/correo', rutasCorreo);
app.use('/api/estabilidad', rutasEstabilidad);
app.use('/api/capacitaciones', rutasCapacitaciones);
app.use('/api/control-cambios', rutasControlCambios);
app.use('/api/estado', rutasEstado);
app.use('/api/usuarios', rutasUsuarios);
app.use('/api/auth', rutasAuth);

app.use('/api', (_req, res) => res.status(404).json({ error: 'endpoint inexistente' }));

// --- Estaticos ------------------------------------------------------------
// El repo tiene los .html en la raiz, junto a server/, package.json y .git.
// Servir la raiz entera los expondria, asi que solo se habilitan los .html:
// las apps son de un unico archivo y no tienen otros assets.
// Primero se resuelve QUE archivo se pide y si la ruta es legitima; despues, en
// permitirArchivo, si quien pide puede verlo. Separar las dos cosas evita que
// un chequeo de permisos trabaje sobre una ruta sin validar.
app.get(/.*/, cargarSesion, (req, res, next) => {
    const crudo = req.path === '/' ? '/index.html' : req.path;

    // Se decodifica ANTES de validar: req.path conserva el porcentaje-encoding,
    // asi que buscar '..' sobre el crudo dejaria pasar un '%2e%2e%2f'.
    let ruta;
    try {
        ruta = decodeURIComponent(crudo);
    } catch {
        return res.status(400).end(); // encoding invalido
    }

    if (!ruta.toLowerCase().endsWith('.html')) return next();
    if (ruta.includes('\0')) return res.status(400).end();

    // Ademas de mirar la ruta, se confirma que el destino resuelto siga dentro
    // de la raiz. Es la garantia que no depende de adivinar todas las formas de
    // escribir un '..'.
    const destino = resolve(RAIZ, '.' + ruta);
    if (destino !== RAIZ && !destino.startsWith(RAIZ + sep)) {
        return res.status(400).end();
    }

    req.rutaArchivo = destino.slice(RAIZ.length + 1);
    req.destinoArchivo = destino;
    next();
}, permitirArchivo, (req, res, next) => {
    if (!req.destinoArchivo) return next();
    res.sendFile(req.destinoArchivo, (err) => {
        if (err) next(err.status === 404 ? undefined : err);
    });
});

app.use((_req, res) => res.status(404).send('No encontrado'));

// --- Errores --------------------------------------------------------------
app.use((err, req, res, _next) => {
    console.error('[http]', req.method, req.originalUrl, '->', err.message);
    if (res.headersSent) return;
    // Que falte la base no es un error del servidor: es una configuracion
    // pendiente, y conviene que se distinga de un bug al mirar los logs.
    if (err.sinBase) {
        return res.status(503).json({ error: 'la API no tiene base de datos configurada' });
    }
    res.status(500).json({ error: 'error interno del servidor' });
});

// --- Arranque -------------------------------------------------------------
// Se escucha PRIMERO y recien despues se toca la base. El orden importa: las 21
// apps que todavia no dependen de Postgres tienen que quedar servidas aunque la
// base no responda. Nada de lo que pase aca abajo puede tumbar el proceso.
function arrancar() {
    app.listen(PUERTO, '0.0.0.0', () => {
        console.log(`[http] escuchando en :${PUERTO}`);
    });

    if (!hayBase) {
        console.warn('[arranque] sin base configurada: no se migra ni se replica');
        return;
    }

    migrar()
        .then(async () => {
            MIGRACIONES = 'ok';
            // Un sync que estaba corriendo cuando se reinicio el contenedor
            // quedo con estado 'corriendo' y nadie lo va a cerrar. Como
            // /api/estado mira la ultima corrida de cada dominio, ese dominio
            // se veria trabado hasta la proxima replica, y el chequeo estricto
            // del deploy fallaba esperandolo. Se cierran al arrancar.
            const { rowCount } = await consultar(
                `UPDATE sync_log SET estado = 'error', fin_en = now(),
                        error = 'interrumpido por reinicio del servicio'
                 WHERE estado = 'corriendo'`
            );
            if (rowCount) {
                console.warn(`[arranque] ${rowCount} sync(s) interrumpido(s) por el reinicio anterior`);
            }

            // Avisos por correo. Se revisa seguido pero cada tarea manda una
            // sola vez al dia: la condicion de "ya corrio hoy" vive en la base y
            // no en este proceso, asi que un deploy a media mañana no dispara
            // otra tanda.
            //
            // Va ANTES del corte por SYNC_INTERVALO_MIN a proposito: apagar las
            // replicas no tiene por que apagar las notificaciones.
            const TAREAS_AVISO = [
                ['capa', revisarAvisosCapa],
                ['estabilidad', revisarAvisosEstabilidad],
                ['capacitaciones:plan', revisarRecordatoriosPlan],
                ['capacitaciones:inducciones', revisarInduccionesPendientes],
                ['envases:aprobacion', revisarPendientesAprobacion],
                ['graneles:pendientes', revisarGranelesPendientes],
                ['graneles:resumen', revisarGranelesResumen],
                ['fabuloso:reporte', revisarReporteFabuloso],
                ['proceso:pendientes', revisarProcesoPendientes],
                ['rotulos:fin-de-semana', revisarRotulosDelFinde],
                ['aprobaciones:resumen-mensual', revisarResumenAprobaciones],
                ['envases:recordatorio-lcc', revisarRecordatoriosLcc],
                ['control-cambios', revisarAvisosControlCambios],
                ['estandares:vencimientos', revisarVencimientosEstandares],
                ['estandares:resumen', revisarResumenEstandares],
                ['auditorias:acciones', revisarAccionesAuditoria],
                ['auditorias:mes', revisarAuditoriasDelMes],
                ['auditorias:informes', revisarInformesPendientes],
                ['auditorias:autoinspecciones', revisarAutoinspecciones],
                ['documentos:vigencias', revisarVigenciasDocumentos],
                ['documentos:tareas', revisarTareasDocumentos],
                ['documentos:vencimientos', revisarVencimientosDocumentos],
                ['documentos:resumen', revisarResumenDocumentos],
                ['datos-logisticos:msp', revisarVencimientosMSP],
            ];
            const revisarAvisos = () => {
                // Cada una falla por separado: que una se caiga no puede dejar
                // sin avisos a las demas.
                for (const [nombre, fn] of TAREAS_AVISO) {
                    fn()
                        .then((r) => {
                            if (r?.estado === 'ok') console.log(`[avisos:${nombre}]`, JSON.stringify(r));
                        })
                        .catch((err) => console.error(`[avisos:${nombre}]`, err.message));
                }
            };
            revisarAvisos();
            setInterval(revisarAvisos, 10 * 60_000);

            const minutos = Number(process.env.SYNC_INTERVALO_MIN ?? 15);
            if (minutos <= 0) {
                console.log('[sync] replica periodica desactivada (SYNC_INTERVALO_MIN=0)');
                return;
            }
            // Cada replica falla por separado: que un Apps Script este caido no
            // puede impedir que se repliquen las demas.
            const replicarTodo = () => {
                for (const { nombre, fn } of REPLICAS) {
                    fn().catch((err) => console.error(`[sync:${nombre}]`, err.message));
                }
            };

            // Primera pasada al arrancar, para que un deploy nuevo no quede con
            // la base vacia hasta que venza el intervalo.
            replicarTodo();
            setInterval(replicarTodo, minutos * 60_000);
            console.log(
                `[sync] replicas cada ${minutos} min: ` +
                REPLICAS.map((r) => r.nombre).join(', ')
            );
        })
        .catch((err) => {
            MIGRACIONES = `error: ${err.message}`;
            // Migracion fallida = la API queda inservible, pero el sitio sigue
            // sirviendo los .html. Se ve en GET /api/salud.
            console.error('[arranque] no se pudo preparar la base:', err.message);
            console.error('[arranque] el sitio sigue en pie; la API respondera con error');
        });
}

arrancar();

for (const senal of ['SIGTERM', 'SIGINT']) {
    process.on(senal, async () => {
        console.log(`[${senal}] cerrando`);
        if (pool) await pool.end().catch(() => {});
        process.exit(0);
    });
}
