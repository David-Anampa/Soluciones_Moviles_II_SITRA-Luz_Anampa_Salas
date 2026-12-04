-- Excepción única autorizada por el usuario: actualizar cargos existentes con precios actuales.
-- No instala sincronización automática ni modifica costos de lotes.
BEGIN;
LOCK TABLE public.dispensacion_items IN SHARE ROW EXCLUSIVE MODE;
CREATE TEMP TABLE precios_existentes_corte ON COMMIT DROP AS
SELECT di.id,di.dispensacion_id,di.medicamento_id,f.numero_ficha,f.tipo_atencion,m.precio_kairos,
 public.calcular_cargo_ficha(m.precio_venta,m.precio_kairos,f.tipo_atencion,fin.porcentaje_descuento,
 EXISTS(SELECT 1 FROM public.financiamiento_medicamentos fm WHERE fm.financiamiento_id=f.financiamiento_id AND fm.medicamento_id=di.medicamento_id)) cargo,
 to_jsonb(di) anterior
FROM public.dispensacion_items di JOIN public.dispensaciones f ON f.id=di.dispensacion_id
JOIN public.medicamentos m ON m.id=di.medicamento_id LEFT JOIN public.financiamientos fin ON fin.id=f.financiamiento_id
WHERE (f.tipo_atencion='PARTICULAR' AND m.precio_venta IS NOT NULL)
 OR (f.tipo_atencion IN ('SEGURO','CONVENIO') AND m.precio_kairos IS NOT NULL AND fin.id IS NOT NULL AND fin.tipo=f.tipo_atencion);
DO $$
DECLARE dato record; nuevo public.dispensacion_items; costos_antes jsonb; stock_antes jsonb;
BEGIN
 IF EXISTS(SELECT 1 FROM public.auditoria_trazabilidad WHERE tipo_evento='REVALORIZACION_INICIAL_CERRADA' AND detalles_extra->>'operacion'='cargos_existentes_2026_12_04') THEN
 RAISE EXCEPTION 'Esta actualización excepcional ya fue aplicada. No debe repetirse con precios futuros.';
 END IF;
 SELECT jsonb_agg(jsonb_build_array(id,costo_compra_lote) ORDER BY id) INTO costos_antes FROM public.dispensacion_item_lotes;
 SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id) INTO stock_antes FROM public.inventario_stock s;
 FOR dato IN SELECT * FROM precios_existentes_corte LOOP
 UPDATE public.dispensacion_items SET precio_kairos_aplicado=dato.precio_kairos,
 porcentaje_descuento_aplicado=(dato.cargo->>'descuento')::numeric,
 precio_unitario_aplicado=(dato.cargo->>'unitario')::numeric
 WHERE id=dato.id RETURNING * INTO nuevo;
 IF dato.anterior IS DISTINCT FROM to_jsonb(nuevo) THEN
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,medicamento_id,entidad_referencia_id,tabla_referencia,descripcion,estado_anterior,estado_nuevo,detalles_extra)
 VALUES('REVALORIZACION_INICIAL_FICHA',dato.medicamento_id,dato.id,'dispensacion_items','Actualización excepcional de precios de pedidos existentes autorizada por el usuario',dato.anterior,to_jsonb(nuevo),
 jsonb_build_object('origen','actualizacion_asistida','operacion','cargos_existentes_2026_12_04','ficha_id',dato.dispensacion_id,'numero_ficha',dato.numero_ficha,'tipo_atencion',dato.tipo_atencion,'motivo','Finalización de carga inicial: aplicar Venta o Kairos actuales según financiamiento. Los cambios futuros solo afectan nuevos pedidos.'));
 END IF;
 END LOOP;
 IF costos_antes IS DISTINCT FROM (SELECT jsonb_agg(jsonb_build_array(id,costo_compra_lote) ORDER BY id) FROM public.dispensacion_item_lotes)
 OR stock_antes IS DISTINCT FROM (SELECT jsonb_agg(to_jsonb(s) ORDER BY s.id) FROM public.inventario_stock s) THEN
 RAISE EXCEPTION 'No se permite modificar costos históricos ni existencias.';
 END IF;
 INSERT INTO public.auditoria_trazabilidad(tipo_evento,tabla_referencia,descripcion,detalles_extra)
 VALUES('REVALORIZACION_INICIAL_CERRADA','dispensacion_items','Finalizada actualización excepcional de cargos existentes',jsonb_build_object('origen','actualizacion_asistida','operacion','cargos_existentes_2026_12_04','items_con_precio_disponible',(SELECT count(*) FROM precios_existentes_corte),'items_sin_precio_actual_o_financiamiento',(SELECT count(*) FROM public.dispensacion_items di WHERE NOT EXISTS(SELECT 1 FROM precios_existentes_corte c WHERE c.id=di.id))));
END $$;
COMMIT;
