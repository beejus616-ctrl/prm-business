"use client";

import { useRouter } from "next/navigation";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";

export function SessionNotice() {
  const router = useRouter();
  async function signOut() {
    await createSupabaseBrowserClient().auth.signOut();
    router.replace("/iniciar-sesion");
    router.refresh();
  }

  return (
    <div className="rounded-md border border-line bg-canvas p-3">
      <p className="text-xs font-semibold text-ink">Sesión de PRM Business</p>
      <button type="button" onClick={signOut} className="mt-2 text-xs font-medium text-accent underline underline-offset-2">
        Cerrar sesión
      </button>
    </div>
  );
}
