BEGIN;
CREATE TABLE IF NOT EXISTS public.reportes_cierre (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(), tipo text NOT NULL CHECK(tipo IN('FICHA','ABASTECIMIENTO')),
 registro_id uuid NOT NULL, codigo text NOT NULL, estado_final text NOT NULL, clave_cierre text NOT NULL,
 fecha_cierre timestamptz, tipo_carpeta text NOT NULL, datos jsonb NOT NULL, origen_captura text NOT NULL,
 creado_en timestamptz NOT NULL DEFAULT now(), estado text NOT NULL DEFAULT 'PENDIENTE'
 CHECK(estado IN('PENDIENTE','PROCESANDO','ESPERA_DRIVE','SUBIDO','ERROR','ERROR_CAPTURA')),
 intentos integer NOT NULL DEFAULT 0, proximo_intento timestamptz NOT NULL DEFAULT now(), ultimo_error text,
 lease_id uuid, lease_hasta timestamptz, drive_id text, ruta text, pdf_sha256 text, subido_en timestamptz,
 UNIQUE(tipo,registro_id,estado_final,clave_cierre)
);
ALTER TABLE public.reportes_cierre ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reportes_cierre DROP CONSTRAINT IF EXISTS reportes_cierre_estado_check;
ALTER TABLE public.reportes_cierre ADD CONSTRAINT reportes_cierre_estado_check CHECK(estado IN('PENDIENTE','PROCESANDO','ESPERA_DRIVE','SUBIDO','ERROR','ERROR_CAPTURA'));
REVOKE ALL ON public.reportes_cierre FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.reportes_cierre TO service_role;
CREATE TABLE IF NOT EXISTS public.reportes_carpetas(parent_id text NOT NULL,nombre text NOT NULL,drive_id text NOT NULL,PRIMARY KEY(parent_id,nombre));
ALTER TABLE public.reportes_carpetas ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.reportes_carpetas FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.reportes_carpetas TO service_role;
CREATE TABLE IF NOT EXISTS public.reportes_worker_control(singleton boolean PRIMARY KEY DEFAULT true CHECK(singleton),lease_id uuid,lease_hasta timestamptz);
INSERT INTO public.reportes_worker_control(singleton) VALUES(true) ON CONFLICT DO NOTHING;
ALTER TABLE public.reportes_worker_control ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.reportes_worker_control FROM PUBLIC,anon,authenticated;
INSERT INTO storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
VALUES('reportes-cierre','reportes-cierre',false,20971520,ARRAY['application/pdf']) ON CONFLICT(id) DO NOTHING;
DO $$ BEGIN IF EXISTS(SELECT 1 FROM storage.buckets WHERE id='reportes-cierre' AND public) THEN RAISE EXCEPTION 'El bucket de reportes debe ser privado'; END IF; END $$;
DO $$ BEGIN
 IF NOT EXISTS(SELECT 1 FROM pg_policies WHERE schemaname='storage' AND tablename='objects' AND policyname='reportes_solo_servidor') THEN
  CREATE POLICY reportes_solo_servidor ON storage.objects AS RESTRICTIVE FOR ALL TO anon,authenticated USING(bucket_id<>'reportes-cierre') WITH CHECK(bucket_id<>'reportes-cierre');
 END IF;
END $$;

