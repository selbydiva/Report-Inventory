CREATE OR REPLACE FUNCTION store_insert_svac3i5i2()
RETURNS TRIGGER AS
$$
DECLARE
    table_name VARCHAR;
	raw_table VARCHAR;
    source_table VARCHAR;
    id_inventory_column VARCHAR;
    inventory_table VARCHAR;
    col_names VARCHAR;
    val_placeholders VARCHAR;
    args VARCHAR[];
    i INT;
    col RECORD;
    new_json JSONB;
    sql VARCHAR;
    record_data RECORD;
    working_sql VARCHAR;
    found BOOLEAN;
	density_val DECIMAL;
	error_margin_density_val DECIMAL;
	grid_name VARCHAR;
	error_instrument DECIMAL;
	source_vehicle_code VARCHAR;
	period_date DATE;
	max_ef_year INT;
	max_ce_year INT;
	period_year INT;
	fe_som DECIMAL;
	error_pct_som DECIMAL;
	max_ie_year INT;
	max_dm_year INT;
	calculation_error_error_margin_pct DECIMAL;
	instrument_error_error_margin_pct DECIMAL;
	id_column VARCHAR;
	kap_pro_ch4 DECIMAL;
	error_aerobic_const_bod_def DECIMAL;
	aerobic_const_bod_def DECIMAL;
	aerobic_const_bod_up DECIMAL;
	aerobic_const_bod_low DECIMAL;
	wastewater_default_gwpn2o_value DECIMAL;
	wastewater_default_gwpch4_value DECIMAL;
	wastewater_default_faktorkonversinh3menjadin_value DECIMAL;
	wastewater_default_faktorkonversin2onmenjadin2o_value DECIMAL;
	aerobic_const_n_low DECIMAL;
	aerobic_const_n_up DECIMAL;
	aerobic_const_n_def DECIMAL;
	n2on_to_n2o_factor DECIMAL;
	nh3_to_n_factor DECIMAL;
	gwp_ch4 DECIMAL;
	gwp_n2o DECIMAL;
	error_aerobic_const_n_low DECIMAL;
	error_emission_factor_wastewater DECIMAL;
	emission_factor_wastewater DECIMAL;

BEGIN
	source_table := 'svac3i5i2_offsite_wastewaters';
	inventory_table := 'inventory_svac3i5i2s';
	id_inventory_column := 'inventory_svac3i5i2_id';
	id_column := 'svac3i5i2_offsite_wastewater_id';
	raw_table := 'svac3i5i2_offsite_wastewater_rdrs';
	
    
	working_sql := format(
		            'SELECT svac.* FROM %I svac
		             JOIN %I inv ON inv.id = svac.%I
		             JOIN period_lists pl ON pl.id = inv.period_list_id
		             WHERE pl.period_value BETWEEN
		                (SELECT period_value FROM period_lists WHERE id = $1)
		                AND
		                (SELECT period_value FROM period_lists WHERE id = $2)',
		            source_table, inventory_table, id_inventory_column
		        );



		-- Declare found (if there is no data in working_sql query)
        found := FALSE;

		-- Executing convert & store all data process for the table
        FOR record_data IN EXECUTE working_sql USING NEW.start_period, NEW.end_period LOOP
            found := TRUE; -- Declare found (if there is data in working_sql query)
            BEGIN
				-- Convert data format into JSONB
                new_json := to_jsonb(record_data);
                col_names := '';
                val_placeholders := '';
                args := ARRAY[]::TEXT[];
                i := 1;

				-- Get all column name of the table
                FOR col IN
                    SELECT column_name, data_type
                    FROM information_schema.columns
                    WHERE columns.table_name = raw_table
                      AND column_name <> 'id'
                LOOP
                    col_names := col_names || quote_ident(col.column_name) || ', '; -- Collect column names into comma-separated list
                    val_placeholders := val_placeholders || format('$%s::%s, ', i, col.data_type); -- Collect type for each column

					
