import type { Metadata } from "next";
import { ModulePlaceholder } from "@/components/ui/module-placeholder";
import { es } from "@/lib/i18n/es-MX";

export const metadata: Metadata = { title: es.modules.settings.title };

export default function Page() {
  return (
    <ModulePlaceholder
      title={es.modules.settings.title}
      description={es.modules.settings.description}
      phase={2}
    />
  );
}