-- Serializador privado: nunca usa una sesión simulada ni expone datos al cliente.
CREATE OR REPLACE FUNCTION public.datos_reporte_cierre_servidor(p_tipo text,p_id uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE base jsonb; items jsonb; historia jsonb;
BEGIN
 IF p_tipo='FICHA' THEN
  SELECT to_jsonb(f)||jsonb_build_object('area_nombre',a.nombre,'area_tema_color',a.tema_color,
   'kit_nombre',coalesce(f.solicitud_datos#>>'{confirmacion_kit,kit_nombre}',k.nombre),
   'solicitado_por_nombre',ps.nombre,'preparado_por_nombre',pp.nombre,'anulado_por_nombre',pa.nombre)
  INTO base FROM public.dispensaciones f LEFT JOIN public.areas a ON a.codigo=f.area_origen
  LEFT JOIN public.kits k ON k.id=f.kit_id LEFT JOIN public.profiles ps ON ps.id=f.solicitado_por
  LEFT JOIN public.profiles pp ON pp.id=f.preparado_por LEFT JOIN public.profiles pa ON pa.id=f.anulado_por WHERE f.id=p_id;
  SELECT coalesce(jsonb_agg(to_jsonb(i)||jsonb_build_object('nombre_comercial',m.nombre_comercial,'laboratorio',m.laboratorio,'unidad',m.unidad_presentacion,
   'lotes_despachados',coalesce((SELECT jsonb_agg(to_jsonb(il)||jsonb_build_object('numero_lote',l.numero_lote,'fecha_vencimiento',l.fecha_vencimiento) ORDER BY il.id)
    FROM public.dispensacion_item_lotes il JOIN public.lotes l ON l.id=il.lote_id WHERE il.dispensacion_item_id=i.id),'[]'::jsonb)) ORDER BY i.categoria_item,m.nombre_comercial,i.id),'[]'::jsonb)
  INTO items FROM public.dispensacion_items i JOIN public.medicamentos m ON m.id=i.medicamento_id WHERE i.dispensacion_id=p_id;
  SELECT coalesce(jsonb_agg(jsonb_build_object('id',e.id,'tipo_evento',e.tipo_evento,'fecha_evento',e.fecha,
   'usuario_id',e.usuario_id,'usuario_nombre',coalesce(u.nombre,'Sistema'),'usuario_rol',u.rol,
   'area_origen',e.area_origen,'area_destino',e.area_destino,'medicamento_nombre',m.nombre_comercial,
   'numero_lote',l.numero_lote,'cantidad',e.cantidad,'descripcion',e.descripcion,'detalles_extra',e.detalles_extra) ORDER BY e.fecha,e.id),'[]'::jsonb)
  INTO historia FROM public.auditoria_trazabilidad e LEFT JOIN public.profiles u ON u.id=e.usuario_id
  LEFT JOIN public.medicamentos m ON m.id=e.medicamento_id LEFT JOIN public.lotes l ON l.id=e.lote_id
  WHERE (e.tabla_referencia='dispensaciones' AND e.entidad_referencia_id=p_id) OR e.detalles_extra->>'ficha_id'=p_id::text;
  RETURN base||jsonb_build_object('items',items,'historial',historia);
 ELSIF p_tipo='ABASTECIMIENTO' THEN
  SELECT to_jsonb(p)||jsonb_build_object('solicitante',jsonb_build_object('nombre',ps.nombre),'responsable_almacen',jsonb_build_object('nombre',pa.nombre),
   'responsable_farmacia',jsonb_build_object('nombre',pf.nombre)) INTO base
  FROM public.pedidos_abastecimiento p LEFT JOIN public.profiles ps ON ps.id=p.solicitante_id
  LEFT JOIN public.profiles pa ON pa.id=p.responsable_almacen_id LEFT JOIN public.profiles pf ON pf.id=p.responsable_farmacia_id WHERE p.id=p_id;
  SELECT coalesce(jsonb_agg(to_jsonb(i)||jsonb_build_object('medicamento',jsonb_build_object('nombre_comercial',m.nombre_comercial,'laboratorio',m.laboratorio)) ORDER BY i.categoria_item,m.nombre_comercial,i.id),'[]'::jsonb)
  INTO items FROM public.pedidos_abastecimiento_items i JOIN public.medicamentos m ON m.id=i.medicamento_id WHERE i.pedido_id=p_id;
  SELECT coalesce(jsonb_agg(jsonb_build_object('id',e.id,'evento',e.tipo_evento,'fecha',e.fecha,'usuario_id',e.usuario_id,
   'usuario',coalesce(u.nombre,'Sistema'),'usuario_rol',u.rol,'area_origen',e.area_origen,'area_destino',e.area_destino,
   'producto',m.nombre_comercial,'lote',l.numero_lote,'cantidad',e.cantidad,'descripcion',e.descripcion,
   'motivo',coalesce(e.detalles_extra->>'motivo',e.detalles_extra->>'notas')) ORDER BY e.fecha,e.id),'[]'::jsonb)
  INTO historia FROM public.auditoria_trazabilidad e LEFT JOIN public.profiles u ON u.id=e.usuario_id
  LEFT JOIN public.medicamentos m ON m.id=e.medicamento_id LEFT JOIN public.lotes l ON l.id=e.lote_id
  WHERE e.tabla_referencia='pedidos_abastecimiento' AND e.entidad_referencia_id=p_id
   OR e.tabla_referencia='diferencias_abastecimiento' AND (e.detalles_extra->>'pedido_id'=p_id::text
    OR EXISTS(SELECT 1 FROM public.diferencias_abastecimiento d WHERE d.id=e.entidad_referencia_id AND d.pedido_id=p_id));
  RETURN jsonb_build_object('pedido',base||jsonb_build_object('items',items),'historial',historia);
 END IF;
 RAISE EXCEPTION 'Tipo de reporte no válido';
END;$$;

CREATE OR REPLACE FUNCTION public.capturar_reporte_cierre_servidor(p_tipo text,p_id uuid,p_origen text DEFAULT 'CIERRE') RETURNS uuid
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE datos jsonb; base jsonb; cierre timestamptz; v_estado text; carpeta text; codigo text; reporte uuid; clave text;
BEGIN
 datos:=public.datos_reporte_cierre_servidor(p_tipo,p_id);
 base:=CASE WHEN p_tipo='ABASTECIMIENTO' THEN datos->'pedido' ELSE datos END;
 IF base IS NULL THEN RETURN NULL; END IF;
 v_estado:=base->>'estado';
 IF p_tipo='FICHA' THEN
  IF v_estado NOT IN('ENTREGADO','CANCELADO') THEN RETURN NULL; END IF;
  cierre:=(CASE WHEN v_estado='ENTREGADO' THEN base->>'fecha_entrega' ELSE base->>'fecha_anulacion' END)::timestamptz;
  carpeta:=CASE WHEN base->>'tipo_ficha'='NEONATOLOGIA' THEN 'Neonatología' ELSE 'General' END; codigo:=base->>'numero_ficha';
 ELSE
  IF v_estado NOT IN('COMPLETADO','CANCELADO','RECHAZADO') THEN RETURN NULL; END IF;
  cierre:=(CASE WHEN v_estado='CANCELADO' THEN base->>'fecha_cancelacion' WHEN v_estado='RECHAZADO' THEN base->>'fecha_rechazo' ELSE coalesce(base->>'fecha_completado',base->>'fecha_confirmacion_farmacia') END)::timestamptz;
  carpeta:=CASE WHEN base->>'iniciativa'='TRASLADO_ALMACEN' THEN 'Envíos de Almacén' ELSE 'Solicitudes de Farmacia' END; codigo:=base->>'codigo';
 END IF;
 clave:=coalesce(extract(epoch FROM cierre)::text,'SIN_FECHA');
 INSERT INTO public.reportes_cierre(tipo,registro_id,codigo,estado_final,clave_cierre,fecha_cierre,tipo_carpeta,datos,origen_captura,estado,ultimo_error)
 VALUES(p_tipo,p_id,codigo,v_estado,clave,cierre,carpeta,datos,p_origen,CASE WHEN cierre IS NULL THEN 'ERROR_CAPTURA' ELSE 'PENDIENTE' END,
  CASE WHEN cierre IS NULL THEN 'El registro no conserva fecha de cierre. Requiere revisión antes de archivarlo.' END)
 ON CONFLICT(tipo,registro_id,estado_final,clave_cierre) DO NOTHING RETURNING id INTO reporte;
 IF reporte IS NOT NULL THEN
  INSERT INTO public.auditoria_trazabilidad(tipo_evento,usuario_id,entidad_referencia_id,tabla_referencia,descripcion,detalles_extra)
  VALUES('REPORTE_CIERRE_CAPTURADO',auth.uid(),reporte,'reportes_cierre','Datos del cierre conservados para archivo PDF',jsonb_build_object('registro_id',p_id,'tipo',p_tipo,'origen_captura',p_origen,'codigo',codigo));
 ELSE SELECT id INTO reporte FROM public.reportes_cierre WHERE tipo=p_tipo AND registro_id=p_id AND reportes_cierre.estado_final=v_estado AND clave_cierre=clave;
 END IF;
 RETURN reporte;
END;$$;

CREATE OR REPLACE FUNCTION public.solicitar_envio_reportes() RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE secreto text;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.reportes_cierre WHERE (estado IN('PENDIENTE','ERROR') AND proximo_intento<=now()) OR estado='PROCESANDO' AND lease_hasta<now()
  OR estado='ESPERA_DRIVE' AND EXISTS(SELECT 1 FROM public.drive_central WHERE refresh_vault_id IS NOT NULL)) THEN RETURN; END IF;
 SELECT decrypted_secret INTO secreto FROM vault.decrypted_secrets WHERE name='sitra_reportes_despacho' LIMIT 1;
 IF secreto IS NULL THEN RETURN; END IF;
 PERFORM net.http_post(url:='https://nedeqnvpkalrchswrapr.supabase.co/functions/v1/despachar-reportes',headers:=jsonb_build_object('Content-Type','application/json','x-sitra-reportes',secreto),body:='{}'::jsonb,timeout_milliseconds:=5000);
END;$$;

CREATE OR REPLACE FUNCTION public.capturar_cierre_automatico_hu027() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE tipo text:=CASE WHEN TG_TABLE_NAME='dispensaciones' THEN 'FICHA' ELSE 'ABASTECIMIENTO' END;
BEGIN
 IF TG_OP='UPDATE' THEN
  IF OLD.estado IS NOT DISTINCT FROM NEW.estado THEN RETURN NEW; END IF;
 END IF;
 -- Diferido hasta el final de la transacción: incluye auditoría y cantidades finales.
 PERFORM public.capturar_reporte_cierre_servidor(tipo,NEW.id);
 PERFORM public.solicitar_envio_reportes();
 RETURN NEW;
EXCEPTION WHEN OTHERS THEN
 -- Un fallo del archivo no debe deshacer una atención clínica.
 BEGIN
  INSERT INTO public.reportes_cierre(tipo,registro_id,codigo,estado_final,clave_cierre,tipo_carpeta,datos,origen_captura,estado,ultimo_error)
  VALUES(tipo,NEW.id,coalesce(to_jsonb(NEW)->>'numero_ficha',to_jsonb(NEW)->>'codigo'),NEW.estado,'ERROR_'||extract(epoch FROM now())::text,
   CASE WHEN tipo='FICHA' THEN 'General' ELSE 'Abastecimiento' END,to_jsonb(NEW),'ERROR_CIERRE','ERROR_CAPTURA','No se pudo capturar la trazabilidad completa. Requiere revisión administrativa.') ON CONFLICT DO NOTHING;
 EXCEPTION WHEN OTHERS THEN RAISE WARNING 'No se pudo registrar la captura de reporte de cierre'; END;
 RETURN NEW;
END;$$;
DROP TRIGGER IF EXISTS reporte_cierre_ficha ON public.dispensaciones;
CREATE CONSTRAINT TRIGGER reporte_cierre_ficha AFTER INSERT OR UPDATE ON public.dispensaciones DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN(NEW.estado IN('ENTREGADO','CANCELADO')) EXECUTE FUNCTION public.capturar_cierre_automatico_hu027();
DROP TRIGGER IF EXISTS reporte_cierre_abastecimiento ON public.pedidos_abastecimiento;
CREATE CONSTRAINT TRIGGER reporte_cierre_abastecimiento AFTER INSERT OR UPDATE ON public.pedidos_abastecimiento DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN(NEW.estado IN('COMPLETADO','CANCELADO','RECHAZADO')) EXECUTE FUNCTION public.capturar_cierre_automatico_hu027();

CREATE OR REPLACE FUNCTION public.reclamar_reporte_servidor(p_lease uuid) RETURNS jsonb
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE registro public.reportes_cierre;
BEGIN
 SELECT * INTO registro FROM public.reportes_cierre WHERE (estado IN('PENDIENTE','ERROR') AND proximo_intento<=now()) OR estado='PROCESANDO' AND lease_hasta<now()
  OR estado='ESPERA_DRIVE' AND EXISTS(SELECT 1 FROM public.drive_central WHERE refresh_vault_id IS NOT NULL) ORDER BY creado_en FOR UPDATE SKIP LOCKED LIMIT 1;
 IF NOT FOUND THEN RETURN NULL; END IF;
 UPDATE public.reportes_cierre SET estado='PROCESANDO',lease_id=p_lease,lease_hasta=now()+interval '150 seconds',intentos=intentos+1 WHERE id=registro.id RETURNING * INTO registro;
 RETURN to_jsonb(registro);
END;$$;
CREATE OR REPLACE FUNCTION public.pdf_listo_sin_drive_servidor(p_id uuid,p_lease uuid,p_sha text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 UPDATE public.reportes_cierre SET estado='ESPERA_DRIVE',pdf_sha256=p_sha,ultimo_error='PDF preparado. Falta autorizar la cuenta central de Google Drive.',lease_id=NULL,lease_hasta=NULL
 WHERE id=p_id AND lease_id=p_lease AND lease_hasta>now();
 IF NOT FOUND THEN RAISE EXCEPTION 'La ejecución del reporte venció'; END IF;
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,entidad_referencia_id,tabla_referencia,descripcion,detalles_extra)
 VALUES('REPORTE_PDF_PREPARADO',p_id,'reportes_cierre','PDF privado preparado; pendiente de conexión con Drive',jsonb_build_object('sha256',p_sha));
END;$$;
CREATE OR REPLACE FUNCTION public.bloquear_reportes_worker(p_lease uuid,p_liberar boolean) RETURNS boolean
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 IF p_liberar THEN UPDATE public.reportes_worker_control SET lease_id=NULL,lease_hasta=NULL WHERE singleton AND lease_id=p_lease;
 ELSE UPDATE public.reportes_worker_control SET lease_id=p_lease,lease_hasta=now()+interval '150 seconds' WHERE singleton AND (lease_hasta IS NULL OR lease_hasta<now()); END IF;
 RETURN FOUND;
END;$$;
CREATE OR REPLACE FUNCTION public.reservar_drive_id_reporte(p_id uuid,p_lease uuid,p_drive text) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE resultado text;
BEGIN
 UPDATE public.reportes_cierre SET drive_id=coalesce(drive_id,p_drive) WHERE id=p_id AND lease_id=p_lease AND estado='PROCESANDO' AND lease_hasta>now() RETURNING drive_id INTO resultado;
 IF NOT FOUND THEN RAISE EXCEPTION 'La ejecución del reporte venció'; END IF;
 RETURN resultado;
END;$$;
CREATE OR REPLACE FUNCTION public.reservar_carpeta_reporte_servidor(p_parent text,p_nombre text,p_drive text) RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE resultado text;
BEGIN
 INSERT INTO public.reportes_carpetas(parent_id,nombre,drive_id) VALUES(p_parent,p_nombre,p_drive)
 ON CONFLICT(parent_id,nombre) DO UPDATE SET drive_id=reportes_carpetas.drive_id RETURNING drive_id INTO resultado;
 RETURN resultado;
END;$$;
CREATE OR REPLACE FUNCTION public.finalizar_reporte_servidor(p_id uuid,p_lease uuid,p_error text,p_ruta text DEFAULT NULL,p_sha text DEFAULT NULL,p_actor uuid DEFAULT NULL) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 UPDATE public.reportes_cierre SET estado=CASE WHEN p_error IS NULL THEN 'SUBIDO' ELSE 'ERROR' END,
  ultimo_error=left(p_error,400),ruta=coalesce(p_ruta,ruta),pdf_sha256=coalesce(p_sha,pdf_sha256),subido_en=CASE WHEN p_error IS NULL THEN now() ELSE subido_en END,
  proximo_intento=now()+least(3600,power(2,least(intentos,7))::integer*30)*interval '1 second',lease_id=NULL,lease_hasta=NULL
 WHERE id=p_id AND lease_id=p_lease AND lease_hasta>now();
 IF NOT FOUND THEN RAISE EXCEPTION 'La ejecución del reporte venció'; END IF;
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,usuario_id,entidad_referencia_id,tabla_referencia,descripcion,detalles_extra)
 VALUES(CASE WHEN p_error IS NULL THEN 'REPORTE_PDF_ARCHIVADO' ELSE 'REPORTE_PDF_PENDIENTE' END,p_actor,p_id,'reportes_cierre',
 CASE WHEN p_error IS NULL THEN 'PDF archivado en la carpeta central' ELSE 'Archivo PDF pendiente de reintento' END,jsonb_build_object('ruta',p_ruta,'sha256',p_sha,'error',left(p_error,400)));