------------------------------------------------------------------------------------------------------------------------------------------------------------					
					--- CONVERT PROCESS ---
					-- COLUMN : emission_report_id
					IF col.column_name = 'emission_report_id' THEN
                        args := array_append(args, NEW.id::TEXT);

					-- COLUMN : (svac_id)
					ELSIF col.column_name = id_column THEN
			            args := array_append(args, record_data.id::TEXT);
						--RAISE NOTICE 'record_data.id %',record_data.id;

					-- COLUMN : entry_period_id_name
                    ELSIF col.column_name = 'entry_period_id_name' THEN
                    	args := array_append(args,
                                transform_foreignkey('name', 'entry_periods', inventory_table, 'id', 'entry_period_id', 'id',
                                                     (new_json ->> id_inventory_column)::BIGINT)::TEXT);       
						
					-- COLUMN : period_list_id_period_value
                    ELSIF col.column_name = 'period_list_id_period_value' THEN
						args := array_append(args,
	                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
	                                                     (new_json ->> id_inventory_column)::BIGINT)::TEXT);
						period_date := 
	                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
	                                                     (new_json ->> id_inventory_column)::BIGINT);
	                       
					-- COLUMN : source_material_id_name
                    ELSIF col.column_name = 'source_material_id_name' THEN
	                    args := array_append(args,
	                            transform_foreignkey('name', 'source_materials', source_table, 'id', 'source_material_id', 'source_material_id',
	                                                 record_data.source_material_id)::TEXT);
							--RAISE NOTICE 'source_material_id_name %', array_to_string(args, ', ');
							
					-- COLUMN : service_account_id_name
                    ELSIF col.column_name = 'service_account_id_name' THEN
	                	args := array_append(args,
	                            transform_foreignkey('name', 'service_accounts', source_table, 'id', 'service_account_id', 'service_account_id',
	                                                 record_data.service_account_id::BIGINT)::TEXT);
							--RAISE NOTICE 'service_account_id_name %', array_to_string(args, ', ');

					-- COLUMN : entry_unit_id_unit
                    ELSIF col.column_name = 'entry_unit_id_unit' THEN
	                	args := array_append(args,
	                            transform_foreignkey('unit', 'entry_units', source_table, 'id', 'entry_unit_id', 'entry_unit_id',
	                                                 record_data.entry_unit_id)::TEXT);
							--RAISE NOTICE 'entry_unit_id_unit %', array_to_string(args, ', ');

					-- 	COLUMN : emission_factor_id_value
			        ELSIF col.column_name = 'emission_factor_id_value' THEN
						SELECT fe INTO emission_factor_wastewater FROM fe_wastewater(record_data.inlet_bod, record_data.inlet_cod, record_data.inlet_nitrogen, 
								record_data.inlet_nh3, record_data.outlet_bod, record_data.outlet_cod, record_data.outlet_nitrogen, record_data.outlet_nh3, 
								record_data.source_material_id);
							args := array_append(args, emission_factor_wastewater::TEXT);

					-- COLUMN : error_margin_calculation_pct
			        ELSIF col.column_name = 'error_margin_calculation_pct' THEN
				    	SELECT error_perhitungan INTO error_emission_factor_wastewater FROM fe_wastewater(record_data.inlet_bod, record_data.inlet_cod, record_data.inlet_nitrogen, 
							record_data.inlet_nh3, record_data.outlet_bod, record_data.outlet_cod, record_data.outlet_nitrogen, record_data.outlet_nh3, 
							record_data.source_material_id);
							args := array_append(args, error_emission_factor_wastewater::TEXT);
					
					-- COLUMN : error_margin_instrument_pct
			        ELSIF col.column_name = 'error_margin_instrument_pct' THEN
						period_date := 
	                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
	                                                     (new_json ->> id_inventory_column)::BIGINT);
						SELECT DATE_PART('year', period_date) INTO period_year;
						SELECT MAX(ie_year) INTO max_ie_year FROM instrument_errors
						WHERE data_activity_id = (
				                    SELECT data_activity_id
				                    FROM source_materials
				                    WHERE id = record_data.source_material_id)
						AND ie_year < period_year;

						SELECT error_margin_pct INTO error_instrument
				        FROM instrument_errors
				        WHERE data_activity_id = (
				                    SELECT data_activity_id
				                    FROM source_materials
				                    WHERE id = record_data.source_material_id AND ie_year = max_ie_year
						);
				        args := array_append(args, error_instrument::TEXT);
							--RAISE NOTICE 'error_margin_instrument_pct %', array_to_string(args, ', ');
				
						
					-- COLUMN : wastewater_default_kapasitasproduksich4maksimal
					ELSIF col.column_name = 'wastewater_default_kapasitasproduksich4maksimal' THEN
						SELECT default_value INTO kap_pro_ch4  
						FROM wastewater_references 
						WHERE data = 'Kapasitas Produksi CH4 Maksimal' AND unit = 'kg CH4/kg BOD'; 						
						args := array_append(args, kap_pro_ch4::TEXT);		
					-- COLUMN : wastewater_default_methanecorrectionfactor_value
					ELSIF col.column_name = 'wastewater_default_methanecorrectionfactor_value' THEN
						SELECT default_value INTO aerobic_const_bod_def 
						FROM wastewater_references  
						WHERE data = 'Methane Correction Factor : Centralised, aerobic treatment plant'; 
						args := array_append(args, aerobic_const_bod_def::TEXT);
					-- COLUMN : wastewater_error_margin_pct_methanecorrectionfactor_value
					ELSIF col.column_name = 'wastewater_error_margin_pct_methanecorrectionfactor_value' THEN
						SELECT error_margin_pct INTO error_aerobic_const_bod_def 
						FROM wastewater_references  
						WHERE data = 'Methane Correction Factor : Centralised, aerobic treatment plant'; 
						args := array_append(args, error_aerobic_const_bod_def::TEXT);	
					-- COLUMN : wastewater_upper_methanecorrectionfactor_value
					ELSIF col.column_name = 'wastewater_upper_methanecorrectionfactor_value' THEN
						SELECT upper_value INTO aerobic_const_bod_up 
						FROM wastewater_references  
						WHERE data = 'Methane Correction Factor : Centralised, aerobic treatment plant'; 
						args := array_append(args, aerobic_const_bod_up::TEXT);	
					-- COLUMN : wastewater_lower_methanecorrectionfactor_value
					ELSIF col.column_name = 'wastewater_lower_methanecorrectionfactor_value' THEN
						SELECT lower_value INTO aerobic_const_bod_low 
						FROM wastewater_references  
						WHERE data = 'Methane Correction Factor : Centralised, aerobic treatment plant'; 
						args := array_append(args, aerobic_const_bod_low::TEXT);		
					-- COLUMN : wastewater_default_emissionfactor_value
					ELSIF col.column_name = 'wastewater_default_emissionfactor_value' THEN
						SELECT default_value INTO aerobic_const_n_def 
						FROM wastewater_references  
						WHERE data = 'Emission Factor : Centralised, aerobic treatment plant' and  
						unit = 'kg N2O-N/kg N'; 
						args := array_append(args, aerobic_const_n_def::TEXT);
					-- COLUMN : wastewater_upper_emissionfactorvalue
					ELSIF col.column_name = 'wastewater_upper_emissionfactorvalue' THEN
						SELECT upper_value INTO aerobic_const_n_up 
						FROM wastewater_references  
						WHERE data = 'Emission Factor : Centralised, aerobic treatment plant' and  
						unit = 'kg N2O-N/kg N'; 
						args := array_append(args, aerobic_const_n_up::TEXT);
					-- COLUMN : wastewater_lower_emissionfactor_value
					ELSIF col.column_name = 'wastewater_lower_emissionfactor_value' THEN
						SELECT lower_value INTO aerobic_const_n_low 
						FROM wastewater_references  
						WHERE data = 'Emission Factor : Centralised, aerobic treatment plant' and  
						unit = 'kg N2O-N/kg N'; 
						args := array_append(args, aerobic_const_n_low::TEXT);	
					-- COLUMN : wastewater_default_faktorkonversin2onmenjadin2o_value
					ELSIF col.column_name = 'wastewater_default_faktorkonversin2onmenjadin2o_value' THEN
						SELECT default_value INTO n2on_to_n2o_factor 
						FROM wastewater_references  
						WHERE data = 'Faktor Konversi N2O-N menjadi N2O'; 
						args := array_append(args, n2on_to_n2o_factor::TEXT);
					-- COLUMN : wastewater_default_faktorkonversinh3menjadin_value
					ELSIF col.column_name = 'wastewater_default_faktorkonversinh3menjadin_value' THEN
						SELECT default_value INTO nh3_to_n_factor 
						FROM wastewater_references  
						WHERE data = 'Faktor Konversi NH3 menjadi N'; 
						args := array_append(args, nh3_to_n_factor::TEXT);
					-- COLUMN : wastewater_default_gwpch4_value
					ELSIF col.column_name = 'wastewater_default_gwpch4_value' THEN
						SELECT default_value INTO gwp_ch4 
						FROM wastewater_references  
						WHERE data = 'GWP CH4'; 
						args := array_append(args, gwp_ch4::TEXT);
					-- COLUMN : wastewater_default_gwpn2o_value
					ELSIF col.column_name = 'wastewater_default_gwpn2o_value' THEN
						-- Fetch GWP of N2O
						SELECT default_value INTO gwp_n2o 
						FROM wastewater_references  
						WHERE data = 'GWP N2O'; 
						args := array_append(args, gwp_n2o::TEXT);
					ELSIF col.column_name = 'wastewater_error_margin_pct_upper_emissionfactor_value' THEN
						SELECT error_margin_pct INTO error_aerobic_const_n_low 
						FROM wastewater_references  
						WHERE data = 'Emission Factor : Centralised, aerobic treatment plant' and  
						unit = 'kg N2O-N/kg N'; 
						args := array_append(args, error_aerobic_const_n_low::TEXT);
					-- COLUMN : wastewater_error_margin_pct_methanecorrectionfactor_value
					ELSIF col.column_name = 'wastewater_error_margin_pct_methanecorrectionfactor_value' THEN
						SELECT error_margin_pct INTO error_aerobic_const_bod_def 
						FROM wastewater_references  
						WHERE data = 'Methane Correction Factor : Centralised, aerobic treatment plant'; 
						args := array_append(args, aerobic_const_bod_low::TEXT);	
					-- COLUMN : wastewater_error_margin_pct_methanecorrectionfactor_value
					ELSIF col.column_name = 'wastewater_error_margin_pct_upper_emissionfactor_value' THEN
						SELECT error_margin_pct INTO error_aerobic_const_n_low 
						FROM wastewater_references  
						WHERE data = 'Emission Factor : Centralised, aerobic treatment plant' and  
						unit = 'kg N2O-N/kg N'; 
						args := array_append(args, error_aerobic_const_n_low::TEXT);	
					-- COLUMN : notes
					ELSIF col.column_name = 'notes' THEN
						args := array_append(args, '');

					-- OTHER COLUMNS (NO NEED TO BE CONVERTED)
					ELSE
                        args := array_append(args, (new_json ->> col.column_name)::TEXT);
						RAISE NOTICE '% :::: %', col.column_name, args;
                    END IF;
