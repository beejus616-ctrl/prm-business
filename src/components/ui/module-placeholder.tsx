import { PageHeader } from "@/components/ui/page-header";
import { es } from "@/lib/i18n/es-MX";

/**
 * Honest "not built yet" screen for modules scheduled in later phases.
 * It shows no sample data on purpose.
 */
export function ModulePlaceholder({
  title,
  description,
  phase,
}: {
  title: string;
  description: string;
  phase: number;
}) {
  return (
    <div className="flex flex-col gap-8">
      <PageHeader title={title} description={description} />
      <section className="rounded-lg border border-dashed border-line-strong bg-surface px-6 py-16 text-center">
        <p className="text-sm font-medium text-ink">{es.modules.availableIn(phase)}</p>
        <p className="mx-auto mt-1 max-w-sm text-sm text-muted">{description}</p>
      </section>
    </div>
  );
}
