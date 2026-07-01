-- ============================================================
-- ODL 1: cmdl_card_main
-- Description: Comprehensive card member master table covering
--              card status, product, demographics, spend,
--              loyalty, service enrollments, and banking flags.
-- Primary Key:  cm13
-- Alternate Keys: cm11, cm15, cust_xref_id
-- Grain: One row per card member (cm13) - Consumer/Open segment
-- ============================================================

CREATE TABLE IF NOT EXISTS cmdl_card_main (
    -- Identity keys
    cm13                    STRING      COMMENT 'Card Member Primary ID (11-digit card number + 2 check digits)',
    cm11                    STRING      COMMENT 'Customer 11-digit ID',
    cm15                    STRING      COMMENT 'Full 15-digit card account number (plastic number)',
    cust_xref_id            STRING      COMMENT 'Customer cross-reference ID — links cards to banking at customer level',
    prod_ia_cd              STRING      COMMENT 'Product IA Code — identifies card product',
    act_mr_no               STRING      COMMENT 'Account MR number',
    ctry_id                 STRING      COMMENT 'Country ID',

    -- Card status fields
    card_acct_sta_cd        STRING      COMMENT 'Card account status code',
    card_acct_sta_dt        DATE        COMMENT 'Card account status date',

    -- Product fields
    fmly_ds_tx              STRING      COMMENT 'Card family description',
    card_rollup_ds_tx       STRING      COMMENT 'Card rollup description',
    lob_abb_nm              STRING      COMMENT 'Line of business abbreviation',

    -- Loyalty fields
    tier_cd                 STRING      COMMENT 'Loyalty tier code',
    tot_avail_pt            BIGINT      COMMENT 'Total available points',
    mr_pt_dt                DATE        COMMENT 'Membership rewards point date',
    mr_enroll_dt            DATE        COMMENT 'Membership rewards enroll date',

    -- Service enrollment flags
    benefit_enroll_fl       STRING      COMMENT 'Benefit enrollment flag',
    benefit_enroll_dt       DATE        COMMENT 'Benefit enrollment date',

    -- MYCA / digital flags
    myca_login_cnt          INT         COMMENT 'MYCA login count',
    myca_login_last_ts      TIMESTAMP   COMMENT 'MYCA last login timestamp',
    myca_login_first_ts     TIMESTAMP   COMMENT 'MYCA first login timestamp',
    myca_acct_creation_ts   TIMESTAMP   COMMENT 'MYCA account creation timestamp',

    -- Customer indicator flags
    cust_ind_fl             STRING      COMMENT 'Customer-level indicator flags',

    -- Country reference
    rgn_id                  STRING      COMMENT 'Region ID',
    rgn_nm                  STRING      COMMENT 'Region name',

    -- Banking flags (derived from cmdl_banking_details)
    cust_hysa_avlb_in       STRING      COMMENT 'High-yield savings account availability indicator',
    cust_cch_avlb_in        STRING      COMMENT 'Cash account availability indicator',
    cust_bch_avlb_in        STRING      COMMENT 'Banking checking account availability indicator',

    -- Audit
    rec_insert_dt           DATE        COMMENT 'Record insert date',
    rec_update_dt           DATE        COMMENT 'Record last update date'
)
COMMENT 'Consumer card member master ODL. One row per cm13 grain.'
STORED AS ORC;
