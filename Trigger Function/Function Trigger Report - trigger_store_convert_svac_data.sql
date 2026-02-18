CREATE OR REPLACE FUNCTION store_convert_svac_data()
RETURNS TRIGGER AS
$$
DECLARE
    table_name TEXT;
    source_table TEXT;
    raw_table TEXT;
	raw_table_2 TEXT;
	raw_table_3 TEXT;
    id_table_raw TEXT;
	id_table_raw_2 TEXT;
	id_table_raw_3 TEXT;
	id_table_raw_4 TEXT;
    id_inventory_column TEXT;
    inventory_table TEXT;
    inventory_exists BOOL;
    col_names TEXT;
    val_placeholders TEXT;
    args TEXT[];
    i INT;
    col RECORD;
    new_json JSONB;
    sql TEXT;
    record_data RECORD;
    working_sql TEXT;
    found BOOLEAN;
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
	density_val DECIMAL;
	error_margin_density_val DECIMAL;
	grid_name VARCHAR;
	electricity_meter_class VARCHAR;
	error_electricity_instrument_pct DECIMAL;
	emission_factor_grid DECIMAL;
	error_ef_grid DECIMAL;
	latitude DECIMAL;
	longitude DECIMAL;
	error_instrument DECIMAL;
	tenant_name VARCHAR;
	period_value_tnd DATE;
	instrument_error_water_supply DECIMAL;
	emission_factor_wastewater DECIMAL;
	error_emission_factor_wastewater DECIMAL;
	source_vehicle_code VARCHAR;
	fuel_consumption_max DECIMAL;  
	fuel_consumption_avg DECIMAL;
	refrigerant_capacity_max DECIMAL;
	refrigerant_capacity_avg DECIMAL;
	refrig_annual_leakage_max_pct DECIMAL;
	refrig_annual_leakage_avg_pct DECIMAL;
	refrig_total_distance_yearly DECIMAL;
	ev_battery_capacity_max DECIMAL;
	ev_battery_capacity_avg DECIMAL;
	ev_range_max DECIMAL;
	ev_range_avg DECIMAL;
	emission_factor_value_fuel DECIMAL;
	calculation_error_error_margin_pct_fuel DECIMAL;
	gwp_refrigerant DECIMAL;
	ev_electricitygrid_ef_emission_factor DECIMAL;
	ev_electricitygrid_ef_emission_factor_error DECIMAL;
	ev_error_electricity_instrument_pct DECIMAL;
	error_aerobic_const_n_low DECIMAL;
	vehicle_error DECIMAL;
	vehicle_ef DECIMAL;
	period_date DATE;
	max_ef_year INT;
	max_ce_year INT;
	period_year INT;
	fe_som DECIMAL;
	error_pct_som DECIMAL;
	max_ie_year INT;
	max_dm_year INT;
	error_gwp_refrigerant DECIMAL;
	calculation_error_error_margin_pct DECIMAL;
	instrument_error_error_margin_pct DECIMAL;
	employee_full_name VARCHAR;
	

-- SVAC Tables
    table_names TEXT[] := ARRAY[
		'svac12_gases',
        'svac11_fuels',
		'svac13_altfuels',
		'svac14_refrigerants',
		'svac15_wastewaters',
		'svac16_solidwastes',
		'svac21_electricities',
		'svac3i5i2_offsite_wastewaters',
		'svac3i5i1_offsite_wastes',
		'svac3i8i1_fuel_upstreams',
		'svac3i8i2_gas_upstreams',
		'svac3i8i3_refrigerant_upstreams',
		'svac3i13i3_refrigerant_downstreams',
		'svac3i13i1_fuel_downstreams',
		'svac3i13i2_gas_downstreams',
		'svac3i3_td_loss_electricities',
		'svac3i1i2_water_supplies',
		'svac3i1i1_laundry_washes',
		'svac3i13i4_electricity_downstreams',
		'svac3i8i4_electricity_upstreams',
		'svac3i13i5_watersupply_downstreams',
		'svac3i8i5_watersupply_upstreams',
		'svac3i4i1_guest_transports',
		'svac3i4i2_freight_upstreams',
		'svac3i9_freight_downstreams',
		'svac36_employee_btravels'
		--'svac36_travel_departures',
		--'svac36_travel_inevents',
		--'svac36_travel_returns'
    ];
