-- Builds the empty structure for the telecom project: the schema, the staging
-- tables (raw CSV copies), the dimension tables (lookups) and the fact tables
-- (the numbers). No data goes in here. The data comes in 02_load.sql.

-- Everything lives in its own schema, so it stays apart from my other work.

CREATE SCHEMA IF NOT EXISTS telecom;

-- Safe to re-run: drop facts first, then dimensions, then staging.
-- The order matters because the fact tables point at the dimensions.
-- WARNING: this deletes the tables AND all the data in them. Only run it on
-- purpose, when I want to start from zero.

DROP TABLE IF EXISTS
  telecom.fact_porting, telecom.fact_subscriptions,
  telecom.dim_service, telecom.dim_operator,
  telecom.dim_state, telecom.dim_quarter,
  telecom.stg_porting, telecom.stg_voice, telecom.stg_internet
CASCADE;

-- Staging tables: column order must match your CSV files.
-- These are plain copies of the cleaned CSVs, with no keys and no rules,
-- so the import can't fail on a constraint.

-- One row per quarter, state and operator (internet)

CREATE TABLE telecom.stg_internet (
  quarter text, state text, service text,
  operator_raw text, subscribers bigint);

-- Same layout for voice.
-- NOTE: check this against the voice CSV before importing. In my live database
-- the voice staging table was loaded with the columns quarter, state, service,
-- voice (service held the operator name and voice held the count), and the
-- load script reads those names. Whatever the table uses, the load script
-- must use the same column names.

CREATE TABLE telecom.stg_voice (
  quarter text, state text, service text,
  operator_raw text, subscribers bigint);

-- Porting is national, so there is no state column here.
-- direction is PORT-IN or PORT-OUT.

CREATE TABLE telecom.stg_porting (
  quarter text, direction text,
  operator_raw text, ported bigint);

-- Dimension tables.
-- Each one is a lookup list. serial gives every row its own id automatically,
-- and the fact tables use those ids instead of repeating long text.

-- Quarters, for example '2025-Q4'

CREATE TABLE telecom.dim_quarter (
  quarter_id serial PRIMARY KEY,
  quarter_label text UNIQUE NOT NULL,
  year int NOT NULL,
  quarter_number int NOT NULL);

-- States (36 + FCT). zone_name is filled from my own state-to-zone list,
-- not from the source zone tables, which were swapped in Q3 and Q4 2025.
-- The is_unallocated flag is added later in the load script.

CREATE TABLE telecom.dim_state (
  state_id serial PRIMARY KEY,
  state_name text UNIQUE NOT NULL,
  zone_name text);

-- Operators. operator_raw is the name exactly as in the source,
-- operator_name is the clean name (EMTS becomes 9mobile),
-- operator_group is what the dashboard uses (MTN Fixed counts under MTN).

CREATE TABLE telecom.dim_operator (
  operator_id serial PRIMARY KEY,
  operator_raw text UNIQUE NOT NULL,
  operator_name text,
  operator_group text);

-- Just two rows: Internet and Voice

CREATE TABLE telecom.dim_service (
  service_id serial PRIMARY KEY,
  service_type text UNIQUE NOT NULL);

-- Fact tables.
-- They hold the numbers. REFERENCES links each id to its dimension, so a row
-- can't point at a quarter, state or operator that doesn't exist.

-- Subscribers by quarter, state, operator and service.
-- The primary key is the four ids together, so the same combination can't be
-- loaded twice.

CREATE TABLE telecom.fact_subscriptions (
  quarter_id int REFERENCES telecom.dim_quarter,
  state_id int REFERENCES telecom.dim_state,
  operator_id int REFERENCES telecom.dim_operator,
  service_id int REFERENCES telecom.dim_service,
  subscribers bigint NOT NULL,
  PRIMARY KEY (quarter_id, state_id, operator_id, service_id));

-- Porting by quarter, network and direction (national only, no state or service).
-- The CHECK only allows the two valid direction values.

CREATE TABLE telecom.fact_porting (
  quarter_id int REFERENCES telecom.dim_quarter,
  operator_id int REFERENCES telecom.dim_operator,
  direction text CHECK (direction IN ('PORT-IN', 'PORT-OUT')),
  ported bigint NOT NULL,
  PRIMARY KEY (quarter_id, operator_id, direction));