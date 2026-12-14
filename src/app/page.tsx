"use client";

import { useEffect } from "react";
import { useRouter } from "next/navigation";

export default function Home() {
  const router = useRouter();

  useEffect(() => {
    const query = new URLSearchParams(window.location.search);
    const hashParams = new URLSearchParams(window.location.hash.replace(/^#/, ""));
    const hasAuthToken = hashParams.has("access_token") || hashParams.has("refresh_token");
    const isInvite = query.has("code")
      || query.get("type") === "invite"
      || query.has("token_hash")
      || hashParams.get("type") === "invite"
      || hasAuthToken;

    if (isInvite) {
      query.set("invitacion", "1");
      router.replace(`/iniciar-sesion?${query.toString()}${window.location.hash}`);
      return;
    }

    router.replace("/panel");
  }, [router]);

  return <main className="flex min-h-dvh items-center justify-center text-sm text-muted">Abriendo PRM Business…</main>;
}
