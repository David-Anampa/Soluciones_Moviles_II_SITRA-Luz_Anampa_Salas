BEGIN;
-- Solo añade identidad/recorrido al contrato existente; conserva sus permisos.
DO $$
DECLARE ddl text; ancla text:='jsonb_build_object(''id'',a.id,''evento'',a.tipo_evento,''fecha'',a.fecha,';
BEGIN
 ddl:=pg_get_functiondef('public.historial_pedido_abastecimiento(uuid)'::regprocedure);
 IF position('''usuario_id''' IN ddl)>0 THEN RETURN; END IF;
 IF position(ancla IN ddl)=0 THEN RAISE EXCEPTION 'Contrato de historial no reconocido'; END IF;
 ddl:=replace(ddl,ancla,ancla||'''usuario_id'',a.usuario_id,''usuario_rol'',p.rol,''area_origen'',a.area_origen,''area_destino'',a.area_destino,');
 EXECUTE ddl;
END $$;
NOTIFY pgrst,'reload schema';
COMMIT;
