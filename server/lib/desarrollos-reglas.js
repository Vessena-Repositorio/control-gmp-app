/**
 * Desarrollos e Innovaciones — las reglas del proceso.
 *
 * Es politica, no dato: vive en el codigo para que se pueda revisar en un
 * diff, igual que lib/permisos.js. Los plazos, las cadenas de tiempo y el
 * catalogo de entregables salieron del Comite del 20/11/2026 y del panel de
 * tiempos y responsabilidades.
 *
 * Todo el calculo pasa por acá y lo hace el SERVIDOR: la pantalla recibe las
 * fechas ya calculadas y solo las dibuja. En capacitaciones tenemos la misma
 * regla escrita dos veces -- en la app y en los avisos -- y cada vez que una
 * cambio sin la otra, la pantalla y el correo dijeron cosas distintas sobre el
 * mismo dato. Acá no se repite.
 *
 * Las fechas se manejan como texto 'YYYY-MM-DD' de punta a punta. Con objetos
 * Date el servidor en UTC y la planta en UTC-3 no coinciden en el dia, y en un
 * modulo donde todo son fechas tope eso se nota.
 */

// ─── El motor de fechas: bloques en paralelo ────────────────────────────────
//
// La duracion de un proyecto es la suma, bloque por bloque, de su etapa mas
// larga: las etapas de un mismo bloque corren JUNTAS. Es el modelo de la
// planilla de Desarrollos, adoptado el 02/12/2026 en lugar del plazo fijo por
// tipo y origen, porque el anterior no podia expresar que el material de
// empaque lleva 7 meses y corre en paralelo con la formula, la estabilidad y
// el MSP.
//
// Las etapas vienen de la base (des_plantillas), no de acá: son dato, y se
// corrigen desde la pantalla sin desplegar.

/**
 * Agrupa las etapas de una plantilla en bloques y resuelve cuando termina cada
 * uno, contando dias desde el ingreso.
 *
 * Devuelve [{ bloque, dias, hasta, etapas: [...] }], en orden.
 */
/**
 * Resuelve el desfase de cada etapa a partir de sus DEPENDENCIAS.
 *
 * Una etapa que depende de otras arranca cuando termina la ultima de ellas --
 * "lo que ocurra posterior", como lo dijo Claudia para el clise, que espera al
 * arte y al dimensional. Eso no se puede escribir como un numero fijo: si
 * manana el arte dura mas, el clise tiene que correrse solo. Por eso el dato
 * es la dependencia y el desfase se calcula.
 *
 * Las dependencias valen DENTRO del bloque: entre bloques ya hay un orden. Una
 * que apunte a algo de otro bloque se ignora, no se inventa.
 *
 * Si una etapa no depende de nada, vale su `offset_dias` cargado a mano, que
 * sigue sirviendo para los casos sueltos.
 *
 * `empieza_con` es la tercera: arranca el mismo dia que arranca otro, no
 * cuando aquel termina. La cotizacion de materias primas se pide junto con el
 * desarrollo de la formula, no despues (Claudia, 04/12/2026).
 *
 * `pronto_para` es distinta de las otras tres: NO mueve ninguna fecha. Es un
 * compromiso -- "el molde tiene que estar pronto para cuando se hagan las
 * pruebas en maquina" (Claudia, 04/12/2026) -- y lo que hace es CONTROLARLO.
 * El tema arranca con su tramo y dura sus dias; de ahi sale una holgura contra
 * el arranque del otro, y si es negativa el plan lo dice en vez de acomodar
 * las fechas por su cuenta. Adelantar el molde a mano, o estirar la fecha
 * hasta que entre, serian las dos formas de tapar el problema.
 *
 * Y `termina_con` es la otra mitad: no cuando EMPIEZA un tema sino cuando se
 * da por CERRADO. El diseño del arte arranca el dia uno de la cadena, al mismo
 * tiempo que el tipo de material, pero no se cierra hasta que la prueba en
 * maquina dice que la etiqueta corre bien en la linea (Claudia, 04/12/2026).
 * El tema se ESTIRA: dura lo mas largo entre sus propios dias y lo que falta
 * para que cierre el otro, y nunca se acorta. "Termina cuando termina aquel"
 * quiere decir "no se da por cerrado antes", no "se cierra aunque no este
 * hecho". Un nombre que no exista en el bloque se ignora, igual que una
 * dependencia colgada: no se inventa nada.
 */
export function conDesfaseResuelto(lista) {
    const porNombre = new Map(lista.map((e) => [e.etapa, e]));
    const cache = new Map();

    /* El guardia de ciclos distingue las dos preguntas -- cuando ARRANCA y
       cuando CIERRA un tema -- porque son dos recursiones distintas sobre el
       mismo nombre: finDe pregunta por el inicio del mismo tema, y si
       compartieran marca se cortaria a si misma y devolveria 0. */
    const finDe = (e, enCurso) => {
        if (cache.has(e.etapa)) return cache.get(e.etapa);
        // Un ciclo -- A espera a B y B espera a A -- no puede colgar el
        // calculo ni inventar una fecha: se corta tratando a la etapa como si
        // arrancara con el bloque.
        if (enCurso.has('fin:' + e.etapa)) return 0;
        enCurso.add('fin:' + e.etapa);
        let fin = inicioDe(e, enCurso) + (Number(e.dias) || 0);
        // No se cierra antes que el tema con el que termina.
        const par = e.termina_con ? porNombre.get(e.termina_con) : null;
        if (par && par !== e) fin = Math.max(fin, finDe(par, enCurso));
        enCurso.delete('fin:' + e.etapa);
        cache.set(e.etapa, fin);
        return fin;
    };

    const inicioDe = (e, enCurso) => {
        if (enCurso.has('ini:' + e.etapa)) return 0;
        enCurso.add('ini:' + e.etapa);
        const previas = (e.depende_de || [])
            .map((n) => porNombre.get(n))
            .filter((d) => d && d !== e);
        let inicio = previas.length
            ? Math.max(...previas.map((d) => finDe(d, enCurso)))
            : (Number(e.offset_dias) || 0);
        /* `empieza_con` es la tercera relacion: arranca el mismo dia que arranca
           otro. "La cotizacion de materias primas empieza cuando empieza el
           desarrollo de formula" (Claudia, 04/12/2026) -- no cuando termina, que
           es lo unico que sabia decir `depende_de`.

           Con las dos cargadas gana la mas tardia: ni se adelanta a sus
           dependencias ni al tema con el que arranca. */
        const junto = e.empieza_con ? porNombre.get(e.empieza_con) : null;
        if (junto && junto !== e) inicio = Math.max(inicio, inicioDe(junto, enCurso));
        enCurso.delete('ini:' + e.etapa);
        return inicio;
    };

    return lista.map((e) => {
        const offset = inicioDe(e, new Set());
        /* Los dias que el tema OCUPA, que es lo que miran el bloque y las
           fechas. Para casi todos son los suyos; para uno con `termina_con`
           son los que van de su arranque al cierre del otro. Los propios
           quedan a la vista en `dias_propios`: es el dato que se edita, y si
           la pantalla mostrara el estirado nadie entenderia por que al
           guardar 60 vuelve 75. */
        const fin = finDe(e, new Set());
        /* La holgura del compromiso: cuantos dias sobran entre que este tema
           cierra y que arranca el que tiene que esperarlo. Negativa = no llega.
           Null = no hay compromiso, o el tema del compromiso no esta en este
           bloque (pasa en la pantalla Plantillas, que mira el camino sin la
           cadena del empaque: ahi se muestra el compromiso sin veredicto). */
        const meta = e.pronto_para ? porNombre.get(e.pronto_para) : null;
        const holgura = (meta && meta !== e) ? inicioDe(meta, new Set()) - fin : null;
        return { ...e, offset_dias: offset,
                 dias_propios: Number(e.dias) || 0,
                 dias: Math.max(0, fin - offset),
                 pronto_para: e.pronto_para || null,
                 holgura_dias: holgura,
                 a_tiempo: holgura === null ? null : holgura >= 0 };
    });
}

