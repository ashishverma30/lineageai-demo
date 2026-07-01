-- ============================================================
-- ODL 3: cmdl_banking_details
-- Description: Banking account-level detail table covering
--              checking, savings, HYSA with transaction metrics,
--              demographics, and enrollment flags.
-- Primary Key:  acct_no
-- Alternate Keys: cust_xref_id, alt_acct_id
-- Grain: One row per banking account (acct_no grain — all banking products)
-- ============================================================

CREATE TABLE IF NOT EXISTS cmdl_banking_details (
    -- Identity keys
    acct_no                         STRING      COMMENT 'Banking account number (encrypted)',
    cust_xref_id                    STRING      COMMENT 'Customer cross-reference ID — links banking to card at customer level',
    alt_acct_id                     STRING      COMMENT 'Alternate account ID',
    alt_acct_id_2                   STRING      COMMENT 'Secondary alternate account ID',

    -- Account fields
    acct_ctgy_cd                    STRING      COMMENT 'Account category code',
    acct_sta_ds                     STRING      COMMENT 'Account status description',
    prod_cd                         STRING      COMMENT 'Product code',
    prod_ia_cd                      STRING      COMMENT 'Product IA code',
    prod_nm                         STRING      COMMENT 'Product name',
    bal_am                          DECIMAL(18,2) COMMENT 'Account balance amount',
    acct_setup_dt                   DATE          COMMENT 'Account setup date',
    acct_canc_dt                    DATE          COMMENT 'Account cancellation date',

    -- Banking indicator flags (from cmdl_banking_indicator_entity)
    myca_enroll_in                  STRING      COMMENT 'MYCA enrollment indicator',
    email_bounce_in                 STRING      COMMENT 'Email bounce indicator',

    -- Transaction aggregation (from cncd_inflow_outflow_trans_union_banking stage)
    debit_card_spend_o              DECIMAL(18,2) COMMENT 'Debit card spend outflow',
    inflow_transaction_ach_o        DECIMAL(18,2) COMMENT 'ACH inflow transaction amount',
    outflow_transaction_o           DECIMAL(18,2) COMMENT 'Outflow transaction amount',
    recurring_deposits_o            DECIMAL(18,2) COMMENT 'Recurring deposits',
    amex_pay_bill_o                 DECIMAL(18,2) COMMENT 'Amex pay bill amount',
    utility_subs_dr_crd_o           DECIMAL(18,2) COMMENT 'Utility subscription debit card outflow',

    -- Direct deposit fields (from checking_dd stage)
    direct_deposits_90days_ct       INT         COMMENT 'Direct deposits count in last 90 days',
    direct_deposits_90days_am       DECIMAL(18,2) COMMENT 'Direct deposits amount in last 90 days',

    -- Zelle enrollment (from cmdl_banking_details_zelle_enrollment_indicator stage)
    zelle_active                    STRING      COMMENT 'Zelle active indicator',

    -- Checking and savings (from checking_and_saving_final stage)
    deposit_inactive_90days_in      STRING      COMMENT 'Deposit inactive for 90 days indicator (derived from presence)',

    -- Address / demographics (SDE encrypted reference from cust360_customer_demographics)
    ad_alt_city_nm                  STRING      COMMENT 'Alternate city name (SDE tag reference)',
    ad_alt_ctry_cd                  STRING      COMMENT 'Alternate country code',
    ad_alt_state                    STRING      COMMENT 'Alternate state',
    ad_home_ctry_cd                 STRING      COMMENT 'Home country code',
    ad_home_pstl_cd                 STRING      COMMENT 'Home postal code',
    ad_home_state                   STRING      COMMENT 'Home state',

    -- Banking availability flags (derived, fed back to cmdl_card_main)
    cust_hysa_avlb_in               STRING      COMMENT 'HYSA availability indicator — shared upstream to cmdl_card_main',
    cust_cch_avlb_in                STRING      COMMENT 'Cash account availability indicator — shared upstream',
    cust_bch_avlb_in                STRING      COMMENT 'Banking checking availability indicator — shared upstream',

    -- Audit
    rec_insert_dt                   DATE        COMMENT 'Record insert date',
    rec_update_dt                   DATE        COMMENT 'Record last update date'
)
COMMENT 'Banking account-level ODL. One row per acct_no grain — all banking products.'
STORED AS ORC;
