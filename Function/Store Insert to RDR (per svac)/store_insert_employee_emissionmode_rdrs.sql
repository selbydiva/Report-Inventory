CREATE OR REPLACE FUNCTION store_insert_employee_emissionmode_rdrs()
RETURNS TRIGGER AS
$$
DECLARE
    table_name VARCHAR;
	raw_table VARCHAR;
    source_table VARCHAR;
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
	source_vehicle_code VARCHAR;
	max_ef_year INT;
	max_ce_year INT;
	fe_som DECIMAL;
	error_pct_som DECIMAL;
	id_column VARCHAR;

BEGIN
	source_table := 'employee_emissionmodes';
	id_column := 'employee_emissionmode_id';
	raw_table := 'employee_emissionmode_rdrs';
	
    
	working_sql := format(
		            'SELECT emp_mode.* FROM %I emp_mode
		             JOIN survey_periods sp ON sp.id = emp_mode.survey_period_id
		             WHERE sp.survey_startdate >= 
		                (SELECT period_value FROM period_lists WHERE id = $1)
		                AND sp.survey_enddate <=
		                (SELECT period_value FROM period_lists WHERE id = $2)',
		            source_table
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
					RAISE NOTICE 'COL TABLE %', source_table;
                    col_names := col_names || quote_ident(col.column_name) || ', '; -- Collect column names into comma-separated list
                    val_placeholders := val_placeholders || format('$%s::%s, ', i, col.data_type); -- Collect type for each column
					
					
------------------------------------------------------------------------------------------------------------------------------------------------------------					
					--- CONVERT PROCESS ---
					-- COLUMN : emission_report_id
					IF col.column_name = 'emission_report_id' THEN
						RAISE NOTICE 'SOURCE TABLE %', source_table;
                        args := array_append(args, NEW.id::TEXT);

					-- COLUMN : (svac_id)
					ELSIF col.column_name = id_column THEN
			            args := array_append(args, record_data.id::TEXT);
						--RAISE NOTICE 'record_data.id %',record_data.id;
						
					-- COLUMN : employee_id_full_name
					ELSIF col.column_name = 'employee_id_full_name' THEN
						args := array_append(args, (SELECT full_name::TEXT FROM employees WHERE id = record_data.employee_id));

					-- COLUMN : survey_period_id_survei_name
					ELSIF col.column_name = 'survey_period_id_survei_name' THEN
						args := array_append(args, (SELECT survey_name::TEXT FROM survey_periods WHERE id = record_data.survey_period_id));

					-- COLUMN : source_vehicle_id_code
					ELSIF col.column_name = 'source_vehicle_id_code' THEN
						args := array_append(args, (SELECT code::TEXT FROM source_vehicles WHERE id = record_data.source_vehicle_id));

					-- COLUMN : vehicle_emission_factor_emission_factor
					ELSIF col.column_name = 'vehicle_emission_factor_emission_factor' THEN
						args := array_append(args, (SELECT emission_factor::TEXT FROM vehicle_emission_factors WHERE source_vehicle_id = record_data.source_vehicle_id));

					-- COLUMN : vehicle_emission_factor_error_margin_pct
					ELSIF col.column_name = 'vehicle_emission_factor_error_margin_pct' THEN
						args := array_append(args, (SELECT error_margin_pct::TEXT FROM vehicle_emission_factors WHERE source_vehicle_id = record_data.source_vehicle_id));	

					-- COLUMN : transportation_type_id_name
					ELSIF col.column_name = 'transportation_type_id_name' THEN
						args := array_append(args, (SELECT name::TEXT FROM transportation_types WHERE id = record_data.transportation_type_id));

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
DROP TRIGGER IF EXISTS a_store_insert_employee_emissionmode_rdrs ON emission_reports;

-- Create new trigger on report table
CREATE TRIGGER a_store_insert_employee_emissionmode_rdrs
AFTER INSERT ON emission_reports
FOR EACH ROW
EXECUTE FUNCTION store_insert_employee_emissionmode_rdrs();

INSERT INTO emission_reports (user_id, report_title, report_code, start_period,end_period) VALUES (4, 'XX', 'XX', 7,19);

select * from employee_emissionmodes;
select * from employee_emissionmode_rdrs;
select * from svac11_fuel_rdrs;
select * from svac12_gas_rdrs;
delete from svac12_gas_rdrs;


SELECT * FROM settings;
SELECT * FROM source_vehicles where vehicle_type ilike '%bus%';
SELECT DISTINCT vehicle_type FROM source_vehicles;
SELECT * FROM vehicle_tech_specifications;
INSERT INTO employee_emissionmodes(employee_id, survey_period_id, avg_workdays_week, mode_number, mode_sequence, transportation_type_id,
	source_vehicle_id, destination, distance, latitude, longitude, passenger_number, is_other_vehicle_brand, spatial_destination)
VALUES(24, 1, 3, 1, 1, 1, 10, 'Bandung', 10, 12, 10, 2, 't', 'abc')
SELECT * FROM employees;
SELECT * FROM survey_periods;
SELECT * FROM source_vehicles;

SELECT emp_mode.*, sp.* FROM  employee_emissionmodes emp_mode
		             JOIN survey_periods sp ON sp.id = emp_mode.survey_period_id
		             WHERE sp.survey_startdate >= 
		                (SELECT period_value FROM period_lists WHERE id = 7)
		                AND sp.survey_enddate <=
		                (SELECT period_value FROM period_lists WHERE id = 19);

SELECT period_value FROM period_lists WHERE id = 7;
SELECT period_value FROM period_lists WHERE id = 19;

SELECT * FROM survey_periods;
SELECT full_name::TEXT FROM employees WHERE id = 23;

SELECT * FROM employees;

SELECT * FROM employee_emissionmode_rdrs;
select * from employee_emissionmodes;
INSERT INTO emission_reports (user_id, report_title, report_code, start_period,end_period) VALUES (4, 'XX', 'XX', 7,19);
SELECT * FROM survey_periods;
DELETE FROM employee_emissionmode_rdrs;
