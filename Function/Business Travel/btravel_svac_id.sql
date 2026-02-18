--- INSERT SERVICE_ACCOUNT_ID
CREATE OR REPLACE FUNCTION btravel_svac_id()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
	datanya VARCHAR;
	salt VARCHAR;
	combined VARCHAR;
BEGIN
	
	SELECT * INTO salt FROM app('salt');
    combined := NEW.event_name || NEW.btravel_startdate || NEW.btravel_enddate;
    SELECT encode(hmac(combined, 
        salt, 'sha256'
    ), 'hex') INTO datanya;
	NEW.datanya := datanya;
	NEW.service_account_id := 9;
	NEW.emission := 0;
	NEW.error_margin_pct := 0;
	NEW.error_margin_abs := 0;
	NEW.datanya := datanya;
	RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS btravel_svac_id ON svac36_employee_btravels;

CREATE TRIGGER btravel_svac_id
BEFORE INSERT ON svac36_employee_btravels
FOR EACH ROW 
EXECUTE FUNCTION btravel_svac_id();