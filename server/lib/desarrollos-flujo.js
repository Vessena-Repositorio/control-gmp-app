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
 * Las preguntas que corresponde mostrar, dado lo contestado hasta ahora.
 *
 * Una pregunta se muestra si no cuelga de nadie, o si su padre está visible Y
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
 * @returns {Array} las filas visibles, en el orden en que vinieron
 */
export function visiblesDe(arbol, resp) {
    const visible = new Map();
    for (const p of arbol) visible.set(p.clave, !p.abre_si_pregunta);

    for (let pasada = 0; pasada < arbol.length + 1; pasada++) {
        let cambio = false;
        for (const p of arbol) {
            if (!p.abre_si_pregunta) continue;
            const padreVisible = visible.get(p.abre_si_pregunta) === true;
            const valorPadre = resp.get(p.abre_si_pregunta);
            const abre = padreVisible && (p.abre_si_valores || []).includes(valorPadre);
            if (visible.get(p.clave) !== abre) { visible.set(p.clave, abre); cambio = true; }
        }
        if (!cambio) break;
    }

    return arbol.filter((p) => visible.get(p.clave));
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
