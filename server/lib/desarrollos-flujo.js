/**
 * El motor de flujo: qué se pregunta y qué camino sale de lo contestado.
 *
 * Claudia dibujó el flujograma el 17/12/2026 y eligió rehacer el motor en vez
 * de mapear las respuestas a los trece caminos que ya existían: "vamos con B".
 *
 * Hasta acá el camino era la ENTRADA -- se elegía Complejo, Estándar o Simple
 * en tres radios y de ahí salía el plan entero. Ahora es el RESULTADO: se
 * contesta un árbol de preguntas y el camino se deduce.
 *
 * Las dos funciones son puras y no tocan la base: reciben el catálogo ya leído
 * y las respuestas, y devuelven qué mostrar y qué camino salió. Van acá y no en
 * la pantalla para que la regla exista una sola vez. La pantalla pregunta al
 * servidor en cada respuesta; es una llamada a una red local y vale más que
 * tener la misma matriz escrita dos veces y que se separen con el tiempo.
 */

/**
 * Respuestas que NO salen del árbol sino de un campo del formulario.
 *
 * `linea_tercerizado` lo manda la pantalla mirando la línea de envasado
 * elegida. Claudia, 18/12/2026: "si la linea es tercerizado necesito que
 * pregunte (...) es como otro bloque que se prende solo si la linea es
 * tercerizado".
 *
 * La alternativa era agregar al árbol una pregunta "¿es tercerizado?", y eso
 * es justo lo que hay que evitar: sería la misma definición en dos lugares,
 * que es como se llegó a que eligiera "maquinaria no" y apareciera que sí.
 *
 * Es una lista cerrada y no "cualquier clave desconocida" a propósito: una
 * pregunta que cuelgue de un padre mal escrito tiene que seguir sin mostrarse
 * nunca, no mostrarse siempre.
 */
export const RESPUESTAS_EXTERNAS = new Set(['linea_tercerizado']);

/**
 * Resuelve el árbol: qué preguntas quedan abiertas y qué respuestas se dan por
 * sentadas. Lo usan `visiblesDe` y `fijadasDe`, que son las dos caras de esto.
 *
 * Una pregunta se abre si no cuelga de nadie, o si su padre está visible Y
 * contestado con alguno de los valores que la abren. Lo primero importa: si se
 * contesta "local", se abre el bloque de fórmula y se contesta, y después se
 * cambia a "importado", las respuestas del bloque siguen guardadas pero el
 * bloque no se muestra ni cuenta. Si solo se mirara la respuesta del padre sin
 * mirar si el padre mismo está visible, una rama abandonada seguiría contando.
 *
 * No se asume que el catálogo venga ordenado por dependencia: se resuelve por
 * pasadas hasta que nada cambia. Con un orden mal cargado el resultado es el
 * mismo, en vez de depender de un ORDER BY.
 *
 * @param {Array}  arbol  filas de des_preguntas del árbol
 * @param {Map}    resp   clave de pregunta -> valor contestado
 * @returns {{visible: Map, fijadas: Map}}
 */
