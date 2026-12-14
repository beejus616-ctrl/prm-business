import type { Metadata } from "next";
import Link from "next/link";
import { archiveProduct, createProduct } from "./actions";
import { PageHeader } from "@/components/ui/page-header";
import { getCompanyContext } from "@/lib/supabase/company";
import { formatCurrency, formatQuantity } from "@/lib/format";

export const metadata: Metadata = { title: "Productos" };
type ProductRow = { id: string; name: string; sku: string; unit: string; purchase_price: number | string; sale_price: number | string; current_stock: number | string; min_stock: number | string; is_active: boolean };

const inputClass = "w-full rounded-md border border-line bg-canvas px-3 py-2 text-sm outline-none focus:ring-2 focus:ring-accent";

export default async function ProductsPage({ searchParams }: { searchParams: Promise<Record<string, string | string[] | undefined>> }) {
  const params = await searchParams;
  const { supabase, companyId, role } = await getCompanyContext();
  const canManage = ["owner", "admin"].includes(role ?? "");
  const { data: products } = companyId
    ? await supabase.from("products").select("id,name,sku,unit,purchase_price,sale_price,current_stock,min_stock,is_active").eq("company_id", companyId).order("name")
    : { data: [] };
  const productRows = (products ?? []) as ProductRow[];

  if (!companyId) return <section className="rounded-lg border border-line bg-surface p-6"><PageHeader title="Productos" description="El catálogo aparecerá aquí cuando tu cuenta esté asociada a un negocio." /><p className="mt-4 text-sm text-muted">Estamos preparando la cuenta propietaria. No tienes que cargar datos todavía.</p></section>;

  return <div className="flex flex-col gap-7">
    <PageHeader title="Productos" description="Administra el catálogo, precios y niveles mínimos de inventario." />
    {params.error && <p role="alert" className="rounded-md bg-red-50 p-3 text-sm text-red-800">{params.error === "guardar" ? "No se pudo guardar. Revisa si el SKU ya existe." : "No se pudo completar la operación."}</p>}
    {params.guardado && <p className="rounded-md bg-emerald-50 p-3 text-sm text-emerald-800">Producto guardado.</p>}
    {params.archivado && <p className="rounded-md bg-emerald-50 p-3 text-sm text-emerald-800">Producto archivado.</p>}
    {canManage && <details className="rounded-lg border border-line bg-surface p-5">
      <summary className="cursor-pointer font-semibold">Agregar producto</summary>
      <form action={createProduct} className="mt-5 grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        <label className="grid gap-1 text-sm">Nombre<input className={inputClass} name="name" required maxLength={200} /></label>
        <label className="grid gap-1 text-sm">SKU / código<input className={inputClass} name="sku" required maxLength={64} /></label>
        <label className="grid gap-1 text-sm">Unidad<input className={inputClass} name="unit" defaultValue="pza" required maxLength={20} /></label>
        <label className="grid gap-1 text-sm">Costo de compra<input className={inputClass} name="purchase_price" type="number" min="0" step="0.0001" defaultValue="0" required /></label>
        <label className="grid gap-1 text-sm">Precio de venta<input className={inputClass} name="sale_price" type="number" min="0" step="0.0001" defaultValue="0" required /></label>
        <label className="grid gap-1 text-sm">Avisar cuando queden<input className={inputClass} name="min_stock" type="number" min="0" step="0.001" defaultValue="0" required /></label>
        <div className="sm:col-span-2 lg:col-span-3"><button className="rounded-md bg-accent px-4 py-2.5 text-sm font-semibold text-white">Guardar producto</button></div>
      </form>
    </details>}
    <section className="overflow-hidden rounded-lg border border-line bg-surface">
      <div className="border-b border-line px-5 py-4"><h2 className="font-semibold">Catálogo</h2><p className="mt-1 text-xs text-muted">{productRows.length} productos</p></div>
      {!productRows.length ? <p className="p-8 text-center text-sm text-muted">Todavía no hay productos. Agrega el primero arriba.</p> : <div className="overflow-x-auto"><table className="w-full text-left text-sm"><thead className="bg-canvas text-xs text-muted"><tr>{["Producto","SKU","Existencia","Mínimo","Costo","Venta",""].map((h,i)=><th key={i} className="px-4 py-3 font-medium">{h}</th>)}</tr></thead><tbody className="divide-y divide-line">{productRows.map((p)=><tr key={p.id} className={!p.is_active?"opacity-50":""}><td className="px-4 py-3 font-medium">{p.name}<span className="ml-2 text-xs text-muted">{p.unit}</span>{!p.is_active&&<span className="ml-2 text-xs">Archivado</span>}</td><td className="px-4 py-3 text-muted">{p.sku}</td><td className="px-4 py-3 tabular-nums">{formatQuantity(Number(p.current_stock))}</td><td className="px-4 py-3 tabular-nums">{formatQuantity(Number(p.min_stock))}</td><td className="px-4 py-3 tabular-nums">{formatCurrency(Number(p.purchase_price))}</td><td className="px-4 py-3 tabular-nums">{formatCurrency(Number(p.sale_price))}</td><td className="px-4 py-3">{canManage&&p.is_active&&<form action={archiveProduct}><input type="hidden" name="id" value={p.id}/><button className="text-xs text-muted underline">Archivar</button></form>}</td></tr>)}</tbody></table></div>}
    </section>
    <p className="text-xs text-muted">El inventario inicial se registra como una entrada en <Link className="underline" href="/movimientos">Movimientos</Link>; nunca se modifica directamente.</p>
  </div>;
}
