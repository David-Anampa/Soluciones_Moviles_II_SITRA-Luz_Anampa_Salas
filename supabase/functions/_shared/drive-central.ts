import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

export const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info", "Access-Control-Allow-Methods": "POST, OPTIONS" };
export function json(status: number, body: unknown) {
  return new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" } });
}
export const server = () => createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false, autoRefreshToken: false } });
export const b64 = (bytes: Uint8Array) => btoa(String.fromCharCode(...bytes)).replaceAll("+", "-").replaceAll("/", "_").replaceAll("=", "");
export const random = () => b64(crypto.getRandomValues(new Uint8Array(48)));
export async function hash(text: string) {
  return [...new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode(text)))].map((n) => n.toString(16).padStart(2, "0")).join("");
}
export async function actor(req: Request) {
  const client = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data, error } = await client.auth.getUser();
  if (error || !data.user) return null;
  const { data: profile } = await server().from("profiles").select("rol,activo").eq("id", data.user.id).single();
  return profile?.activo && ["ADMINISTRADOR", "JEFATURA_FARMACIA"].includes(profile.rol) ? data.user.id : null;
}
export async function token(params: Record<string, string>) {
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ client_id: Deno.env.get("GOOGLE_DRIVE_CLIENT_ID")!, client_secret: Deno.env.get("GOOGLE_DRIVE_CLIENT_SECRET")!, ...params }),
    signal: AbortSignal.timeout(12000),
  });
  if (!response.ok) throw new Error("Google no aceptó la autorización. Vuelve a conectar la cuenta central.");
  return await response.json();
}
export async function drive(access: string, path: string, options: RequestInit = {}) {
  const response = await fetch(`https://www.googleapis.com/drive/v3/${path}`, {
    ...options, headers: { Authorization: `Bearer ${access}`, "Content-Type": "application/json", ...options.headers },
    signal: AbortSignal.timeout(12000),
  });
  if (!response.ok) throw new Error("Google Drive rechazó la operación. Revisa la conexión y los permisos de la carpeta.");
  return response.status === 204 ? null : await response.json();
}
export async function permissions(access: string, folder: string) {
  const result: { id: string; emailAddress?: string; role: string; type: string }[] = [];
  let page = "";
  do {
    const query = new URLSearchParams({ fields: "nextPageToken,permissions(id,emailAddress,role,type)", pageSize: "100" });
    if (page) query.set("pageToken", page);
    const response = await drive(access, `files/${folder}/permissions?${query}`);
    result.push(...(response.permissions ?? []));
    page = response.nextPageToken ?? "";
  } while (page);
  return result;
}