function resolver(arbol, resp) {
    const visible = new Map();
    for (const p of arbol) visible.set(p.clave, !p.abre_si_pregunta);

    /* Las respuestas que el motor da por sentadas (157). Ver `fijada` abajo. */
    const fijadas = new Map();
    const efectiva = (clave) => (fijadas.has(clave) ? fijadas.get(clave) : resp.get(clave));

    /* Un padre "presente": o está visible en el árbol, o es un campo del
       formulario que no vive en el árbol (RESPUESTAS_EXTERNAS). */
    const padrePresente = (padre) =>
        (RESPUESTAS_EXTERNAS.has(padre) && !visible.has(padre)) || visible.get(padre) === true;

    /* La puerta que CIERRA (154), al lado de la que abre. Se lee igual: el
       padre tiene que estar visible y contestado con alguno de esos valores.
       Existe porque `abre_si_pregunta` es uno solo y hay condiciones que son
       un "salvo que": el empaque secundario se pregunta cuando el material es
       nuevo, SALVO que el primario sea flexible. Colgarla del flexible en vez
       de cerrarla dejaba sin preguntar el caso de etiqueta nueva sin primario
       nuevo. */
    /* Las puertas como REGLAS (172), al lado de las columnas. Una pregunta
       puede tener dos motivos distintos para cerrarse o para darse por
       contestada -- el secundario se cierra con un flexible nuevo Y con un
       flexible modificado -- y una columna sola no alcanza. Se cumplen todas
       las condiciones juntas, como en las reglas de los temas; para un "o",
       dos puertas. */
    const puertaCorre = (g) =>
        (g.condiciones || []).length > 0
        && g.condiciones.every((c) => padrePresente(c.pregunta) && efectiva(c.pregunta) === c.valor);

    const puertasDe = (p, tipo) => (p.puertas || []).filter((g) => g.tipo === tipo && g.aplica !== false);

    const cerrada = (p) => {
        if (puertasDe(p, 'cierra').some(puertaCorre)) return true;
        if (!p.cierra_si_pregunta) return false;
        const padre = p.cierra_si_pregunta;
        return padrePresente(padre) && (p.cierra_si_valores || []).includes(efectiva(padre));
    };

    /* La tercera puerta (157): la que no pregunta porque la respuesta ya se
       sabe. La dictó Claudia el 23/12: si el envase primario es rígido, lleva
       etiqueta como secundario, porque si no estaríamos vendiendo un producto
       con envase y sin etiqueta. Preguntarlo dejaba armar ese proyecto
       imposible, y el plan que salía definía un arte que nunca se diseñaba.
       No alcanzaba con cerrarla: una pregunta cerrada no aporta respuesta y
       las dos preguntas que cuelgan de ella --el origen y el tipo de
       secundario-- se cerraban también. Así que la respuesta se FIJA: la
       pregunta no se muestra, pero vale como contestada para todo lo demás.
       La respuesta fijada pisa lo que hubiera guardado de antes, que es el
       punto: un proyecto viejo con "no" contestado pasa a leerse bien. */
    /* Devuelve el valor fijado, o undefined si ninguna puerta fija esta
       pregunta. Las reglas (172) van primero y entre ellas gana la de mayor
       prioridad, que es como se resuelve que un rígido modificado fije el
       primario en "no" y un flexible lo fije en "sí". */
    const fijada = (p) => {
        const reglas = puertasDe(p, 'fija').filter(puertaCorre)
            .sort((a, b) => (b.prioridad || 0) - (a.prioridad || 0));
        if (reglas.length) return reglas[0].valor;
        if (!p.fija_si_pregunta || p.fija_valor === null || p.fija_valor === undefined) return undefined;
        const padre = p.fija_si_pregunta;
        return (padrePresente(padre) && (p.fija_si_valores || []).includes(efectiva(padre)))
            ? p.fija_valor : undefined;
    };

    for (let pasada = 0; pasada < arbol.length + 1; pasada++) {
        let cambio = false;
        for (const p of arbol) {
            /* Una pregunta de raiz tambien se puede cerrar, asi que la puerta
               se mira antes de saltear las que no tienen `abre_si`. */
            if (!p.abre_si_pregunta) {
                const abierta = !cerrada(p);
                if (visible.get(p.clave) !== abierta) { visible.set(p.clave, abierta); cambio = true; }
            } else {
                /* Un padre que no está en el árbol es un campo del formulario
                   (RESPUESTAS_EXTERNAS): no se "muestra", así que se lo toma por
                   presente y lo único que decide es lo que vino contestado. */
                const valorPadre = efectiva(p.abre_si_pregunta);
                const abre = padrePresente(p.abre_si_pregunta)
                    && (p.abre_si_valores || []).includes(valorPadre)
                    && !cerrada(p);
                if (visible.get(p.clave) !== abre) { visible.set(p.clave, abre); cambio = true; }
            }

            /* Se fija sólo lo que de otro modo se preguntaría: una pregunta que
               ni siquiera está abierta no tiene respuesta que dar por sentada. */
            const valor = visible.get(p.clave) === true ? fijada(p) : undefined;
            if (valor !== undefined && fijadas.get(p.clave) !== valor) {
                fijadas.set(p.clave, valor); cambio = true;
            } else if (valor === undefined && fijadas.has(p.clave)) {
                fijadas.delete(p.clave); cambio = true;
            }
        }
        if (!cambio) break;
    }

    return { visible, fijadas };
}

/**
 * Las preguntas que corresponde mostrar. Las de respuesta fijada quedan
 * afuera: no se preguntan, aunque cuenten como contestadas.
 */
export function visiblesDe(arbol, resp) {
    const { visible, fijadas } = resolver(arbol, resp);
    return arbol.filter((p) => visible.get(p.clave) && !fijadas.has(p.clave));
}

/**
 * Las respuestas que el motor da por sentadas, dado lo contestado.
 *
 * Quien arma el plan tiene que sumarlas a lo que contestó la persona: son
 * respuestas que no se preguntan pero sí pesan, y sin ellas las reglas que
 * dependen de ellas no se disparan nunca.
 *
 * @returns {Map} clave de pregunta -> valor fijado
 */
export function fijadasDe(arbol, resp) {
    return resolver(arbol, resp).fijadas;
}

