-- Corrección solicitada por el usuario el 04/12/2026. No es una prueba.
-- Costo de caja 163.62 / 100 = 1.6362; precio_compra NUMERIC(12,2) guarda 1.64.
BEGIN;
DO $$
DECLARE a public.medicamentos; actualizado public.medicamentos; ins public.medicamentos;
 lote public.lotes; lote_nuevo public.lotes; stock_antes jsonb; stock_despues jsonb;
 lab_existia boolean; lab_id uuid;
BEGIN
 SELECT * INTO a FROM public.medicamentos WHERE gtin='7750215001234' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'No se encontró Amoxicilina por su GTIN confirmado.'; END IF;
 SELECT * INTO ins FROM public.medicamentos WHERE gtin='7750215003456' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'No se encontró Insulina por su GTIN confirmado.'; END IF;
 SELECT * INTO lote FROM public.lotes WHERE medicamento_id=a.id AND numero_lote='L2026-A15' FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'No se encontró el lote confirmado L2026-A15.'; END IF;
 SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id) INTO stock_antes FROM public.inventario_stock s
 JOIN public.lotes l ON l.id=s.lote_id WHERE l.medicamento_id IN (a.id,ins.id);
 SELECT EXISTS(SELECT 1 FROM public.laboratorios WHERE clave=public.clave_laboratorio('FARMINDUSTRIA')) INTO lab_existia;
 UPDATE public.medicamentos SET nombre_comercial='AMOXICILINA 500MG TAB X 100',laboratorio='FARMINDUSTRIA',
 cod_art='FARM-MGE0087',precio_venta=0.80,precio_kairos=1.10,categoria='MEDICAMENTO' WHERE id=a.id
 RETURNING * INTO actualizado;
 IF to_jsonb(a) IS DISTINCT FROM to_jsonb(actualizado) THEN
  INSERT INTO public.auditoria_trazabilidad(tipo_evento,medicamento_id,entidad_referencia_id,tabla_referencia,descripcion,estado_anterior,estado_nuevo,detalles_extra)
  VALUES('MEDICAMENTO_EDITADO',a.id,a.id,'medicamentos','Datos de Amoxicilina corregidos por instrucción del usuario',to_jsonb(a),to_jsonb(actualizado),
   jsonb_build_object('origen','actualizacion_asistida','motivo','Nombre, laboratorio, código y precios expresamente proporcionados por el usuario. Sin cambiar GTIN ni existencias.'));
 END IF;
 IF NOT lab_existia THEN
  SELECT id INTO lab_id FROM public.laboratorios WHERE clave=public.clave_laboratorio('FARMINDUSTRIA');
  INSERT INTO public.auditoria_trazabilidad(tipo_evento,entidad_referencia_id,tabla_referencia,descripcion,detalles_extra)
  VALUES('LABORATORIO_CREADO',lab_id,'laboratorios','FARMINDUSTRIA incorporado por corrección solicitada del medicamento',jsonb_build_object('origen','actualizacion_asistida'));
 END IF;
 UPDATE public.lotes SET precio_compra=round(163.62::numeric/100,2),laboratorio='FARMINDUSTRIA'
 WHERE id=lote.id RETURNING * INTO lote_nuevo;
 IF to_jsonb(lote) IS DISTINCT FROM to_jsonb(lote_nuevo) THEN
  INSERT INTO public.auditoria_trazabilidad(tipo_evento,medicamento_id,lote_id,entidad_referencia_id,tabla_referencia,descripcion,estado_anterior,estado_nuevo,detalles_extra)
  VALUES('CORRECCION_DATOS_LOTE',a.id,lote.id,lote.id,'lotes','Costo y laboratorio de Amoxicilina proporcionados por el usuario',to_jsonb(lote),to_jsonb(lote_nuevo),
   jsonb_build_object('origen','actualizacion_asistida','motivo','Costo de caja confirmado por el usuario; división entre 100 unidades',
    'costo_caja',163.62,'unidades_caja',100,'costo_unitario_exacto',163.62::numeric/100,'costo_unitario_guardado',round(163.62::numeric/100,2),
    'sin_reescribir_cargos_historicos',true));
 END IF;
 IF ins.activo THEN
  UPDATE public.medicamentos SET activo=false WHERE id=ins.id RETURNING * INTO actualizado;
  INSERT INTO public.auditoria_trazabilidad(tipo_evento,medicamento_id,entidad_referencia_id,tabla_referencia,descripcion,estado_anterior,estado_nuevo,detalles_extra)
  VALUES('MEDICAMENTO_RETIRADO_CATALOGO',ins.id,ins.id,'medicamentos','Insulina retirada del catálogo activo por solicitud del usuario',to_jsonb(ins),to_jsonb(actualizado),
   jsonb_build_object('origen','actualizacion_asistida','motivo','Conservar stock, lotes y fichas vinculadas; no realizar eliminación física',
    'items_ficha_vinculados',(SELECT count(*) FROM public.dispensacion_items WHERE medicamento_id=ins.id),
    'lotes',(SELECT count(*) FROM public.lotes WHERE medicamento_id=ins.id)));
 END IF;
 SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id) INTO stock_despues FROM public.inventario_stock s
 JOIN public.lotes l ON l.id=s.lote_id WHERE l.medicamento_id IN (a.id,ins.id);
 IF stock_antes IS DISTINCT FROM stock_despues THEN RAISE EXCEPTION 'La operación no debe modificar existencias.'; END IF;
END $$;
COMMIT;
