-- ============================================================
-- DML: Transform for cmdl_banking_details
-- ODL 3 of 3
-- Source: cmdl_banking_data_entity (BASE_TABLE) + stage aggregations
-- Output: cmdl_banking_details
-- Join key: acct_no (PK), cust_xref_id (bridge to cmdl_card_main)
-- Cross-ODL: Feeds cust_hysa_avlb_in, cust_cch_avlb_in, cust_bch_avlb_in
--            back into cmdl_card_main via cust_xref_id (FEEDS_INTO)
-- SDE encryption: cust360_customer_demographics used for address decryption
-- ============================================================

INSERT OVERWRITE TABLE cmdl_banking_details

WITH

-- ── BASE: Banking data entity ─────────────────────────────
bnk_dt AS (
    SELECT
        acct_no,
        cust_xref_id,
        alt_acct_id,
        acct_ctgy_cd,
        acct_sta_ds,
        prod_cd,
        prod_ia_cd,
        prod_nm,
        bal_am,
        acct_setup_dt,
        acct_canc_dt
    FROM cmdl_banking_data_entity               -- BASE_TABLE
),

-- ── LOOKUP: Banking indicator flags ──────────────────────
bnk_lvl AS (
    SELECT
        alt_acct_id,
        myca_enroll_in,
        email_bounce_in
        -- banking-level indicators: myca_enroll_in, email_bounce_in, etc.
    FROM cmdl_banking_indicator_entity
    WHERE bnk_dt.alt_acct_id = bnk_dt_bank_lvl.alt_acct_id  -- illustrative
),

-- ── STAGE: Transaction aggregation (inflow/outflow union) ─
bnk_dt_aggreg AS (
    SELECT
        acct_no,
        SUM(debit_card_spend_o)         AS debit_card_spend_o,
        SUM(inflow_transaction_ach_o)   AS inflow_transaction_ach_o,
        SUM(outflow_transaction_o)      AS outflow_transaction_o,
        SUM(recurring_deposits_o)       AS recurring_deposits_o,
        SUM(amex_pay_bill_o)            AS amex_pay_bill_o,
        SUM(utility_subs_dr_crd_o)      AS utility_subs_dr_crd_o
    FROM cncd_inflow_outflow_trans_union_banking  -- AGGREGATION stage
    GROUP BY acct_no
),

-- ── STAGE: Direct deposit (checking) ─────────────────────
cdd AS (
    SELECT
        acct_no,
        direct_deposits_90days_ct,
        direct_deposits_90days_am
    FROM checking_dd                             -- LOOKUP stage
    -- decrypt_sde('NGBD-SDE-Bank-Info', bnk_dt.acct_no) = cdd.acct_no
),

-- ── STAGE: Zelle enrollment ───────────────────────────────
zelle AS (
    SELECT
        acct_no,
        zelle_active
    FROM cmdl_banking_details_zelle_enrollment_indicator  -- LOOKUP stage
    -- decrypt_sde('NGBD-SDE-Bank-Info', bnk_dt.acct_no) = zelle.acct_no
),

-- ── STAGE: Checking and saving final ─────────────────────
csf AS (
    SELECT
        acct_no,
        deposit_inactive_90days_in    -- derived from presence
    FROM checking_and_saving_final    -- LOOKUP stage
    -- decrypt_sde('NGBD-SDE-Bank-Info', bnk_dt.acct_no) = csf.acct_no
),

-- ── SDE TAG REFERENCE: Address demographics ───────────────
-- cust360_customer_demographics used as SDE_TAG_REFERENCE
-- to decrypt and standardise address columns
addr_ref AS (
    SELECT
        ad_alt_city_nm,
        ad_alt_ctry_cd,
        ad_alt_state,
        ad_home_ctry_cd,
        ad_home_pstl_cd,
        ad_home_state
    FROM cust360_customer_demographics           -- SDE_TAG_REFERENCE
),

