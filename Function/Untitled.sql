SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_type = 'BASE TABLE';

SELECT * FROM pct_material_usage;
SELECT * FROM source_materials;
SELECT * FROM emission_factors;
SELECT * FROM water_lab_results;
SELECT * FROM brand_materials;
SELECT * FROM paylaod;
SELECT * FROM vehicle_tech_specifications;
SELECT * FROM vehicle_emission_factors;
SELECT * FROM emission_factors;
SELECT * FROM gas_emission_factors;
SELECT * FROM green_house_gases;
SELECT * FROM emission_reports;
SELECT * FROM report_data_finals where emission_report_id = 397 and component_code ilike '%public%';
SELECT * FROM svac3i5i2_offsite_wastewaters;
SELECT * FROM svac3i4i1_guest_transport_rdrs;

--------------------------

-- FAKTOR EMISI source material
SELECT som.name, ef.value as emission_factor, ef.ef_year FROM emission_factors ef 
FULL OUTER JOIN source_materials som ON som.id = ef.source_material_id;

-- FAKTOR EMISI gas
SELECT ghg.gas_code, gef
