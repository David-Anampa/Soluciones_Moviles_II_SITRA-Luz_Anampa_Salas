BEGIN;
ALTER TABLE public.cambios_correo_usuario ADD COLUMN IF NOT EXISTS correos_descartados text[] NOT NULL DEFAULT '{}';
CREATE OR REPLACE FUNCTION public.corregir_cambio_correo_servidor(p_operacion uuid,p_admin uuid,p_nuevo text) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE op public.cambios_correo_usuario; usuario uuid; actual text;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.profiles WHERE id=p_admin AND activo AND rol::text='ADMINISTRADOR') THEN RAISE EXCEPTION 'Solo Administración'; END IF;
 SELECT usuario_id INTO STRICT usuario FROM public.cambios_correo_usuario WHERE id=p_operacion;
 PERFORM 1 FROM public.profiles WHERE id=usuario FOR UPDATE;
 SELECT * INTO STRICT op FROM public.cambios_correo_usuario WHERE id=p_operacion FOR UPDATE;
 IF op.estado NOT IN('PENDIENTE_AUTH','PENDIENTE_DRIVE') OR op.lease_hasta>now() THEN RAISE EXCEPTION 'Operación terminada o en curso'; END IF;
 p_nuevo:=lower(btrim(p_nuevo));
 IF p_nuevo IS NULL OR length(p_nuevo)>254 OR p_nuevo !~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$' THEN RAISE EXCEPTION 'Correo no válido'; END IF;
 IF EXISTS(SELECT 1 FROM auth.users WHERE lower(email)=p_nuevo AND id<>usuario) OR EXISTS(SELECT 1 FROM public.profiles WHERE lower(email)=p_nuevo AND id<>usuario) THEN RAISE EXCEPTION 'Correo utilizado'; END IF;
 SELECT lower(email) INTO STRICT actual FROM auth.users WHERE id=usuario;
 IF actual NOT IN(op.anterior,op.nuevo) AND NOT(actual=ANY(op.correos_descartados)) THEN RAISE EXCEPTION 'Correo modificado por otra operación'; END IF;
 IF p_nuevo=op.nuevo THEN RETURN to_jsonb(op); END IF;
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,usuario_id,entidad_referencia_id,tabla_referencia,descripcion,detalles_extra)
 VALUES('USUARIO_CORREO_PENDIENTE_CORREGIDO',p_admin,usuario,'profiles','Administración corrigió el destino del cambio de correo pendiente',jsonb_build_object('operacion_id',op.id,'correo_original',op.anterior,'descartado',op.nuevo,'nuevo',p_nuevo,'correo_acceso_actual',actual));
 UPDATE public.cambios_correo_usuario SET correos_descartados=ARRAY(SELECT DISTINCT unnest(correos_descartados||ARRAY[nuevo])),
 nuevo=p_nuevo,estado='PENDIENTE_AUTH',auth_actualizado=false,ultimo_error='Destino corregido. Falta confirmar el correo y sincronizar Drive.',actualizado_en=now()
 WHERE id=op.id RETURNING * INTO op;
 -- Conserva el permiso original para retirarlo solo después de confirmar el correcto.
 RETURN to_jsonb(op);
END;$$;
REVOKE ALL ON FUNCTION public.corregir_cambio_correo_servidor(uuid,uuid,text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.corregir_cambio_correo_servidor(uuid,uuid,text) TO service_role;
CREATE OR REPLACE FUNCTION public.estado_cambio_correo_usuario(p_usuario uuid) RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.profiles WHERE id=auth.uid() AND activo AND rol::text='ADMINISTRADOR') THEN RAISE EXCEPTION 'Solo Administración'; END IF;
 RETURN (SELECT jsonb_build_object('id',id,'anterior',anterior,'nuevo',nuevo,'estado',estado,'auth_actualizado',auth_actualizado,'ultimo_error',ultimo_error,'correo_actual',(SELECT lower(email) FROM auth.users WHERE id=p_usuario))
 FROM public.cambios_correo_usuario WHERE usuario_id=p_usuario AND estado IN ('PENDIENTE_AUTH','PENDIENTE_DRIVE') ORDER BY creado_en DESC LIMIT 1);
END;$$;
REVOKE ALL ON FUNCTION public.estado_cambio_correo_usuario(uuid) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.estado_cambio_correo_usuario(uuid) TO authenticated;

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
  IF correo_perfil NOT IN (op.anterior,op.nuevo) AND NOT (correo_perfil=ANY(op.correos_descartados)) THEN RAISE EXCEPTION 'Perfil modificado por otra operación'; END IF;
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
 RETURN to_jsonb(op)||jsonb_build_object('correo_actual',correo_auth);
END;$$;

NOTIFY pgrst,'reload schema';
COMMIT;
