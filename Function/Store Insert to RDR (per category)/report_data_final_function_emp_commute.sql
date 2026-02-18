CREATE OR REPLACE FUNCTION report_data_final_function_emp_commute(input_emission_report_id BIGINT)
RETURNS TABLE (emission_report_id BIGINT, component_code TEXT, component_value VARCHAR, created_at TIMESTAMP, updated_at TIMESTAMP)
AS $$
DECLARE
	report_startperiod DATE;
	report_endperiod DATE;
	component_each_id BIGINT;
	calculation_type TEXT;
	rdr_table TEXT;
	sum_emission DECIMAL;
	agg_uncertainty DECIMAL;
	total_agg DECIMAL;
	material_usage_name TEXT;
	sum_emission_list DECIMAL[] := ARRAY[]::DECIMAL[];
	agg_uncertainty_list DECIMAL[] := ARRAY[]::DECIMAL[];
	final_agg_uncertainty DECIMAL;
	gas_id BIGINT;
	formula RECORD;  
	record_data RECORD;
	sql TEXT;
	sql_2 TEXT;
	sql_5 TEXT;
	sql_6 TEXT;
	sql_7 TEXT;
	emission_each_som DECIMAL;
	sum_emission_total_stat_mob DECIMAL;
	pct_material_usage DECIMAL;
	agg_uncertainty_stat_mob DECIMAL;
	found_rows BOOLEAN := FALSE;
	component_name_text VARCHAR;
	has_rows BOOLEAN;
	column_exists BOOLEAN;
	r RECORD;
	rdr_tables_array TEXT[] := ARRAY[
		'svac37_emp_commute_rdrs'
        -- Add more tables as needed
    ];
	
BEGIN
	
	-- Get report start period 
	SELECT period_value INTO report_startperiod FROM period_lists
	WHERE id = (
	SELECT start_period FROM emission_reports WHERE id = input_emission_report_id
	);

	-- Get report end period
	SELECT period_value INTO report_endperiod FROM period_lists
	WHERE id = (
	SELECT end_period FROM emission_reports WHERE id = input_emission_report_id
	);

	-- Looping each component that related to iso and ghg component
	FOR component_each_id IN
		SELECT DISTINCT rcr.report_component_id
		    FROM report_component_report_isoghg rcr
		    JOIN material_usage_report_component_rdr_table murc
		        ON murc.report_component_id = rcr.report_component_id
		    JOIN rdr_tables rt
		        ON rt.id = murc.rdr_table_id
		    WHERE rt.rdr_table_name = ANY(rdr_tables_array)
			
	LOOP
		
		SELECT component_type INTO calculation_type FROM report_components
		WHERE id = component_each_id;
		-- Get gas_id for its component
		select component_name INTO component_name_text FROM report_components WHERE id = component_each_id;
		RAISE NOTICE 'component_name_text %', component_name_text;
		
		
		
		IF calculation_type = 'fullemission' THEN -- Condition if calculation_type = fullemission
			total_agg := 0;
			
			-- Looping each record from pivot table material_usage_report_component_rdr_table that containt component_id
			FOR formula IN
				SELECT * FROM material_usage_report_component_rdr_table
				WHERE report_component_id = component_each_id
			LOOP
				

				-- Get rdr_table_name for corresponding record (formula)
				SELECT rdr_table_name INTO rdr_table FROM rdr_tables WHERE id = formula.rdr_table_id;
				sql := 'SELECT sum(emission) FROM ' || quote_ident(rdr_table) ||
		           		'  WHERE period_list_id_period_value >= $1 AND period_list_id_period_value <= $2 AND emission_report_id = $3';
				EXECUTE sql INTO sum_emission USING report_startperiod, report_endperiod, input_emission_report_id;


				-- Summing each total_agg from each looping
				total_agg = sum_emission;
				sql_5 := format( 'SELECT EXISTS (SELECT 1 FROM %I WHERE period_list_id_period_value >= $1 AND period_list_id_period_value <= $2 AND emission_report_id = $3)', rdr_table); 
				EXECUTE sql_5 INTO has_rows using report_startperiod, report_endperiod, input_emission_report_id; 
				IF NOT has_rows THEN 
					total_agg := 0; 
				END IF;		
			END LOOP;
			
		ELSIF calculation_type = 'uncertainty' THEN  -- Condition if calculation_type = uncertainty
			-- Looping each record from pivot table material_usage_report_component_rdr_table that containt component_id
			
			FOR formula IN
				SELECT * FROM material_usage_report_component_rdr_table
				WHERE report_component_id = component_each_id
			LOOP

				-- Get rdr_table_name for corresponding record (formula)
				SELECT rdr_table_name INTO rdr_table FROM rdr_tables WHERE id = formula.rdr_table_id;	
				sql := 'SELECT  func_report_error_agg(error_margin_pct, emission) FROM ' || quote_ident(rdr_table) || ' WHERE period_list_id_period_value >= $1 AND period_list_id_period_value <= $2 AND emission_report_id = $3';
				EXECUTE sql INTO agg_uncertainty USING report_startperiod, report_endperiod, input_emission_report_id;
				total_agg = agg_uncertainty;
				sql_5 := format( 'SELECT EXISTS (SELECT 1 FROM %I WHERE period_list_id_period_value >= $1 AND period_list_id_period_value <= $2 AND emission_report_id = $3)', rdr_table); 
				EXECUTE sql_5 INTO has_rows using report_startperiod, report_endperiod, input_emission_report_id; 
				IF NOT has_rows THEN 
					total_agg := 0; 
				END IF;
			END LOOP;
		END IF;

		-- Declare output
		emission_report_id := input_emission_report_id;
		component_value := round(total_agg, 2);
		SELECT rc.component_code INTO component_code FROM report_components rc WHERE rc.id = component_each_id;
		created_at := NOW();
		updated_at := NOW();
		RAISE NOTICE '-- TOTAL RESULT';
		RAISE NOTICE 'emission_report_id %',emission_report_id;
		RAISE NOTICE 'component_value %',component_value;
		RAISE NOTICE 'component_code %',component_code;
		-- Store data to 'virtual table'
		RETURN NEXT;
	END LOOP;
END;
$$ LANGUAGE plpgsql; 