import type { Metadata } from "next";
import { ModulePlaceholder } from "@/components/ui/module-placeholder";
import { es } from "@/lib/i18n/es-MX";

export const metadata: Metadata = { title: es.modules.movements.title };

export default function Page() {
  return (
    <ModulePlaceholder
      title={es.modules.movements.title}
      description={es.modules.movements.description}
      phase={4}
    />
  );
}
