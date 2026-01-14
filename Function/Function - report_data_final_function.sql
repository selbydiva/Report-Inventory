CREATE OR REPLACE FUNCTION report_data_final_function_scope1(input_emission_report_id BIGINT)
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
	rdr_tables TEXT[] := ARRAY[
		'svac12_gas_rdrs',
        'svac11_fuel_rdrs',
		'svac13_altfuel_rdrs',
		'svac14_refrigerant_rdrs',
		'svac15_wastewater_rdrs',
		'svac16_solidwaste_rdrs',
		'svac3i5i2_offsite_wastewater_rdrs',
		'svac3i5i1_offsite_waste_rdrs',
		'svac3i8i1_fuel_upstream_rdrs',
		'svac3i8i2_gas_upstream_rdrs',
		'svac3i8i3_refrigerant_upstream_rdrs',
		'svac3i13i3_refrigerant_downstream_rdrs',
		'svac3i13i2_gas_downstream_rdrs',
		'svac3i13i1_fuel_downstream_rdrs'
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
	-- For Example : component that related to svac12_gas_rdrs is CA Mobile Combustion Total, CA Mobile Gasses Consumption, CA Mobile Combustion CH4, etc.
	FOR component_each_id IN
		SELECT DISTINCT rcr.report_component_id
		    FROM report_component_report_isoghg rcr
		    JOIN material_usage_report_component_rdr_table murc
		        ON murc.report_component_id = rcr.report_component_id
		    JOIN rdr_tables rt
		        ON rt.id = murc.rdr_table_id
		    WHERE rt.rdr_table_name = ANY(rdr_tables)
	LOOP
		-- Get calculation_type (full_emission, gas_emission or uncertainty) for its component
		SELECT component_type INTO calculation_type FROM report_components
		WHERE id = component_each_id;
		
		-- SELECT component_name INTO component_name_text FROM report_components WHERE id = component_each_id;
		-- RAISE NOTICE 'component_name_text %',component_name_text;
		
		-- Get gas_id for its component
		SELECT green_house_gases_id INTO gas_id FROM report_components WHERE id = component_each_id;
		
		IF calculation_type = 'fullemission' THEN -- Condition if calculation_type = fullemission
			total_agg := 0;
			
			-- Looping each record from pivot table material_usage_report_component_rdr_table that containt component_id to get material_usage and rdr_table that corresponding to the component
			FOR formula IN
				SELECT * FROM material_usage_report_component_rdr_table
				WHERE report_component_id = component_each_id
			LOOP
				
				-- Get material_usage_name for corresponding record (formula)
				sum_emission := 0;
				
				SELECT name INTO material_usage_name FROM material_usages WHERE id = formula.material_usage_id;
				--RAISE NOTICE 'material_usage_name %',material_usage_name;
				
				-- Get rdr_table_name for corresponding record (formula)
				SELECT rdr_table_name INTO rdr_table FROM rdr_tables WHERE id = formula.rdr_table_id;
				--RAISE NOTICE 'material_usage_name %',material_usage_name;
				--RAISE NOTICE 'RDR TABLE!!! %',rdr_table;

				-- Get the percentage of the material usage from settings (usage : if the material usage is total)
				SELECT elem->>'pct_value' INTO pct_material_usage
				FROM jsonb_array_elements(contract('pct_consumptions')::jsonb) AS elem
				WHERE (elem->>'pct_rdr_table')::bigint = formula.rdr_table_id AND (elem->>'pct_material_usage_id')::bigint = formula.material_usage_id;
				
				--RAISE NOTICE 'formula.material_usage_id %', formula.material_usage_id;
				--RAISE NOTICE 'formula.rdr_table_id %', formula.rdr_table_id;
				--RAISE NOTICE 'pct_material_usage %', pct_material_usage;

				-- Check if material_usage_id_name column exist in the record (formula)
				SELECT EXISTS (
			        SELECT 1
			        FROM information_schema.columns
			        WHERE table_name = rdr_table
			          AND column_name = 'material_usage_id_name'
			    ) INTO column_exists;

				--RAISE NOTICE 'rdr_table %',rdr_table;
				IF column_exists THEN -- Condition if material_usage_id_name column exists

					-- Aggregate emission from the rdr table for the corresponding material usage from the pivot table
					sql := 'SELECT sum(emission) FROM ' || quote_ident(rdr_table) ||
		           		'  WHERE period_list_id_period_value BETWEEN $1 AND $2 AND material_usage_id_name = $3 AND emission_report_id = $4';
					EXECUTE sql INTO sum_emission USING report_startperiod, report_endperiod, material_usage_name, input_emission_report_id;
					RAISE NOTICE 'sum_emission %',sum_emission;

					-- Aggregate emission from the rdr table for material usage is total (multiple by pct_material_usage from settings )
					sql_2 := format(
								    'SELECT sum(emission) FROM %I
								     WHERE period_list_id_period_value BETWEEN $1 AND $2 
								       AND (material_usage_id_name = %L OR material_usage_id_name = %L OR material_usage_id_name = %L) 
								       AND emission_report_id = $3',
								    rdr_table, 'Total Fuels', 'Total Gases', 'Total Refrigerants'
								);
					EXECUTE sql_2 INTO sum_emission_total_stat_mob USING report_startperiod, report_endperiod, input_emission_report_id;
					
					-- RAISE NOTICE 'rdr_table %',rdr_table;
					-- RAISE NOTICE 'report_startperiod %',report_startperiod;
					-- RAISE NOTICE 'report_endperiod %',report_endperiod;
					-- RAISE NOTICE 'input_emission_report_id %',input_emission_report_id;
					
					sum_emission := COALESCE(sum_emission, 0) + COALESCE((sum_emission_total_stat_mob * pct_material_usage / 100), 0);
					RAISE NOTICE 'sum_emission_total_stat_mob %', sum_emission_total_stat_mob;
					--RAISE NOTICE 'total_pct %',sum_emission_total_stat_mob*pct_material_usage/100;
					
				ELSE  -- Condition if material_usage_id_name column dont exists
					sql := 'SELECT sum(emission) FROM ' || quote_ident(rdr_table) ||
		           		'  WHERE period_list_id_period_value BETWEEN $1 AND $2 AND emission_report_id = $3';
					EXECUTE sql INTO sum_emission USING report_startperiod, report_endperiod, input_emission_report_id;
				END IF;

				-- Summing each total_agg from each looping
				total_agg := COALESCE(total_agg, 0) + COALESCE(sum_emission, 0);
				
				
				
				RAISE NOTICE 'total_agg fullemission%', total_agg;
			END LOOP;
			
		ELSIF calculation_type = 'uncertainty' THEN  -- Condition if calculation_type = uncertainty

			--RAISE NOTICE 'THIS IS UNCERTAINTY';

			-- Create temporary table for store 
			DROP TABLE IF EXISTS temp_results_sql;
			CREATE TEMP TABLE temp_results_sql (
					    source_material_id_name VARCHAR,
					    total_emission DECIMAL,
					    error_margin_pct DECIMAL
					);
					
			-- Looping each record from pivot table material_usage_report_component_rdr_table that containt component_id
			FOR formula IN
				SELECT * FROM material_usage_report_component_rdr_table
				WHERE report_component_id = component_each_id
			LOOP
				-- Get material_usage_name for corresponding record (formula)
				SELECT name INTO material_usage_name FROM material_usages WHERE id = formula.material_usage_id;

				-- Get rdr_table_name for corresponding record (formula)
				SELECT rdr_table_name INTO rdr_table FROM rdr_tables WHERE id = formula.rdr_table_id;
				
				-- Get the percentage of the material usage from settings (usage : if the material usage is total)
				SELECT elem->>'pct_value' INTO pct_material_usage
				FROM jsonb_array_elements(contract('pct_consumptions')::jsonb) AS elem
				WHERE (elem->>'pct_rdr_table')::bigint = formula.rdr_table_id AND (elem->>'pct_material_usage_id')::bigint = formula.material_usage_id;
				--RAISE NOTICE 'material_usage_name %',material_usage_name;
				--RAISE NOTICE 'RDR TABLE!!! %',rdr_table;
				-- Check if material_usage_id_name column exist in the record (formula)
				
				SELECT EXISTS (
			        SELECT 1
			        FROM information_schema.columns
			        WHERE table_name = rdr_table
			          AND column_name = 'material_usage_id_name'
			    ) INTO column_exists;
				-- SELECT sum(total_emission), func_report_error_agg(error_margin_pct, total_emission) FROM

				IF column_exists THEN -- Condition if material_usage_id_name column exists
					--RAISE NOTICE 'IF : material_usage_name %', material_usage_name;

					-- Aggregate emission by source material id and get the distinct error_margin_pct (using max because only one unique value)
					sql := '
					INSERT INTO temp_results_sql (source_material_id_name, total_emission, error_margin_pct)
								    SELECT
								        source_material_id_name,
								        SUM(emission) AS total_emission,
								        MAX(error_margin_pct) AS error_margin_pct
								    FROM (
								        SELECT
								            source_material_id_name,
								            emission,
								            error_margin_pct
								        FROM ' || quote_ident(rdr_table) || '
								        WHERE period_list_id_period_value BETWEEN $1 AND $2
								          AND material_usage_id_name = $3
								          AND emission_report_id = $4
								
								        UNION ALL
								
								        SELECT
								            source_material_id_name,
								            (emission * $5 / 100) AS emission,
								            error_margin_pct
								        FROM ' || quote_ident(rdr_table) || '
								        WHERE period_list_id_period_value BETWEEN $1 AND $2
								          AND material_usage_id_name IN (''Total Fuels'', ''Total Gases'', ''Total Refrigerants'')
								          AND emission_report_id = $4
								    ) u GROUP BY source_material_id_name
								    
								';

					EXECUTE sql USING report_startperiod, report_endperiod, material_usage_name, input_emission_report_id,pct_material_usage;


					
					-- RAISE NOTICE 'sum_emission_total_stat_mob %', sum_emission_total_stat_mob;
					-- RAISE NOTICE 'agg_uncertainty_stat_mob %', agg_uncertainty_stat_mob;
				ELSE -- Condition if material_usage_id_name column dont exists
					sql := 'INSERT INTO temp_results_sql (source_material_id_name, total_emission, error_margin_pct) 
					SELECT source_material_id_name, SUM(emission) AS total_emission, MAX(error_margin_pct) AS error_margin_pct FROM ' || quote_ident(rdr_table) ||
		           		'  WHERE period_list_id_period_value BETWEEN $1 AND $2 AND emission_report_id = $3 GROUP BY source_material_id_name';
					EXECUTE sql USING report_startperiod, report_endperiod, input_emission_report_id;
				END IF;
				-- Append result of sum(emission) and func_report_error_agg(error_margin_pct, emission) for each looping
				-- sum_emission_list := array_append(sum_emission_list, sum_emission);
				-- sum_emission_list := array_append(sum_emission_list, coalesce(sum_emission_total_stat_mob,0));
				-- agg_uncertainty_list := array_append(agg_uncertainty_list, agg_uncertainty);
				-- agg_uncertainty_list := array_append(agg_uncertainty_list, coalesce(agg_uncertainty_stat_mob,0));
				-- RAISE NOTICE 'sum_emission_list %', sum_emission_list;
				-- RAISE NOTICE 'agg_uncertainty_list %', agg_uncertainty_list;
				
			END LOOP;
			SELECT sum(total_emission), func_report_error_agg(error_margin_pct, total_emission) INTO sum_emission, agg_uncertainty FROM 
				(SELECT sum(total_emission) as total_emission, MAX(error_margin_pct) as error_margin_pct FROM temp_results_sql GROUP BY source_material_id_name);
			--RAISE NOTICE 'agg_uncertainty %',agg_uncertainty;

			total_agg := coalesce(agg_uncertainty,0);
			--sql_6 := format( 'SELECT EXISTS (SELECT 1 FROM %I WHERE period_list_id_period_value BETWEEN $1 AND $2)', rdr_table ); EXECUTE sql_6 INTO has_rows  using report_startperiod, report_endperiod; IF NOT has_rows THEN total_agg := 0; END IF;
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
				
				SELECT elem->>'pct_value' INTO pct_material_usage
				FROM jsonb_array_elements(contract('pct_consumptions')::jsonb) AS elem
				WHERE (elem->>'pct_rdr_table')::bigint = formula.rdr_table_id AND (elem->>'pct_material_usage_id')::bigint = formula.material_usage_id;
				
				-- Check if material_usage_id_name column exist in the record (formula)
				SELECT EXISTS (
			        SELECT 1
			        FROM information_schema.columns
			        WHERE table_name = rdr_table
			          AND column_name = 'material_usage_id_name'
			    ) INTO column_exists;
				IF column_exists THEN -- Condition if material_usage_id_name column exists
					sql := 'SELECT * FROM ' || quote_ident(rdr_table) ||
		           		' WHERE period_list_id_period_value BETWEEN $1 AND $2 
						   AND material_usage_id_name = $3  
						   AND emission_report_id = $4';

					-- Looping each row from rdr_table
					FOR record_data IN EXECUTE sql USING report_startperiod, report_endperiod, material_usage_name, input_emission_report_id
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
						-- RAISE NOTICE 'total_agg_1 %', total_agg;
					END LOOP;
					--RAISE NOTICE '2';

					sql_2 := format(
								    'SELECT * FROM %I
								     WHERE period_list_id_period_value BETWEEN $1 AND $2 
								       AND (material_usage_id_name = %L OR material_usage_id_name = %L OR material_usage_id_name = %L) 
								       AND emission_report_id = $3',
								    rdr_table, 'Total Fuels', 'Total Gases', 'Total Refrigerants'
								);



					-- Looping each row from rdr_table
					FOR record_data IN EXECUTE sql_2 USING report_startperiod, report_endperiod, input_emission_report_id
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
						
						total_agg := total_agg + (emission_each_som*pct_material_usage/100);

						IF NOT found_rows THEN
					        --RAISE NOTICE 'No data found in % between % and %', rdr_table, report_startperiod, report_endperiod;
					        -- Handle empty result here
					    END IF;
						-- RAISE NOTICE 'total_agg GAS%', total_agg;
					END LOOP;
					 
				ELSE -- Condition if material_usage_id_name column dont exists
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

SELECT report_data_final_function(57)
SELECT report_data_final_function(56)
SELECT report_data_final_function_scope2(147);
SELECT * FROM settings;
SELECT * FROM emission_reports;
SELECT * FROM report_data_finals WHERE emission_report_id = 245 AND component_code ilike '%tenant%';
SELECT som.name, gef.ef_value FROM gas_emission_factors gef JOIN source_materials som on som.id=gef.source_material_id where som.name in('LPG','CNG');
INSERT INTO emission_reports (user_id, report_title, report_code, start_period,end_period) VALUES (4, 'XX', 'XX', 7,19);

SELECT * FROM REPORT_DA

SELECT * FROM svac3i8i1_fuel_upstream_rdrs;
SELECT * FROM svac3i13i4_electricity_downstream_rdrs;
SELECT * FROM svac3i8i4_electricity_upstream_rdrs;
SELECT * FROM svac3i8i2_gas_upstream_rdrs;
SELECT * FROM svac3i8i3_refrigerant_upstream_rdrs;
--DELETE FROM emission_reports;
select * from period_lists;
SELECT *  FROM report_components WHERE component_code ilike '%public%';
SELECT * FROM svac3i5i2_offsite_wastewaters;