export function bloquesDe(etapas) {
    const porBloque = new Map();
    for (const e of (etapas || [])) {
        if (e.aplica === false) continue;
        if (!porBloque.has(e.bloque)) porBloque.set(e.bloque, []);
        porBloque.get(e.bloque).push(e);
    }
    let acumulado = 0;
    return [...porBloque.keys()].sort((a, b) => a - b).map((bloque) => {
        const lista = conDesfaseResuelto(porBloque.get(bloque).sort((a, b) => a.orden - b.orden));
        /* El bloque dura hasta que termina la ultima de sus etapas, no la suma
           de todas: corren en paralelo. Es toda la diferencia entre este
           modelo y el anterior.

           `offset_dias` deja meter una subcadena SECUENCIAL adentro de un
           bloque paralelo: la del material de empaque, donde el clise se hace
           sobre el arte, pero toda la cadena corre junto a la formula y el
           MSP. Una etapa con offset no arranca con el bloque sino tantos dias
           despues. */
        const dias = Math.max(...lista.map((e) => (Number(e.offset_dias) || 0) + (Number(e.dias) || 0)));
        const desde = acumulado;
        acumulado += dias;
        return { bloque, dias, desde, hasta: acumulado, etapas: lista };
    });
}

/**
 * El tema de la plantilla que representa al material de empaque. Es el que se
 * cambia por la cadena del empaque cuando el proyecto elige una variante.
 */
export const TEMA_EMPAQUE = 'Material de empaque';

/**
 * Mete la cadena del empaque adentro del camino del producto.
 *
 * El tema "Material de empaque" -- una sola fila con un plazo -- se cambia por
 * las etapas de la variante elegida, todas en el MISMO bloque (siguen
 * corriendo en paralelo con la formula, el MSP y las muestras) pero con
 * `offset_dias` acumulado, que es lo que las pone una detras de otra: el
 * clise se hace sobre el arte.
 *
 * Si el proyecto no eligio variante -- el producto terminado importado no la
 * lleva, porque el manufacturador se encarga del empaque -- el tema queda como
 * estaba.
 */
export function conCadenaDeEmpaque(etapasProducto, cadenaEmpaque) {
    const cadena = (cadenaEmpaque || []).filter((e) => e.aplica !== false)
        .slice().sort((a, b) => a.orden - b.orden);
    if (!cadena.length) return etapasProducto;

    /* Las etapas que manda la seccion de empaque. La PRIMERA se reemplaza por
       la cadena completa y las demas desaparecen: el plazo del empaque tiene
       que salir de un solo lugar. Sin esto se contaba dos veces, porque el
       camino traia ademas su propia "Compra de material de empaque" y la
       cadena ya incluye produccion y embarque.

       El nombre queda como respaldo para las filas que todavia no tengan la
       marca (es_empaque, migracion 092). */
    const delEmpaque = etapasProducto
        .filter((e) => e.es_empaque || e.etapa === TEMA_EMPAQUE)
        .sort((a, b) => a.bloque - b.bloque || a.orden - b.orden);
    const tema = delEmpaque[0];
    if (!tema) return etapasProducto;
    const sobran = new Set(delEmpaque.slice(1));

    /* Las etapas de la cadena entran con sus dependencias y sin desfase: lo
       calcula bloquesDe(), igual que para las del camino. Antes se les ponia
       un desfase acumulado, que las dejaba en fila india aunque varias puedan
       correr juntas -- el arte con el tipo de material, el clise sin esperar
       las muestras. */
    const expandida = cadena.map((e, i) => ({
        // Decimales sobre el orden del tema que reemplazan, para que queden en
        // su lugar dentro del camino sin renumerar lo demas.
        orden: tema.orden + i / 100,
        bloque: tema.bloque,
        etapa: e.etapa,
        dias: Number(e.dias) || 0,
        offset_dias: 0,
        depende_de: e.depende_de || [],
        // El arte no se cierra antes que las pruebas en maquina (101).
        termina_con: e.termina_con || null,
        empieza_con: e.empieza_con || null,
        pronto_para: e.pronto_para || null,
        aplica: true,
        deEmpaque: true,
        // El tope de retrabajos viaja con el tema de la cadena (124): los dos
        // que se pueden rehacer -- muestras de material y pruebas en maquina
        // -- viven aca y no en el camino del producto.
        retrabajos_max: Number(e.retrabajos_max) || 0,
        // Toda la cadena es del carril del empaque (migración 099).
        carril: e.carril || 'Arte y empaque',
    }));

    /* Se renumera al final: `orden` es entero en la base y los decimales
       servian solo para dejar la cadena en su lugar dentro del camino. */
    return etapasProducto
        .flatMap((e) => (e === tema ? expandida : (sobran.has(e) ? [] : [e])))
        .sort((a, b) => a.bloque - b.bloque || a.orden - b.orden)
        .map((e, i) => ({ ...e, orden: i + 1 }));
}

