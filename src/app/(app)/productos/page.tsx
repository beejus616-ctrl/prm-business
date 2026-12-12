import type { Metadata } from "next";
import { ModulePlaceholder } from "@/components/ui/module-placeholder";
import { es } from "@/lib/i18n/es-MX";

export const metadata: Metadata = { title: es.modules.products.title };

export default function Page() {
  return (
    <ModulePlaceholder
      title={es.modules.products.title}
      description={es.modules.products.description}
      phase={3}
    />
  );
}