END;$$;

CREATE OR REPLACE FUNCTION public.estado_archivo_reportes() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM public.validar_dashboard_hu028();
 RETURN jsonb_build_object('pendientes',(SELECT count(*) FROM public.reportes_cierre WHERE estado IN('PENDIENTE','PROCESANDO','ESPERA_DRIVE')),
 'subidos',(SELECT count(*) FROM public.reportes_cierre WHERE estado='SUBIDO'),'errores',(SELECT count(*) FROM public.reportes_cierre WHERE estado IN('ERROR','ERROR_CAPTURA')),
 'ultimos',coalesce((SELECT jsonb_agg(to_jsonb(r)) FROM (SELECT id,tipo,registro_id,codigo,estado,estado_final,fecha_cierre,tipo_carpeta,ultimo_error,ruta,drive_id FROM public.reportes_cierre ORDER BY creado_en DESC LIMIT 12) r),'[]'::jsonb));
END;$$;
CREATE OR REPLACE FUNCTION public.reactivar_archivos_reportes() RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM public.validar_dashboard_hu028();
 UPDATE public.reportes_cierre SET proximo_intento=now() WHERE estado IN('ERROR','PENDIENTE');
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,usuario_id,tabla_referencia,descripcion) VALUES('REPORTES_REINTENTO_SOLICITADO',auth.uid(),'reportes_cierre','Reintento de archivos pendientes solicitado');
 PERFORM public.solicitar_envio_reportes();
