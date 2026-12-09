import type { Metadata } from "next";
import { PageHeader } from "@/components/ui/page-header";
import { es } from "@/lib/i18n/es-MX";

export const metadata: Metadata = { title: es.dashboard.title };

const METRICS = [
  es.dashboard.metrics.totalProducts,
  es.dashboard.metrics.lowStock,
  es.dashboard.metrics.outOfStock,
  es.dashboard.metrics.inventoryValue,
] as const;

/**
 * Phase 0 shell. Values are deliberately blank: there is no data source yet and
 * the product rule is "no fake data as a substitute for real functionality".
 */
export default function DashboardPage() {
  return (
    <div className="flex flex-col gap-8">
      <PageHeader title={es.dashboard.title} description={es.dashboard.description} />

      <section aria-label={es.dashboard.title}>
        <dl className="grid grid-cols-2 divide-y divide-line overflow-hidden rounded-lg border border-line bg-surface lg:grid-cols-4 lg:divide-x lg:divide-y-0">
          {METRICS.map((label) => (
            <div key={label} className="flex flex-col gap-2 p-5">
              <dt className="text-sm text-muted">{label}</dt>
              <dd className="text-2xl font-semibold tabular-nums tracking-tight text-subtle">
                <span aria-hidden="true">—</span>
                <span className="sr-only">{es.dashboard.noData}</span>
              </dd>
            </div>
          ))}
        </dl>
        <p className="mt-3 text-xs text-muted">{es.dashboard.notConnected}</p>
      </section>

      <section className="rounded-lg border border-line bg-surface">
        <h2 className="border-b border-line px-5 py-3 text-sm font-semibold text-ink">
          {es.dashboard.recentMovements}
        </h2>
        <p className="px-5 py-10 text-center text-sm text-muted">
          {es.dashboard.recentMovementsEmpty}
        </p>
      </section>
    </div>
  );
}
