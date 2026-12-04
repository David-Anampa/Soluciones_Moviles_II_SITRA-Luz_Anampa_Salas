BEGIN;
CREATE TABLE IF NOT EXISTS public.cambios_correo_usuario (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), usuario_id uuid NOT NULL REFERENCES public.profiles(id),
 solicitado_por uuid NOT NULL REFERENCES public.profiles(id), anterior text NOT NULL, nuevo text NOT NULL,
 estado text NOT NULL DEFAULT 'PENDIENTE_AUTH' CHECK(estado IN ('PENDIENTE_AUTH','PENDIENTE_DRIVE','COMPLETADO','CANCELADO')),
 auth_actualizado boolean NOT NULL DEFAULT false, drive_evaluado boolean NOT NULL DEFAULT false,
 permiso_anterior_id text, permiso_anterior_rol text, ultimo_error text,
 lease_id uuid, lease_hasta timestamptz, creado_en timestamptz NOT NULL DEFAULT now(), actualizado_en timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS cambio_correo_pendiente_usuario ON public.cambios_correo_usuario(usuario_id) WHERE estado IN ('PENDIENTE_AUTH','PENDIENTE_DRIVE');
ALTER TABLE public.cambios_correo_usuario ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.cambios_correo_usuario FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.cambios_correo_usuario TO service_role;

CREATE OR REPLACE FUNCTION public.estado_cambio_correo_usuario(p_usuario uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.profiles WHERE id=auth.uid() AND activo AND rol::text='ADMINISTRADOR') THEN RAISE EXCEPTION 'Solo Administración'; END IF;
 RETURN (SELECT jsonb_build_object('id',id,'anterior',anterior,'nuevo',nuevo,'estado',estado,'auth_actualizado',auth_actualizado,'ultimo_error',ultimo_error)
 FROM public.cambios_correo_usuario WHERE usuario_id=p_usuario AND estado IN ('PENDIENTE_AUTH','PENDIENTE_DRIVE') ORDER BY creado_en DESC LIMIT 1);
END;$$;
REVOKE ALL ON FUNCTION public.estado_cambio_correo_usuario(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.estado_cambio_correo_usuario(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.iniciar_cambio_correo_servidor(p_admin uuid,p_usuario uuid,p_anterior text,p_nuevo text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE perfil public.profiles; op public.cambios_correo_usuario;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.profiles WHERE id=p_admin AND activo AND rol::text='ADMINISTRADOR') THEN RAISE EXCEPTION 'Solo Administración'; END IF;
 SELECT * INTO STRICT perfil FROM public.profiles WHERE id=p_usuario FOR UPDATE;
 p_nuevo:=lower(btrim(p_nuevo)); p_anterior:=lower(btrim(p_anterior));
 IF length(p_nuevo)>254 OR p_nuevo !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' OR p_nuevo=p_anterior THEN RAISE EXCEPTION 'Correo no válido'; END IF;
 SELECT * INTO op FROM public.cambios_correo_usuario WHERE usuario_id=p_usuario AND estado IN ('PENDIENTE_AUTH','PENDIENTE_DRIVE');
 IF FOUND THEN
  IF op.nuevo<>p_nuevo OR op.anterior<>p_anterior THEN RAISE EXCEPTION 'Resuelve primero el cambio de correo pendiente'; END IF;
  RETURN to_jsonb(op);
 END IF;
 -- Recuperar una respuesta perdida sin volver a cambiar Auth ni Drive.
 SELECT * INTO op FROM public.cambios_correo_usuario WHERE usuario_id=p_usuario AND anterior=p_anterior AND nuevo=p_nuevo AND estado='COMPLETADO' ORDER BY creado_en DESC LIMIT 1;
 IF FOUND AND lower(perfil.email)=p_nuevo THEN RETURN to_jsonb(op); END IF;
 IF lower(perfil.email)<>p_anterior THEN RAISE EXCEPTION 'El correo cambió en otra sesión. Actualiza el usuario'; END IF;
 IF EXISTS(SELECT 1 FROM auth.users WHERE lower(email)=p_nuevo AND id<>p_usuario)
 OR EXISTS(SELECT 1 FROM public.profiles WHERE lower(email)=p_nuevo AND id<>p_usuario) THEN RAISE EXCEPTION 'El correo ya está utilizado'; END IF;
 INSERT INTO public.cambios_correo_usuario(usuario_id,solicitado_por,anterior,nuevo) VALUES(p_usuario,p_admin,p_anterior,p_nuevo) RETURNING * INTO op;
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,usuario_id,entidad_referencia_id,tabla_referencia,descripcion,estado_anterior,estado_nuevo,detalles_extra)
 VALUES('USUARIO_CORREO_SOLICITADO',p_admin,p_usuario,'profiles','Cambio administrativo de correo solicitado',jsonb_build_object('email',p_anterior),jsonb_build_object('email',p_nuevo),jsonb_build_object('operacion_id',op.id));
 RETURN to_jsonb(op);
END;$$;

CREATE OR REPLACE FUNCTION public.bloquear_cambio_correo_servidor(p_operacion uuid,p_lease uuid,p_liberar boolean) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF p_liberar THEN
  UPDATE public.cambios_correo_usuario SET lease_id=NULL,lease_hasta=NULL WHERE id=p_operacion AND lease_id=p_lease;
 ELSE
  UPDATE public.cambios_correo_usuario SET lease_id=p_lease,lease_hasta=now()+interval '2 minutes'
  WHERE id=p_operacion AND estado IN ('PENDIENTE_AUTH','PENDIENTE_DRIVE') AND (lease_hasta IS NULL OR lease_hasta<now());
 END IF;
 RETURN FOUND;
END;$$;

CREATE OR REPLACE FUNCTION public.resultado_cambio_correo_servidor(p_operacion uuid,p_admin uuid,p_estado text,p_error text DEFAULT NULL) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE op public.cambios_correo_usuario; correo_auth text; correo_perfil text;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.profiles WHERE id=p_admin AND activo AND rol::text='ADMINISTRADOR') THEN RAISE EXCEPTION 'Solo Administración'; END IF;
 IF p_estado NOT IN ('PENDIENTE_AUTH','PENDIENTE_DRIVE','COMPLETADO') THEN RAISE EXCEPTION 'Estado no válido'; END IF;
 SELECT * INTO STRICT op FROM public.cambios_correo_usuario WHERE id=p_operacion FOR UPDATE;
 SELECT lower(email) INTO correo_auth FROM auth.users WHERE id=op.usuario_id;
 IF correo_auth=op.nuevo THEN
  SELECT lower(email) INTO correo_perfil FROM public.profiles WHERE id=op.usuario_id FOR UPDATE;
  IF correo_perfil NOT IN (op.anterior,op.nuevo) THEN RAISE EXCEPTION 'Perfil modificado por otra operación'; END IF;
  UPDATE public.profiles SET email=op.nuevo,updated_at=now() WHERE id=op.usuario_id;
  IF NOT op.auth_actualizado THEN
   INSERT INTO public.auditoria_trazabilidad(tipo_evento,usuario_id,entidad_referencia_id,tabla_referencia,descripcion,estado_anterior,estado_nuevo,detalles_extra)
   VALUES('USUARIO_CORREO_ACTUALIZADO',p_admin,op.usuario_id,'profiles','Correo de acceso y perfil actualizados conservando identidad e historial',jsonb_build_object('email',op.anterior),jsonb_build_object('email',op.nuevo),jsonb_build_object('operacion_id',op.id));
  END IF;
  UPDATE public.cambios_correo_usuario SET auth_actualizado=true WHERE id=op.id;
 ELSIF p_estado<>'PENDIENTE_AUTH' THEN RAISE EXCEPTION 'Auth todavía no confirma el nuevo correo'; END IF;
 UPDATE public.cambios_correo_usuario SET estado=p_estado,ultimo_error=left(p_error,500),actualizado_en=now() WHERE id=op.id RETURNING * INTO op;
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,usuario_id,entidad_referencia_id,tabla_referencia,descripcion,detalles_extra)
 VALUES(CASE WHEN p_estado='COMPLETADO' THEN 'USUARIO_CORREO_SINCRONIZADO' ELSE 'USUARIO_CORREO_PENDIENTE' END,p_admin,op.usuario_id,'profiles','Resultado de sincronización del cambio de correo',jsonb_build_object('operacion_id',op.id,'estado',p_estado,'detalle',left(p_error,500)));
 RETURN to_jsonb(op);