/**
 * Los dias que ocupa cada tema en ESTE proyecto, no en la plantilla (124).
 *
 * Dos cosas pueden apartar a un proyecto de su plantilla sin que la plantilla
 * cambie:
 *
 *   retrabajo    el tema se rehizo. "Al activarlo, el item vuelve a correr la
 *                misma cantidad de dias que tiene asignada. No es un plazo
 *                aparte ni un porcentaje" (Claudia, 09/12/2026). Asi que son
 *                los dias por (1 + cuantas veces se rehizo).
 *   dias_manual  alguien le puso otra duracion a mano.
 *
 * El retrabajo se aplica SOBRE la duracion manual si hay las dos: si el tema
 * dura 20 dias porque alguien lo escribio asi, rehacerlo son otros 20.
 *
 * Esto corre ANTES de resolver las fechas, asi que todo lo que depende del
 * tema se corre solo. Es lo que pide A.1: cualquier cambio redibuja el Gantt.
 */
export function conAjustesDelProyecto(etapas, ajustes) {
    if (!ajustes || !ajustes.size) return etapas;
    return etapas.map((e) => {
        const a = ajustes.get(e.etapa);
        if (!a) return e;
        const propios = Number(e.dias) || 0;
        const base = (a.dias_manual === null || a.dias_manual === undefined)
            ? propios : Number(a.dias_manual);
        const veces = Math.max(0, Number(a.retrabajos) || 0);
        return { ...e, dias_base: base, retrabajos: veces, dias: base * (1 + veces) };
    });
}

/** Dias que tarda el proyecto completo segun su plantilla. */
export function duracionDe(etapas) {
    const b = bloquesDe(etapas);
    return b.length ? b[b.length - 1].hasta : null;
}

/** Suma dias de calendario a 'YYYY-MM-DD'. */
export function sumarDias(iso, dias) {
    if (!iso || !/^\d{4}-\d{2}-\d{2}$/.test(iso) || !Number.isFinite(dias)) return null;
    const f = new Date(iso + 'T00:00:00Z');
    f.setUTCDate(f.getUTCDate() + dias);
    return f.toISOString().slice(0, 10);
}

/**
 * Las etapas del proyecto con su fecha resuelta.
 *
 * Cada etapa es un TEMA con su propia fecha, aunque comparta el tramo con
 * otras: el empaque, el MSP, la materia prima y la solicitud de muestras
 * arrancan juntas, pero no terminan el mismo dia (Claudia, 02/12/2026:
 * "pueden correr paralelo pero son temas diferentes con sus fechas").
 *
 * Todas las del bloque arrancan cuando termina el bloque anterior; cada una
 * termina a sus propios dias. El bloque termina con la mas larga, y eso es lo
 * que habilita al siguiente.
 */
export function etapasConFecha(ingreso, etapas) {
    return bloquesDe(etapas).flatMap((b) =>
        b.etapas.map((e) => {
            const dias = Number(e.dias) || 0;
            const offset = Number(e.offset_dias) || 0;
            return {
                orden: e.orden, bloque: e.bloque, etapa: e.etapa, dias,
                offset_dias: offset,
                // Los dias cargados y el tema que lo estira, cuando no son
                // lo mismo que `dias` (migracion 101).
                dias_propios: e.dias_propios === undefined ? dias : e.dias_propios,
                termina_con: e.termina_con || null,
                empieza_con: e.empieza_con || null,
                // El compromiso y si se cumple. No mueve fechas: las informa.
                pronto_para: e.pronto_para || null,
                holgura_dias: e.holgura_dias === undefined ? null : e.holgura_dias,
                a_tiempo: e.a_tiempo === undefined ? null : e.a_tiempo,
                fecha_limite: (e.holgura_dias === undefined || e.holgura_dias === null)
                    ? null : sumarDias(ingreso, b.desde + offset + dias + e.holgura_dias),
                // De qué trabajo es el tema. Solo agrupa; no entra en el
                // cálculo (migración 099).
                carril: e.carril || 'Común',
                // El retrabajo (124): cuántas veces se puede rehacer este
                // tema, cuántas se rehizo, y los días que tenía antes de
                // rehacerlo. `dias` ya viene multiplicado.
                retrabajos_max: Number(e.retrabajos_max) || 0,
                retrabajos: Number(e.retrabajos) || 0,
                dias_base: e.dias_base === undefined ? dias : Number(e.dias_base),
                fecha_inicio: sumarDias(ingreso, b.desde + offset),
                fecha_fin: sumarDias(ingreso, b.desde + offset + dias),
            };
        })
    );
}

// ─── Plazos por tipo y origen ───────────────────────────────────────────────
//
// REFERENCIA, no calculo. Desde el 02/12/2026 la fecha objetivo sale de la
// plantilla (bloquesDe); esto queda para mostrarlo al lado y que se vea cuando
// las dos fuentes no coinciden. Cuando dos numeros hablan del mismo dato y no
// cierran, la app lo dice en vez de elegir uno por su cuenta.
//
// Son los meses que fijo el Comite el 20/11/2026, despues de encontrar que los
// plazos anteriores eran menores que el lead time de la etiqueta en cuatro de
// las seis combinaciones.
//
// Que tan lejos estan de la realidad, con lo unico que hay medido (proyectos
// lanzados, ingreso a lanzamiento real):
//
//   estandar local       panel 7 m    plantilla 3,2 m    real 8,3 m  (n=1)
//   estandar importado   panel 9 m    plantilla 5,6 m    real 7,1 m  (n=1)
//   simple local         panel 6 m    plantilla 2,1 m    real 3,6-4,1 (n=3)
//   complejo importado   panel 11 m   plantilla 13,0 m   real 20,6 m (n=1)
export const PLAZOS = {
    Simple:   { local: 6, importado: 8 },
    Estandar: { local: 7, importado: 9 },
    Complejo: { local: 9, importado: 11 },
};

// Si el cliente proporciona el arte (maquila) se ahorran los dos meses de
// arte: un Simple local pasa de 6 a 4 meses.
export const DESCUENTO_MAQUILA = 2;

export const TIPOS = ['Complejo', 'Estandar', 'Simple'];
export const ORIGENES = ['local', 'importado'];

/**
 * Cuanto tarda el arte, por tipo (Claudia, 02/12/2026).
 *
 * No es lo mismo un arte que solo cambia color, esencia o presentacion sobre
 * una etiqueta que ya existe, que uno de un producto nuevo: el primero sale en
 * mes y medio y el segundo lleva dos y medio.
 *
 * Esto NO mueve el plazo total del proyecto -- ese sigue siendo el de PLAZOS,
 * que es una decision del Comite y no una suma de eslabones -- sino el momento
 * en que hay que ARRANCAR el arte para llegar. Los demas hitos no dependen de
 * cuanto dura el arte sino de cuando termina: el clise arranca el dia que el
 * arte cierra, dure lo que dure.
 */
