# lineageai-demo

Demo repository for **LineageAI** — replicates the structure and logic of 3 real Amex ODLs for demonstration purposes.

No real Amex data. All table names and column names are based on the JSON relationship analysis shared by the engineering team.

---

## What's in here

```
src/sql/
  DDL/
    cmdl_card_main.sql                    ← ODL 1: Consumer card member master
    cmdl_global_corp_card_pa_main.sql     ← ODL 2: Corporate card PA master
    cmdl_banking_details.sql              ← ODL 3: Banking account detail

  DML/transform/
    cmdl_TL_card_data_entity_umdl.sql     ← Transform that builds ODL 1
    cmdl_TL_corp_card_pa_entity_umdl.sql  ← Transform that builds ODL 2
    cmdl_TL_banking_data_entity_umdl.sql  ← Transform that builds ODL 3
```

---

## The 3 ODLs and how they relate

### ODL 1 — cmdl_card_main
Consumer card member master. One row per `cm13` (11-digit card number + 2 check digits).
Sources from 8 transform-layer tables + 1 foundation table + 4 raw sources.
**Receives** banking availability flags (`cust_hysa_avlb_in`, `cust_cch_avlb_in`, `cust_bch_avlb_in`) from ODL 3 via `cust_xref_id`.

### ODL 2 — cmdl_global_corp_card_pa_main
Corporate card PA master. One row per `cm15 + ctc_id + clnt_orgn_id`.
Shares source tables with ODL 1 (`gcp_card_main`, `r42_loyalty_customer_instrument_profile`).
Processes Corporate segment only (`bus_unit_cd = 'C'`). No direct join to ODL 1 or ODL 3.

### ODL 3 — cmdl_banking_details
Banking account detail. One row per `acct_no`.
**Feeds into** ODL 1 — produces `cust_hysa_avlb_in`, `cust_cch_avlb_in`, `cust_bch_avlb_in` which are joined into `cmdl_card_main` via `cust_xref_id`.

---

## Cross-ODL dependency map

```
cmdl_banking_details  ──FEEDS_INTO──►  cmdl_card_main
      (via cust_xref_id, GROUP BY acct_ctgy_cd → banking flags)

cmdl_card_main  ──SHARED_SOURCE──  cmdl_global_corp_card_pa_main
      (both source from gcp_card_main + r42_loyalty_customer_instrument_profile)

cmdl_global_corp_card_pa_main  ──NO_DIRECT_DEPENDENCY──  cmdl_card_main
      (Corporate vs Consumer — independent pipelines)
```

---

## Shared key columns

| Column | Description | Present in |
|---|---|---|
| `cm13` | Card Member Primary ID (11-digit) | cmdl_card_main (PK) |
| `cm15` | Full 15-digit card account number | cmdl_card_main, cmdl_global_corp_card_pa_main, cmdl_banking_details |
| `cust_xref_id` | Customer cross-ref ID | cmdl_card_main, cmdl_banking_details — **primary bridge** |
| `clnt_orgn_id` | Client Organisation ID | cmdl_global_corp_card_pa_main (PK component) |
| `acct_no` | Banking account number | cmdl_banking_details (PK) |
| `prod_ia_cd` | Product IA Code | cmdl_card_main, cmdl_banking_details, cmdl_global_corp_card_pa_main |

---

## Using this repo with LineageAI

Point LineageAI at this repo:

```
Repo URL:  https://github.com/your-org/lineageai-demo
Token:     your GitHub personal access token
```

LineageAI will scan `src/sql/DDL/` and `src/sql/DML/` and produce:
- ER diagram showing all 3 ODLs and their source tables
- Column lineage for each ODL
- Cross-ODL dependency map
