import { Brand } from "./brand";
import { NavLinks } from "./nav-links";
import { SessionNotice } from "./session-notice";

export function Sidebar() {
  return (
    <aside className="sticky top-0 hidden h-dvh flex-col gap-6 border-r border-line bg-surface p-4 lg:flex">
      <div className="px-1 pt-1">
        <Brand />
      </div>
      <div className="flex-1 overflow-y-auto">
        <NavLinks />
      </div>
      <SessionNotice />
    </aside>
  );
}
