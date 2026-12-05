BEGIN;
CREATE TABLE IF NOT EXISTS public.drive_accesos_automaticos (
 usuario_id uuid NOT NULL, correo text NOT NULL,
 estado text NOT NULL CHECK(estado IN('PENDIENTE','CONFIRMADO','ERROR')),
 permiso_id text, ultimo_error text, comprobado_en timestamptz NOT NULL DEFAULT now(),
 PRIMARY KEY(usuario_id,correo)
);
ALTER TABLE public.drive_accesos_automaticos ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.drive_accesos_automaticos FROM PUBLIC,anon,authenticated;
GRANT SELECT,INSERT,UPDATE ON public.drive_accesos_automaticos TO service_role;

CREATE OR REPLACE FUNCTION public.solicitar_sincronizacion_jefaturas_drive() RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE secreto text;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.drive_central WHERE refresh_vault_id IS NOT NULL) THEN RETURN; END IF;
 SELECT decrypted_secret INTO secreto FROM vault.decrypted_secrets WHERE name='sitra_reportes_despacho' LIMIT 1;
 IF secreto IS NULL THEN RETURN; END IF;
 PERFORM net.http_post(url:='https://nedeqnvpkalrchswrapr.supabase.co/functions/v1/despachar-reportes',
 headers:=jsonb_build_object('Content-Type','application/json','x-sitra-reportes',secreto),body:='{}'::jsonb,timeout_milliseconds:=5000);
END;$$;
REVOKE ALL ON FUNCTION public.solicitar_sincronizacion_jefaturas_drive() FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.solicitar_sincronizacion_jefaturas_drive() TO service_role;
-- Recupera accesos incluso sin cierres PDF pendientes y cuando se añade otra jefa.
SELECT cron.schedule('sitra-sincronizar-jefaturas-drive','*/5 * * * *','select public.solicitar_sincronizacion_jefaturas_drive()');
NOTIFY pgrst,'reload schema';
COMMIT;
