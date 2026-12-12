import { es } from "@/lib/i18n/es-MX";

export type NavIcon = "dashboard" | "products" | "movements" | "suppliers" | "reports" | "settings";

export interface NavItem {
  href: string;
  label: string;
  icon: NavIcon;
}

export const NAV_ITEMS: readonly NavItem[] = [
  { href: "/panel", label: es.nav.dashboard, icon: "dashboard" },
  { href: "/productos", label: es.nav.products, icon: "products" },
  { href: "/movimientos", label: es.nav.movements, icon: "movements" },
  { href: "/proveedores", label: es.nav.suppliers, icon: "suppliers" },
  { href: "/reportes", label: es.nav.reports, icon: "reports" },
  { href: "/configuracion", label: es.nav.settings, icon: "settings" },
] as const;
