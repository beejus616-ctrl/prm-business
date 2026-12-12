/**
 * Spanish (Mexico) UI copy: the primary language of PRM Business.
 * Keep strings here (not inline in components) so a second locale can be added
 * later without touching component code.
 */
export const es = {
  brand: { name: "PRM Business", short: "PRM" },
  nav: {
    dashboard: "Panel",
    products: "Productos",
    movements: "Movimientos",
    suppliers: "Proveedores",
    reports: "Reportes",
    settings: "Configuración",
    main: "Navegación principal",
    open: "Abrir menú",
    close: "Cerrar menú",
    skip: "Saltar al contenido",
  },
  shell: {
    sessionTitle: "Sin sesión iniciada",
    sessionBody: "La autenticación y los permisos por rol llegan en la Fase 2.",
  },
  dashboard: {
    title: "Panel",
    description: "Resumen del inventario de tu negocio.",
    metrics: {
      totalProducts: "Productos",
      lowStock: "Stock bajo",
      outOfStock: "Agotados",
      inventoryValue: "Valor estimado del inventario",
    },
    noData: "Sin datos",
    recentMovements: "Movimientos recientes",
    recentMovementsEmpty: "Aún no hay movimientos registrados.",
    notConnected: "Las cifras se conectarán a la base de datos al construir los módulos de inventario.",
  },
  modules: {
    availableIn: (phase: number) => `Disponible en la Fase ${phase}`,
    products: {
      title: "Productos",
      description: "Catálogo, precios, existencias y niveles mínimos.",
    },
    movements: {
      title: "Movimientos",
      description: "Entradas, salidas, ajustes y devoluciones con historial auditable.",
    },
    suppliers: {
      title: "Proveedores",
      description: "Datos de contacto, productos suministrados e historial.",
    },
    reports: {
      title: "Reportes",
      description: "Valoración de inventario, niveles de stock y stock bajo.",
    },
    settings: {
      title: "Configuración",
      description: "Datos del negocio, usuarios y permisos.",
    },
  },
  errors: {
    title: "Algo salió mal",
    body: "Ocurrió un error inesperado. Puedes intentarlo de nuevo.",
    retry: "Reintentar",
    notFoundTitle: "Página no encontrada",
    notFoundBody: "La página que buscas no existe o fue movida.",
    backToDashboard: "Volver al panel",
  },
} as const;
