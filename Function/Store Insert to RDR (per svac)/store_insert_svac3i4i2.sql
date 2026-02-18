CREATE OR REPLACE FUNCTION store_insert_svac3i4i2()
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
	error_ef_vehicle DECIMAL;
	ef_vehicle DECIMAL;

BEGIN
	source_table := 'svac3i4i2_freight_upstreams';
	inventory_table := 'inventory_svac3i4i2s';
	id_inventory_column := 'inventory_svac3i4i2_id';
	id_column := 'svac3i4i2_freight_upstream_id';
	raw_table := 'svac3i4i2_freight_upstream_rdrs';
	
    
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

					-- COLUMN : transportation_type_id_name
					ELSIF col.column_name = 'transportation_type_id_name' THEN
						args := array_append(args, (SELECT name::TEXT FROM transportation_types WHERE id = record_data.transportation_type_id));

					-- COLUMN : source_vehicle_id_code
					ELSIF col.column_name = 'source_vehicle_id_code' THEN
						args := array_append(args, (SELECT sv.code::TEXT FROM source_vehicles sv WHERE sv.id = record_data.source_vehicle_id));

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

					-- COLUMN : electricity_meter_accuracy_id_electricity_meter_class
					ELSIF col.column_name = 'electricity_meter_accuracy_id_electricity_meter_class' THEN
						args := array_append(args, (SELECT ema.electricity_meter_class::TEXT
														FROM electricity_meter_accuracies ema
														WHERE id = record_data.electricity_meter_accuracy_id));

					-- COLUMN : entry_unit_id_unit
                    ELSIF col.column_name = 'entry_unit_id_unit' THEN
	                	args := array_append(args,
	                            transform_foreignkey('unit', 'entry_units', source_table, 'id', 'entry_unit_id', 'entry_unit_id',
	                                                 record_data.entry_unit_id)::TEXT);
							--RAISE NOTICE 'entry_unit_id_unit %', array_to_string(args, ', ');

					-- COLUMN : vehicle_emission_factor_emission_factor
					ELSIF col.column_name = 'vehicle_emission_factor_emission_factor' THEN
						period_date := transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
		                                                     (new_json ->> id_inventory_column)::BIGINT);
						
						SELECT DATE_PART('year', period_date) INTO period_year;

						SELECT MAX(ef_year) INTO max_ef_year
						FROM vehicle_emission_factors
						WHERE id = record_data.source_vehicle_id
						AND ef_year != period_year AND ef_year < period_year;

						SELECT emission_factor INTO ef_vehicle FROM vehicle_emission_factors 
						WHERE id = record_data.source_vehicle_id AND ef_year = period_year;

						IF ef_vehicle IS NULL THEN
							SELECT emission_factor INTO ef_vehicle FROM vehicle_emission_factors 
							WHERE id = record_data.source_vehicle_id AND ef_year = max_ef_year;
						END IF;
						args := array_append(args, ef_vehicle::TEXT);

					-- COLUMN : vehicle_emission_factor_error_margin_pct
					ELSIF col.column_name = 'vehicle_emission_factor_error_margin_pct' THEN
						period_date := transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
		                                                     (new_json ->> id_inventory_column)::BIGINT);
						
						SELECT DATE_PART('year', period_date) INTO period_year;

						SELECT MAX(ef_year) INTO max_ef_year
						FROM vehicle_emission_factors
						WHERE id = record_data.source_vehicle_id
						AND ef_year != period_year AND ef_year < period_year;

						SELECT error_margin_pct INTO error_ef_vehicle FROM vehicle_emission_factors 
						WHERE id = record_data.source_vehicle_id AND ef_year = period_year;

						IF ef_vehicle IS NULL THEN
							SELECT error_margin_pct INTO error_ef_vehicle FROM vehicle_emission_factors 
							WHERE id = record_data.source_vehicle_id AND ef_year = max_ef_year;
						END IF;
						args := array_append(args, error_ef_vehicle::TEXT);

					-- COLUMN : vehicle_tech_spec_fuel_consumption_max
					ELSIF col.column_name = 'vehicle_tech_spec_fuel_consumption_max' THEN
						args := array_append(args, (SELECT vts.fuel_consumption_max::TEXT FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : vehicle_tech_spec_fuel_consumption_avg
					ELSIF col.column_name = 'vehicle_tech_spec_fuel_consumption_avg' THEN
						args := array_append(args, (SELECT vts.fuel_consumption_avg::TEXT FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : vehicle_tech_spec_refrigerant_capacity_max
					ELSIF col.column_name = 'vehicle_tech_spec_refrigerant_capacity_max' THEN
						args := array_append(args, (SELECT vts.refrigerant_capacity_max::TEXT FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : vehicle_tech_spec_refrigerant_capacity_avg
					ELSIF col.column_name = 'vehicle_tech_spec_refrigerant_capacity_avg' THEN
						args := array_append(args, (SELECT vts.refrigerant_capacity_avg::TEXT FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : vehicle_tech_spec_refrig_annual_leakage_max
					ELSIF col.column_name = 'vehicle_tech_spec_refrig_annual_leakage_max' THEN
						args := array_append(args, (SELECT vts.refrig_annual_leakage_max_pct::TEXT FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : vehicle_tech_spec_refrig_annual_leakage_avg
					ELSIF col.column_name = 'vehicle_tech_spec_refrig_annual_leakage_avg' THEN
						args := array_append(args, (SELECT vts.refrig_annual_leakage_avg_pct::TEXT FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : vehicle_tech_spec_refrig_total_distance_yearly
					ELSIF col.column_name = 'vehicle_tech_spec_refrig_total_distance_yearly' THEN
						args := array_append(args, (SELECT vts.refrig_total_distance_yearly::TEXT FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : vehicle_tech_spec_curb_weight
					ELSIF col.column_name = 'vehicle_tech_spec_curb_weight' THEN
						args := array_append(args, (SELECT curb_weight::TEXT FROM vehicle_tech_specifications
						WHERE source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : vehicle_tech_spec_load_capacity
					ELSIF col.column_name = 'vehicle_tech_spec_load_capacity' THEN
						args := array_append(args, (SELECT load_capacity::TEXT FROM vehicle_tech_specifications
						WHERE source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : emission_factor_id_value
					ELSIF col.column_name = 'emission_factor_id_value' THEN
						args := array_append(args, (SELECT value::TEXT FROM emission_factors
								WHERE source_material_id = record_data.source_material_id));

					-- COLUMN : vehicle_tech_spec_ev_battery_capacity_max
					ELSIF col.column_name = 'vehicle_tech_spec_ev_battery_capacity_max' THEN
						args := array_append(args, (SELECT vts.ev_battery_capacity_max::TEXT FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : vehicle_tech_spec_ev_battery_capacity_avg
					ELSIF col.column_name = 'vehicle_tech_spec_ev_battery_capacity_avg' THEN
						args := array_append(args, (SELECT vts.ev_battery_capacity_avg::TEXT FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : vehicle_tech_spec_av_range_max
					ELSIF col.column_name = 'vehicle_tech_spec_av_range_max' THEN
						args := array_append(args, (SELECT vts.ev_range_max::TEXT FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : vehicle_tech_spec_av_range_avg
					ELSIF col.column_name = 'vehicle_tech_spec_av_range_avg' THEN
						args := array_append(args, (SELECT vts.ev_range_avg::TEXT FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : vehicle_tech_spec_ev_energy_consumption
					ELSIF col.column_name = 'vehicle_tech_spec_ev_energy_consumption' THEN
						args := array_append(args, (SELECT vts.ev_energy_consumption::TEXT FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : emission_factor_value_fuel
					ELSIF col.column_name = 'emission_factor_value_fuel' THEN
						args := array_append(args, (SELECT ef.value::TEXT FROM emission_factors ef
						WHERE ef.source_material_id = record_data.source_material_id));

					-- COLUMN : emission_factor_value_refrigerant
					ELSIF col.column_name = 'emission_factor_value_refrigerant' THEN
						args := array_append(args, (SELECT ef.value::TEXT FROM emission_factors ef 
						WHERE ef.source_material_id = (SELECT source_material_id FROM vehicle_tech_specifications WHERE source_vehicle_id = record_data.source_vehicle_id)));

					-- COLUMN : calculation_error_error_margin_pct_fuel
					ELSIF col.column_name = 'calculation_error_error_margin_pct_fuel' THEN
						args := array_append(args, (SELECT ce.error_margin_pct::TEXT FROM calculation_errors ce
						WHERE ce.source_material_id = record_data.source_material_id));

					-- COLUMN : calculation_error_error_margin_pct_refrigerant
					ELSIF col.column_name = 'calculation_error_error_margin_pct_refrigerant' THEN
						args := array_append(args, (SELECT ce.error_margin_pct::TEXT FROM calculation_errors ce
						WHERE ce.source_material_id = (SELECT source_material_id FROM vehicle_tech_specifications WHERE source_vehicle_id = record_data.source_vehicle_id)));

					-- COLUMN : calculation_error_error_margin_pct
					ELSIF col.column_name = 'calculation_error_error_margin_pct' THEN
						args := array_append(args, (SELECT ce.error_margin_pct::TEXT FROM calculation_errors ce
						WHERE ce.source_material_id = record_data.source_material_id));

					-- COLUMN : instrument_error_error_margin_pct
					ELSIF col.column_name = 'instrument_error_error_margin_pct' THEN
						args := array_append(args, (SELECT error_margin_pct::TEXT FROM instrument_errors 
						WHERE data_activity_id = (SELECT sm.data_activity_id FROM source_materials sm WHERE sm.id = record_data.source_material_id)));

					-- COLUMN : electricitygrid_ef_emission_factor
					ELSIF col.column_name = 'electricitygrid_ef_emission_factor' THEN
						args := array_append(args, (SELECT elec.emission_factor::TEXT FROM electricitygrid_efs elec
						WHERE elec.grid_name = (SELECT ieg.grid_name
					    FROM indonesia_electricity_grids ieg
					    WHERE ST_Contains(
					        geom,
					        ST_SetSRID(ST_MakePoint(record_data.ev_startlocation_longitude::DOUBLE PRECISION, record_data.ev_startlocation_latitude::DOUBLE PRECISION), 4326)
					    )) 
					    LIMIT 1));

					-- COLUMN : electricitygrid_ef_error_margin_pct
					ELSIF col.column_name = 'electricitygrid_ef_error_margin_pct' THEN
						args := array_append(args, (SELECT elec.error_margin_pct::TEXT FROM electricitygrid_efs elec
						WHERE elec.grid_name = (SELECT ieg.grid_name
					    FROM indonesia_electricity_grids ieg
					    WHERE ST_Contains(
					        geom,
					        ST_SetSRID(ST_MakePoint(record_data.ev_startlocation_longitude::DOUBLE PRECISION, record_data.ev_startlocation_latitude::DOUBLE PRECISION), 4326)
					    )) 
					    LIMIT 1));

					-- COLUMN : electricity_meter_accuracy_error_electricity_instrument_pct
					ELSIF col.column_name = 'electricity_meter_accuracy_error_electricity_instrument_pct' THEN
						args := array_append(args, (SELECT error_electricity_instrument_pct::TEXT FROM electricity_meter_accuracies 
						WHERE id = record_data.electricity_meter_accuracy_id));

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
DROP TRIGGER IF EXISTS a_store_insert_svac3i4i2 ON emission_reports;

-- Create new trigger on report table
CREATE TRIGGER a_store_insert_svac3i4i2
AFTER INSERT ON emission_reports
FOR EACH ROW
EXECUTE FUNCTION store_insert_svac3i4i2();

INSERT INTO emission_reports (user_id, report_title, report_code, start_period,end_period) VALUES (4, 'XX', 'XX', 7,19);

select * from svac3i4i2_freight_upstreams;
select * from svac3i4i2_freight_upstream_rdrs;
--DELETE FROM svac3i4i2_freight_upstream_rdrs;
select * from svac12_gas_rdrs;
--delete from svac3i4i2_freight_upstream_rdrs;

