import { NextResponse } from "next/server";

export const dynamic = "force-dynamic";

/** Liveness probe for uptime monitors / Vercel checks. Exposes no configuration. */
export function GET() {
  return NextResponse.json({ status: "ok", service: "prm-business" });
}
