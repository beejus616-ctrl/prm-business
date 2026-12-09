import type { Metadata } from "next";
import { ModulePlaceholder } from "@/components/ui/module-placeholder";
import { es } from "@/lib/i18n/es-MX";

export const metadata: Metadata = { title: es.modules.reports.title };

export default function Page() {
  return (
    <ModulePlaceholder
      title={es.modules.reports.title}
      description={es.modules.reports.description}
      phase={6}
    />
  );
}