------------------------------------------------------------------------------------------------------------------------------------------------------------
                    i := i + 1;
					--RAISE NOTICE '% : %',col.column_name, args[array_length(args, 1)];

					RAISE NOTICE '% => %',
					    col.column_name,
					    args[array_length(args,1)];					

                END LOOP;

                col_names := LEFT(col_names, -2);
                val_placeholders := LEFT(val_placeholders, -2);
				--RAISE NOTICE 'args: %', args;
                sql := format('INSERT INTO %I (%s) VALUES (%s)', raw_table, col_names, val_placeholders);
				--RAISE NOTICE 'col_names %', col_names;
				
				--RAISE NOTICE 'arg %', array_to_string(args, ', ');
                -- Manually unpack args for EXECUTE USING
                EXECUTE format('%s', sql) USING
                    CASE WHEN array_length(args, 1) >= 1 THEN args[1] END,
                    CASE WHEN array_length(args, 1) >= 2 THEN args[2] END,
                    CASE WHEN array_length(args, 1) >= 3 THEN args[3] END,
                    CASE WHEN array_length(args, 1) >= 4 THEN args[4] END,
                    CASE WHEN array_length(args, 1) >= 5 THEN args[5] END,
                    CASE WHEN array_length(args, 1) >= 6 THEN args[6] END,
                    CASE WHEN array_length(args, 1) >= 7 THEN args[7] END,
                    CASE WHEN array_length(args, 1) >= 8 THEN args[8] END,
                    CASE WHEN array_length(args, 1) >= 9 THEN args[9] END,
                    CASE WHEN array_length(args, 1) >= 10 THEN args[10] END,
                    CASE WHEN array_length(args, 1) >= 11 THEN args[11] END,
                    CASE WHEN array_length(args, 1) >= 12 THEN args[12] END,
                    CASE WHEN array_length(args, 1) >= 13 THEN args[13] END,
                    CASE WHEN array_length(args, 1) >= 14 THEN args[14] END,
					CASE WHEN array_length(args, 1) >= 15 THEN args[15] END,
                    CASE WHEN array_length(args, 1) >= 16 THEN args[16] END,
					CASE WHEN array_length(args, 1) >= 17 THEN args[17] END,
                    CASE WHEN array_length(args, 1) >= 18 THEN args[18] END,
                    CASE WHEN array_length(args, 1) >= 19 THEN args[19] END,
                    CASE WHEN array_length(args, 1) >= 20 THEN args[20] END,
                    CASE WHEN array_length(args, 1) >= 21 THEN args[21] END,
					CASE WHEN array_length(args, 1) >= 22 THEN args[22] END,
                    CASE WHEN array_length(args, 1) >= 23 THEN args[23] END,
					CASE WHEN array_length(args, 1) >= 24 THEN args[24] END,
                    CASE WHEN array_length(args, 1) >= 25 THEN args[25] END,
                    CASE WHEN array_length(args, 1) >= 26 THEN args[26] END,
                    CASE WHEN array_length(args, 1) >= 27 THEN args[27] END,
                    CASE WHEN array_length(args, 1) >= 28 THEN args[28] END,
					CASE WHEN array_length(args, 1) >= 29 THEN args[29] END,
                    CASE WHEN array_length(args, 1) >= 30 THEN args[30] END,
					CASE WHEN array_length(args, 1) >= 31 THEN args[31] END,
					CASE WHEN array_length(args, 1) >= 32 THEN args[32] END,
					CASE WHEN array_length(args, 1) >= 33 THEN args[33] END,
					CASE WHEN array_length(args, 1) >= 34 THEN args[34] END,
					CASE WHEN array_length(args, 1) >= 35 THEN args[35] END,
					CASE WHEN array_length(args, 1) >= 36 THEN args[36] END,
					CASE WHEN array_length(args, 1) >= 37 THEN args[37] END,
					CASE WHEN array_length(args, 1) >= 38 THEN args[38] END,
					CASE WHEN array_length(args, 1) >= 39 THEN args[39] END,
					CASE WHEN array_length(args, 1) >= 40 THEN args[40] END,
					CASE WHEN array_length(args, 1) >= 41 THEN args[41] END,
					CASE WHEN array_length(args, 1) >= 42 THEN args[42] END,
					CASE WHEN array_length(args, 1) >= 43 THEN args[43] END,
					CASE WHEN array_length(args, 1) >= 44 THEN args[44] END,
					CASE WHEN array_length(args, 1) >= 45 THEN args[45] END,
					CASE WHEN array_length(args, 1) >= 46 THEN args[46] END,
					CASE WHEN array_length(args, 1) >= 47 THEN args[47] END,
					CASE WHEN array_length(args, 1) >= 48 THEN args[48] END,
					CASE WHEN array_length(args, 1) >= 49 THEN args[49] END,
					CASE WHEN array_length(args, 1) >= 50 THEN args[50] END,
					CASE WHEN array_length(args, 1) >= 51 THEN args[51] END,
					CASE WHEN array_length(args, 1) >= 52 THEN args[52] END,
					CASE WHEN array_length(args, 1) >= 53 THEN args[53] END,
					CASE WHEN array_length(args, 1) >= 54 THEN args[54] END,
					CASE WHEN array_length(args, 1) >= 55 THEN args[55] END,
					CASE WHEN array_length(args, 1) >= 56 THEN args[56] END;
					
            EXCEPTION
                WHEN OTHERS THEN
                   RAISE NOTICE '❌ Error with column % %: ', SQLERRM,col.column_name ;
					
					continue;
			
            END;
			
        END LOOP;

        IF NOT found THEN
           RAISE NOTICE '⚠️ Loop not entered — no matching rows in EXECUTE';
        END IF;
    

    RETURN NEW;
END;

$$ LANGUAGE plpgsql; 


-- Drop old trigger if exists
DROP TRIGGER IF EXISTS a_store_insert_svac3i5i2 ON emission_reports;

-- Create new trigger on report table
CREATE TRIGGER a_store_insert_svac3i5i2
AFTER INSERT ON emission_reports
FOR EACH ROW
EXECUTE FUNCTION store_insert_svac3i5i2();

SELECT * FROM svac3i5i2_offsite_wastewater_rdrs;
--DELETE FROM svac3i5i2_offsite_wastewater_rdrs;
SELECT * FROM svac15_wastewaters;

INSERT INTO emission_reports (user_id, report_title, report_code, start_period,end_period) VALUES (4, 'XX', 'XX', 7,19);