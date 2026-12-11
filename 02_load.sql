
-- Fills the dimension tables from the staging tables.
-- Run order: 1) import the CSVs into the stg_ tables, 2) this script, 3) the facts.
-- Careful: don't run this twice. The dimensions would get duplicate rows
-- (or errors). To start over, empty them first:
--   TRUNCATE telecom.fact_porting, telecom.fact_subscriptions,
--            telecom.dim_service, telecom.dim_operator,
--            telecom.dim_state, telecom.dim_quarter RESTART IDENTITY;


-- Sanity check before I touch anything.
-- Expect 2849 internet, 3108 voice and 58 porting rows
-- (56 from the file + 2 VTEL rows added by hand).
SELECT 'internet' AS t, COUNT(*) FROM telecom.stg_internet
UNION ALL SELECT 'voice', COUNT(*) FROM telecom.stg_voice
UNION ALL SELECT 'porting', COUNT(*) FROM telecom.stg_porting;

-- Give each staging row its own id. I do this after the import, because the
-- CSV files don't have this column and the import would fail if it existed first.
-- Only run these once: a second run errors with "column already exists".
ALTER TABLE telecom.stg_internet ADD COLUMN row_id serial PRIMARY KEY;
ALTER TABLE telecom.stg_voice    ADD COLUMN row_id serial PRIMARY KEY;
ALTER TABLE telecom.stg_porting  ADD COLUMN row_id serial PRIMARY KEY;


-- Quarters: one row per quarter label, like '2024-Q2'.
-- year and quarter_number are cut out of the label text.
-- DISTINCT + UNION removes repeats across the three staging tables.
INSERT INTO telecom.dim_quarter (quarter_label, year, quarter_number)
SELECT q, split_part(q, '-', 1)::int, right(q, 1)::int
FROM (SELECT DISTINCT TRIM(quarter) AS q FROM telecom.stg_internet
      UNION SELECT DISTINCT TRIM(quarter) FROM telecom.stg_voice
      UNION SELECT DISTINCT TRIM(quarter) FROM telecom.stg_porting) x
ORDER BY q;   -- sorted, so quarter_id runs 1 to 7 in time order


-- Services: just two values, typed in directly.
-- (My first version read this from the staging tables, but in stg_voice the
-- "service" column holds operator names, so MTN, GLO and the rest ended up in
-- this table and every voice row failed to join. Typing the two values is safer.)
INSERT INTO telecom.dim_service (service_type)
VALUES ('Internet'), ('Voice');


-- States: 37 locations (36 states + FCT).
-- The zone comes from my own list below, not from the zone tables in the source,
-- because those were swapped in the Q3 and Q4 2025 files.
-- LEFT JOIN keeps every state even if I missed one in the list
-- (it would then show a blank zone, which is easy to spot).
INSERT INTO telecom.dim_state (state_name, zone_name)
SELECT s.state_name, z.zone_name
FROM (SELECT DISTINCT UPPER(TRIM(state)) AS state_name FROM telecom.stg_internet
      UNION SELECT DISTINCT UPPER(TRIM(state)) FROM telecom.stg_voice) s
LEFT JOIN (VALUES
  -- South West
  ('EKITI','South West'),('LAGOS','South West'),('OGUN','South West'),
  ('ONDO','South West'),('OSUN','South West'),('OYO','South West'),
  -- South South
  ('AKWA IBOM','South South'),('BAYELSA','South South'),('CROSS RIVER','South South'),
  ('DELTA','South South'),('EDO','South South'),('RIVERS','South South'),
  -- South East
  ('ABIA','South East'),('ANAMBRA','South East'),('EBONYI','South East'),
  ('ENUGU','South East'),('IMO','South East'),
  -- North Central (the FCT is counted here)
  ('BENUE','North Central'),('KOGI','North Central'),('KWARA','North Central'),
  ('NASSARAWA','North Central'),('NIGER','North Central'),('PLATEAU','North Central'),
  ('FCT','North Central'),
  -- North East
  ('ADAMAWA','North East'),('BAUCHI','North East'),('BORNO','North East'),
  ('GOMBE','North East'),('TARABA','North East'),('YOBE','North East'),
  -- North West
  ('JIGAWA','North West'),('KADUNA','North West'),('KANO','North West'),
  ('KATSINA','North West'),('KEBBI','North West'),('SOKOTO','North West'),
  ('ZAMFARA','North West')
) AS z(state_name, zone_name) ON z.state_name = s.state_name
ORDER BY z.zone_name, s.state_name;


-- Operators: the big four get clean names, everything else is grouped as
-- "Other operators". Fixed-line numbers join their parent group.
-- Note: in stg_voice the operator name is in the column called "service"
-- (and the counts are in "voice"), so that's the column I read here.
-- If VTEL should appear, its rows must already be in stg_porting before this runs.
INSERT INTO telecom.dim_operator (operator_raw, operator_name, operator_group)
SELECT r.operator_raw,
       COALESCE(m.operator_name, INITCAP(r.operator_raw)),   -- no clean name? tidy the raw one
       COALESCE(m.operator_group, 'Other operators')         -- not in my list = Other operators
FROM (SELECT DISTINCT UPPER(TRIM(operator_raw)) AS operator_raw FROM telecom.stg_internet
      UNION SELECT DISTINCT UPPER(TRIM(service)) FROM telecom.stg_voice
      UNION SELECT DISTINCT UPPER(TRIM(operator_raw)) FROM telecom.stg_porting) r
LEFT JOIN (VALUES
  ('MTN','MTN','MTN'), ('MTN FIXED','MTN Fixed','MTN'),
  ('GLO','Glo','Glo'), ('GLO FIXED','Glo Fixed','Glo'),
  ('AIRTEL','Airtel','Airtel'), ('EMTS','9mobile','9mobile')   -- EMTS is 9mobile's company name
) AS m(operator_raw, operator_name, operator_group) ON m.operator_raw = r.operator_raw
ORDER BY r.operator_raw;