export const ARTE_MESES = { Simple: 1.5, Estandar: 2.5, Complejo: 2.5 };

/** Meses de arte del proyecto. Sin clasificar se asume lo mas largo. */
export const mesesDeArte = (p) => ARTE_MESES[p && p.tipo] ?? 2.5;

export const ESTADOS = ['Solicitud', 'Desarrollo', 'Lanzamiento', 'Cumplido',
                        'En pausa', 'En carpeta', 'Discontinuado'];

// Estados en los que el proyecto corre contra el reloj. Los demas no llevan
// semaforo: un proyecto en carpeta no esta "atrasado".
export const ESTADOS_ACTIVOS = ['Desarrollo', 'Lanzamiento'];

// ─── Cadenas de tiempo ──────────────────────────────────────────────────────
//
// Los eslabones de cada cadena son secuenciales; las cadenas corren en
// paralelo entre si. El plazo del proyecto lo define la mas larga, que en todo
// proyecto con arte nuevo es el empaque. Son tiempos de PRIMERA COMPRA: en una
// recompra no se repite el clise.
export const CADENAS = [
    { clave: 'empaque_local',    nombre: 'Empaque local (etiqueta, faja, caja)',
      eslabones: [['Arte', '1,5 o 2,5'], ['Clisé', 1], ['Producción', 2]], total: '4,5 a 5,5',
      nota: 'El arte lleva 1,5 meses en un Simple y 2,5 en un Estándar o un Complejo' },
    { clave: 'empaque_importado', nombre: 'Empaque importado',
      eslabones: [['Arte', '1,5 o 2,5'], ['Producción', 1], ['Embarque', 4]], total: '6,5 a 7,5',
      nota: 'Sin clisé; el embarque manda. El arte, igual que en el local: 1,5 o 2,5 según el tipo' },
    { clave: 'mp_importada',     nombre: 'Materia prima importada',
      eslabones: [['Producción', 1], ['Embarque', 4]], total: 5 },
    { clave: 'mp_local',         nombre: 'Materia prima local',
      eslabones: [['Entrega', 0.25]], total: 0.25 },
    { clave: 'molde',            nombre: 'Molde o matriz',
      eslabones: [['Fabricación', 2], ['Pruebas y ajustes', 0.5]], total: 2.5,
      nota: 'Solo si el envase o la tapa son nuevos' },
    { clave: 'estabilidad',      nombre: 'Estabilidad de fórmula',
      eslabones: [['Prueba', 3]], total: 3 },
    { clave: 'msp',              nombre: 'Registro / habilitación MSP',
      eslabones: [['Trámite', 2]], total: 2 },
];

/**
 * Cuanto antes de la fecha objetivo tiene que estar cada hito. Sale de la
 * cadena de empaque: local 5 m (arte 2, clise 1, produccion 2), importado 7 m
 * (arte 2, produccion 1, embarque 4), mas el medio mes de cierre.
 *
 * Cada eslabon tiene su fecha propia, no una fecha compartida. Al principio el
 * arte y la OC eran un solo hito -- "Arte definido y OC emitida" -- y eso
 * escondia cual de los dos era el que fallaba (Claudia, 02/12/2026: "el arte
 * definido debe tener su propia fecha luego OC etc").
 *
 * Por la cadena, el arte y la OC caen el mismo dia: la orden sale el dia que
 * el arte cierra. Por eso la OC admite una fecha propia, cargada en la
 * apertura (`override`): las condiciones que la frenan -- presupuesto sin
 * recibir, pago del cliente, minimo de compra -- fueron la causa de atraso mas
 * repetida de 2026, y adelantar ese tope es lo que da margen para resolverlas
 * antes de que el lead time del proveedor arranque.
 */
const HITOS_DEF = [
    {
        clave: 'inicio_arte',
        titulo: 'Inicio del arte',
        detalle: 'Arranca la cadena de empaque',
        // Es el unico hito que depende de cuanto DURA el arte: se cuenta
        // desde el dia en que tiene que estar cerrado, hacia atras. Un Simple
        // arranca mes y medio antes; un Estandar o un Complejo, dos y medio.
        antes: { local: 3.5, importado: 5.5 },
        masArte: true,
        claves: ['arte_definido'],
        // La app no puede ver que el arte esta "en marcha", solo si ya quedo
        // definido. Por eso este hito avisa en amarillo y no en rojo: pasada
        // la fecha todavia quedan los dos meses de arte, pero cada dia que se
        // demore corre el lanzamiento.
        soloAviso: true,
        enMaquila: false,
    },
    {
        clave: 'arte_definido',
        titulo: 'Arte definido',
        detalle: 'Sin el arte cerrado no arranca el clisé ni la producción del empaque',
        antes: { local: 3.5, importado: 5.5 },
        claves: ['arte_definido'],
        enMaquila: false,              // en maquila el arte lo da el cliente
        override: 'fecha_tope_arte',
    },
    {
        clave: 'oc_empaque',
        titulo: 'OC de empaque y clisé emitida',
        detalle: 'Acá arranca el lead time del proveedor: 3 meses local, 5 importado',
        antes: { local: 3.5, importado: 5.5 },
        claves: ['oc_empaque'],
        enMaquila: true,               // el arte no aplica, la OC si
        override: 'fecha_tope_oc',
    },
    {
        clave: 'clise',
        titulo: 'Clisé comprado, etiquetas a imprimir',
        detalle: 'Un mes de clisé y dos de producción antes de que el material salga',
        antes: { local: 2.5 },
        claves: ['clise'],
        enMaquila: true,
        // El empaque importado no lleva clise: su cadena es arte, produccion y
        // embarque.
        soloSi: (p) => p.origen !== 'importado',
    },
    {
        clave: 'material',
        titulo: 'Material recibido y conforme',
        detalle: 'Queda medio mes para producir y liberar',
        antes: { local: 0.5, importado: 0.5 },
        claves: ['materiales_recibidos'],
        enMaquila: true,
    },
];

/** Los hitos que admiten una fecha propia, cargada en la apertura. */
export const TOPES_PROPIOS = HITOS_DEF
    .filter((h) => h.override)
    .map((h) => ({ clave: h.clave, titulo: h.titulo, campo: h.override }));

