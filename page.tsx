import { redirect } from "next/navigation";

/** Entry point. Phase 2 will redirect to /iniciar-sesion when there is no session. */
export default function Home() {
  redirect("/panel");
}
