-- Actualización autorizada: costos por unidad, confirmados el 04/12/2026.
BEGIN;
DO $$
DECLARE dato record; anterior public.medicamentos; nuevo public.medicamentos; viejo_lote public.lotes; nuevo_lote public.lotes; adrenalina public.medicamentos; fk record; cuantos bigint; vinculados bigint:=0;
BEGIN
 FOR dato IN SELECT * FROM (VALUES
 ('7750215005678','PARACETAMOL 10MG/1ML INY X 10',27.10,36.00,38.20,'FRESENIUS KABI','FARM-AMP0057'),
 ('7750215006543','CEFTRIAXONA 1GR IM/IV INY X 10',10.90,15.00,15.40,'DANY','FARM-AMP0173'),
 ('7750215009012','FENTANILO 0.5MG/10ML SOL INY X 10',37.60,50.00,53.00,'VITALIS',NULL)
 ) AS t(gtin,nombre,costo,venta,kairos,laboratorio,codigo)
 LOOP
 SELECT * INTO STRICT anterior FROM public.medicamentos m WHERE m.gtin=dato.gtin FOR UPDATE;
 UPDATE public.medicamentos SET nombre_comercial=dato.nombre,laboratorio=dato.laboratorio,cod_art=coalesce(dato.codigo,anterior.cod_art),precio_venta=dato.venta,precio_kairos=dato.kairos,categoria='MEDICAMENTO' WHERE id=anterior.id RETURNING * INTO nuevo;
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,medicamento_id,entidad_referencia_id,tabla_referencia,descripcion,estado_anterior,estado_nuevo,detalles_extra)
 VALUES('MEDICAMENTO_EDITADO',anterior.id,anterior.id,'medicamentos','Datos y precios proporcionados por el usuario',to_jsonb(anterior),to_jsonb(nuevo),jsonb_build_object('origen','actualizacion_asistida','motivo','Corrección expresa del catálogo; costos confirmados por unidad','costo_unitario_confirmado',dato.costo,'costo_pendiente_ingreso_lote',NOT EXISTS(SELECT 1 FROM public.lotes WHERE medicamento_id=anterior.id),'codigo_pendiente_confirmacion',dato.codigo IS NULL));
 FOR viejo_lote IN SELECT * FROM public.lotes WHERE medicamento_id=anterior.id FOR UPDATE LOOP
 UPDATE public.lotes SET precio_compra=dato.costo,laboratorio=dato.laboratorio WHERE id=viejo_lote.id RETURNING * INTO nuevo_lote;
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,medicamento_id,lote_id,entidad_referencia_id,tabla_referencia,descripcion,estado_anterior,estado_nuevo,detalles_extra)
 VALUES('CORRECCION_DATOS_LOTE',anterior.id,viejo_lote.id,viejo_lote.id,'lotes','Costo unitario y laboratorio corregidos por instrucción del usuario',to_jsonb(viejo_lote),to_jsonb(nuevo_lote),jsonb_build_object('origen','actualizacion_asistida','motivo','Costo confirmado por unidad; sin modificar existencias ni valorizaciones históricas'));
 END LOOP;
 END LOOP;
 SELECT * INTO STRICT adrenalina FROM public.medicamentos WHERE gtin='7750215007890' FOR UPDATE;
 FOR fk IN SELECT c.conrelid::regclass AS tabla,a.attname AS columna FROM pg_constraint c JOIN pg_attribute a ON a.attrelid=c.conrelid AND a.attnum=c.conkey[1] WHERE c.contype='f' AND c.confrelid='public.medicamentos'::regclass LOOP
 EXECUTE format('SELECT count(*) FROM %s WHERE %I=$1',fk.tabla,fk.columna) INTO cuantos USING adrenalina.id;
 vinculados:=vinculados+cuantos;
 END LOOP;
 IF vinculados=0 THEN
 DELETE FROM public.medicamentos WHERE id=adrenalina.id;
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,entidad_referencia_id,tabla_referencia,descripcion,estado_anterior,detalles_extra) VALUES('MEDICAMENTO_ELIMINADO',adrenalina.id,'medicamentos','Adrenalina eliminada por solicitud del usuario',to_jsonb(adrenalina),jsonb_build_object('origen','actualizacion_asistida','registros_relacionados',0,'motivo','Retirar registro solicitado sin movimientos ni vínculos'));
 ELSE
 UPDATE public.medicamentos SET activo=false WHERE id=adrenalina.id RETURNING * INTO nuevo;
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,medicamento_id,entidad_referencia_id,tabla_referencia,descripcion,estado_anterior,estado_nuevo,detalles_extra) VALUES('MEDICAMENTO_RETIRADO_CATALOGO',adrenalina.id,adrenalina.id,'medicamentos','Adrenalina retirada por solicitud del usuario conservando vínculos',to_jsonb(adrenalina),to_jsonb(nuevo),jsonb_build_object('origen','actualizacion_asistida','registros_relacionados',vinculados));
 END IF;
END $$;
COMMIT;
