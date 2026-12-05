BEGIN;
-- Consulta acumulada, no crea stock en áreas ni modifica consumo/recepciones.
CREATE OR REPLACE FUNCTION public.consultar_recepciones_area_existencias(p_area text DEFAULT NULL)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
DECLARE v_areas jsonb; v_codigo text; v_recibidos jsonb;
BEGIN
 IF NOT EXISTS(SELECT 1 FROM public.profiles WHERE id=auth.uid() AND activo AND rol IN('ENFERMERIA','ADMINISTRADOR')) THEN
  RAISE EXCEPTION 'Solo personal del área o Administración' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_agg(jsonb_build_object('id',a.id,'codigo',a.codigo,'nombre',a.nombre,'activo',a.activo) ORDER BY a.nombre,a.codigo),'[]'::jsonb)
 INTO v_areas FROM public.areas a WHERE a.activo AND a.codigo NOT IN('ALMACEN','FARMACIA') AND public.puede_consultar_ficha_hu006(a.codigo);
 v_codigo:=coalesce(nullif(btrim(p_area),''),v_areas->0->>'codigo');
 IF v_codigo IS NULL THEN RETURN jsonb_build_object('areas',v_areas,'area',NULL,'recibidos','{}'::jsonb); END IF;
 IF NOT EXISTS(SELECT 1 FROM jsonb_array_elements(v_areas) a WHERE a->>'codigo'=v_codigo) THEN
  RAISE EXCEPTION 'Área no asignada o inactiva' USING ERRCODE='42501'; END IF;
 SELECT coalesce(jsonb_object_agg(x.medicamento_id::text,x.cantidad),'{}'::jsonb) INTO v_recibidos FROM (
  SELECT i.medicamento_id,sum(CASE WHEN l.cantidad IS NULL THEN i.cantidad_entregada ELSE l.cantidad END)::bigint cantidad
  FROM public.dispensaciones d JOIN public.dispensacion_items i ON i.dispensacion_id=d.id
  LEFT JOIN LATERAL(SELECT sum(dl.cantidad-dl.cantidad_reingresada)::bigint cantidad
    FROM public.dispensacion_item_lotes dl WHERE dl.dispensacion_item_id=i.id) l ON true
  WHERE d.area_origen=v_codigo AND d.estado='ENTREGADO' AND d.fecha_entrega IS NOT NULL
  GROUP BY i.medicamento_id
 ) x;
 RETURN jsonb_build_object('areas',v_areas,'area',v_codigo,'recibidos',v_recibidos);
END;$$;
REVOKE ALL ON FUNCTION public.consultar_recepciones_area_existencias(text) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.consultar_recepciones_area_existencias(text) TO authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;
