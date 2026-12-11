# Nigeria Mobile Market Analysis

**MTN, Airtel, Glo, 9mobile: Who’s Winning?**  
Market share, growth and customer switching in Nigerian telecoms (Q2 2024 – Q4 2025)

---

## Project Overview

At the end of 2025, Nigeria had roughly **180 million** active voice subscriptions and **148 million** active internet subscriptions.  

This project answers three practical questions:

1. Who holds the largest market share?
2. Who is growing (or declining), and where?
3. Who is winning or losing customers through number portability?

The analysis uses official quarterly data from the National Bureau of Statistics (NBS), supplied by the Nigerian Communications Commission (NCC).

**Tools:** Power Query → PostgreSQL → Power BI (+ Python for EDA)

---

## Dataset

**Source:** NBS Telecoms Data (Active Voice & Internet Subscriptions + Porting)  
**Period:** Q2 2024 to Q4 2025 (7 quarters)  
**Geography:** 36 states + FCT  

### What the data contains
- Active voice and internet subscriptions by state and operator
- National number porting (port-in / port-out) by operator

### What the data does **not** contain
- Tariffs, revenue or ARPU
- Data usage / traffic
- Unique subscribers (these are SIM counts, not people)
- State-level porting figures

---

## Data Quality Issues Found

Before any analysis could start, several problems had to be handled:

| Issue | Description | How it was handled |
|-------|-------------|--------------------|
| Report-style layout | Title banners, group-label rows, TOTAL rows and growth columns | Removed; only clean data rows kept |
| Dashes instead of zeros | Operator cells contained `-` (with irregular spaces) | Treated as 0 |
| Swapped zone summaries | Q3/Q4 2025 voice and internet zone tables appeared swapped | Zones rebuilt from state names |
| Unallocated subscribers | "OTHERS (Undefined)" and ISP rows | Removed from state analysis; tracked separately |
| Label mismatches | Some small-operator names differed between Excel and PDF | Kept as OperatorRaw; mapped in dimension table |
| Limited history | Only 7 quarters available | YoY growth restricted to available overlapping quarters |

Control totals from the source TOTAL rows were used to validate every cleaning step.

---

## Data Cleaning Summary

1. Reshaped the original workbook into one clean file per quarter and service
2. Stacked the seven quarterly files with Power Query
3. Converted dashes/blanks → 0
4. Removed non-state rows (ISP / OTHERS)
5. Unpivoted operator columns into long format
6. Validated row counts and quarterly totals against source

**Final clean row counts:**
- Internet: 2,849 rows
- Voice: 3,108 rows
- Porting: 70 rows (approx.)

---

## Data Model (PostgreSQL)

A simple star schema was built:

### Dimensions
- `dim_quarter`
- `dim_state` (with geopolitical zones)
- `dim_operator` (with clean names + operator groups)
- `dim_service` (Voice / Internet)

### Facts
- `fact_subscriptions`
- `fact_porting`

### Key Views
- `v_subs_by_group` – base summary by operator group
- `v_market_share` – market share %
- `v_qoq_growth` – quarter-on-quarter growth
- `v_state_rank` – largest/smallest states
- `v_zone_totals` – zone-level aggregates
- `v_internet_to_voice` – adoption ratio
- `v_net_porting` – net customer switching

---

## Key Insights (High Level)

- **MTN** remains the clear market leader in both Voice and Internet.
- **Airtel** holds a strong second position.
- **Glo** and **9mobile** are significantly smaller.
- Market shares are relatively stable across the seven quarters, with limited dramatic shifts.
- Number portability volumes are small relative to total subscriptions, but still reveal clear net winners and losers in specific quarters.
- Lagos consistently ranks as the largest state by subscriptions.
- Internet-to-voice ratios vary meaningfully by geopolitical zone.

*(Detailed findings and charts are in the Power BI dashboard and the EDA notebook.)*

---

## Project Structure

```text
├── data/
│   ├── raw/                  # Original NBS files (not committed)
│   └── processed/            # Clean CSVs loaded into PostgreSQL
├── sql/
│   ├── 01_schema.sql         # Tables and constraints
│   ├── 02_load.sql           # Dimension population
│   └── 03_views.sql          # Analysis views
├── notebooks/
│   └── Telecom_EDA_analysis.ipynb
├── dashboard/                # Power BI file (.pbix)
├── docs/
│   └── Data_Governance_Pack.docx
└── README.md
```

---

## How to Reproduce

1. Place the cleaned CSVs into the staging tables (`stg_internet`, `stg_voice`, `stg_porting`)
2. Run `01_schema.sql` → `02_load.sql` → `03_views.sql`
3. Connect Power BI to the PostgreSQL views
4. Open the EDA notebook for additional exploration

---

## Limitations

- Figures are **active SIM subscriptions**, not unique people.
- Only seven quarters are available → full year-on-year analysis is limited.
- Porting data is national only (no state breakdown).
- No revenue, tariff or usage information is present.
- Some small-operator labels are inconsistent across sources.

---

## Author

**Temisan Idundun (Sophia)**  
Data Analysis Portfolio Project – 2025/2026

---

## Licence

This project is for educational and portfolio purposes.  
Source data belongs to the National Bureau of Statistics / Nigerian Communications Commission.

