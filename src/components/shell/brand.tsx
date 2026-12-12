import Link from "next/link";
import { es } from "@/lib/i18n/es-MX";

export function Brand() {
  return (
    <Link
      href="/panel"
      className="flex items-center gap-2.5 rounded-md outline-none focus-visible:ring-2 focus-visible:ring-accent focus-visible:ring-offset-2"
    >
      <span
        aria-hidden="true"
        className="flex size-8 items-center justify-center rounded-md bg-accent text-[13px] font-bold tracking-tight text-white"
      >
        {es.brand.short}
      </span>
      <span className="text-[15px] font-semibold tracking-tight text-ink">{es.brand.name}</span>
    </Link>
  );
}