// ─── Lineas de envasado ─────────────────────────────────────────────────────
//
// En las exigidas, Planificacion necesita la fecha probable de lanzamiento con
// dos meses de anticipacion. Tres de los cuatro proyectos lanzados en 2026 se
// atrasaron por disponibilidad de linea, no por el producto.
export const LINEAS = [
    { nombre: 'Bidonera', envase: 'Bidón', exigida: false,
      que: 'Alcohol en gel, suavizante concentrado' },
    { nombre: 'Alfie', envase: 'Doypack', exigida: false,
      que: 'Deter ropa y suavizante 3 y 5 L, jabón de manos doypack 750 ml' },
    { nombre: 'Alwid', envase: 'Botella PET', exigida: true,
      que: 'Deter LV limón 1,25 L' },
    { nombre: 'Bossar', envase: 'Doypack', exigida: true,
      que: 'Deter ropa, suavizantes y limpiadores específicos de 400 a 900 ml' },
    { nombre: 'Strunk', envase: 'Botella PET', exigida: true,
      que: 'Limpiadores líquidos de superficies 900 ml y 1,8 L' },
    { nombre: 'Elf', envase: 'Botella PET', exigida: true,
      que: 'Deter LV de 640 ml a 1,35 L, jabón de manos botella 900 ml' },
    { nombre: 'Alcoholes', envase: 'Botella PET', exigida: true,
      que: 'Alcoholes, perfumadores y limpiadores específicos de 250 a 900 ml' },
    { nombre: 'Hipoclorito 1 L', envase: 'PEAD', exigida: true,
      que: 'Hipoclorito 1 L', nota: 'Etiquetado en línea' },
    { nombre: 'Hipoclorito 2 L', envase: 'PEAD', exigida: true,
      que: 'Hipoclorito 2 L', nota: 'Etiquetado previo fuera de línea: paso adicional' },
    { nombre: 'Envasado manual', envase: '—', exigida: false, que: '' },
    { nombre: 'Tercerizado', envase: '—', exigida: false, que: '' },
    { nombre: 'Sin línea propia', envase: '—', exigida: false,
      que: 'Producto terminado importado o comprado' },
];

export const LINEAS_EXIGIDAS = LINEAS.filter((l) => l.exigida).map((l) => l.nombre);

// Cuantos meses antes del lanzamiento hay que avisarle a Planificacion.
export const MESES_AVISO_LINEA = 2;

// ─── Motivos de reprogramacion ──────────────────────────────────────────────
//
// Lista cerrada a proposito. Con texto libre, las 100 reprogramaciones de 2026
// no se pudieron agrupar por causa, que era justamente la pregunta.
export const MOTIVOS_REPROGRAMACION = [
    'Material de empaque',
    'Arte sin definir',
    'Orden de compra sin emitir',
    'Mínimo de compra',
    'Pago del cliente',
    'Presupuesto del proveedor',
    'Negociación de precio con el proveedor',
    'Fórmula o estabilidad',
    'Muestras o sensoriales',
    'Molde o equipamiento',
    'Disponibilidad de línea',
    'Regulatorio MSP',
    'Decisión comercial',
    'Pendiente de definición del cliente',
];

// ─── Tipos de decision ──────────────────────────────────────────────────────
export const TIPOS_DECISION = [
    { tipo: 'Aprobar un gasto o inversión',
      quien: 'Finanzas, con propuesta de Ingeniería o Calidad',
      fase: 'Factibilidad y Desarrollo',
      siNo: 'Se frena la compra del componente y con ella toda la cadena de empaque' },
    { tipo: 'Aceptar un costo o margen', quien: 'Comercial y Finanzas',
      fase: 'Factibilidad',
      siNo: 'No se puede cerrar el costeo ni emitir la orden de compra' },
    { tipo: 'Definir un diseño o arte', quien: 'Calidad, con aprobación de Comercial',
      fase: 'Desarrollo',
      siNo: 'No arranca el clisé ni la producción: se pierde la cadena de empaque' },
    { tipo: 'Priorizar entre proyectos o frente a la línea', quien: 'Comercial',
      fase: 'Apertura y Liberación',
      siNo: 'El proyecto queda sin lugar en el plan de producción' },
    { tipo: 'Asumir o no una condición comercial',
      quien: 'Comercial y Finanzas, con Compras', fase: 'Factibilidad',
      siNo: 'La orden de compra no se emite y el lead time no arranca' },
    { tipo: 'Continuar, pausar o discontinuar', quien: 'Comité Gerencial',
      fase: 'Cualquiera',
      siNo: 'El proyecto sigue ocupando lugar en la cartera sin avanzar' },
];

// ─── Catalogo de entregables ────────────────────────────────────────────────
//
// Se crean al abrir el proyecto. `aplica` decide cuales: un Simple no lleva
// desarrollo de formula, estabilidad ni molde; un Estandar lleva estabilidad
// solo si varia el activo; el empaque importado no lleva clise; en maquila el
// arte lo da el cliente.
//
// Los responsables son claves de ROL, no personas. Quien ocupa cada rol vive
// en la tabla des_roles, asi que un cambio de puesto no obliga a reescribir la
// historia de todos los proyectos.
export const FASES = ['Apertura', 'Factibilidad', 'Desarrollo',
                      'Orden de compra', 'Validación', 'Liberación y lanzamiento'];

/* Los carriles: de qué trabajo es cada tema del plan (Claudia, 04/12/2026:
   "todo lo que es formula es formula... todo lo que es arte es dimensional,
   diseño, pruebas de material de empaque").

   Agrupan, no calculan: las fechas siguen saliendo de los tramos y las
   dependencias. Son tres y cerrados a propósito -- con nombre libre, una falta
   de ortografía parte un carril en dos y nadie se entera. Cuál le toca a cada
   tema es dato (des_plantillas.carril, migración 099) y se corrige desde la
   pantalla Plantillas. */
// 'Tercerizado' (143) es la franja del envasado tercerizado: busqueda del
// proveedor, contrato y habilitacion del MSP. Corre en el mismo tramo que el
// resto --colgada de la estabilidad de formula-- y no en un tramo propio,
// porque un tramo nuevo esperaria ademas el arte, el empaque y el registro.
export const CARRILES = ['Fórmula', 'Arte y empaque', 'Común', 'Tercerizado'];

const siempre = () => true;

/* Un entregable que cubre temas opcionales no se le pide al proyecto que no
   los lleva. `temas_excluidos` es lo que se destildo al abrirlo (migracion
   096): si el desarrollo no lleva molde ni equipamiento, el plan ya no los
   tiene, y pedir el entregable igual dejaria una tarea que nadie puede
   cerrar. Alcanza con que lleve UNO de los temas que el entregable cubre. */
const lleva = (p, ...temas) => {
    const fuera = new Set(p.temas_excluidos || []);
    return temas.some((t) => !fuera.has(t));
};

