"use client";

import { Suspense, useEffect, useState, type FormEvent } from "react";
import { useRouter, useSearchParams } from "next/navigation";
import type { EmailOtpType } from "@supabase/supabase-js";
import { createSupabaseBrowserClient } from "@/lib/supabase/client";
import { Brand } from "@/components/shell/brand";

const inputClass = "rounded-md border border-line bg-canvas px-3 py-2.5 outline-none focus:ring-2 focus:ring-accent";

function LoginForm() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const inviteRequested = searchParams.get("invitacion") === "1";
  const resetRequested = searchParams.get("actualizar") === "1";
  const code = searchParams.get("code");
  const tokenHash = searchParams.get("token_hash");
  const type = searchParams.get("type") as EmailOtpType | null;
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [message, setMessage] = useState("");
  const [messageType, setMessageType] = useState<"error" | "success">("error");
  const [busy, setBusy] = useState(false);
  const [mode, setMode] = useState<"login" | "set-password">("login");

  useEffect(() => {
    const hash = new URLSearchParams(window.location.hash.replace(/^#/, ""));
    const inviteLink = inviteRequested || searchParams.get("type") === "invite" || hash.get("type") === "invite" || hash.has("access_token");
    const resetLink = resetRequested || hash.get("type") === "recovery";
    if (!inviteLink && !resetLink) return;

    let active = true;
    async function preparePasswordSetup() {
      const supabase = createSupabaseBrowserClient();
      let authError: Error | null = null;

      if (code) {
        const result = await supabase.auth.exchangeCodeForSession(code);
        authError = result.error;
      } else if (tokenHash && type) {
        const result = await supabase.auth.verifyOtp({ token_hash: tokenHash, type });
        authError = result.error;
      } else {
        const result = await supabase.auth.getSession();
        authError = result.error;
      }

      if (!active) return;
      if (authError) {
        setMessageType("error");
        setMessage("El enlace venció o ya se utilizó. Solicita otro enlace para crear tu contraseña.");
        return;
      }

      const { data } = await supabase.auth.getUser();
      if (!active) return;
      if (data.user) {
        setEmail(data.user.email ?? "");
        setMode("set-password");
      } else {
        setMessageType("error");
        setMessage("No pudimos validar el enlace. Abre el enlace más reciente que recibiste por correo.");
      }
    }

    void preparePasswordSetup();
    return () => { active = false; };
  }, [inviteRequested, resetRequested, code, tokenHash, type, searchParams]);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setBusy(true);
    setMessage("");
    setMessageType("error");
    const supabase = createSupabaseBrowserClient();

    if (mode === "set-password") {
      if (password.length < 10) {
        setBusy(false);
        setMessage("Usa una contraseña de al menos 10 caracteres.");
        return;
      }
      if (password !== confirm) {
        setBusy(false);
        setMessage("Las contraseñas no coinciden.");
        return;
      }
      const { error } = await supabase.auth.updateUser({ password });
      setBusy(false);
      if (error) {
        setMessage("No se pudo guardar la contraseña. Solicita un enlace nuevo e inténtalo otra vez.");
        return;
      }
    } else {
      const { error } = await supabase.auth.signInWithPassword({ email, password });
      setBusy(false);
      if (error) {
        setMessage("No pudimos iniciar sesión. Revisa tu correo y contraseña, o solicita un enlace para crear una contraseña.");
        return;
      }
    }

    const requestedNext = searchParams.get("next");
    const safeNext = requestedNext?.startsWith("/") && !requestedNext.startsWith("//") ? requestedNext : "/panel";
    router.replace(safeNext);
    router.refresh();
  }

  async function sendPasswordLink() {
    if (!email.trim()) {
      setMessage("Escribe tu correo para enviarte un enlace para crear tu contraseña.");
      return;
    }
    setBusy(true);
    setMessage("");
    const { error } = await createSupabaseBrowserClient().auth.resetPasswordForEmail(email.trim(), {
      redirectTo: `${window.location.origin}/iniciar-sesion?actualizar=1`,
    });
    setBusy(false);
    setMessageType(error ? "error" : "success");
    setMessage(error
      ? "No pudimos enviar el enlace. Revisa el correo e inténtalo de nuevo."
      : "Te enviamos un enlace al correo. Ábrelo en esta computadora para crear tu contraseña.");
  }

  const settingPassword = mode === "set-password";

  return (
    <main className="flex min-h-dvh items-center justify-center px-4 py-12">
      <section className="w-full max-w-md rounded-xl border border-line bg-surface p-8 shadow-float">
        <div className="mb-8"><Brand /></div>
        <h1 className="text-2xl font-semibold tracking-tight">{settingPassword ? "Crea tu contraseña" : "Iniciar sesión"}</h1>
        <p className="mt-2 text-sm text-muted">{settingPassword ? "Elige una contraseña para terminar de activar tu acceso." : "Accede a la cuenta de tu negocio."}</p>
        <form className="mt-7 flex flex-col gap-5" onSubmit={submit}>
          <label className="flex flex-col gap-2 text-sm font-medium">
            Correo electrónico
            <input className={inputClass} type="email" autoComplete="email" required value={email} onChange={(event) => setEmail(event.target.value)} />
          </label>
          <label className="flex flex-col gap-2 text-sm font-medium">
            {settingPassword ? "Nueva contraseña" : "Contraseña"}
            <input className={inputClass} type="password" autoComplete={settingPassword ? "new-password" : "current-password"} minLength={settingPassword ? 10 : undefined} required value={password} onChange={(event) => setPassword(event.target.value)} />
          </label>
          {settingPassword && (
            <label className="flex flex-col gap-2 text-sm font-medium">
              Confirma la contraseña
              <input className={inputClass} type="password" autoComplete="new-password" minLength={10} required value={confirm} onChange={(event) => setConfirm(event.target.value)} />
            </label>
          )}
          {message && <p role="status" className={`rounded-md p-3 text-sm ${messageType === "success" ? "bg-green-50 text-green-800" : "bg-red-50 text-red-800"}`}>{message}</p>}
          <button disabled={busy} className="rounded-md bg-accent px-4 py-3 text-sm font-semibold text-white hover:opacity-90 disabled:opacity-60">
            {busy ? "Un momento…" : settingPassword ? "Guardar contraseña y entrar" : "Entrar"}
          </button>
        </form>
        {!settingPassword && (
          <button type="button" disabled={busy} onClick={sendPasswordLink} className="mt-4 text-left text-sm font-medium text-accent underline underline-offset-2 disabled:opacity-60">
            No tengo contraseña / olvidé mi contraseña
          </button>
        )}
        {!settingPassword && <p className="mt-5 text-xs leading-5 text-muted">El acceso es por invitación. Si todavía no tienes cuenta, el administrador del negocio debe invitarte.</p>}
      </section>
    </main>
  );
}

export default function LoginPage() {
  return (
    <Suspense fallback={<main className="flex min-h-dvh items-center justify-center px-4 py-12"><p className="text-sm text-muted">Cargando inicio de sesión…</p></main>}>
      <LoginForm />
    </Suspense>
  );
}
