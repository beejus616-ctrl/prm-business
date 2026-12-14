"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";
import { getCompanyContext } from "@/lib/supabase/company";

const schema = z.object({
  product_id: z.string().uuid(),
  type: z.enum(["entry", "exit", "return"]),
  quantity: z.coerce.number().finite().positive().max(999999999),
  reason: z.string().trim().max(500).optional(),
});

export async function recordMovement(formData: FormData) {
  const parsed = schema.safeParse(Object.fromEntries(formData));
  if (!parsed.success) redirect("/movimientos?error=datos");
  const { supabase, companyId } = await getCompanyContext();
  if (!companyId) redirect("/movimientos?error=sin-negocio");

  const { error } = await supabase.rpc("record_movement", {
    p_company_id: companyId,
    p_product_id: parsed.data.product_id,
    p_type: parsed.data.type,
    p_quantity: parsed.data.quantity,
    p_reason: parsed.data.reason || null,
    p_supplier_id: null,
    p_unit_cost: null,
    p_reference: null,
  });
  revalidatePath("/movimientos");
  revalidatePath("/productos");
  revalidatePath("/panel");
  if (error) redirect("/movimientos?error=guardar");
  redirect("/movimientos?guardado=1");
}
