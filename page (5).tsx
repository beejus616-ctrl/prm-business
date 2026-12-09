import type { Metadata } from "next";
import { ModulePlaceholder } from "@/components/ui/module-placeholder";
import { es } from "@/lib/i18n/es-MX";

export const metadata: Metadata = { title: es.modules.suppliers.title };

export default function Page() {
  return (
    <ModulePlaceholder
      title={es.modules.suppliers.title}
      description={es.modules.suppliers.description}
      phase={5}
    />
  );
}
