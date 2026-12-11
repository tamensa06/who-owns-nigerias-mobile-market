-- Views for the telecom project (schema: telecom)
-- Every view reads from the star schema tables. Nothing is stored in a view,
-- so it always shows the current data.


-- The base summary.
-- One row per quarter, service and operator group (MTN, Airtel, Glo, 9mobile, Other).
-- Fixed-line numbers are already counted under their parent group via dim_operator.
-- The next views are built on top of this one.

CREATE OR REPLACE VIEW telecom.v_subs_by_group AS
SELECT q.quarter_id, q.quarter_label, sv.service_type, o.operator_group,
       SUM(f.subscribers) AS subs
FROM telecom.fact_subscriptions f
JOIN telecom.dim_quarter  q  USING (quarter_id)
JOIN telecom.dim_operator o  USING (operator_id)
JOIN telecom.dim_service  sv USING (service_id)
GROUP BY q.quarter_id, q.quarter_label, sv.service_type, o.operator_group;


-- Who owns the market?
-- Share = a group's subscribers divided by everyone's subscribers in the same
-- quarter and service. PARTITION BY keeps voice and internet apart, and each
-- quarter on its own, so every quarter adds up to about 100%.

CREATE OR REPLACE VIEW telecom.v_market_share AS
SELECT quarter_id, quarter_label, service_type, operator_group, subs,
       ROUND(100.0 * subs / SUM(subs) OVER (PARTITION BY quarter_id, service_type), 2)
         AS share_pct
FROM telecom.v_subs_by_group;


-- Who is growing fastest?
-- LAG() looks at the previous quarter for the same service and group.
-- Growth = (this quarter - last quarter) / last quarter.
-- The first quarter (2024-Q2) has nothing before it, so its growth is empty.
-- NULLIF stops a divide-by-zero if a group ever had 0 subscribers.

CREATE OR REPLACE VIEW telecom.v_qoq_growth AS
SELECT quarter_id, quarter_label, service_type, operator_group, subs,
       LAG(subs) OVER w AS prev_subs,
       ROUND(100.0 * (subs - LAG(subs) OVER w) / NULLIF(LAG(subs) OVER w, 0), 2) AS qoq_pct
FROM telecom.v_subs_by_group
WINDOW w AS (PARTITION BY service_type, operator_group ORDER BY quarter_id);


-- Which states are the largest?
-- Rank 1 = the state with the most subscribers, per quarter and service.
-- I leave out the UNALLOCATED row because it isn't a real state.

CREATE OR REPLACE VIEW telecom.v_state_rank AS
SELECT q.quarter_id, q.quarter_label, sv.service_type, st.state_name, st.zone_name,
       SUM(f.subscribers) AS subs,
       RANK() OVER (PARTITION BY q.quarter_id, sv.service_type
                    ORDER BY SUM(f.subscribers) DESC) AS rnk
FROM telecom.fact_subscriptions f
JOIN telecom.dim_quarter q  USING (quarter_id)
JOIN telecom.dim_state   st USING (state_id)
JOIN telecom.dim_service sv USING (service_id)
WHERE NOT st.is_unallocated
GROUP BY q.quarter_id, q.quarter_label, sv.service_type,
         st.state_id, st.state_name, st.zone_name;


-- Zone totals.
-- Zones are built from the states, not taken from the source zone tables
-- (those were swapped in the Q3 and Q4 2025 files).

CREATE OR REPLACE VIEW telecom.v_zone_totals AS
SELECT q.quarter_id, q.quarter_label, sv.service_type, st.zone_name,
       SUM(f.subscribers) AS subs
FROM telecom.fact_subscriptions f
JOIN telecom.dim_quarter q  USING (quarter_id)
JOIN telecom.dim_state   st USING (state_id)
JOIN telecom.dim_service sv USING (service_id)
WHERE NOT st.is_unallocated
GROUP BY q.quarter_id, q.quarter_label, sv.service_type, st.zone_name;


-- Where is internet adoption behind voice?
-- Ratio = internet subscribers / voice subscribers in each zone.
-- 1.0 would mean one internet subscription per voice subscription;
-- below 1 means more voice than internet.
-- FILTER lets me add up only the rows for one service in the same query.

CREATE OR REPLACE VIEW telecom.v_internet_to_voice AS
SELECT quarter_id, quarter_label, zone_name,
       SUM(subs) FILTER (WHERE service_type = 'Internet') AS internet_subs,
       SUM(subs) FILTER (WHERE service_type = 'Voice')    AS voice_subs,
       ROUND(1.0 * SUM(subs) FILTER (WHERE service_type = 'Internet')
             / NULLIF(SUM(subs) FILTER (WHERE service_type = 'Voice'), 0), 3)
         AS internet_to_voice
FROM telecom.v_zone_totals
GROUP BY quarter_id, quarter_label, zone_name;


-- Who gains and loses customers?
-- Net porting = customers who ported in - customers who ported out.
-- Positive means the network is gaining customers, negative means losing them.
-- The source only gives porting for the whole country, so there's no state split.

CREATE OR REPLACE VIEW telecom.v_net_porting AS
SELECT q.quarter_id, q.quarter_label, o.operator_name,
       SUM(CASE WHEN p.direction = 'PORT-IN'  THEN p.ported ELSE 0 END) AS port_in,
       SUM(CASE WHEN p.direction = 'PORT-OUT' THEN p.ported ELSE 0 END) AS port_out,
       SUM(CASE WHEN p.direction = 'PORT-IN'  THEN p.ported ELSE 0 END)
     - SUM(CASE WHEN p.direction = 'PORT-OUT' THEN p.ported ELSE 0 END) AS net_porting
FROM telecom.fact_porting p
JOIN telecom.dim_quarter  q USING (quarter_id)
JOIN telecom.dim_operator o USING (operator_id)
GROUP BY q.quarter_id, q.quarter_label, o.operator_name;


-- Final checks

-- Voice shares for 2025-Q2.
--  MTN 51.97, Airtel 34.34, Glo 12.16, 9mobile 1.42, Other 0.11

SELECT * FROM telecom.v_market_share
WHERE service_type = 'Voice' AND quarter_label = '2025-Q2'
ORDER BY share_pct DESC;

-- Every quarter and service should add up to about 100 (rounding can add 0.01 or so).

SELECT quarter_label, service_type, ROUND(SUM(share_pct), 1) AS total_pct
FROM telecom.v_market_share GROUP BY 1, 2 ORDER BY 2, 1;

-- Net porting for 2025-Q2.
--  MTN +2,269, Airtel +908, Glo +191, 9mobile -3,368 (they add up to 0)

SELECT * FROM telecom.v_net_porting WHERE quarter_label = '2025-Q2';