/**
 * El camino que sale de lo contestado.
 *
 * Se evalúan las reglas de mayor a menor prioridad y gana la primera que se
 * cumple entera. Las prioridades que trae la 128 son Complejo 30, Estándar 20 y
 * Simple 10, así que "hay algo nuevo" le gana a cualquier otra lectura: una
 * fórmula nueva es complejo aunque además solo se le cambie el arte.
 *
 * Las condiciones de una regla son un Y. Un O se escribe como dos reglas con el
 * mismo camino; por eso "es simple si es importado" y "es simple si lo fabrica
 * un proveedor externo" son dos filas y no una.
 *
 * Solo se miran las respuestas de preguntas VISIBLES. Sin eso, una rama
 * abandonada decidiría el camino: quien contesta "local", dice que la fórmula
 * es nueva y después se pasa a "importado" tendría un importado clasificado
 * como complejo por una respuesta que ya no se le pregunta.
 *
 * @param {Array} reglas  filas de des_camino_reglas con sus condiciones
 * @param {Map}   resp    respuestas de preguntas visibles
 * @returns {{camino: string|null, regla: string|null}}
 */
export function caminoDe(reglas, resp) {
    const ordenadas = [...reglas].sort(
        (a, b) => (b.prioridad || 0) - (a.prioridad || 0) || String(a.clave).localeCompare(String(b.clave)));

    for (const r of ordenadas) {
        const cond = r.condiciones || [];
        if (!cond.length) continue;
        if (cond.every((c) => resp.get(c.pregunta) === c.valor)) {
            return { camino: r.camino, regla: r.clave };
        }
    }
    return { camino: null, regla: null };
}

/**
 * De las visibles, cuáles están sin contestar.
 *
 * Sirve para dos cosas distintas: decirle a la pantalla qué falta, y saber si
 * el camino que salió es definitivo o puede cambiar con lo que falte. Un
 * proyecto con preguntas sin contestar puede tener camino -- "es importado" lo
 * resuelve con una sola respuesta -- pero no se puede dar por cerrado.
 */
export function faltanDe(visibles, resp) {
    return visibles.filter((p) => !resp.has(p.clave)).map((p) => p.clave);
}

/**
 * El plan: qué ítems entran, dado lo contestado.
 *
 * Cada regla que se cumple entera toca un ítem. Se aplican de menor a mayor
 * prioridad para que la de prioridad más alta sea la última en escribir, y
 * 'no_entra' gana sobre todo lo demás: es lo que permite escribir un "salvo
 * que" sin reescribir las reglas que ya estaban.
 *
 * Las dependencias se podan contra lo que realmente entró. Es lo que hace que
 * funcione la regla que dictó Claudia el 17/12: "si son las existentes entonces
 * esos tiempos de solicitud y arribo de materias primas no corre". El
 * desarrollo de fórmula espera a la solicitud de muestras de MP; si las MP son
 * existentes esa solicitud no entra, y si la dependencia quedara apuntándole,
 * el motor de fechas esperaría a un tema que no existe.
 *
 * @param {Array} items   el catálogo (des_items)
 * @param {Array} reglas  las reglas con sus condiciones
 * @param {Map}   resp    respuestas de preguntas visibles
 * @returns {Array} los ítems del plan, ordenados por tramo
 */
export function itemsDe(items, reglas, resp) {
    const porNombre = new Map(items.map((i) => [i.etapa, i]));
    const dentro = new Map();
    const fuera = new Set();

    const ordenadas = [...reglas].sort(
        (a, b) => (a.prioridad || 0) - (b.prioridad || 0) || String(a.clave).localeCompare(String(b.clave)));

    for (const r of ordenadas) {
        const cond = r.condiciones || [];
        if (!cond.length) continue;
        if (!cond.every((c) => resp.get(c.pregunta) === c.valor)) continue;

        if (r.efecto === 'no_entra') { fuera.add(r.item); continue; }

        const base = porNombre.get(r.item);
        if (!base || base.aplica === false) continue;

        const actual = dentro.get(r.item) || { ...base };
        if (r.efecto === 'dias' && r.dias != null) actual.dias = r.dias;
        if (r.efecto === 'depende' && r.depende_de) actual.depende_de = r.depende_de;
        /* Lo mismo que 'depende', para la relación de a uno (156). Hizo falta
           cuando el arte se partió en dos: la solicitud de muestras arranca
           con el arte, y cuál de los dos arranca depende de si el primario es
           flexible. */
        if (r.efecto === 'empieza_con' && r.empieza_con) actual.empieza_con = r.empieza_con;
        dentro.set(r.item, actual);
    }

    for (const e of fuera) dentro.delete(e);

    const nombres = new Set(dentro.keys());
    for (const it of dentro.values()) {
        if (Array.isArray(it.depende_de)) {
            it.depende_de = it.depende_de.filter((d) => nombres.has(d));
        }
        /* Lo mismo con las relaciones de a uno. Un termina_con o un empieza_con
           que apunta a un tema que no entró no es una dependencia rota: es una
           relación que dejó de tener sentido. */
        for (const k of ['termina_con', 'empieza_con', 'pronto_para']) {
            if (it[k] && !nombres.has(it[k])) it[k] = null;
        }
    }

    return [...dentro.values()].sort(
        (a, b) => (a.bloque - b.bloque) || (a.orden - b.orden) || a.etapa.localeCompare(b.etapa));
}