END;$$;

CREATE OR REPLACE FUNCTION public.acceso_anterior_cambio_correo_servidor(p_operacion uuid,p_permiso text,p_rol text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 UPDATE public.cambios_correo_usuario SET drive_evaluado=true,permiso_anterior_id=p_permiso,permiso_anterior_rol=p_rol,actualizado_en=now()
 WHERE id=p_operacion AND NOT drive_evaluado;
END;$$;

CREATE OR REPLACE FUNCTION public.cancelar_cambio_correo_usuario(p_operacion uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE op public.cambios_correo_usuario;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.profiles WHERE id=auth.uid() AND activo AND rol::text='ADMINISTRADOR') THEN RAISE EXCEPTION 'Solo Administración'; END IF;
 SELECT * INTO STRICT op FROM public.cambios_correo_usuario WHERE id=p_operacion FOR UPDATE;
 IF op.auth_actualizado OR op.estado<>'PENDIENTE_AUTH' OR op.lease_hasta>now()
 OR NOT EXISTS(SELECT 1 FROM auth.users WHERE id=op.usuario_id AND lower(email)=op.anterior) THEN RAISE EXCEPTION 'El correo cambió o hay una operación en curso. Actualiza y reintenta la sincronización'; END IF;
 UPDATE public.cambios_correo_usuario SET estado='CANCELADO',actualizado_en=now() WHERE id=op.id;
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,usuario_id,entidad_referencia_id,tabla_referencia,descripcion,detalles_extra)
 VALUES('USUARIO_CAMBIO_CORREO_CANCELADO',auth.uid(),op.usuario_id,'profiles','Cambio de correo cancelado antes de modificar Auth',jsonb_build_object('operacion_id',op.id,'anterior',op.anterior,'nuevo',op.nuevo));
END;$$;
REVOKE ALL ON FUNCTION public.cancelar_cambio_correo_usuario(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.cancelar_cambio_correo_usuario(uuid) TO authenticated;

DO $$
DECLARE firma text;
BEGIN
 FOREACH firma IN ARRAY ARRAY['iniciar_cambio_correo_servidor(uuid,uuid,text,text)',
 'bloquear_cambio_correo_servidor(uuid,uuid,boolean)', 'resultado_cambio_correo_servidor(uuid,uuid,text,text)',
 'acceso_anterior_cambio_correo_servidor(uuid,text,text)'] LOOP
 EXECUTE 'REVOKE ALL ON FUNCTION public.'||firma||' FROM PUBLIC,anon,authenticated';
 EXECUTE 'GRANT EXECUTE ON FUNCTION public.'||firma||' TO service_role';
 END LOOP;
END;$$;
NOTIFY pgrst,'reload schema';
COMMIT;