export const CATALOGO_TAREAS = [
    // ── Apertura ────────────────────────────────────────────────────────────
    { clave: 'mail_apertura', fase: 'Apertura',
      titulo: 'Mail con posicionamiento de precio, costo objetivo y forecast',
      r: ['comercial'], a: ['lider_desarrollo'], aplica: siempre },
    { clave: 'clasificacion', fase: 'Apertura',
      titulo: 'Clasificación del tipo de desarrollo',
      r: ['lider_desarrollo'], a: [], aplica: siempre },
    { clave: 'fecha_objetivo', fase: 'Apertura',
      titulo: 'Fecha objetivo calculada',
      r: ['lider_desarrollo'], a: ['comercial'], aplica: siempre },
    { clave: 'linea_identificada', fase: 'Apertura',
      titulo: 'Línea de envasado identificada',
      r: ['lider_desarrollo', 'planificacion'], a: ['comercial'], aplica: siempre },
    { clave: 'lead_time', fase: 'Apertura',
      titulo: 'Lead time de componentes estimado',
      r: ['lider_desarrollo', 'calidad'], a: [], aplica: siempre },
    { clave: 'tope_arte_oc', fase: 'Apertura',
      titulo: 'Fecha tope de definición de arte y de emisión de OC',
      r: ['lider_desarrollo'], a: [], aplica: siempre },

    // ── Factibilidad ────────────────────────────────────────────────────────
    { clave: 'proveedores', fase: 'Factibilidad',
      titulo: 'Contacto con proveedores y cotizaciones',
      r: ['calidad'], a: [], aplica: siempre },
    { clave: 'costeo_prelim', fase: 'Factibilidad',
      titulo: 'Costeo preliminar dentro del costo objetivo',
      r: ['calidad'], a: ['comercial', 'finanzas'], aplica: siempre },
    { clave: 'viabilidad', fase: 'Factibilidad',
      titulo: 'Viabilidad financiera',
      r: ['finanzas'], a: [], aplica: siempre },
    { clave: 'molde_necesidad', fase: 'Factibilidad',
      titulo: 'Necesidad de molde, matriz o equipamiento',
      r: ['ingenieria'], a: [], aplica: siempre },
    { clave: 'componentes_compartidos', fase: 'Factibilidad',
      titulo: 'Componentes compartidos con otros proyectos',
      r: ['lider_desarrollo'], a: [], aplica: siempre },

    // ── Desarrollo ──────────────────────────────────────────────────────────
    { clave: 'arte_definido', fase: 'Desarrollo',
      titulo: 'Arte de etiqueta o faja definido',
      r: ['calidad'], a: ['comercial'],
      // En maquila el arte lo da el cliente: no es un entregable nuestro, y
      // por eso tambien se descuentan los dos meses del plazo.
      aplica: (p) => !p.maquila },
    { clave: 'material_empaque', fase: 'Desarrollo',
      titulo: 'Elección de material de empaque',
      r: ['calidad'], a: [], aplica: siempre },
    { clave: 'formula', fase: 'Desarrollo',
      titulo: 'Desarrollo de fórmula',
      r: ['calidad'], a: [], aplica: (p) => p.tipo === 'Complejo' },
    { clave: 'estabilidad', fase: 'Desarrollo',
      titulo: 'Estabilidad de fórmula',
      r: ['calidad', 'control_calidad'], a: [],
      aplica: (p) => p.tipo === 'Complejo' || (p.tipo === 'Estandar' && p.varia_activo) },
    { clave: 'sensoriales', fase: 'Desarrollo',
      titulo: 'Ciclo de muestras y pruebas sensoriales',
      r: ['aseguramiento'], a: [], aplica: siempre },
    { clave: 'molde', fase: 'Desarrollo',
      titulo: 'Molde, matriz y equipamiento',
      r: ['ingenieria'], a: [],
      // Se saltea si el proyecto dijo que no lleva ninguno de los dos. El de
      // Factibilidad -- 'Necesidad de molde, matriz o equipamiento' -- sigue
      // pidiendose siempre: ahi es donde ingenieria confirma que no hace falta.
      aplica: (p) => p.tipo === 'Complejo'
          && lleva(p, 'Moldes y matricería', 'Equipamiento') },
    { clave: 'clise', fase: 'Desarrollo',
      titulo: 'Clisé comprado y etiquetas enviadas a imprimir',
      r: ['compras'], a: ['calidad'],
      // El empaque importado no lleva clise: su cadena es arte, produccion y
      // embarque.
      aplica: (p) => p.origen !== 'importado' },

    // ── Orden de compra ─────────────────────────────────────────────────────
    { clave: 'presupuesto', fase: 'Orden de compra',
      titulo: 'Presupuesto del proveedor recibido',
      r: ['calidad'], a: [], aplica: siempre },
    { clave: 'pago_cliente', fase: 'Orden de compra',
      titulo: 'Condición de pago del cliente acordada',
      r: ['compras'], a: ['finanzas'], aplica: siempre },
    { clave: 'minimo_compra', fase: 'Orden de compra',
      titulo: 'Mínimo de compra resuelto o consolidado',
      r: ['compras'], a: ['comercial'], aplica: siempre },
    { clave: 'oc_empaque', fase: 'Orden de compra',
      titulo: 'OC de empaque y clisé emitida',
      r: ['compras'], a: ['lider_desarrollo', 'calidad'], aplica: siempre },
    { clave: 'oc_mp', fase: 'Orden de compra',
      titulo: 'OC de materia prima emitida',
      r: ['compras'], a: ['lider_desarrollo', 'calidad'], aplica: siempre },

    // ── Validacion ──────────────────────────────────────────────────────────
    { clave: 'especificaciones', fase: 'Validación',
      titulo: 'Especificaciones generadas',
      r: ['control_calidad'], a: ['calidad'], aplica: siempre },
    { clave: 'datos_logisticos', fase: 'Validación',
      titulo: 'Datos logísticos y alta en sistema',
      r: ['control_calidad'], a: [], aplica: siempre },
    { clave: 'msp', fase: 'Validación',
      titulo: 'Registro y habilitación MSP',
      r: ['calidad'], a: [], aplica: siempre },
    { clave: 'informe_estabilidad', fase: 'Validación',
      titulo: 'Informe de estabilidad y sensoriales finales',
      r: ['aseguramiento'], a: [], aplica: siempre },
    { clave: 'costeo_final', fase: 'Validación',
      titulo: 'Costeo final del producto',
      r: ['calidad'], a: ['finanzas'], aplica: siempre },

    // ── Liberacion y lanzamiento ────────────────────────────────────────────
    { clave: 'materiales_recibidos', fase: 'Liberación y lanzamiento',
      titulo: 'Materiales recibidos y conformes',
      r: ['control_calidad'], a: [], aplica: siempre },
    { clave: 'fecha_produccion', fase: 'Liberación y lanzamiento',
      titulo: 'Fecha de producción acordada (aviso 2 meses antes)',
      r: ['lider_desarrollo', 'planificacion'], a: ['comercial'], aplica: siempre },
    { clave: 'plan_produccion', fase: 'Liberación y lanzamiento',
      titulo: 'Plan de producción y envasado cargado',
      r: ['operaciones', 'planificacion'], a: [], aplica: siempre },
    { clave: 'produccion_lote', fase: 'Liberación y lanzamiento',
      titulo: 'Producción del lote',
      r: ['operaciones'], a: [], aplica: siempre },
    { clave: 'liberacion_lote', fase: 'Liberación y lanzamiento',
      titulo: 'Liberación del lote',
      r: ['control_calidad'], a: [], aplica: siempre },
    { clave: 'lecciones', fase: 'Liberación y lanzamiento',
      titulo: 'Lecciones aprendidas registradas',
      r: ['lider_desarrollo'], a: [], aplica: siempre },
];

