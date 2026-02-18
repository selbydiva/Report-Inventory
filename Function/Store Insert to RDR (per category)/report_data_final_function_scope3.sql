CREATE OR REPLACE FUNCTION report_data_final_function_scope3(input_emission_report_id BIGINT)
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
		
		'svac3i4i1_guest_transport_rdrs',
		'svac3i4i2_freight_upstream_rdrs',
		'svac3i9_freight_downstream_rdrs'
		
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
		RAISE NOTICE 'component_each_id %',component_each_id;
		SELECT component_type INTO calculation_type FROM report_components
		WHERE id = component_each_id;
		-- Get gas_id for its component
		select component_name INTO component_name_text FROM report_components WHERE id = component_each_id;
		RAISE NOTICE 'component_name_text %', component_name_text;
		
		SELECT green_house_gases_id INTO gas_id FROM report_components WHERE id = component_each_id;
		
		IF calculation_type = 'fullemission' THEN -- Condition if calculation_type = fullemission
			total_agg := 0;
			
			-- Looping each record from pivot table material_usage_report_component_rdr_table that containt component_id
			FOR formula IN
				SELECT * FROM material_usage_report_component_rdr_table
				WHERE report_component_id = component_each_id
			LOOP
				
				-- Get material_usage_name for corresponding record (formula)
				
				SELECT name INTO material_usage_name FROM material_usages WHERE id = formula.material_usage_id;
				RAISE NOTICE 'material_usage_name %',material_usage_name;
				-- Get rdr_table_name for corresponding record (formula)
				SELECT rdr_table_name INTO rdr_table FROM rdr_tables WHERE id = formula.rdr_table_id;
				sql := 'SELECT sum(emission) FROM ' || quote_ident(rdr_table) ||
		           		'  WHERE period_list_id_period_value BETWEEN $1 AND $2 AND emission_report_id = $3';
				EXECUTE sql INTO sum_emission USING report_startperiod, report_endperiod, input_emission_report_id;


				-- Summing each total_agg from each looping
				total_agg = sum_emission;
				sql_5 := format( 'SELECT EXISTS (SELECT 1 FROM %I WHERE period_list_id_period_value BETWEEN $1 AND $2)', rdr_table); EXECUTE sql_5 INTO has_rows using report_startperiod, report_endperiod; IF NOT has_rows THEN total_agg := 0; END IF;
				
				
				
			END LOOP;
			
		ELSIF calculation_type = 'uncertainty' THEN  -- Condition if calculation_type = uncertainty

			
			-- Looping each record from pivot table material_usage_report_component_rdr_table that containt component_id
			DROP TABLE IF EXISTS temp_results_sql;
			CREATE TEMP TABLE temp_results_sql (
					    source_material VARCHAR,
					    total_emission DECIMAL,
					    error_margin_pct DECIMAL,
						source_vehicle VARCHAR NULL
					);
			FOR formula IN
				SELECT * FROM material_usage_report_component_rdr_table
				WHERE report_component_id = component_each_id
			LOOP
				-- Get material_usage_name for corresponding record (formula)
				SELECT name INTO material_usage_name FROM material_usages WHERE id = formula.material_usage_id;

				-- Get rdr_table_name for corresponding record (formula)
				SELECT rdr_table_name INTO rdr_table FROM rdr_tables WHERE id = formula.rdr_table_id;

				SELECT EXISTS (
			        SELECT 1
			        FROM information_schema.columns
			        WHERE table_name = rdr_table
			          AND column_name = 'source_vehicle_id_code'
			    ) INTO column_exists;

				IF NOT column_exists  THEN
					sql := 'INSERT INTO temp_results_sql (source_material, total_emission, error_margin_pct) 
					SELECT source_material_id_name, SUM(emission) AS total_emission, MAX(error_margin_pct) AS error_margin_pct FROM ' || quote_ident(rdr_table) ||
		           		'  WHERE period_list_id_period_value BETWEEN $1 AND $2 AND emission_report_id = $3 GROUP BY source_material_id_name';
					EXECUTE sql USING report_startperiod, report_endperiod, input_emission_report_id;
				ELSE 
					sql := 'INSERT INTO temp_results_sql (source_material, total_emission, error_margin_pct, source_vehicle) 
					SELECT source_material_id_name, SUM(emission) AS total_emission, MAX(error_margin_pct) AS error_margin_pct, source_vehicle_id_code FROM ' || quote_ident(rdr_table) ||
		           		'  WHERE period_list_id_period_value BETWEEN $1 AND $2 AND emission_report_id = $3 GROUP BY source_material_id_name, source_vehicle_id_code';
					EXECUTE sql USING report_startperiod, report_endperiod, input_emission_report_id;
				END IF;
			END LOOP;
			SELECT sum(total_emission), func_report_error_agg(error_margin_pct, total_emission) INTO sum_emission, agg_uncertainty FROM 
				 temp_results_sql;
			--RAISE NOTICE 'agg_uncertainty %',agg_uncertainty;

			total_agg := agg_uncertainty;
			sql_6 := format( 'SELECT EXISTS (SELECT 1 FROM %I WHERE period_list_id_period_value BETWEEN $1 AND $2)', rdr_table ); EXECUTE sql_6 INTO has_rows  using report_startperiod, report_endperiod; IF NOT has_rows THEN total_agg := 0; END IF;
			--RAISE NOTICE 'total_agg %',total_agg;
		ELSIF calculation_type = 'gasemission' THEN -- Condition if calculation_type = gasemission
			
			total_agg := 0;

			-- Looping each record from pivot table material_usage_report_component_rdr_table that containt component_id
			FOR formula IN
				SELECT * FROM material_usage_report_component_rdr_table
				WHERE report_component_id = component_each_id
				
			LOOP 
				-- Get material_usage_name for corresponding record (formula)
				SELECT name INTO material_usage_name FROM material_usages WHERE id = formula.material_usage_id;

				-- Get rdr_table_name for corresponding record (formula)
				SELECT rdr_table_name INTO rdr_table FROM rdr_tables WHERE id = formula.rdr_table_id;
				
				
				-- Check if material_usage_id_name column exist in the record (formula)
				
					 
				
					sql := 'SELECT * FROM ' || quote_ident(rdr_table) ||
		           		' WHERE period_list_id_period_value BETWEEN $1 AND $2 AND emission_report_id = $3';

					-- Looping each row from rdr_table
					FOR record_data IN EXECUTE sql USING report_startperiod, report_endperiod, input_emission_report_id
					LOOP

						-- Calculate emission from(consumption x gas ef)
						SELECT record_data.emission * (gef.ef_value/
							(SELECT sum(gef.ef_value) FROM gas_emission_factors gef WHERE gef.source_material_id = (SELECT id FROM source_materials 
								WHERE name = record_data.source_material_id_name)
								))
						INTO emission_each_som 
						FROM gas_emission_factors gef
						WHERE gef.source_material_id = (SELECT id FROM source_materials WHERE name = record_data.source_material_id_name) 
						AND gef.green_house_gases_id = gas_id;
						--RAISE NOTICE 'emission_each_som %', emission_each_som;
						
						total_agg := total_agg + emission_each_som;
						sql_7 := format( 'SELECT EXISTS (SELECT 1 FROM %I WHERE period_list_id_period_value BETWEEN $1 AND $2)', rdr_table ); EXECUTE sql_7 INTO has_rows using report_startperiod, report_endperiod; IF NOT has_rows THEN total_agg := 0; END IF;
						-- RAISE NOTICE 'total_agg GAS%', total_agg;
					END LOOP;				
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

