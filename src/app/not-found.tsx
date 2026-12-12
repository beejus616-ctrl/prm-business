import Link from "next/link";
import { es } from "@/lib/i18n/es-MX";

export default function NotFound() {
  return (
    <main className="flex min-h-dvh flex-col items-center justify-center gap-3 px-6 text-center">
      <h1 className="text-2xl font-semibold tracking-tight">{es.errors.notFoundTitle}</h1>
      <p className="max-w-sm text-sm text-muted">{es.errors.notFoundBody}</p>
      <Link
        href="/panel"
        className="mt-2 rounded-md bg-accent px-4 py-2 text-sm font-medium text-white outline-none hover:bg-accent-hover focus-visible:ring-2 focus-visible:ring-accent focus-visible:ring-offset-2"
      >
        {es.errors.backToDashboard}
      </Link>
    </main>
  );
}
