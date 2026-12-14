import "server-only";
import { createSupabaseServerClient } from "@/lib/supabase/server";

export async function getCompanyContext() {
  const supabase = await createSupabaseServerClient();
  const { data: { user } } = await supabase.auth.getUser();
  if (!user) return { supabase, user: null, companyId: null, role: null };

  const { data: membership } = await supabase
    .from("company_members")
    .select("company_id, role")
    .eq("user_id", user.id)
    .order("created_at", { ascending: true })
    .limit(1)
    .maybeSingle();

  return {
    supabase,
    user,
    companyId: membership?.company_id ?? null,
    role: membership?.role ?? null,
  };
}
