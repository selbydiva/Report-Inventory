-- Create Function to Aggregate child's Data and Update Parent's Data
CREATE OR REPLACE FUNCTION agg_child_btravel(p_induk_id BIGINT)
RETURNS void
LANGUAGE plpgsql
AS $$
DECLARE
    emisi NUMERIC;
	total NUMERIC;
	agg_error NUMERIC;
BEGIN
	 SELECT COALESCE(SUM(t.total_emisi), 0) 
	 	INTO total
        FROM (
            SELECT SUM(a1.emission) AS total_emisi
            FROM svac36_travel_departures a1
            WHERE a1.svac36_employee_btravel_id = p_induk_id

            UNION ALL
            SELECT SUM(a2.emission) AS total_emisi
            FROM svac36_travel_inevents a2
            WHERE a2.svac36_employee_btravel_id = p_induk_id

            UNION ALL
            SELECT SUM(a3.emission) AS total_emisi
            FROM svac36_travel_returns a3
            WHERE a3.svac36_employee_btravel_id = p_induk_id

            UNION ALL
            SELECT SUM(a4.emission) AS total_emisi
            FROM svac36_accommodations a4
            WHERE a4.svac36_employee_btravel_id = p_induk_id
        ) t;

		SELECT func_report_error_agg(s.error_margin_pct, s.emission) 
		INTO agg_error
		FROM
		
		((SELECT sum(v.emission) as emission, 
		max(v.error_margin_pct) as error_margin_pct 
		FROM
		(SELECT sv.code as vehicle_code, sm.name as som_name, svac.emission as emission, svac.error_margin_pct as error_margin_pct FROM
					svac36_travel_departures svac
					JOIN source_vehicles sv ON sv.id = svac.source_vehicle_id
					JOIN source_materials sm ON sm.id = svac.source_material_id
					WHERE svac.svac36_employee_btravel_id = p_induk_id
		            AND svac.error_margin_pct IS NOT NULL
		
		UNION ALL
		
		SELECT sv.code as vehicle_code, sm.name as som_name, svac.emission as emission, svac.error_margin_pct as error_margin_pct FROM
					svac36_travel_inevents svac
					JOIN source_vehicles sv ON sv.id = svac.source_vehicle_id
					JOIN source_materials sm ON sm.id = svac.source_material_id
					WHERE svac.svac36_employee_btravel_id = p_induk_id
		            AND svac.error_margin_pct IS NOT NULL
		            
		 UNION ALL
		 
		 SELECT sv.code as vehicle_code, sm.name as som_name, svac.emission as emission, svac.error_margin_pct as error_margin_pct FROM
					svac36_travel_returns svac
					JOIN source_vehicles sv ON sv.id = svac.source_vehicle_id
					JOIN source_materials sm ON sm.id = svac.source_material_id
					WHERE svac.svac36_employee_btravel_id = p_induk_id
		            AND svac.error_margin_pct IS NOT NULL) v
		
		GROUP BY v.vehicle_code, v.som_name)
		
		UNION ALL
		
		SELECT SUM(a4.emission) as emission, func_report_error_agg(a4.error_margin_pct, a4.emission) as error_margin_pct
		            FROM svac36_accommodations a4
		            WHERE a4.svac36_employee_btravel_id = p_induk_id AND
					a4.error_margin_pct IS NOT NULL) s
		WHERE s.error_margin_pct IS NOT NULL;
	--RAISE EXCEPTION 'agg_error %',agg_error;
			

	--RAISE EXCEPTION 'total %',total;
    UPDATE svac36_employee_btravels i
	
    SET emission = total
	where i.id = p_induk_id;

	UPDATE svac36_employee_btravels i
	
    SET error_margin_pct = agg_error
	where i.id = p_induk_id;

	UPDATE svac36_employee_btravels i
	
    SET error_margin_abs = total * agg_error / 100
	where i.id = p_induk_id;
	--RAISE EXCEPTION 'p_induk_id %',p_induk_id; 

END;
$$;

-- Cretae Function Trigger to Run agg_child_btravel Function
CREATE OR REPLACE FUNCTION trigger_agg_child_btravel()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM agg_child_btravel(
        COALESCE(NEW.svac36_employee_btravel_id,
                 OLD.svac36_employee_btravel_id)
    );
	
    RETURN NULL;
END;
$$;

-- DROP TRIGGER IF EXISTS trg_departures_recalc_emisi ON svac36_travel_departures;
-- DROP TRIGGER IF EXISTS trg_inevents_recalc_emisi ON svac36_travel_inevents;
-- DROP TRIGGER IF EXISTS trg_returns_recalc_emisi ON svac36_travel_returns;
-- DROP TRIGGER IF EXISTS trg_accommodation_recalc_emisi ON svac36_accommodations;

-- Embed trigger_agg_child_btravel Trigger to svac36_travel_departures
CREATE TRIGGER trigger_agg_child_btravel_departure
AFTER INSERT OR UPDATE  OF emission
ON svac36_travel_departures
FOR EACH row
EXECUTE FUNCTION trigger_agg_child_btravel();

-- Embed trigger_agg_child_btravel Trigger to svac36_travel_inevents
CREATE TRIGGER trigger_agg_child_btravel_inevent
AFTER INSERT OR UPDATE  OF emission
ON svac36_travel_inevents
FOR EACH row
EXECUTE FUNCTION trigger_agg_child_btravel();

-- Embed trigger_agg_child_btravel Trigger to svac36_travel_returns
CREATE TRIGGER trigger_agg_child_btravel_return
AFTER INSERT OR UPDATE  OF emission
ON svac36_travel_returns
FOR EACH row
EXECUTE FUNCTION trigger_agg_child_btravel();

-- Embed trigger_agg_child_btravel Trigger to svac36_accommodations
CREATE TRIGGER trigger_agg_child_btravel_accommodation
AFTER INSERT OR UPDATE  OF emission 
ON svac36_accommodations
FOR EACH row
EXECUTE FUNCTION trigger_agg_child_btravel();