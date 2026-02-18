CREATE OR REPLACE FUNCTION insert_to_rdf()
RETURNS TRIGGER AS
$$
DECLARE
BEGIN
	INSERT INTO report_data_finals(emission_report_id, component_code, component_value, created_at, updated_at) SELECT * FROM report_data_final_function_scope1(NEW.id);
	INSERT INTO report_data_finals(emission_report_id, component_code, component_value, created_at, updated_at) SELECT * FROM report_data_final_function_scope2(NEW.id);
	INSERT INTO report_data_finals(emission_report_id, component_code, component_value, created_at, updated_at) SELECT * FROM report_data_final_function_scope3(NEW.id);
	INSERT INTO report_data_finals(emission_report_id, component_code, component_value, created_at, updated_at) SELECT * FROM report_data_final_function_btravel(NEW.id);
	INSERT INTO report_data_finals(emission_report_id, component_code, component_value, created_at, updated_at) SELECT * FROM report_data_final_function_emp_commute(NEW.id);
	INSERT INTO report_data_finals(emission_report_id, component_code, component_value, created_at, updated_at) SELECT * FROM meta_function(NEW.id);
	RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS B_trigger_insert_to_rdf ON emission_reports;

-- Create new trigger on report table
CREATE TRIGGER B_trigger_insert_to_rdf
AFTER INSERT ON emission_reports
FOR EACH ROW
EXECUTE FUNCTION insert_to_rdf();
