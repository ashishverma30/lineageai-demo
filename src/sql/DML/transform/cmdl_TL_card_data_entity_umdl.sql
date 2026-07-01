-- ============================================================
-- DML: Transform for cmdl_card_main
-- ODL 1 of 3
-- Source: cmdl_card_data_entity (BASE_TABLE) + multiple LOOKUPs
-- Output: cmdl_card_main
-- Join key: cm13 (primary), cm15, cust_xref_id (bridges)
-- ============================================================

INSERT OVERWRITE TABLE cmdl_card_main

WITH

-- ── BASE: Core card entity ────────────────────────────────
card AS (
    SELECT
        cm13,
        cm11,
        cm15,
        cust_xref_id,
        prod_ia_cd,
        act_mr_no,
        ctry_id
    FROM cmdl_card_data_entity
),

-- ── LOOKUP: Card indicator flags ──────────────────────────
crd AS (
    SELECT
        cm13,
        card_acct_sta_cd,
        card_acct_sta_dt
    FROM cmdl_card_indicator_entity
),

-- ── LOOKUP: Product metadata ──────────────────────────────
prod AS (
    SELECT
        prod_ia_cd,
        fmly_ds_tx,
        card_rollup_ds_tx,
        lob_abb_nm
    FROM cmdl_product_data_entity
),

-- ── LOOKUP: Loyalty MR ────────────────────────────────────
lmr AS (
    SELECT
        cm13,
        tier_cd,
        tot_avail_pt,
        mr_pt_dt,
        mr_enroll_dt
    FROM cmdl_loyalty_mr_all_entity
    WHERE act_mr_no = card.act_mr_no   -- illustrative; handled in JOIN below
),

-- ── LOOKUP: Service enrollment (benefit flags) ────────────
svc AS (
    SELECT
        cm13,
        benefit_enroll_fl,
        benefit_enroll_dt
    FROM cmdl_service_enrollment_entity
),

-- ── LOOKUP: MYCA digital activity ─────────────────────────
dis AS (
    SELECT
        cm13,
        myca_login_cnt,
        myca_login_last_ts,
        myca_login_first_ts,
        myca_acct_creation_ts
    FROM cmdl_myca_activity_entity
),

-- ── LOOKUP: Customer-level indicator ─────────────────────
ind AS (
    SELECT
        cust_xref_id,
        cust_ind_fl
    FROM cmdl_customer_indicator_entity
),

-- ── LOOKUP: Country reference ─────────────────────────────
coun AS (
    SELECT
        ctry_id,
        rgn_id,
        rgn_nm
    FROM cmdl_country_reference_entity
),

-- ── REFERENCE: Product rollup (from cmdl_card_product_main) ──
prod_ref AS (
    SELECT
        card_rollup_ds_tx,
        lob_abb_nm
    FROM cmdl_card_product_main
),

-- ── FOUNDATION: Demographics reference ───────────────────
demo AS (
    SELECT
        prod_ia_cd,   -- gaicodeiaprodidd
        cm15,         -- gainbrplstvalidd
        cm13
    FROM triumph_demographics
),

-- ── RAW SOURCE: Loyalty instrument profile ────────────────
loyalty_src AS (
    SELECT
        instmt_prfl_prim_id,
        instmt_blk,
        prod_enroll_blk
    FROM r42_loyalty_customer_instrument_profile
),

-- ── BANKING FLAGS: Derived from cmdl_banking_details ─────
-- cmdl_card_main reads cmdl_banking_details to derive banking
-- availability flags grouped by acct_ctgy_cd
bnk_flags AS (
    SELECT
        cust_xref_id,
        MAX(CASE WHEN acct_ctgy_cd = 'HYSA' THEN 'Y' ELSE 'N' END) AS cust_hysa_avlb_in,
        MAX(CASE WHEN acct_ctgy_cd = 'CCH'  THEN 'Y' ELSE 'N' END) AS cust_cch_avlb_in,
        MAX(CASE WHEN acct_ctgy_cd = 'BCH'  THEN 'Y' ELSE 'N' END) AS cust_bch_avlb_in
    FROM cmdl_banking_details                        -- ← FEEDS_INTO from cmdl_banking_details
    GROUP BY cust_xref_id
)

-- ── FINAL SELECT ──────────────────────────────────────────
SELECT
    card.cm13,
    card.cm11,
    card.cm15,
    card.cust_xref_id,
    card.prod_ia_cd,
    card.act_mr_no,
    card.ctry_id,

    -- Card status
    crd.card_acct_sta_cd,
    crd.card_acct_sta_dt,

    -- Product
    prod.fmly_ds_tx,
    prod.card_rollup_ds_tx,
    prod.lob_abb_nm,

    -- Loyalty
    lmr.tier_cd,
    lmr.tot_avail_pt,
    lmr.mr_pt_dt,
    lmr.mr_enroll_dt,

    -- Service
    svc.benefit_enroll_fl,
    svc.benefit_enroll_dt,

    -- Digital
    dis.myca_login_cnt,
    dis.myca_login_last_ts,
    dis.myca_login_first_ts,
    dis.myca_acct_creation_ts,

    -- Customer indicator
    ind.cust_ind_fl,

    -- Country
    coun.rgn_id,
    coun.rgn_nm,

    -- Banking availability flags (FEEDS_INTO from cmdl_banking_details)
    bnk_flags.cust_hysa_avlb_in,
    bnk_flags.cust_cch_avlb_in,
    bnk_flags.cust_bch_avlb_in,

    CURRENT_DATE() AS rec_insert_dt,
    CURRENT_DATE() AS rec_update_dt

FROM card

-- Transform layer joins
LEFT JOIN crd    ON card.cm13         = crd.cm13
LEFT JOIN prod   ON card.prod_ia_cd   = prod.prod_ia_cd
LEFT JOIN lmr    ON card.act_mr_no    = lmr.mr_no      -- act_mr_no = mr_no
LEFT JOIN svc    ON card.cm13         = svc.cm13
LEFT JOIN dis    ON card.cm13         = dis.cm13
LEFT JOIN ind    ON card.cust_xref_id = ind.cust_xref_id
LEFT JOIN coun   ON card.ctry_id      = coun.ctry_id
LEFT JOIN bnk_flags ON card.cust_xref_id = bnk_flags.cust_xref_id   -- ← cross-ODL bridge

-- Consumer/Open segment filter
WHERE card.prod_ia_cd IS NOT NULL
;
