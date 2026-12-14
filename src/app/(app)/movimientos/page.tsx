import type { Metadata } from "next";
import Link from "next/link";
import { PageHeader } from "@/components/ui/page-header";
import { getCompanyContext } from "@/lib/supabase/company";
import { formatDateTime, formatQuantity } from "@/lib/format";
import { recordMovement } from "./actions";

export const metadata: Metadata = { title: "Movimientos" };
type ProductOption = { id: string; name: string; sku: string; current_stock: number | string; unit: string };
type MovementRow = { id: string; product_id: string; type: string; quantity: number | string; stock_before: number | string; stock_after: number | string; reason: string | null; created_at: string };
type ProductName = { id: string; name: string };
const inputClass = "w-full rounded-md border border-line bg-canvas px-3 py-2 text-sm outline-none focus:ring-2 focus:ring-accent";

export default async function MovementsPage({ searchParams }: { searchParams: Promise<Record<string,string|string[]|undefined>> }) {
  const params = await searchParams;
  const { supabase, companyId } = await getCompanyContext();
  if (!companyId) return <section className="rounded-lg border border-line bg-surface p-6"><PageHeader title="Movimientos" description="Registra entradas y salidas de inventario."/><p className="mt-4 text-sm text-muted">Esta pantalla estará lista cuando tu usuario quede asociado a un negocio.</p></section>;

  const [{ data: products }, { data: movements }, { data: allProducts }] = await Promise.all([
    supabase.from("products").select("id,name,sku,current_stock,unit").eq("company_id", companyId).eq("is_active", true).order("name"),
    supabase.from("inventory_movements").select("id,product_id,type,quantity,stock_before,stock_after,reason,created_at").eq("company_id", companyId).order("created_at", { ascending: false }).limit(50),
    supabase.from("products").select("id,name").eq("company_id", companyId),
  ]);
  const productOptions = (products ?? []) as ProductOption[];
  const movementRows = (movements ?? []) as MovementRow[];
  const productNames = new Map(((allProducts ?? []) as ProductName[]).map((product) => [product.id, product.name]));

  return <div className="flex flex-col gap-7">
    <PageHeader title="Movimientos" description="Cada entrada o salida actualiza existencias y queda registrada en el historial."/>
    {params.error&&<p role="alert" className="rounded-md bg-red-50 p-3 text-sm text-red-800">No se registró el movimiento. Revisa el producto y las existencias disponibles.</p>}
    {params.guardado&&<p className="rounded-md bg-emerald-50 p-3 text-sm text-emerald-800">Movimiento registrado.</p>}
    <section className="rounded-lg border border-line bg-surface p-5">
      <h2 className="font-semibold">Registrar movimiento</h2>
      {!productOptions.length ? <p className="mt-3 text-sm text-muted">Primero <Link className="underline" href="/productos">agrega un producto</Link>.</p> : <form action={recordMovement} className="mt-4 grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <label className="grid gap-1 text-sm">Producto<select className={inputClass} name="product_id" required>{productOptions.map((p)=><option key={p.id} value={p.id}>{p.name} · {p.sku} (hay {formatQuantity(Number(p.current_stock))} {p.unit})</option>)}</select></label>
        <label className="grid gap-1 text-sm">Tipo<select className={inputClass} name="type"><option value="entry">Entrada</option><option value="exit">Salida</option><option value="return">Devolución</option></select></label>
        <label className="grid gap-1 text-sm">Cantidad<input className={inputClass} name="quantity" type="number" min="0.001" step="0.001" required/></label>
        <label className="grid gap-1 text-sm">Motivo (opcional)<input className={inputClass} name="reason" maxLength={500}/></label>
        <div className="sm:col-span-2 lg:col-span-4"><button className="rounded-md bg-accent px-4 py-2.5 text-sm font-semibold text-white">Registrar</button></div>
      </form>}
    </section>
    <section className="overflow-hidden rounded-lg border border-line bg-surface">
      <div className="border-b border-line px-5 py-4"><h2 className="font-semibold">Historial reciente</h2></div>
      {!movementRows.length ? <p className="p-8 text-center text-sm text-muted">Aún no hay movimientos.</p> : <div className="overflow-x-auto"><table className="w-full text-left text-sm"><thead className="bg-canvas text-xs text-muted"><tr>{["Fecha","Producto","Tipo","Cambio","Antes","Después","Motivo"].map((h)=><th key={h} className="px-4 py-3 font-medium">{h}</th>)}</tr></thead><tbody className="divide-y divide-line">{movementRows.map((m)=><tr key={m.id}><td className="whitespace-nowrap px-4 py-3">{formatDateTime(m.created_at)}</td><td className="px-4 py-3">{productNames.get(m.product_id) ?? "Producto"}</td><td className="px-4 py-3">{({entry:"Entrada",exit:"Salida",return:"Devolución",adjustment:"Ajuste"} as Record<string,string>)[m.type] ?? m.type}</td><td className="px-4 py-3 tabular-nums">{formatQuantity(Number(m.quantity))}</td><td className="px-4 py-3 tabular-nums">{formatQuantity(Number(m.stock_before))}</td><td className="px-4 py-3 tabular-nums">{formatQuantity(Number(m.stock_after))}</td><td className="px-4 py-3 text-muted">{m.reason||"—"}</td></tr>)}</tbody></table></div>}
    </section>
  </div>;
}