SELECT report_data_final_function(57)
SELECT report_data_final_function(56)
SELECT report_data_final_function_scope2(152);
SELECT * FROM svac21_electricity_rdrs;
--DELETE FROM svac21_electricity_rdrs;
SELECT * FROM svac21_electricities;
SELECT * FROM settings;
SELECT * FROM emission_reports
SELECT * FROM report_data_finals WHERE emission_report_id = 152;
SELECT som.name, gef.ef_value FROM gas_emission_factors gef JOIN source_materials som on som.id=gef.source_material_id where som.name in('LPG','CNG') 

INSERT INTO emission_reports (user_id, report_title, report_code, start_period,end_period) VALUES (4, 'XX', 'XX', 7,19);
SELECT report_data_final_function(330)
SELECT * FROM emission_reports where id = 344;
SELECT * FROM report_data_finals where emission_report_id = 350 and component_value = '0.00';
SELECT report_data_final_function_scope3(423);
SELECT * FROM REPORT_DA
SELECT * FROM svac3i13i4_electricity_downstream_rdrs;
SELECT * FROM svac3i5i2_offsite_wastewater_rdrs;
SELECT * FROM svac3i3_td_loss_electricity_rdrs;
SELECT * FROM svac36_employee_btravel_rdrs;
SELECT * FROM svac36_employee_btravels;