BEGIN
    FOREACH table_name IN ARRAY table_names LOOP 	-- Looping each svac table name (have been declared above)
		source_table := table_name;
		raw_table := LEFT(source_table, LENGTH(source_table) - 1) || '_rdrs'; -- Declare the rdr table as the corresponding table for the svac table
		inventory_table := 'inventory_' || SPLIT_PART(source_table, '_', 1) || 's'; -- Declare inventory table for corresponding svac table (if available)
        -- Declare svac rdr table name
		raw_table := LEFT(source_table, LENGTH(source_table) - 1) || '_rdrs';
		raw_table_2 := LEFT(source_table, LENGTH(source_table) - 2) || '_rdrs';
		raw_table_3 := LEFT(source_table, LENGTH(source_table) - 3) || 'y_rdrs';
		

		-- Adjust rdr table name with available rdr table name
		IF EXISTS (
		    SELECT 1 FROM information_schema.tables
		    WHERE tables.table_name = raw_table
		) THEN
		    raw_table := raw_table;
		
		ELSIF EXISTS (
		    SELECT 1 FROM information_schema.tables
		    WHERE tables.table_name = raw_table_2
		) THEN
		    raw_table := raw_table_2;		
		ELSIF EXISTS (
		    SELECT 1 FROM information_schema.tables
		    WHERE tables.table_name = raw_table_3
		) THEN
		    raw_table := raw_table_3;		
		ELSE
		    RAISE NOTICE 'No matching table found for %', source_table;
		END IF;

		
		-- Declare id column name of data svac 
        id_table_raw := LEFT(source_table, LENGTH(source_table) - 1) || '_id';
		id_table_raw_2 := LEFT(source_table, LENGTH(source_table)) || '_id';
		id_table_raw_3 := LEFT(source_table, LENGTH(source_table) - 3) || 'y_id';
		id_table_raw_4 := LEFT(source_table, LENGTH(source_table) - 2) || '_id';
		RAISE NOTICE 'id_table_raw_4 %',id_table_raw_4;

		-- Adjust id column name with real id column name
		IF EXISTS (
		    SELECT 1
		    FROM information_schema.columns
		    WHERE columns.table_name = raw_table AND columns.column_name = id_table_raw
		) THEN
		    id_table_raw := id_table_raw;
		ELSIF EXISTS (
			SELECT 1
		    FROM information_schema.columns
		    WHERE columns.table_name = raw_table AND columns.column_name = id_table_raw_2
		) THEN
			id_table_raw := id_table_raw_2;
		ELSIF EXISTS (
			SELECT 1
		    FROM information_schema.columns
		    WHERE columns.table_name = raw_table AND columns.column_name = id_table_raw_3
		) THEN
			id_table_raw := id_table_raw_3;
		ELSIF EXISTS (
			SELECT 1
		    FROM information_schema.columns
		    WHERE columns.table_name = raw_table AND columns.column_name = id_table_raw_4
		) THEN
			id_table_raw := id_table_raw_4;
		END IF;

        id_inventory_column := 'inventory_' || SPLIT_PART(source_table, '_', 1) || '_id'; -- Declare id column name of inventory data svac
        

		-- Check if inventory table exist or not
        EXECUTE format(
            'SELECT EXISTS (
                SELECT 1 FROM information_schema.tables
                WHERE table_schema = %L AND table_name = %L
            )',
            'public', inventory_table
        ) INTO inventory_exists;

        
		-- Get svac data
        IF table_name = 'svac3i3_td_loss_electricities' THEN -- SPECIAL CASE FOR SVAC3I3_TD_LOSS_ELECTRICITIES
		    working_sql := format(
		        'SELECT svac.* FROM %I svac
		         JOIN svac21_electricities svac21 ON svac.svac21_electricity_id = svac21.id
		         JOIN period_lists pl ON svac21.period_list_id = pl.id
		         WHERE pl.period_value BETWEEN
		            (SELECT period_value FROM period_lists WHERE id = $1)
		            AND
		            (SELECT period_value FROM period_lists WHERE id = $2)',
		        source_table
		    );

		ELSIF table_name = 'svac36_employee_btravels' THEN -- SPECIAL CASE FOR SVAC36_EMPLOYEE_BTRAVELS
			working_sql := format(
		        'SELECT svac.* FROM %I svac
					WHERE btravel_startdate >= (SELECT period_value FROM period_lists WHERE id = $1) AND btravel_enddate <= (SELECT period_value FROM period_lists WHERE id = $2)
		         ',
		        source_table
		    );
		ELSIF table_name = 'svac36_travel_departures' OR table_name = 'svac36_travel_inevents' OR table_name = 'svac36_travel_returns' OR table_name = 'svac36_accommodations' THEN -- SPECIAL CASE FOR SVAC36_EMPLOYEE_BTRAVELS
			working_sql := format(
		        'SELECT child.* FROM %I child
				JOIN svac36_employee_btravels parents ON child.svac36_employee_btravel_id = parents.id
					WHERE parents.btravel_startdate >= (SELECT period_value FROM period_lists WHERE id = $1) AND btravel_enddate <= (SELECT period_value FROM period_lists WHERE id = $2)
		         ',
		        source_table
		    );
			
		ELSE
		    BEGIN
		        EXECUTE format(
		            'SELECT 1 FROM %I svac JOIN period_lists pl ON svac.period_list_id = pl.id LIMIT 1',
		            source_table
		        );
		
		        working_sql := format(
		            'SELECT svac.* FROM %I svac
		             JOIN period_lists pl ON svac.period_list_id = pl.id
		             WHERE pl.period_value BETWEEN
		                (SELECT period_value FROM period_lists WHERE id = $1)
		                AND
		                (SELECT period_value FROM period_lists WHERE id = $2)',
		            source_table
		        );
		
		    EXCEPTION WHEN OTHERS THEN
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
		    END;
		END IF;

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

					--- CONVERT PROCESS ---
					
					-- COLUMN : emission_report_id
					IF col.column_name = 'emission_report_id' THEN
                        args := array_append(args, NEW.id::TEXT);

					-- COLUMN : entry_period_id_name
                    ELSIF col.column_name = 'entry_period_id_name' THEN
                        IF inventory_exists THEN
                            args := array_append(args,
                                transform_foreignkey('name', 'entry_periods', inventory_table, 'id', 'entry_period_id', 'id',
                                                     (new_json ->> id_inventory_column)::BIGINT)::TEXT);
                        ELSE
                            args := array_append(args,
                                transform_foreignkey('name', 'entry_periods', source_table, 'id', 'entry_period_id', 'entry_period_id',
                                                     record_data.entry_period_id)::TEXT);
                        END IF;
						
					-- COLUMN : period_list_id_period_value
                    ELSIF col.column_name = 'period_list_id_period_value' THEN
						RAISE NOTICE 'period_list_id_period_value!!!!!';
						IF source_table = 'svac3i3_td_loss_electricities' THEN
							SELECT pl.period_value INTO period_value_tnd FROM period_lists pl
							JOIN svac21_electricities svac21 ON svac21.period_list_id = pl.id
							WHERE svac21.id = record_data.svac21_electricity_id;
							args := array_append(args, COALESCE(period_value_tnd::TEXT, '0'));
						ELSE
	                        IF inventory_exists THEN
	                            args := array_append(args,
	                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
	                                                     (new_json ->> id_inventory_column)::BIGINT)::TEXT);
								period_date := 
	                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
	                                                     (new_json ->> id_inventory_column)::BIGINT);
	                        ELSE
	                            args := array_append(args,
	                                transform_foreignkey('period_value', 'period_lists', source_table, 'id', 'period_list_id', 'period_list_id',
	                                                     record_data.period_list_id)::TEXT);
								period_date := 
	                                transform_foreignkey('period_value', 'period_lists', source_table, 'id', 'period_list_id', 'period_list_id',
	                                                     record_data.period_list_id);
	                        END IF;
						END IF;
						
					-- COLUMN : source_material_id_name
                    ELSIF col.column_name = 'source_material_id_name' THEN
						IF column_exists(source_table, 'source_material_id') THEN
	                        args := array_append(args,
	                            transform_foreignkey('name', 'source_materials', source_table, 'id', 'source_material_id', 'source_material_id',
	                                                 record_data.source_material_id)::TEXT);
							--RAISE NOTICE 'source_material_id_name %', array_to_string(args, ', ');
						END IF;
						
					-- COLUMN : brand_material_id_name
                    ELSIF col.column_name = 'brand_material_id_name' THEN
						IF column_exists(source_table, 'brand_material_id') THEN
	                        args := array_append(args,
	                            transform_foreignkey('name', 'brand_materials', source_table, 'id', 'brand_material_id', 'brand_material_id',
	                                                 record_data.brand_material_id)::TEXT);
							--RAISE NOTICE 'brand_material_id_name %', array_to_string(args, ', ');
						END IF;
						
					-- COLUMN : material_usage_id_name
                    ELSIF col.column_name = 'material_usage_id_name' THEN
						IF column_exists(source_table, 'material_usage_id') THEN
	                        args := array_append(args,
	                            transform_foreignkey('name', 'material_usages', source_table, 'id', 'material_usage_id', 'material_usage_id',
	                                                 record_data.material_usage_id)::TEXT);
							--RAISE NOTICE 'material_usage_id_name %', array_to_string(args, ', ');
						END IF;

					-- COLUMN : service_account_id_name
                    ELSIF col.column_name = 'service_account_id_name' THEN
						IF column_exists(source_table, 'service_account_id') THEN
	                        args := array_append(args,
	                            transform_foreignkey('name', 'service_accounts', source_table, 'id', 'service_account_id', 'service_account_id',
	                                                 record_data.service_account_id::BIGINT)::TEXT);
							--RAISE NOTICE 'service_account_id_name %', array_to_string(args, ', ');
						END IF;

					-- COLUMN : entry_unit_id_unit
                    ELSIF col.column_name = 'entry_unit_id_unit' THEN
						IF column_exists(source_table, 'entry_unit_id') THEN
							
	                        args := array_append(args,
	                            transform_foreignkey('unit', 'entry_units', source_table, 'id', 'entry_unit_id', 'entry_unit_id',
	                                                 record_data.entry_unit_id)::TEXT);
							--RAISE NOTICE 'entry_unit_id_unit %', array_to_string(args, ', ');
						END IF;

					-- COLUMN : (svac_id)
					ELSIF col.column_name = id_table_raw THEN
			            args := array_append(args, record_data.id::TEXT);
						--RAISE NOTICE 'record_data.id %',record_data.id;

					-- 	COLUMN : emission_factor_id_value
			        ELSIF col.column_name = 'emission_factor_id_value' THEN
						IF table_name = 'svac15_wastewaters' or table_name = 'svac3i5i2_offsite_wastewaters' THEN
							SELECT fe INTO emission_factor_wastewater FROM fe_wastewater(record_data.inlet_bod, record_data.inlet_cod, record_data.inlet_nitrogen, 
								record_data.inlet_nh3, record_data.outlet_bod, record_data.outlet_cod, record_data.outlet_nitrogen, record_data.outlet_nh3, 
								record_data.source_material_id);
							args := array_append(args, emission_factor_wastewater::TEXT);
						ELSIF column_exists(source_table, 'electricitygrid_ef_id') THEN
							SELECT emission_factor FROM electricitygrid_efs INTO emission_factor_grid 
							WHERE id = record_data.electricitygrid_ef_id;
							args := array_append(args, emission_factor_grid::TEXT);
						ELSIF column_exists(source_table, 'source_material_id') THEN
							BEGIN
								period_date := 
		                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
		                                                     (new_json ->> id_inventory_column)::BIGINT);
								SELECT DATE_PART('year', period_date) INTO period_year;
								SELECT MAX(ef_year) INTO max_ef_year FROM emission_factors
								WHERE source_material_id = record_data.source_material_id
								AND ef_year < period_year;
	
								IF max_ef_year IS NULL THEN
									RAISE NOTICE 'There is no data before year %', year_submit;
								END IF;
							
								-- Fetch emission factor and its unit from the most recent available year
								SELECT value INTO fe_som FROM emission_factors
								WHERE source_material_id = record_data.source_material_id AND ef_year = max_ef_year;
								args := array_append(args, fe_som::TEXT);
							EXCEPTION
							 	WHEN OTHERS THEN
									SELECT DATE_PART('year', record_data.btravel_startdate) INTO period_year;
									SELECT MAX(ef_year) INTO max_ef_year FROM emission_factors
									WHERE source_material_id = record_data.source_material_id
									AND ef_year < period_year;
	
									IF max_ef_year IS NULL THEN
										RAISE NOTICE 'There is no data before year %', year_submit;
									END IF;
	
									
									-- Fetch emission factor and its unit from the most recent available year
									SELECT value INTO fe_som FROM emission_factors
									WHERE source_material_id = record_data.source_material_id AND ef_year = max_ef_year;
									args := array_append(args, fe_som::TEXT);
							END;
							
							--RAISE NOTICE 'emission_factor_id_value %', array_to_string(args, ', ');
						ELSE
	                        args := array_append(args, (new_json ->> col.column_name)::TEXT);
							RAISE NOTICE '% :::: %', col.column_name, args;
						END IF;

					-- COLUMN : error_margin_calculation_pct
			        ELSIF col.column_name = 'error_margin_calculation_pct' THEN
						IF table_name = 'svac15_wastewaters' OR table_name = 'svac3i5i2_offsite_wastewaters' THEN
							SELECT error_perhitungan INTO error_emission_factor_wastewater FROM fe_wastewater(record_data.inlet_bod, record_data.inlet_cod, record_data.inlet_nitrogen, 
							record_data.inlet_nh3, record_data.outlet_bod, record_data.outlet_cod, record_data.outlet_nitrogen, record_data.outlet_nh3, 
							record_data.source_material_id);
							args := array_append(args, error_emission_factor_wastewater::TEXT);
						ELSIF column_exists(source_table, 'electricitygrid_ef_id') THEN
							SELECT error_margin_pct FROM electricitygrid_efs INTO error_ef_grid 
							WHERE id = record_data.electricitygrid_ef_id;
							args := array_append(args, error_ef_grid::TEXT);
						ELSIF column_exists(source_table, 'source_material_id') THEN
				            period_date := 
	                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
	                                                     (new_json ->> id_inventory_column)::BIGINT);
							SELECT DATE_PART('year', period_date) INTO period_year;
							SELECT MAX(ce_year) INTO max_ce_year FROM calculation_errors
							WHERE source_material_id = record_data.source_material_id
							AND ce_year < period_year;

							IF max_ce_year IS NULL THEN
								RAISE NOTICE 'There is no data before year %', year_submit;
							END IF;
						
							-- Fetch emission factor and its unit from the most recent available year
							SELECT error_margin_pct INTO error_pct_som FROM calculation_errors
							WHERE source_material_id = record_data.source_material_id AND ce_year = max_ce_year;
							args := array_append(args, error_pct_som::TEXT);
							--RAISE NOTICE 'error_margin_calculation_pct %', array_to_string(args, ', ');
						ELSE
	                        args := array_append(args, (new_json ->> col.column_name)::TEXT);
							RAISE NOTICE '% :::: %', col.column_name, args;
						END IF;

					-- COLUMN : density_value
			        ELSIF col.column_name = 'density_value' THEN
						period_date := 
	                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
	                                                     (new_json ->> id_inventory_column)::BIGINT);
						SELECT DATE_PART('year', period_date) INTO period_year;
					    density_val := NULL;
						
					    IF column_exists(source_table, 'brand_material_id') THEN
							SELECT MAX(dm_year) INTO max_dm_year FROM density_materials
							WHERE brand_material_id = record_data.brand_material_id
							AND dm_year < period_year;

							SELECT density INTO density_val FROM density_materials
							WHERE brand_material_id = record_data.brand_material_id AND dm_year = max_dm_year;
												
					    END IF;
					
					    
					    IF density_val IS NULL
					       AND source_table IN ('svac12_gases', 'svac16_solidwastes') THEN

						    SELECT MAX(dm.dm_year) INTO max_dm_year FROM density_materials dm
							JOIN brand_materials bm ON bm.id = dm.brand_material_id
					        WHERE bm.source_material_id = record_data.source_material_id
							AND dm_year < period_year;
							
					        SELECT dm.density
					        INTO density_val
					        FROM density_materials dm
					        JOIN brand_materials bm ON bm.id = dm.brand_material_id
					        WHERE bm.source_material_id = record_data.source_material_id AND dm_year = max_dm_year
					        LIMIT 1;
					    END IF;
					
					    
					    args := array_append(args, COALESCE(density_val::TEXT, '0'));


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
						
						IF column_exists(source_table, 'source_material_id') THEN
				            args := array_append(args, (
				                SELECT error_margin_pct::TEXT
				                FROM instrument_errors
				                WHERE data_activity_id = (
				                    SELECT data_activity_id
				                    FROM source_materials
				                    WHERE id = record_data.source_material_id AND ie_year = max_ie_year
				                )
				                LIMIT 1
				            ));
							--RAISE NOTICE 'error_margin_instrument_pct %', array_to_string(args, ', ');
						END IF;

					-- COLUMN : error_margin_density_pct
			        ELSIF col.column_name = 'error_margin_density_pct' THEN
					    error_margin_density_val := NULL;
						period_date := 
	                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
	                                                     (new_json ->> id_inventory_column)::BIGINT);
						SELECT DATE_PART('year', period_date) INTO period_year;
						
					    IF column_exists(source_table, 'brand_material_id') THEN
							SELECT MAX(dm_year) INTO max_dm_year FROM density_materials
							WHERE brand_material_id = record_data.brand_material_id
							AND dm_year < period_year; 
							
					        SELECT density_error
					        INTO error_margin_density_val
					        FROM density_materials
					        WHERE brand_material_id = record_data.brand_material_id AND dm_year = max_dm_year
					        LIMIT 1;
					    END IF;

					    IF error_margin_density_val IS NULL
					       AND source_table IN ('svac12_gases', 'svac16_solidwastes') THEN

							SELECT MAX(dm.dm_year) INTO max_dm_year FROM density_materials dm
							JOIN brand_materials bm ON bm.id = dm.brand_material_id
					        WHERE bm.source_material_id = record_data.source_material_id
							AND dm_year < period_year;
							
					        SELECT dm.density_error
					        INTO error_margin_density_val
					        FROM density_materials dm
					        JOIN brand_materials bm ON bm.id = dm.brand_material_id
					        WHERE bm.source_material_id = record_data.source_material_id AND dm.dm_year = max_dm_year
					        LIMIT 1;
					    END IF;
					
					    args := array_append(args, COALESCE(error_margin_density_val::TEXT, '0'));

					-- COLUMN : notes
					ELSIF col.column_name = 'notes' THEN
						args := array_append(args, '');
						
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
						
					-- COLUMN : waste_type_id_name
					ELSIF col.column_name = 'waste_type_id_name' THEN
						IF column_exists(source_table, 'waste_type_id') THEN
				            args := array_append(args, transform_foreignkey('name', 'waste_types', source_table, 'id', 'waste_type_id', 'waste_type_id', record_data.waste_type_id)::TEXT);		
						END IF;
						
						
					-- COLUMN : treatment_type_id_name
					ELSIF col.column_name = 'treatment_type_id_name' THEN
						IF column_exists(source_table, 'treatment_type_id') THEN
							args := array_append(args, transform_foreignkey('name', 'treatment_types', source_table, 'id', 'treatment_type_id', 'treatment_type_id', record_data.treatment_type_id)::TEXT);
						END IF;
						
					-- COLUMN : electricitygrid_ef_id_grid_name
					ELSIF col.column_name = 'electricitygrid_ef_id_grid_name' THEN
						IF column_exists(source_table, 'electricitygrid_ef_id') THEN
							RAISE NOTICE 'electricitygrid_ef_id';
							--RAISE NOTICE 'electricitygrid_ef_id %', record_data.electricitygrid_ef_id;
							SELECT elec.grid_name INTO grid_name FROM electricitygrid_efs elec
							WHERE id = record_data.electricitygrid_ef_id;
							 args := array_append(args, COALESCE(grid_name::TEXT, '0'));
						ELSIF source_table = 'svac3i3_td_loss_electricities' THEN
							RAISE NOTICE 'electricitygrid_ef_id_grid_name TND LOSS';
							SELECT elec.grid_name INTO grid_name FROM electricitygrid_efs elec
							JOIN svac21_electricities svac21 ON svac21.electricitygrid_ef_id = elec.id
							JOIN svac3i3_td_loss_electricities svac33 ON svac21.id = svac33.svac21_electricity_id
							WHERE svac33.id = record_data.id;
							args := array_append(args, COALESCE(grid_name::TEXT, '0'));
						END IF;
						
					-- COLUMN : electricity_meter_accuracy_id_electricity_meter_class
					ELSIF col.column_name = 'electricity_meter_accuracy_id_electricity_meter_class' THEN
						IF column_exists(source_table, 'electricity_meter_accuracy_id') THEN
							SELECT ema.electricity_meter_class INTO electricity_meter_class
							FROM electricity_meter_accuracies ema
							WHERE id = record_data.electricity_meter_accuracy_id;
							args := array_append(args, electricity_meter_class::TEXT);
						END IF;
						
					-- COLUMN : error_electricity_instrument_pct
					ELSIF col.column_name = 'error_electricity_instrument_pct' THEN
						IF column_exists(source_table, 'electricity_meter_accuracy_id') THEN
							SELECT ema.error_electricity_instrument_pct INTO error_electricity_instrument_pct 
							FROM electricity_meter_accuracies ema
							WHERE id = record_data.electricity_meter_accuracy_id;		
							args := array_append(args, error_electricity_instrument_pct::TEXT);
						ELSIF source_table = 'svac3i3_td_loss_electricities' THEN
							ELSIF col.column_name = 'electicity_meter_accuracy_error_electricity_instrumen_pct' THEN
							RAISE NOTICE 'electicity_meter_accuracy_error_electricity_instrumen_pct TND LOSS';
							SELECT svac21.error_electricity_instrument_pct INTO error_instrument FROM svac21_electricities svac21
							WHERE svac21.id = record_data.svac21_electricity_id;
							args := array_append(args, COALESCE(error_instrument::TEXT, '0'));
						END IF;
						
					-- COLUMN : tenant_id_company_name
					ELSIF col.column_name = 'tenant_id_company_name' THEN
						SELECT company_name INTO tenant_name FROM tenants WHERE id = record_data.tenant_id;
						args := array_append(args, tenant_name::TEXT);

					ELSIF col.column_name = 'source_vehicle_id_code' THEN
						SELECT sv.code FROM source_vehicles sv INTO source_vehicle_code
						WHERE sv.id = record_data.source_vehicle_id;
						args := array_append(args, source_vehicle_code::TEXT);

					ELSIF col.column_name = 'vehicle_tech_spec_fuel_consumption_max' THEN
						SELECT vts.fuel_consumption_max INTO fuel_consumption_max FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id;
						args := array_append(args, fuel_consumption_max::TEXT);

					ELSIF col.column_name = 'vehicle_tech_spec_fuel_consumption_avg' THEN
						SELECT vts.fuel_consumption_avg INTO fuel_consumption_avg FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id;
						args := array_append(args, fuel_consumption_avg::TEXT);

					ELSIF col.column_name = 'vehicle_tech_spec_refrigerant_capacity_max' THEN
						SELECT vts.refrigerant_capacity_max INTO refrigerant_capacity_max FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id;
						args := array_append(args, refrigerant_capacity_max::TEXT);

					ELSIF col.column_name = 'vehicle_tech_spec_refrigerant_capacity_avg' THEN
						SELECT vts.refrigerant_capacity_avg INTO refrigerant_capacity_avg FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id;
						args := array_append(args, refrigerant_capacity_avg::TEXT);


					ELSIF col.column_name = 'vehicle_tech_spec_refrig_annual_leakage_max' THEN
						SELECT vts.refrig_annual_leakage_max_pct INTO refrig_annual_leakage_max_pct FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id;
						args := array_append(args, refrig_annual_leakage_max_pct::TEXT);


					ELSIF col.column_name = 'vehicle_tech_spec_refrig_annual_leakage_avg' THEN
						SELECT vts.refrig_annual_leakage_avg_pct INTO refrig_annual_leakage_avg_pct FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id;
						args := array_append(args, refrig_annual_leakage_avg_pct::TEXT);

					ELSIF col.column_name = 'vehicle_tech_spec_refrig_total_distance_yearly' THEN
						SELECT vts.refrig_total_distance_yearly INTO refrig_total_distance_yearly FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id;
						args := array_append(args, refrig_total_distance_yearly::TEXT);

					ELSIF col.column_name = 'vehicle_tech_spec_ev_battery_capacity_max' THEN
						SELECT vts.ev_battery_capacity_max INTO ev_battery_capacity_max FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id;
						args := array_append(args, ev_battery_capacity_max::TEXT);

					ELSIF col.column_name = 'vehicle_tech_spec_ev_battery_capacity_avg' THEN
						SELECT vts.ev_battery_capacity_avg INTO ev_battery_capacity_avg FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id;
						args := array_append(args, ev_battery_capacity_avg::TEXT);

					ELSIF col.column_name = 'vehicle_tech_spec_ev_range_max' THEN
						SELECT vts.ev_range_max INTO ev_range_max FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id;
						args := array_append(args, ev_range_max::TEXT);

					ELSIF col.column_name = 'vehicle_tech_spec_ev_range_avg' THEN
						SELECT vts.ev_range_avg INTO ev_range_avg FROM vehicle_tech_specifications vts
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id;
						args := array_append(args, ev_range_avg::TEXT);

					ELSIF col.column_name = 'vehicle_emission_factor_emission_factor' THEN
						SELECT emission_factor FROM vehicle_emission_factors INTO vehicle_ef
						WHERE id = record_data.source_vehicle_id;
						args := array_append(args, vehicle_ef::TEXT);

						    -- -- =========================
						    -- -- GET PERIOD VALUE
						    -- -- =========================
						    -- IF inventory_exists THEN
						    --     period_value :=
						    --         transform_foreignkey(
						    --             'period_value', 'period_lists', inventory_table,
						    --             'id', 'period_list_id', 'id',
						    --             (new_json ->> id_inventory_column)::BIGINT
						    --         )::TEXT;
						    -- ELSE
						    --     period_value :=
						    --         transform_foreignkey(
						    --             'period_value', 'period_lists', source_table,
						    --             'id', 'period_list_id', 'period_list_id',
						    --             record_data.period_list_id
						    --         )::TEXT;
						    -- END IF;
				
						    -- BEGIN
						    --     RAISE NOTICE 'EV vehicle_id %, material_id %, period %, lat %, lon %',
						    --         record_data.source_vehicle_id,
						    --         record_data.source_material_id,
						    --         period_value,
						    --         record_data.ev_startlocation_latitude,
						    --         record_data.ev_startlocation_longitude;
						
						    --     SELECT fe_electricity_vehicle
						    --     INTO STRICT vehicle_ef_electricity
						    --     FROM vehicle_emission_factor_electricity(
						    --         record_data.source_vehicle_id,
						    --         record_data.source_material_id,
						    --         period_value,
						    --         record_data.ev_startlocation_latitude,
						    --         record_data.ev_startlocation_longitude
						    --     );
						    -- EXCEPTION
						    --     WHEN OTHERS THEN
						    --         RAISE NOTICE 'Electricity EF failed: %', SQLERRM;
						    --         vehicle_ef_electricity := NULL;
						    -- END;
						

						    -- BEGIN
						    --     RAISE NOTICE 'FUEL vehicle_id %, material_id %, period %',
						    --         record_data.source_vehicle_id,
						    --         record_data.source_material_id,
						    --         period_value;
						
						    --     SELECT fe_fuel_vehicle
						    --     INTO STRICT vehicle_ef_fuel
						    --     FROM vehicle_emission_factor_fuel(
						    --         record_data.source_vehicle_id,
						    --         record_data.source_material_id,
						    --         period_value
						    --     );
						    -- EXCEPTION
						    --     WHEN OTHERS THEN
						    --         RAISE NOTICE 'Fuel EF failed: %', SQLERRM;
						    --         vehicle_ef_fuel := NULL;
						    -- END;
						
						  
						    -- IF record_data.ev_startlocation_latitude IS NOT NULL
						    --    AND record_data.ev_startlocation_longitude IS NOT NULL THEN
						
						      
						    --     args := array_append(args, COALESCE(vehicle_ef_electricity::TEXT, NULL::TEXT));
						
						    -- ELSE
						
						     
						    --     args := array_append(args, COALESCE(vehicle_ef_fuel::TEXT, NULL::TEXT));
						
						    -- END IF;
						
				


					ELSIF col.column_name = 'vehicle_emission_factor_error_margin_pct' THEN
						SELECT error_margin_pct FROM vehicle_emission_factors INTO vehicle_error
						WHERE id = record_data.source_vehicle_id;
						args := array_append(args, vehicle_error::TEXT);
					-- -- =========================
					-- 	    -- GET PERIOD VALUE
					-- 	    -- =========================
					-- 	    IF inventory_exists THEN
					-- 	        period_value :=
					-- 	            transform_foreignkey(
					-- 	                'period_value', 'period_lists', inventory_table,
					-- 	                'id', 'period_list_id', 'id',
					-- 	                (new_json ->> id_inventory_column)::BIGINT
					-- 	            )::TEXT;
					-- 	    ELSE
					-- 	        period_value :=
					-- 	            transform_foreignkey(
					-- 	                'period_value', 'period_lists', source_table,
					-- 	                'id', 'period_list_id', 'period_list_id',
					-- 	                record_data.period_list_id
					-- 	            )::TEXT;
					-- 	    END IF;
				
					-- 	    BEGIN
					-- 	        RAISE NOTICE 'EV vehicle_id %, material_id %, period %, lat %, lon %',
					-- 	            record_data.source_vehicle_id,
					-- 	            record_data.source_material_id,
					-- 	            period_value,
					-- 	            record_data.ev_startlocation_latitude,
					-- 	            record_data.ev_startlocation_longitude;
						
					-- 	        SELECT error_electricity_vehicle
					-- 	        INTO STRICT vehicle_error_electricity
					-- 	        FROM vehicle_emission_factor_electricity(
					-- 	            record_data.source_vehicle_id,
					-- 	            record_data.source_material_id,
					-- 	            period_value,
					-- 	            record_data.ev_startlocation_latitude,
					-- 	            record_data.ev_startlocation_longitude
					-- 	        );
					-- 	    EXCEPTION
					-- 	        WHEN OTHERS THEN
					-- 	            RAISE NOTICE 'Electricity EF failed: %', SQLERRM;
					-- 	            vehicle_ef_electricity := NULL;
					-- 	    END;
						

					-- 	    BEGIN
					-- 	        RAISE NOTICE 'FUEL vehicle_id %, material_id %, period %',
					-- 	            record_data.source_vehicle_id,
					-- 	            record_data.source_material_id,
					-- 	            period_value;
						
					-- 	        SELECT error_fuel_vehicle
					-- 	        INTO STRICT vehicle_error_fuel
					-- 	        FROM vehicle_emission_factor_fuel(
					-- 	            record_data.source_vehicle_id,
					-- 	            record_data.source_material_id,
					-- 	            period_value
					-- 	        );
					-- 	    EXCEPTION
					-- 	        WHEN OTHERS THEN
					-- 	            RAISE NOTICE 'Fuel EF failed: %', SQLERRM;
					-- 	            vehicle_ef_fuel := NULL;
					-- 	    END;
						
						  
					-- 	    IF record_data.ev_startlocation_latitude IS NOT NULL
					-- 	       AND record_data.ev_startlocation_longitude IS NOT NULL THEN
						
						      
					-- 	        args := array_append(args, COALESCE(vehicle_error_electricity::TEXT, NULL::TEXT));
						
					-- 	    ELSE
						
						     
					-- 	        args := array_append(args, COALESCE(vehicle_error_fuel::TEXT, NULL::TEXT));
						
					-- 	    END IF;
					ELSIF col.column_name = 'emission_factor_value_fuel' THEN
						SELECT ef.value FROM emission_factors ef INTO emission_factor_value_fuel
						WHERE ef.source_material_id = record_data.source_material_id;
						args := array_append(args, emission_factor_value_fuel::TEXT);
						
					ELSIF col.column_name = 'calculation_error_error_margin_pct_fuel' THEN
						period_date := 
	                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
	                                                     (new_json ->> id_inventory_column)::BIGINT);
						SELECT DATE_PART('year', period_date) INTO period_year;
						
						SELECT MAX(ce.ce_year) INTO max_ce_year FROM calculation_errors ce
						JOIN vehicle_tech_specifications AS vts ON vts.source_material_id = ce.source_material_id
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id
						AND ce_year < period_year;
						
						SELECT ce.error_margin_pct INTO calculation_error_error_margin_pct_fuel FROM calculation_errors ce
						WHERE ce.source_material_id = record_data.source_material_id AND ce_year = max_ce_year;
						RAISE NOTICE 'calculation_error_error_margin_pct_fuel :::: %',calculation_error_error_margin_pct_fuel;
						args := array_append(args, calculation_error_error_margin_pct_fuel::TEXT);
					ELSIF col.column_name = 'calculation_error_error_margin_pct' THEN
						IF source_table <> 'svac3i1i2_water_supplies' OR source_table <> 'svac3i8i5_watersupply_upstreams' OR source_table <> 'svac3i13i5_watersupply_downstreams' THEN
							IF record_data.source_vehicle_id IS NULL THEN
								period_date := 
			                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
			                                                     (new_json ->> id_inventory_column)::BIGINT);
								SELECT DATE_PART('year', period_date) INTO period_year;
								
								SELECT MAX(ce.ce_year) INTO max_ce_year FROM calculation_errors ce
								WHERE ce.source_material_id = record_data.source_material_id AND
								ce_year < period_year;
								
								SELECT ce.error_margin_pct INTO calculation_error_error_margin_pct FROM calculation_errors ce
								WHERE ce.id = record_data.source_material_id AND ce_year = max_ce_year;
								args := array_append(args, calculation_error_error_margin_pct::TEXT);
							END IF;
						END IF;
							
					

					ELSIF col.column_name = 'calculation_error_error_margin_pct_refrigerant' THEN
						period_date := 
	                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
	                                                     (new_json ->> id_inventory_column)::BIGINT);
						SELECT DATE_PART('year', period_date) INTO period_year;

						

						SELECT MAX(ce.ce_year) INTO max_ce_year FROM calculation_errors ce
						JOIN vehicle_tech_specifications AS vts ON vts.source_material_id = ce.source_material_id
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id
						AND ce_year < period_year;
						
						SELECT ce.error_margin_pct INTO error_gwp_refrigerant FROM calculation_errors ce
						JOIN vehicle_tech_specifications AS vts ON vts.source_material_id = ce.source_material_id
						WHERE vts.source_vehicle_id = record_data.source_vehicle_id AND ce_year = max_ce_year;
						args := array_append(args, error_gwp_refrigerant::TEXT);
						
					ELSIF col.column_name = 'electricitygrid_ef_emission_factor' THEN
						period_date := 
	                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
	                                                     (new_json ->> id_inventory_column)::BIGINT);
						SELECT DATE_PART('year', period_date) INTO period_year;
						
						SELECT elec.emission_factor FROM electricitygrid_efs elec INTO ev_electricitygrid_ef_emission_factor
						WHERE elec.grid_name = (SELECT ieg.grid_name
					    FROM indonesia_electricity_grids ieg
					    WHERE ST_Contains(
					        geom,
					        ST_SetSRID(ST_MakePoint(record_data.ev_startlocation_longitude::DOUBLE PRECISION, record_data.ev_startlocation_latitude::DOUBLE PRECISION), 4326)
					    )) AND electricity_year = period_year
					    LIMIT 1;
						args := array_append(args, ev_electricitygrid_ef_emission_factor::TEXT);
					ELSIF col.column_name = 'electricitygrid_ef_error_margin_pct' THEN
						period_date := 
	                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
	                                                     (new_json ->> id_inventory_column)::BIGINT);
						SELECT DATE_PART('year', period_date) INTO period_year;
						
						SELECT elec.error_margin_pct FROM electricitygrid_efs elec INTO ev_electricitygrid_ef_emission_factor_error
						WHERE elec.grid_name = (SELECT ieg.grid_name
					    FROM indonesia_electricity_grids ieg
					    WHERE ST_Contains(
					        geom,
					        ST_SetSRID(ST_MakePoint(record_data.ev_startlocation_longitude::DOUBLE PRECISION, record_data.ev_startlocation_latitude::DOUBLE PRECISION), 4326)
					    )) AND electricity_year = period_year
					    LIMIT 1;
						RAISE NOTICE 'ev_electricitygrid_ef_emission_factor_error ::::: %',ev_electricitygrid_ef_emission_factor_error;
						args := array_append(args, ev_electricitygrid_ef_emission_factor_error::TEXT);
						
					ELSIF col.column_name = 'electricity_meter_accuracy_error_electricity_instrument_pct' THEN
						SELECT ema.error_electricity_instrument_pct INTO ev_error_electricity_instrument_pct FROM electricity_meter_accuracies ema
						WHERE ema.id = record_data.electricity_meter_accuracy_id;
						RAISE NOTICE 'ev_error_electricity_instrument_pct :::: %',ev_error_electricity_instrument_pct;
						args := array_append(args, ev_error_electricity_instrument_pct::TEXT);
						
					-- TABLE : svac3i1i1_laundry_washes
					ELSIF source_table = 'svac3i1i1_laundry_washes' THEN
						IF col.column_name = 'electricitygrid_efs_emission_factor' THEN
							SELECT efs.emission_factor FROM electricitygrid_efs efs INTO emission_factor_grid
							WHERE efs.id = record_data.electricitygrid_ef_id;
							args := array_append(args, emission_factor_grid::TEXT);
						ELSEIF col.column_name = 'electricitygrid_efs_error_margin_pct' THEN
							RAISE NOTICE 'electricitygrid_efs_error_margin_pct TND LOSS';
							SELECT efs.error_margin_pct FROM electricitygrid_efs efs INTO error_ef_grid
							WHERE efs.id = record_data.electricitygrid_ef_id;
					 		args := array_append(args, error_ef_grid::TEXT);
						ELSE
	                       	args := array_append(args, (new_json ->> col.column_name)::TEXT);
							RAISE NOTICE '% :::: %', col.column_name, args;
						END IF;
						
					-- TABLE : svac3i1i2_water_supplies
					-- ELSIF source_table = 'svac3i1i2_water_supplies' THEN
					-- 	IF col.column_name = 'electricitygrid_efs_emission_factor' THEN
					-- 		SELECT elec.emission_factor FROM electricitygrid_efs elec INTO emission_factor_grid
					-- 		WHERE elec.id = record_data.electricitygrid_ef_id;
					-- 		args := array_append(args, emission_factor_grid::TEXT);
					-- 	ELSEIF col.column_name = 'electricitygrid_efs_error_margin_pct' THEN
					-- 		SELECT elec.error_margin_pct FROM electricitygrid_efs elec INTO error_ef_grid
					-- 		WHERE elec.id = record_data.electricitygrid_ef_id;
					-- 		args := array_append(args, error_ef_grid::TEXT);
					-- 	ELSEIF col.column_name = 'instrument_error_error_margin_pct' THEN
					-- 		SELECT ie.error_margin_pct FROM instrument_errors ie INTO instrument_error_water_supply
					-- 		JOIN source_materials sm ON ie.data_activity_id = sm.data_activity_id WHERE sm.code = 'WATER-SUPPLY';
					-- 		args := array_append(args, instrument_error_water_supply::TEXT);
					-- 	ELSE
	    --                     args := array_append(args, (new_json ->> col.column_name)::TEXT);
					-- 		RAISE NOTICE '% :::: %', col.column_name, args;
					-- 	END IF;
						
					-- TABLE : svac3i8i5_watersupply_upstreams AND svac3i13i5_watersupply_downstreams
					ELSIF source_table = 'svac3i1i2_water_supplies' OR source_table = 'svac3i8i5_watersupply_upstreams' OR source_table = 'svac3i13i5_watersupply_downstreams' THEN
						
						IF col.column_name = 'instrument_error_error_margin_pct' THEN
							RAISE NOTICE 'AAAAA INSTRUMENTTTT';
							SELECT ie.error_margin_pct FROM instrument_errors ie INTO instrument_error_water_supply
							JOIN source_materials sm ON ie.data_activity_id = sm.data_activity_id WHERE sm.code = 'WATER-SUPPLY';
							args := array_append(args, instrument_error_water_supply::TEXT);
						-- ELSEIF col.column_name = 'tenant_id_company_name' THEN
						-- 	SELECT company_name INTO tenant_name FROM tenants WHERE id = record_data.tenant_id;
						-- 	args := array_append(args, tenant_name::TEXT);
						ELSIF col.column_name = 'electricitygrid_efs_error_margin_pct' THEN
							SELECT elec.error_margin_pct FROM electricitygrid_efs elec INTO error_ef_grid
							WHERE elec.id = record_data.electricitygrid_ef_id;
							args := array_append(args, error_ef_grid::TEXT);
						ELSIF col.column_name = 'electricitygrid_efs_emission_factor' THEN
							SELECT elec.emission_factor FROM electricitygrid_efs elec INTO emission_factor_grid
							WHERE elec.id = record_data.electricitygrid_ef_id;
							args := array_append(args, emission_factor_grid::TEXT);
						ELSE
	                        args := array_append(args, (new_json ->> col.column_name)::TEXT);
							RAISE NOTICE '% :::: %', col.column_name, args;
						END IF;

					ELSIF col.column_name = 'instrument_error_error_margin_pct' THEN
						
						IF source_table NOT IN (
							    'svac3i1i2_water_supplies',
							    'svac3i8i5_watersupply_upstreams',
							    'svac3i13i5_watersupply_downstreams'
							) THEN
							RAISE NOTICE 'AAAAAA 222 SOURCE_TABLE %',source_table;

							IF record_data.source_vehicle_id IS NULL THEN
								period_date := 
			                                transform_foreignkey('period_value', 'period_lists', inventory_table, 'id', 'period_list_id', 'id',
			                                                     (new_json ->> id_inventory_column)::BIGINT);
								SELECT DATE_PART('year', period_date) INTO period_year;
								
								SELECT MAX(ie.ie_year) INTO max_ie_year FROM instrument_errors ie
								JOIN source_materials sm ON ie.data_activity_id = sm.data_activity_id
								WHERE sm.id = record_data.source_material_id
								AND ie_year < period_year;
	
								SELECT ie.error_margin_pct INTO instrument_error_error_margin_pct FROM instrument_errors ie
								JOIN source_materials sm ON ie.data_activity_id = sm.data_activity_id
								WHERE sm.id = record_data.source_material_id AND ie.ie_year = max_ie_year;
								RAISE NOTICE 'instrument_error_error_margin_pct VEHICLE %',instrument_error_error_margin_pct;
							ELSE
								instrument_error_error_margin_pct := NULL;
								
							END IF;
							args := array_append(args, instrument_error_error_margin_pct::TEXT);
						END IF;
						
					-- TABLE : svac3i3_td_loss_electricities
					ELSIF source_table = 'svac3i3_td_loss_electricities' THEN		
						RAISE NOTICE 'HEEEEEYYYYYYYYY';
						IF col.column_name = 'latitude' THEN
							SELECT svac21.latitude
					        INTO STRICT latitude
					        FROM svac3i3_td_loss_electricities td
					        JOIN svac21_electricities svac21
					             ON svac21.id = td.svac21_electricity_id
					        WHERE td.id = record_data.id;
							args := array_append(args, latitude::TEXT);
						ELSIF col.column_name = 'electicity_meter_accuracy_error_electricity_instrumen_pct' THEN
							RAISE NOTICE 'electicity_meter_accuracy_error_electricity_instrumen_pct TND LOSS';
							SELECT svac21.error_electricity_instrument_pct INTO error_instrument FROM svac21_electricities svac21
							WHERE svac21.id = record_data.svac21_electricity_id;
							args := array_append(args, COALESCE(error_instrument::TEXT, '0'));
						ELSIF col.column_name = 'longitude' THEN
							SELECT svac21.longitude
					        INTO STRICT longitude
					        FROM svac3i3_td_loss_electricities td
					        JOIN svac21_electricities svac21
					             ON svac21.id = td.svac21_electricity_id
					        WHERE td.id = record_data.id;
							args := array_append(args, longitude::TEXT);
						ELSIF col.column_name = 'electricitygrid_efs_emission_factor' THEN
							SELECT efs.emission_factor FROM electricitygrid_efs efs INTO emission_factor_grid
							JOIN svac21_electricities svac21 ON svac21.electricitygrid_ef_id = efs.id
							JOIN svac3i3_td_loss_electricities svac33 ON svac21.id = svac33.svac21_electricity_id
					 		WHERE svac33.id = record_data.id;
					 		args := array_append(args, emission_factor_grid::TEXT);
						ELSIF col.column_name = 'electricitygrid_efs_error_margin_pct' THEN
							RAISE NOTICE 'electricitygrid_efs_error_margin_pct TND LOSS';
							SELECT efs.error_margin_pct FROM electricitygrid_efs efs INTO error_ef_grid
							JOIN svac21_electricities svac21 ON svac21.electricitygrid_ef_id = efs.id
							JOIN svac3i3_td_loss_electricities svac33 ON svac21.id = svac33.svac21_electricity_id
					 		WHERE svac33.id = record_data.id;
					 		args := array_append(args, error_ef_grid::TEXT);
						ELSE
	                        args := array_append(args, (new_json ->> col.column_name)::TEXT);
							RAISE NOTICE '% :::: %', col.column_name, args;	
						END IF;
					ELSIF col.column_name = 'employee_id_full_name' THEN --AND source_table IN ('svac36_accommodations','svac36_travel_departures','svac36_travel_returns','svac36_travel_inevents') THEN
						

						SELECT emp.full_name INTO employee_full_name FROM employees emp WHERE emp.id = record_data.employee_id;

						args := array_append(args, employee_full_name::TEXT);
                    ELSE
                        args := array_append(args, (new_json ->> col.column_name)::TEXT);
						RAISE NOTICE '% :::: %', col.column_name, args;
                    END IF;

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
    END LOOP;

    RETURN NEW;
