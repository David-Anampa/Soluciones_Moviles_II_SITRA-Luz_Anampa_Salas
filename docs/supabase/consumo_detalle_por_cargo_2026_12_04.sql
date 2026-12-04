BEGIN;
DO $$
DECLARE funcion record; ddl text;
BEGIN
 FOR funcion IN SELECT oid FROM pg_proc WHERE pronamespace='public'::regnamespace AND proname='detalle_dashboard_hu028' LOOP
 ddl:=pg_get_functiondef(funcion.oid);
 IF position('c.cantidad*c.costo,c.cantidad::bigint,c.medicamento_id,NULL' IN ddl)=0 THEN RAISE EXCEPTION 'Contrato detalle de consumo no reconocido'; END IF;
 ddl:=replace(ddl,'c.cantidad*c.costo,c.cantidad::bigint,c.medicamento_id,NULL','c.cantidad*c.valor,c.cantidad::bigint,c.medicamento_id,NULL');
 EXECUTE ddl;
 END LOOP;
END $$;
COMMIT;
