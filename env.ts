import { z } from "zod";

/**
 * Validated public environment. Read lazily (inside a function) so the app
 * shell builds and runs before Supabase is configured. Values are never logged.
 *
 * NOTE: Next.js only inlines NEXT_PUBLIC_* variables referenced statically as
 * `process.env.NEXT_PUBLIC_X`, so each one is listed explicitly below.
 */
const publicEnvSchema = z.object({
  NEXT_PUBLIC_APP_URL: z.string().url(),
  NEXT_PUBLIC_SUPABASE_URL: z.string().url(),
  NEXT_PUBLIC_SUPABASE_ANON_KEY: z.string().min(1),
});

export type PublicEnv = z.infer<typeof publicEnvSchema>;

export function getPublicEnv(): PublicEnv {
  const parsed = publicEnvSchema.safeParse({
    NEXT_PUBLIC_APP_URL: process.env.NEXT_PUBLIC_APP_URL || "http://localhost:3000",
    NEXT_PUBLIC_SUPABASE_URL: process.env.NEXT_PUBLIC_SUPABASE_URL,
    NEXT_PUBLIC_SUPABASE_ANON_KEY: process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY,
  });

  if (!parsed.success) {
    const names = Object.keys(parsed.error.flatten().fieldErrors).join(", ");
    throw new Error(`Variables de entorno faltantes o inválidas: ${names}. Revisa .env.example.`);
  }
  return parsed.data;
}