END;

$$ LANGUAGE plpgsql; 


-- Drop old trigger if exists
DROP TRIGGER IF EXISTS A_trigger_store_convert_svac_data ON emission_reports;

-- Create new trigger on report table
CREATE TRIGGER A_trigger_store_convert_svac_data
AFTER INSERT ON emission_reports
FOR EACH ROW
EXECUTE FUNCTION store_convert_svac_data();

INSERT INTO emission_reports (user_id, report_title, report_code, start_period,end_period) VALUES (4, 'XX', 'XX', 7,19);
INSERT INTO emission_reports (user_id, report_title, report_code, start_period,end_period) VALUES (4, 'BW XX33333', 'BW-CODE-123XX', 7,19);
SELECT * FROM emission_reports;
SELECT report_data_final_func

SELECT * FROM svac21_electricities;
SELECT * FROM svac21_electricity_rdrs;
SELECT * FROM svac3i3_td_loss_electricity_rdrs;
SELECT * FROM emission_reports;
SELECT * FROM svac3i8i1_fuel_upstream_rdrs;

SELECT * FROM emission_reports;
SELECT * FROM report_data_finals WHERE emission_report_id = 383 AND component_code ilike '%water%';
SELECT * FROM report_data_finals WHERE emission_report_id = 383 AND component_value = '0.00';


