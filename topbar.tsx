import { MobileNav } from "./mobile-nav";
import { Brand } from "./brand";

/** Mobile-only top bar (the sidebar covers desktop). */
export function Topbar() {
  return (
    <header className="sticky top-0 z-30 flex h-14 items-center gap-3 border-b border-line bg-surface px-4 lg:hidden">
      <MobileNav />
      <Brand />
    </header>
  );
}
