import type { Metadata } from "next";
import Link from "next/link";
import { PageHeader } from "@/components/ui/page-header";
import { getCompanyContext } from "@/lib/supabase/company";
import { formatCurrency, formatDateTime, formatQuantity } from "@/lib/format";

export const metadata: Metadata = { title: "Panel" };

type ProductSummary = { id: string; current_stock: number | string; min_stock: number | string; purchase_price: number | string; is_active: boolean };
type MovementSummary = { id: string; product_id: string; type: string; quantity: number | string; created_at: string };
type ProductName = { id: string; name: string };

export default async function DashboardPage() {
  const { supabase, companyId } = await getCompanyContext();
  if (!companyId) return <div className="flex flex-col gap-6"><PageHeader title="Panel" description="Resumen del inventario de tu negocio."/><section className="rounded-lg border border-line bg-surface p-6"><h2 className="font-semibold">Tu cuenta aún no tiene un negocio asociado</h2><p className="mt-2 text-sm text-muted">Cuando habilitemos tu usuario propietario, aquí verás el inventario y la actividad real.</p></section></div>;

  const [{ data: products }, { data: movements }, { data: allProducts }] = await Promise.all([
    supabase.from("products").select("id,current_stock,min_stock,purchase_price,is_active").eq("company_id", companyId).eq("is_active", true),
    supabase.from("inventory_movements").select("id,product_id,type,quantity,created_at").eq("company_id", companyId).order("created_at", { ascending: false }).limit(8),
    supabase.from("products").select("id,name").eq("company_id", companyId),
  ]);

  const active = (products ?? []) as ProductSummary[];
  const recentMovements = (movements ?? []) as MovementSummary[];
  const productNames = new Map(((allProducts ?? []) as ProductName[]).map((product) => [product.id, product.name]));
  const lowStock = active.filter((p) => Number(p.current_stock) <= Number(p.min_stock));
  const inventoryValue = active.reduce((sum, p) => sum + Number(p.current_stock) * Number(p.purchase_price), 0);
  const metrics = [
    ["Productos", String(active.length)],
    ["Stock bajo", String(lowStock.length)],
    ["Agotados", String(active.filter((p) => Number(p.current_stock) === 0).length)],
    ["Valor al costo", formatCurrency(inventoryValue)],
  ];

  return <div className="flex flex-col gap-8">
    <PageHeader title="Panel" description="Resumen actualizado del inventario de tu negocio."/>
    <section aria-label="Resumen del inventario"><dl className="grid grid-cols-2 divide-y divide-line overflow-hidden rounded-lg border border-line bg-surface lg:grid-cols-4 lg:divide-x lg:divide-y-0">{metrics.map(([label,value])=><div key={label} className="flex flex-col gap-2 p-5"><dt className="text-sm text-muted">{label}</dt><dd className="text-2xl font-semibold tabular-nums tracking-tight text-subtle">{value}</dd></div>)}</dl></section>
    <section className="overflow-hidden rounded-lg border border-line bg-surface"><div className="flex items-center justify-between border-b border-line px-5 py-3"><h2 className="text-sm font-semibold">Movimientos recientes</h2><Link href="/movimientos" className="text-xs text-accent underline">Ver historial</Link></div>{!recentMovements.length?<p className="px-5 py-10 text-center text-sm text-muted">Aún no hay movimientos registrados.</p>:<div className="divide-y divide-line">{recentMovements.map((m)=><div key={m.id} className="flex flex-wrap items-center justify-between gap-2 px-5 py-3 text-sm"><span><strong className="font-medium">{productNames.get(m.product_id)??"Producto"}</strong><span className="ml-2 text-xs text-muted">{({entry:"Entrada",exit:"Salida",return:"Devolución",adjustment:"Ajuste"} as Record<string,string>)[m.type]??m.type}</span></span><span className="tabular-nums">{formatQuantity(Number(m.quantity))}</span><time className="text-xs text-muted">{formatDateTime(m.created_at)}</time></div>)}</div>}</section>
    <div className="flex gap-3"><Link href="/productos" className="rounded-md border border-line bg-surface px-4 py-2 text-sm font-medium">Ver productos</Link><Link href="/movimientos" className="rounded-md bg-accent px-4 py-2 text-sm font-medium text-white">Registrar movimiento</Link></div>
  </div>;
}
