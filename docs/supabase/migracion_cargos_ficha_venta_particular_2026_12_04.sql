BEGIN;
-- Base del cargo separada del costo de compra y del consumo de inventario.
CREATE OR REPLACE FUNCTION public.calcular_cargo_ficha(p_venta numeric,p_kairos numeric,p_tipo text,p_descuento numeric,p_cubierto boolean)
RETURNS jsonb LANGUAGE plpgsql IMMUTABLE SET search_path='' AS $$
DECLARE base numeric; descuento numeric:=0;
BEGIN
 IF p_tipo='PARTICULAR' THEN base:=p_venta;
 ELSIF p_tipo IN ('SEGURO','CONVENIO') THEN
  base:=p_kairos;
  IF coalesce(p_cubierto,false) THEN descuento:=coalesce(p_descuento,0); END IF;
 ELSE RAISE EXCEPTION 'Tipo de atención no reconocido.'; END IF;
 IF descuento<0 OR descuento>100 THEN RAISE EXCEPTION 'El descuento debe estar entre 0 y 100.'; END IF;
 RETURN jsonb_build_object('descuento',descuento,'unitario',CASE WHEN base IS NULL THEN NULL ELSE round(base*(1-descuento/100.0),2) END);
END;$$;
REVOKE ALL ON FUNCTION public.calcular_cargo_ficha(numeric,numeric,text,numeric,boolean) FROM PUBLIC,anon,authenticated;
DO $m$
DECLARE ddl text; inicio integer; fin integer; bloque text;
BEGIN
 ddl:=replace(pg_get_functiondef('public.registrar_ficha_hu003(uuid,uuid,jsonb)'::regprocedure),E'\r','');
 IF position('public.calcular_cargo_ficha(' IN ddl)>0 THEN RETURN; END IF;
 inicio:=position('    v_descuento := 0;' IN ddl);
 fin:=position(E'\n    INSERT INTO public.dispensacion_items(' IN substring(ddl FROM inicio));
 IF inicio=0 OR fin=0 OR position('v_tipo_atencion' IN ddl)=0 THEN RAISE EXCEPTION 'Contrato de registro de fichas no reconocido.'; END IF;
 bloque:=$b$    SELECT (cargo->>'descuento')::numeric,(cargo->>'unitario')::numeric
      INTO v_descuento,v_precio_unit
      FROM (SELECT public.calcular_cargo_ficha(
        v_med.precio_venta,v_med.precio_kairos,v_tipo_atencion,v_fin.porcentaje_descuento,
        EXISTS(SELECT 1 FROM public.financiamiento_medicamentos fm WHERE fm.financiamiento_id=v_fin.id AND fm.medicamento_id=v_med_id)
      ) cargo) calculo;
$b$;
 ddl:=overlay(ddl PLACING bloque FROM inicio FOR fin-1);
 EXECUTE ddl;
END $m$;
NOTIFY pgrst,'reload schema';
COMMIT;
