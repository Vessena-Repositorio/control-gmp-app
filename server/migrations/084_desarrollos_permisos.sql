-- ============================================================================
-- Quien entra a Desarrollos e Innovaciones
-- ============================================================================
--
-- Todo recurso nuevo nace cerrado: la 083 creo las tablas y el modulo, pero
-- sin una fila en usuario_recursos la pagina rebota con 403 y el portal ni
-- muestra la tarjeta. Asi tiene que ser -- un permiso no puede fallar hacia el
-- lado abierto -- pero hay que darlo.
--
-- Arranca con las dos que llevan el proceso: Calidad y la Lider de Desarrollo,
-- que son quienes clasifican, fijan la fecha objetivo y cargan los
-- entregables. El resto del Comite se agrega cuando Claudia diga con que rol
-- entra cada uno: Comercial y Finanzas aprueban pero no ejecutan, y
-- Planificacion y Operaciones solo necesitan mirar la carga por linea.
--
-- Los roles de la app (administrador, operador, vista...) son los del portal y
-- no tienen nada que ver con los roles del PROCESO que guarda des_roles: uno
-- dice que puede tocar en la pantalla, el otro quien ejecuta cada entregable.

INSERT INTO usuario_recursos (usuario_id, recurso, rol)
SELECT u.id, r.recurso, r.rol
FROM (VALUES
    ('claudia.barlocco@vessena.com.uy', 'desarrollos', 'administrador'),
    ('gloria.nunez@vessena.com.uy',     'desarrollos', 'administrador')
) AS r(usuario, recurso, rol)
JOIN usuarios u ON lower(u.usuario) = r.usuario
ON CONFLICT (usuario_id, recurso) DO UPDATE SET rol = EXCLUDED.rol;