/** Los entregables que le tocan a este proyecto, segun su clasificacion. */
export function tareasDe(proyecto) {
    return CATALOGO_TAREAS
        .filter((t) => t.aplica(proyecto))
        .map((t, i) => ({ clave: t.clave, fase: t.fase, titulo: t.titulo,
                          responsables: t.r, aprobadores: t.a, orden: i }));
}

// ─── Fechas ─────────────────────────────────────────────────────────────────

/**
 * Suma meses a una fecha 'YYYY-MM-DD'. Acepta medios meses y negativos, que es
 * como estan escritos los hitos ("objetivo menos 5,5 meses").
 *
 * La parte entera se suma como meses de calendario y el resto como dias a
 * razon de 30 por mes, asi que medio mes son 15 dias. Si el mes destino no
 * tiene ese dia -- el 31 en un mes de 30 -- cae al ultimo del mes en vez de
 * desbordar al siguiente, que es lo que hace Date por su cuenta y lo que haria
 * que "6 meses desde el 31 de agosto" diera el 3 de marzo.
 */
export function sumarMeses(iso, meses) {
    if (!iso || !/^\d{4}-\d{2}-\d{2}$/.test(iso)) return null;
    const [y, m, d] = iso.split('-').map(Number);
    const enteros = meses < 0 ? Math.ceil(meses) : Math.floor(meses);
    const resto = meses - enteros;

    const f = new Date(Date.UTC(y, m - 1, 1));
    f.setUTCMonth(f.getUTCMonth() + enteros);
    const ultimoDia = new Date(Date.UTC(f.getUTCFullYear(), f.getUTCMonth() + 1, 0)).getUTCDate();
    f.setUTCDate(Math.min(d, ultimoDia));
    if (resto) f.setUTCDate(f.getUTCDate() + Math.round(resto * 30));
    return f.toISOString().slice(0, 10);
}

/** Dias de `desde` a `hasta`. Negativo si `hasta` ya paso. */
export function diasEntre(desde, hasta) {
    if (!desde || !hasta) return null;
    const a = Date.parse(desde + 'T00:00:00Z');
    const b = Date.parse(hasta + 'T00:00:00Z');
    if (Number.isNaN(a) || Number.isNaN(b)) return null;
    return Math.round((b - a) / 86400000);
}

/** El plazo en meses que le corresponde a esta clasificacion. */
export function plazoDe(proyecto) {
    const porTipo = PLAZOS[proyecto.tipo];
    if (!porTipo) return null;
    const base = porTipo[proyecto.origen];
    if (base === undefined) return null;
    return proyecto.maquila ? base - DESCUENTO_MAQUILA : base;
}

/**
 * La fecha objetivo que sale del calculo. No se carga a mano: la fecha se
 * fijaba a criterio y cuatro de seis combinaciones eran imposibles de cumplir.
 */
export function fechaObjetivoCalculada(proyecto) {
    const plazo = plazoDe(proyecto);
    if (plazo === null || !proyecto.fecha_ingreso) return null;
    return sumarMeses(proyecto.fecha_ingreso, plazo);
}

/**
 * Los hitos del proyecto, contados hacia atras desde la fecha objetivo
 * VIGENTE: es la que dice cuando hay que tener cada cosa hoy. La original
 * queda guardada aparte y es contra la que se mide el cumplimiento.
 *
 * `cumplido` mira los entregables que le dan sentido al hito. Si alguno no le
 * toca a este proyecto -- el arte en maquila -- no cuenta en contra.
 */
export function hitosDe(proyecto, tareas = []) {
    const objetivo = proyecto.fecha_objetivo_actual || proyecto.fecha_objetivo;
    if (!objetivo || !proyecto.origen) return [];
    const hechas = new Map(tareas.map((t) => [t.clave, t.estado]));

    return HITOS_DEF
        .filter((h) => (proyecto.maquila ? h.enMaquila : true))
        .filter((h) => (h.soloSi ? h.soloSi(proyecto) : true))
        .filter((h) => h.antes[proyecto.origen] !== undefined)
        .map((h) => {
            const claves = h.claves.filter((c) => hechas.has(c));
            const cumplido = claves.length > 0 &&
                claves.every((c) => hechas.get(c) === 'hecha' || hechas.get(c) === 'no_aplica');
            const antes = h.antes[proyecto.origen] + (h.masArte ? mesesDeArte(proyecto) : 0);
            const calculada = sumarMeses(objetivo, -antes);
            // La fecha que alguien fijo en la apertura le gana a la que sale
            // de la cadena: la cadena dice cuando alcanza, la apertura cuando
            // hace falta.
            const propia = h.override ? (proyecto[h.override] || null) : null;
            return {
                clave: h.clave,
                titulo: h.titulo,
                detalle: h.detalle,
                soloAviso: !!h.soloAviso,
                fecha: propia || calculada,
                calculada,
                propia,
                editable: h.override || null,
                cumplido,
                // Si no queda ningun entregable que lo respalde, el hito no se
                // puede evaluar: se dice, no se da por cumplido.
                evaluable: claves.length > 0,
            };
        })
        /* Por fecha, no por orden de la cadena. Sin fechas propias las dos
           coinciden, pero en cuanto alguien adelanta el tope de la OC la
           cadena deja de estar en orden cronologico y la lista se lee mal: se
           veria 17 de agosto, despues 1 de agosto. El empate -- arte y OC el
           mismo dia -- mantiene el orden de la cadena, que ahi si es el que
           manda: primero se cierra el arte y recien despues sale la orden. */
        .sort((a, b) => String(a.fecha || '').localeCompare(String(b.fecha || '')));
}

