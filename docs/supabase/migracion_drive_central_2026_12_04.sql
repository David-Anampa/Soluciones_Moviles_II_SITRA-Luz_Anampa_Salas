BEGIN;
CREATE TABLE IF NOT EXISTS public.drive_central (
 singleton boolean PRIMARY KEY DEFAULT true CHECK (singleton),
 propietario_email text NOT NULL DEFAULT 'sitraluzap@gmail.com',
 google_sub text, carpeta_id text, refresh_vault_id uuid,
 comparticion_id uuid, comparticion_hasta timestamptz,
 conectado_por uuid REFERENCES public.profiles(id), conectado_en timestamptz,
 CHECK (propietario_email='sitraluzap@gmail.com')
);
INSERT INTO public.drive_central(singleton) VALUES(true) ON CONFLICT DO NOTHING;
CREATE TABLE IF NOT EXISTS public.drive_oauth_estados (
 hash text PRIMARY KEY CHECK(hash ~ '^[a-f0-9]{64}$'),
 actor uuid NOT NULL REFERENCES public.profiles(id), verifier_vault_id uuid NOT NULL,
 creado_en timestamptz NOT NULL DEFAULT now(), expira_en timestamptz NOT NULL DEFAULT now()+interval '10 minutes'
);
ALTER TABLE public.drive_central ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.drive_oauth_estados ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.drive_central,public.drive_oauth_estados FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.drive_central TO service_role;

CREATE OR REPLACE FUNCTION public.estado_drive_central() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM public.validar_dashboard_hu028();
 RETURN (SELECT jsonb_build_object('propietario',propietario_email,'conectado',refresh_vault_id IS NOT NULL,
 'carpeta_id',carpeta_id,'conectado_en',conectado_en) FROM public.drive_central WHERE singleton);
END;$$;
REVOKE ALL ON FUNCTION public.estado_drive_central() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.estado_drive_central() TO authenticated;

CREATE OR REPLACE FUNCTION public.preparar_oauth_drive_servidor(p_hash text,p_actor uuid,p_verifier text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE secreto uuid;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.profiles WHERE id=p_actor AND activo AND rol::text IN ('ADMINISTRADOR','JEFATURA_FARMACIA')) THEN RAISE EXCEPTION 'Acceso denegado'; END IF;
 PERFORM pg_catalog.pg_advisory_xact_lock(2740401);
 IF length(p_verifier)<43 OR length(p_verifier)>128 THEN RAISE EXCEPTION 'Solicitud inválida'; END IF;
 IF EXISTS(SELECT 1 FROM public.drive_oauth_estados WHERE actor=p_actor AND creado_en>now()-interval '30 seconds') THEN RAISE EXCEPTION 'Espera unos segundos antes de volver a conectar'; END IF;
 DELETE FROM vault.secrets WHERE id IN (SELECT verifier_vault_id FROM public.drive_oauth_estados WHERE expira_en<now() OR actor=p_actor);
 DELETE FROM public.drive_oauth_estados WHERE expira_en<now() OR actor=p_actor;
 secreto:=vault.create_secret(p_verifier);
 INSERT INTO public.drive_oauth_estados(hash,actor,verifier_vault_id) VALUES(p_hash,p_actor,secreto);
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,usuario_id,tabla_referencia,descripcion)
 VALUES('DRIVE_CONEXION_INICIADA',p_actor,'drive_central','Inicio de autorización de la cuenta central');
END;$$;