-- ── BANKING AVAILABILITY FLAGS ────────────────────────────
-- These flags are derived here and then FEED INTO cmdl_card_main
-- via cust_xref_id join (cross-ODL dependency)
banking_flags AS (
    SELECT
        cust_xref_id,
        MAX(CASE WHEN acct_ctgy_cd = 'HYSA' THEN 'Y' ELSE 'N' END) AS cust_hysa_avlb_in,
        MAX(CASE WHEN acct_ctgy_cd = 'CCH'  THEN 'Y' ELSE 'N' END) AS cust_cch_avlb_in,
        MAX(CASE WHEN acct_ctgy_cd = 'BCH'  THEN 'Y' ELSE 'N' END) AS cust_bch_avlb_in
    FROM cmdl_banking_data_entity
    GROUP BY cust_xref_id
)

-- ── FINAL SELECT ──────────────────────────────────────────
SELECT
    bnk_dt.acct_no,
    bnk_dt.cust_xref_id,
    bnk_dt.alt_acct_id,
    bnk_dt.acct_ctgy_cd,
    bnk_dt.acct_sta_ds,
    bnk_dt.prod_cd,
    bnk_dt.prod_ia_cd,
    bnk_dt.prod_nm,
    bnk_dt.bal_am,
    bnk_dt.acct_setup_dt,
    bnk_dt.acct_canc_dt,

    -- Indicator flags
    bnk_lvl.myca_enroll_in,
    bnk_lvl.email_bounce_in,

    -- Transaction aggregations
    bnk_dt_aggreg.debit_card_spend_o,
    bnk_dt_aggreg.inflow_transaction_ach_o,
    bnk_dt_aggreg.outflow_transaction_o,
    bnk_dt_aggreg.recurring_deposits_o,
    bnk_dt_aggreg.amex_pay_bill_o,
    bnk_dt_aggreg.utility_subs_dr_crd_o,

    -- Direct deposits (SDE decrypted)
    cdd.direct_deposits_90days_ct,
    cdd.direct_deposits_90days_am,

    -- Zelle (SDE decrypted)
    zelle.zelle_active,

    -- Deposit activity (SDE decrypted)
    csf.deposit_inactive_90days_in,

    -- Address reference (SDE tag)
    addr_ref.ad_alt_city_nm,
    addr_ref.ad_alt_ctry_cd,
    addr_ref.ad_alt_state,
    addr_ref.ad_home_ctry_cd,
    addr_ref.ad_home_pstl_cd,
    addr_ref.ad_home_state,

    -- Banking availability flags → fed back to cmdl_card_main
    banking_flags.cust_hysa_avlb_in,
    banking_flags.cust_cch_avlb_in,
    banking_flags.cust_bch_avlb_in,

    CURRENT_DATE() AS rec_insert_dt,
    CURRENT_DATE() AS rec_update_dt

FROM bnk_dt

-- ── JOIN CHAIN ───────────────────────────────────────────
LEFT JOIN bnk_lvl
    ON bnk_dt.alt_acct_id = bnk_lvl.alt_acct_id

LEFT JOIN bnk_dt_aggreg
    ON bnk_dt.acct_no = bnk_dt_aggreg.acct_no

LEFT JOIN cdd
    ON decrypt_sde('NGBD-SDE-Bank-Info', bnk_dt.acct_no) = cdd.acct_no

LEFT JOIN zelle
    ON decrypt_sde('NGBD-SDE-Bank-Info', bnk_dt.acct_no) = zelle.acct_no
    -- NOTE: decrypt_sde('NGBD-SDE-Account-Number', zelle.acct_no) used for reverse

LEFT JOIN csf
    ON decrypt_sde('NGBD-SDE-Bank-Info', bnk_dt.acct_no) = csf.acct_no

LEFT JOIN addr_ref
    ON 1=1   -- SDE_TAG_REFERENCE: joined via encryption context, not direct key

LEFT JOIN banking_flags
    ON bnk_dt.cust_xref_id = banking_flags.cust_xref_id
;
