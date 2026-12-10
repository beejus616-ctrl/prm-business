"use client";

import { useEffect, useId, useState } from "react";
import { Icon } from "@/components/ui/icons";
import { es } from "@/lib/i18n/es-MX";
import { Brand } from "./brand";
import { NavLinks } from "./nav-links";
import { SessionNotice } from "./session-notice";

/** Off-canvas navigation for screens narrower than `lg`. */
export function MobileNav() {
  const [open, setOpen] = useState(false);
  const panelId = useId();

  useEffect(() => {
    if (!open) return;
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === "Escape") setOpen(false);
    };
    document.addEventListener("keydown", onKeyDown);
    return () => document.removeEventListener("keydown", onKeyDown);
  }, [open]);

  return (
    <div className="lg:hidden">
      <button
        type="button"
        onClick={() => setOpen(true)}
        aria-expanded={open}
        aria-controls={panelId}
        aria-label={es.nav.open}
        className="flex size-9 items-center justify-center rounded-md text-ink outline-none hover:bg-canvas focus-visible:ring-2 focus-visible:ring-accent"
      >
        <Icon name="menu" width={20} height={20} />
      </button>

      {open ? (
        <div className="fixed inset-0 z-40">
          <button
            type="button"
            aria-label={es.nav.close}
            tabIndex={-1}
            onClick={() => setOpen(false)}
            className="absolute inset-0 bg-ink/40"
          />
          <div
            id={panelId}
            role="dialog"
            aria-modal="true"
            aria-label={es.nav.main}
            className="absolute inset-y-0 left-0 flex w-72 max-w-[85vw] flex-col gap-6 bg-surface p-4 shadow-float"
          >
            <div className="flex items-center justify-between px-1 pt-1">
              <Brand />
              <button
                type="button"
                onClick={() => setOpen(false)}
                aria-label={es.nav.close}
                className="flex size-9 items-center justify-center rounded-md text-muted outline-none hover:bg-canvas focus-visible:ring-2 focus-visible:ring-accent"
              >
                <Icon name="close" width={20} height={20} />
              </button>
            </div>
            <div className="flex-1 overflow-y-auto">
              <NavLinks onNavigate={() => setOpen(false)} />
            </div>
            <SessionNotice />
          </div>
        </div>
      ) : null}
    </div>
  );
}