CREATE OR REPLACE FUNCTION public.consumir_oauth_drive_servidor(p_hash text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE estado public.drive_oauth_estados; verifier text;
BEGIN
 DELETE FROM public.drive_oauth_estados WHERE hash=p_hash RETURNING * INTO estado;
 IF NOT FOUND THEN RETURN NULL; END IF;
 SELECT decrypted_secret INTO verifier FROM vault.decrypted_secrets WHERE id=estado.verifier_vault_id;
 DELETE FROM vault.secrets WHERE id=estado.verifier_vault_id;
 IF estado.expira_en<now() OR NOT EXISTS(SELECT 1 FROM public.profiles WHERE id=estado.actor AND activo AND rol::text IN ('ADMINISTRADOR','JEFATURA_FARMACIA')) THEN RETURN NULL; END IF;
 RETURN jsonb_build_object('actor',estado.actor,'verifier',verifier,'email',(SELECT propietario_email FROM public.drive_central WHERE singleton));
END;$$;

CREATE OR REPLACE FUNCTION public.guardar_drive_central_servidor(p_actor uuid,p_email text,p_sub text,p_refresh text,p_carpeta text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE secreto uuid;
BEGIN
 PERFORM pg_catalog.pg_advisory_xact_lock(2740401);
 IF NOT EXISTS(SELECT 1 FROM public.profiles WHERE id=p_actor AND activo AND rol::text IN ('ADMINISTRADOR','JEFATURA_FARMACIA')) THEN RAISE EXCEPTION 'Acceso denegado'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.drive_central WHERE propietario_email=lower(p_email) AND (google_sub IS NULL OR google_sub=p_sub) AND (carpeta_id IS NULL OR carpeta_id=p_carpeta)) THEN RAISE EXCEPTION 'Cuenta o carpeta central incorrecta'; END IF;
 IF coalesce(length(p_refresh),0)<10 OR coalesce(length(p_sub),0)=0 OR p_carpeta !~ '^[a-zA-Z0-9_-]+$' THEN RAISE EXCEPTION 'Credencial incompleta'; END IF;
 SELECT refresh_vault_id INTO secreto FROM public.drive_central WHERE singleton;
 IF secreto IS NULL THEN secreto:=vault.create_secret(p_refresh);
 ELSE PERFORM vault.update_secret(secreto,p_refresh); END IF;
 UPDATE public.drive_central SET google_sub=p_sub,carpeta_id=p_carpeta,refresh_vault_id=secreto,conectado_por=p_actor,conectado_en=now() WHERE singleton;
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,usuario_id,tabla_referencia,descripcion,detalles_extra)
 VALUES('DRIVE_CENTRAL_CONECTADO',p_actor,'drive_central','Cuenta central autorizada y carpeta preparada',jsonb_build_object('propietario',lower(p_email),'carpeta_id',p_carpeta));
END;$$;

CREATE OR REPLACE FUNCTION public.credencial_drive_central_servidor() RETURNS jsonb
LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$
 SELECT jsonb_build_object('email',c.propietario_email,'carpeta_id',c.carpeta_id,'refresh_token',v.decrypted_secret)
 FROM public.drive_central c JOIN vault.decrypted_secrets v ON v.id=c.refresh_vault_id WHERE singleton;
$$;
CREATE OR REPLACE FUNCTION public.bloquear_comparticion_drive_servidor(p_operacion uuid,p_liberar boolean) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF p_liberar THEN
 UPDATE public.drive_central SET comparticion_id=NULL,comparticion_hasta=NULL WHERE singleton AND comparticion_id=p_operacion;
 ELSE
 UPDATE public.drive_central SET comparticion_id=p_operacion,comparticion_hasta=now()+interval '90 seconds'
 WHERE singleton AND refresh_vault_id IS NOT NULL AND (comparticion_hasta IS NULL OR comparticion_hasta<now());
 END IF;
 RETURN FOUND;
END;$$;
DO $$
DECLARE firma text;
BEGIN
 FOREACH firma IN ARRAY ARRAY[
 'preparar_oauth_drive_servidor(text,uuid,text)', 'consumir_oauth_drive_servidor(text)',
 'guardar_drive_central_servidor(uuid,text,text,text,text)', 'credencial_drive_central_servidor()',
 'bloquear_comparticion_drive_servidor(uuid,boolean)'
 ] LOOP
 EXECUTE 'REVOKE ALL ON FUNCTION public.'||firma||' FROM PUBLIC,anon,authenticated';
 EXECUTE 'GRANT EXECUTE ON FUNCTION public.'||firma||' TO service_role';
 END LOOP;
END;$$;
NOTIFY pgrst,'reload schema';
COMMIT;
