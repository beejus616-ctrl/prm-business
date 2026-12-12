import { es } from "@/lib/i18n/es-MX";

/** Honest placeholder until Phase 2 adds authentication. Shows no fake user. */
export function SessionNotice() {
  return (
    <div className="rounded-md border border-line bg-canvas p-3">
      <p className="text-xs font-semibold text-ink">{es.shell.sessionTitle}</p>
      <p className="mt-1 text-xs leading-relaxed text-muted">{es.shell.sessionBody}</p>
    </div>
  );
}