END;$$;
REVOKE ALL ON FUNCTION public.estado_archivo_reportes(),public.reactivar_archivos_reportes() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.estado_archivo_reportes(),public.reactivar_archivos_reportes() TO authenticated;
DO $$ DECLARE firma text; BEGIN
 FOREACH firma IN ARRAY ARRAY['datos_reporte_cierre_servidor(text,uuid)','capturar_reporte_cierre_servidor(text,uuid,text)','solicitar_envio_reportes()',
 'capturar_cierre_automatico_hu027()','reclamar_reporte_servidor(uuid)','bloquear_reportes_worker(uuid,boolean)','reservar_drive_id_reporte(uuid,uuid,text)',
 'finalizar_reporte_servidor(uuid,uuid,text,text,text,uuid)','reservar_carpeta_reporte_servidor(text,text,text)','pdf_listo_sin_drive_servidor(uuid,uuid,text)'] LOOP
 EXECUTE 'REVOKE ALL ON FUNCTION public.'||firma||' FROM PUBLIC,anon,authenticated'; EXECUTE 'GRANT EXECUTE ON FUNCTION public.'||firma||' TO service_role';
 END LOOP;
END $$;
-- Registros ya cerrados: se documenta que sus datos se recuperaron ahora, no al cierre original.
DO $$ DECLARE r record; BEGIN
 FOR r IN SELECT id FROM public.dispensaciones WHERE estado IN('ENTREGADO','CANCELADO') LOOP PERFORM public.capturar_reporte_cierre_servidor('FICHA',r.id,'HISTORICO_EXISTENTE'); END LOOP;
 FOR r IN SELECT id FROM public.pedidos_abastecimiento WHERE estado IN('COMPLETADO','CANCELADO','RECHAZADO') LOOP PERFORM public.capturar_reporte_cierre_servidor('ABASTECIMIENTO',r.id,'HISTORICO_EXISTENTE'); END LOOP;
END $$;
SELECT cron.schedule('sitra-archivar-reportes','* * * * *','select public.solicitar_envio_reportes()');
NOTIFY pgrst,'reload schema';
COMMIT;