/**
 * Los hitos cuando el proyecto corre por plantilla: uno por TEMA.
 *
 * Al principio el hito era el bloque, con una sola fecha para todas sus
 * etapas. No sirve: el empaque, el MSP, la materia prima y las muestras
 * arrancan juntos pero cada uno tiene su fecha y su responsable, y juntarlos
 * escondia cual era el que iba tarde. El bloque sigue existiendo -- dice que
 * corre en paralelo con que, y cuando puede arrancar el siguiente -- pero ya
 * no es el hito.
 *
 * Si el proyecto fue reprogramado, las fechas se corren todas lo mismo que se
 * corrio el objetivo: la plantilla dice cuanto dura cada tramo, no en que dia
 * del calendario cae.
 */
export function hitosDeEtapas(proyecto, etapasDelProyecto) {
    const etapas = (etapasDelProyecto || []).slice().sort((a, b) => a.bloque - b.bloque || a.orden - b.orden);
    if (!etapas.length) return [];

    // Cuanto se corrio la fecha objetivo respecto de la original. Las etapas se
    // guardaron con las fechas del dia de la apertura; si despues hubo
    // reprogramaciones, el plan entero se mueve con ellas.
    const corrimiento = (proyecto.fecha_objetivo && proyecto.fecha_objetivo_actual)
        ? diasEntre(proyecto.fecha_objetivo, proyecto.fecha_objetivo_actual) : 0;

    const cuantosEnElBloque = new Map();
    for (const e of etapas) cuantosEnElBloque.set(e.bloque, (cuantosEnElBloque.get(e.bloque) || 0) + 1);

    return etapas.map((e) => {
        const base = e.fecha_fin;
        const juntas = cuantosEnElBloque.get(e.bloque) || 1;
        return {
            clave: 'etapa_' + e.orden,
            titulo: e.etapa,
            bloque: e.bloque,
            detalle: e.dias + ' días' + (juntas > 1 ? ' · en paralelo con otros ' + (juntas - 1) : ''),
            fecha: corrimiento ? sumarDias(base, corrimiento) : base,
            calculada: base,
            propia: null,
            editable: null,
            soloAviso: false,
            cumplido: e.estado === 'hecha' || e.estado === 'no_aplica',
            estado: e.estado,
            etapa_id: e.id,
            evaluable: true,
            /* Cuantos dias antes conviene avisar. Treinta fijos servian cuando
               los hitos estaban a meses de distancia, pero un bloque de 7 dias
               -- la solicitud -- entra entero dentro de la ventana, asi que
               todo proyecto nacia en amarillo y el semaforo dejaba de
               distinguir.

               Se avisa en el ultimo TERCIO del tramo, con un tope de 30 dias:
               un tema de 7 avisa con 2 de anticipacion, uno de 45 con 15, y
               los largos con 30. Asi el amarillo significa "esto se viene" y
               no "esto existe". */
            ventana: Math.min(30, Math.max(2, Math.round((e.dias || 0) / 3))),
        };
    }).sort((a, b) => String(a.fecha || '').localeCompare(String(b.fecha || ''))
                   || a.bloque - b.bloque);
}

/**
 * El semaforo. Se calcula, no se carga: un estado que alguien pone a mano
 * dice como se siente el proyecto, no como esta.
 *
 *   rojo     paso una fecha tope sin cumplirse, paso la fecha objetivo, o hay
 *            una decision vencida que lo traba
 *   amarillo un hito vence dentro de los proximos 30 dias, hay una decision
 *            pendiente, o paso el inicio del arte sin que el arte este definido
 *   verde    dentro de plazo y sin hitos vencidos
 *
 * Los proyectos que no estan corriendo -- Solicitud, En pausa, En carpeta,
 * Discontinuado, Cumplido -- no llevan semaforo: 'gris'.
 */
export function semaforoDe(proyecto, hitos = [], decisiones = [], hoy) {
    if (!ESTADOS_ACTIVOS.includes(proyecto.estado)) return { color: 'gris', porque: [] };

    const porque = [];
    let rojo = false, amarillo = false;

    const objetivo = proyecto.fecha_objetivo_actual || proyecto.fecha_objetivo;
    if (objetivo && diasEntre(hoy, objetivo) < 0) {
        rojo = true;
        porque.push('Pasó la fecha objetivo');
    }

    for (const h of hitos) {
        if (!h.fecha || h.cumplido || !h.evaluable) continue;
        const dias = diasEntre(hoy, h.fecha);
        if (dias === null) continue;
        if (dias < 0) {
            if (h.soloAviso) { amarillo = true; porque.push(h.titulo + ': pasó sin cumplirse (cada día corre el lanzamiento)'); }
            else { rojo = true; porque.push(h.titulo + ': venció el ' + h.fecha); }
        } else if (dias <= (h.ventana ?? 30)) {
            amarillo = true;
            porque.push(h.titulo + ': vence en ' + dias + ' día' + (dias === 1 ? '' : 's'));
        }
    }

    for (const d of decisiones) {
        if (d.estado !== 'pendiente') continue;
        if (d.fecha_tope && diasEntre(hoy, d.fecha_tope) < 0) {
            rojo = true;
            porque.push('Decisión vencida: ' + d.que);
        } else {
            amarillo = true;
            porque.push('Decisión pendiente: ' + d.que);
        }
    }

    return { color: rojo ? 'rojo' : amarillo ? 'amarillo' : 'verde', porque };
}

/**
 * Cuando hay que avisarle a Planificacion. Solo en las lineas exigidas: en
 * Bidonera y Alfie no hace falta porque son las menos colapsadas.
 */
export function avisoLinea(proyecto, hoy) {
    if (!LINEAS_EXIGIDAS.includes(proyecto.linea)) return null;
    if (!ESTADOS_ACTIVOS.includes(proyecto.estado)) return null;
    const objetivo = proyecto.fecha_objetivo_actual || proyecto.fecha_objetivo;
    if (!objetivo) return null;
    const desde = sumarMeses(objetivo, -MESES_AVISO_LINEA);
    const dias = diasEntre(hoy, objetivo);
    return { desde, dias, toca: diasEntre(hoy, desde) <= 0 };
}

/** 'YYYY-MM' de una fecha, para detectar dos lanzamientos en el mismo mes. */
export const mesDe = (iso) => (iso ? String(iso).slice(0, 7) : null);
