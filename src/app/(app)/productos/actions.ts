"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";
import { getCompanyContext } from "@/lib/supabase/company";

const productSchema = z.object({
  name: z.string().trim().min(1).max(200),
  sku: z.string().trim().min(1).max(64),
  unit: z.string().trim().min(1).max(20),
  purchase_price: z.coerce.number().finite().min(0),
  sale_price: z.coerce.number().finite().min(0),
  min_stock: z.coerce.number().finite().min(0),
});

export async function createProduct(formData: FormData) {
  const parsed = productSchema.safeParse(Object.fromEntries(formData));
  if (!parsed.success) redirect("/productos?error=datos");

  const { supabase, companyId, role } = await getCompanyContext();
  if (!companyId || !["owner", "admin"].includes(role ?? "")) redirect("/productos?error=sin-negocio");

  const { error } = await supabase.from("products").insert({
    company_id: companyId,
    ...parsed.data,
  });
  revalidatePath("/productos");
  if (error) redirect("/productos?error=guardar");
  redirect("/productos?guardado=1");
}

export async function archiveProduct(formData: FormData) {
  const id = String(formData.get("id") ?? "");
  if (!z.string().uuid().safeParse(id).success) redirect("/productos?error=datos");
  const { supabase, companyId, role } = await getCompanyContext();
  if (!companyId || !["owner", "admin"].includes(role ?? "")) redirect("/productos?error=sin-negocio");

  const { error } = await supabase.from("products").update({ is_active: false }).eq("id", id).eq("company_id", companyId);
  revalidatePath("/productos");
  if (error) redirect("/productos?error=guardar");
  redirect("/productos?archivado=1");
}
