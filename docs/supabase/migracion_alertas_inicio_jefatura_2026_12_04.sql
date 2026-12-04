BEGIN;
CREATE OR REPLACE FUNCTION public.alertas_inicio_jefatura_hu028() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path='' AS $$
BEGIN
 PERFORM public.validar_dashboard_hu028();
 RETURN jsonb_build_object(
 'critico',(SELECT count(*) FROM public.hu028_alertas WHERE tipo='CRITICO'),
 'fefo',(SELECT count(*) FROM public.hu028_alertas WHERE tipo='FEFO'),
 'vencidos',(SELECT count(*) FROM public.hu028_alertas WHERE tipo='VENCIDOS'));
END;$$;
REVOKE ALL ON FUNCTION public.alertas_inicio_jefatura_hu028() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.alertas_inicio_jefatura_hu028() TO authenticated;
NOTIFY pgrst,'reload schema';
COMMIT;
