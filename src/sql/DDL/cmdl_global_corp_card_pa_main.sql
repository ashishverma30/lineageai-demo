-- ============================================================
-- ODL 2: cmdl_global_corp_card_pa_main
-- Description: Global Corporate Card PA (Personal Account) master.
--              Maps corporate card members to their PA contacts,
--              organisations, and limits.
-- Primary Key:  cm15
-- Alternate Keys: clnt_orgn_id, cq_id, ctc_id, corp_id
-- Grain: One row per corporate card-PA combination
--        (cm15 + ctc_id + clnt_orgn_id grain — Corporate segment)
-- ============================================================

CREATE TABLE IF NOT EXISTS cmdl_global_corp_card_pa_main (
    -- Identity keys
    cm15                    STRING      COMMENT 'Full 15-digit card account number (plastic number)',
    clnt_orgn_id            STRING      COMMENT 'Client Organization ID — corporate hierarchy key',
    cq_id                   STRING      COMMENT 'Corporate hierarchy ID',
    ctc_id                  STRING      COMMENT 'Contact ID',
    corp_id                 STRING      COMMENT 'Corporation ID',
    prod_id                 STRING      COMMENT 'Product ID (derived from prod_ia_cd)',

    -- Corporate org fields
    dba_nm                  STRING      COMMENT 'Doing-business-as name',
    leg_nm                  STRING      COMMENT 'Legal entity name',
    mkt_cd                  STRING      COMMENT 'Market code',
    acct_gcc_strat_seg      STRING      COMMENT 'GCC strategy segment',

    -- PA contact fields
    first_nm                STRING      COMMENT 'First name',
    mid_nm                  STRING      COMMENT 'Middle name',
    lst_nm                  STRING      COMMENT 'Last name',
    indie_id_type_cd        STRING      COMMENT 'Individual ID type code',
    source_acct_no          STRING      COMMENT 'Source account number',

    -- Credit / limit fields
    mkt_rating              INT         COMMENT 'Market rating (from creditrisk_eligibility)',
    tpf_corp_id             STRING      COMMENT 'TPF corporation ID',
    dcsn_cd                 STRING      COMMENT 'Decision code (Mexico)',
    jrny_ts                 TIMESTAMP   COMMENT 'Journey timestamp (Mexico)',

    -- GDR / MCA hierarchy
    ica_mca                 STRING      COMMENT 'ICA/MCA identifier',
    ica_1_ica_11            STRING      COMMENT 'ICA hierarchy levels 1-11',
    bca                     STRING      COMMENT 'BCA identifier',

    -- Rewards
    rewards_acct_prfl_prim_id STRING    COMMENT 'Rewards account profile primary ID',
    prog_tier               STRING      COMMENT 'Program tier',
    mr_status               STRING      COMMENT 'Membership rewards status',

    -- Transaction aggregation
    trans_am                DECIMAL(18,2) COMMENT 'Transaction amount',
    trans_dt                DATE          COMMENT 'Transaction date',

    -- Audit
    rec_insert_dt           DATE        COMMENT 'Record insert date',
    rec_update_dt           DATE        COMMENT 'Record last update date'
)
COMMENT 'Corporate card PA master ODL. One row per cm15+ctc_id+clnt_orgn_id grain.'
STORED AS ORC;