SELECT * FROM report_data_finals WHERE component_code ilike '%electricity%';
SELECT * FROM svac3i5i2_offsite_wastewater_rdrs;
SELECT * FROM svac3i5i2_offsite_wastewaters;
SELECT * FROM svac3i5i1_offsite_wastes;
SELECT * FROM svac3i3_td_loss_electricities;
SELECT * FROM svac3i3_td_loss_electricity_rdrs;
SELECT * FROM svac3i1i2_water_supply_rdrs;
SELECT * FROM svac3i1i1_laundry_wash_rdrs;
SELECT * FROM svac3i8i4_electricity_upstream_rdrs;
SELECT * FROM svac3i13i4_electricity_downstream_rdrs;
SELECT * FROM svac3i8i5_watersupply_upstreams;
SELECT * FROM svac3i13i5_watersupply_downstreams;
SELECT * FROM svac3i1i2_water_supplies;
svac3i1i2_water_supplies,
svac3i1i1_laundry_washes
-- DELETE FROM svac3i3_td_loss_electricity_rdrs;
SELECT * FROM service_accounts;
SELECT * FROM settings;
SELECT * FROM svac3i1i1_laundry_washes;
SELECT * FROM report_components;

SELECT * FROM svac3i4i1_guest_transports;
SELECT * FROM svac3i4i2_freight_upstreams;
SELECT * FROM svac3i9_freight_downstreams;
SELECT * FROM svac37_emp_commutes;
SELECT * FROM svac3i4i1_guest_transport_rdrs;
SELECT * FROM svac3i4i2_freight_upstream_rdrs;
SELECT * FROM svac3i9_freight_downstream_rdrs;
--DELETE FROM svac15_wastewaters;
--DELETE FROM svac3i5i2_offsite_wastewaters;
DELETE FROM svac3i4i1_guest_transport_rdrs;
DELETE FROM svac36_travel_returns;
DELETE FROM svac36_travel_departures;
DELETE FROM svac36_travel_inevents;
DELETE FROM svac36_accommodations;
