-- ============================================================
-- DML: Transform for cmdl_global_corp_card_pa_main
-- ODL 2 of 3
-- Source: gcp_card_main (BASE_TABLE) + corp/ICA lookups
-- Output: cmdl_global_corp_card_pa_main
-- Join key: cm15, clnt_orgn_id, ctc_id, cq_id
-- Segment filter: bus_unit_cd = 'C' (Corporate only)
-- Shared source with cmdl_card_main: r42_loyalty_customer_instrument_profile,
--                                    gcp_card_main (raw source for both)
-- ============================================================

INSERT OVERWRITE TABLE cmdl_global_corp_card_pa_main

WITH

-- ── BASE: Corporate card raw source ──────────────────────
pa_data AS (
    SELECT
        cq_id,
        clnt_orgn_id,
        card_acct_no,
        prod_id,
        prod_nm,
        acct_sta_cd,
        acct_setup_dt,
        func_dt,
        tenure,
        first_cd,
        mid_cd,
        lst_cd,
        biz_cd,
        basic_pgm_cd
    FROM gcp_card_main
    WHERE bus_unit_cd = 'C'                         -- Corporate segment only
      AND prtr_type_cd IN ('MA1', 'MA3', 'MA5', 'MA7')
      AND prod_bus_line_cds = 'GRS'
),

-- ── LOOKUP: Client group / org hierarchy ─────────────────
client_grp AS (
    SELECT
        clnt_orgn_id,
        cq_id,
        dba_nm,
        leg_nm,
        corp_id,
        mkt_cd,
        acct_gcc_strat_seg
    FROM gcp_client_group
    WHERE opt_cd NOT IN ('D', 'P')
),

-- ── LOOKUP: CTC app mapping ───────────────────────────────
ctc_app AS (
    SELECT
        ctc_id,
        cq_id
    FROM iri_tl340_cq_ctc_appl
),

-- ── LOOKUP: Contact details ───────────────────────────────
contact AS (
    SELECT
        ctc_id,
        first_nm,
        mid_nm,
        lst_nm,
        indie_id_type_cd,
        source_acct_no
    FROM iri_tl877_contact
),

-- ── LOOKUP: Client group hierarchy (GDR) ─────────────────
gdr_client AS (
    SELECT
        cg_id,
        source_acct_no
    FROM iri_tl878_client_group
),

-- ── LOOKUP: Market CTC floor ──────────────────────────────
mkt_ctc AS (
    SELECT
        ctc_id,
        mkt_cd,
        pmsn_cd
    FROM iri_tl3251_mkt_ctc_flor
),

-- ── SOURCE: Loyalty instrument profile ────────────────────
-- Shared with cmdl_card_main (both source from r42_loyalty_customer_instrument_profile)
loyalty_src AS (
    SELECT
        instmt_prfl_prim_id,
        instmt_blk,     -- JSON with cm15/cm13
        prod_enroll_blk
    FROM r42_loyalty_customer_instrument_profile
),

-- ── SOURCE: Loyalty rewards account ──────────────────────
rewards_src AS (
    SELECT
        rewards_acct_prfl_prim_id,
        prog_tier,
        mr_status
    FROM r42_loyalty_customer_rewards_account_profile
),

-- ── SOURCE: Unbilled transactions (GWP Corp) ─────────────
unbilled AS (
    SELECT
        clnt_orgn_id,
        trans_am,
        trans_dt
    FROM gcp_unbilled_trans_main
    WHERE trans_type = '03'
      AND fin_ctgy = '1'
      AND clnt_orgn_id LIKE '006%'  -- '036' prefix also included
         OR clnt_orgn_id LIKE '036%'
),

-- ── SOURCE: WWCAS authorization (Mexico) ─────────────────
mexico_auth AS (
    SELECT
        tpf_corp_id,
        prob_crdt_loss
    FROM wwcas_authorization
    WHERE mkt_cd = '002'             -- Mexico only
),

-- ── SOURCE: BCA / MCA hierarchy ──────────────────────────
bca_src AS (
    SELECT
        clnt_orgn_id,
        bca,
        ica_1_ica_11,
        ica_mca
    FROM gcp_bca_main
),

-- ── SOURCE: Credit risk eligibility (Mexico) ─────────────
credit_risk AS (
    SELECT
        cm15,
        dcsn_cd,
        jrny_ts
    FROM creditrisk_eligibility
    WHERE mkt_cd = '002'             -- Mexico decision code
),

-- ── STAGE: GCP load card mst v1 (cm_profile_data) ────────
cm_profile AS (
    SELECT
        clnt_orgn_id,
        bca,
        card_acct_no,
        mkt_cd                       -- LEFT OUTER JOIN: card_acct_no = mex_dcsn_cd.cm15
    FROM gcorpa_load_gcp_card_mst_v1
),

-- ── STAGE: Permission data ────────────────────────────────
perm_data AS (
    SELECT
        pa_data.ctc_id,
        pa_permission_data.ctc_id AS perm_ctc_id
    FROM pa_permission_data
),

-- ── STAGE: GDR client group load ─────────────────────────
gdr_load AS (
    SELECT
        d.cg_id,
        e.ica_mca
    FROM gcorpa_load_gdr_client_group d
    JOIN gcorpa_ica_mca_fin e
        ON d.cg_id = e.ica_mca
       AND d.clnt_orgn_id = e.clnt_orgn_id  -- INNER JOIN
),

-- ── STAGE: Loc data calculation ──────────────────────────
loc_calc AS (
    SELECT
        clnt_orgn_id
    FROM gcorpa_calculate_loc_data
),

-- ── STAGE: ICA MCA tmp (hierarchical 11-level) ───────────
ica_mca_tmp AS (
    SELECT
        ica_mca,
        clnt_orgn_id
    FROM gcorpa_ica_mca_tmp
    -- INNER JOIN hierarchical 11-level: ica_mca = bca/mca/ica_n AND clnt_orgn_id = clnt_orgn_id
),

-- ── FINAL MERGE logic ────────────────────────────────────
-- MR class: card_acct_no = cm15 (derived from r42_instrument_profile)
mr_class AS (
    SELECT
        card_acct_no,
        cm15
    FROM gcorpa_load_mr_no
)

-- ── FINAL SELECT ──────────────────────────────────────────
SELECT
    pa_data.cq_id,
    pa_data.clnt_orgn_id,
    pa_data.card_acct_no                AS cm15,
    pa_data.prod_id,
    pa_data.prod_nm,
    pa_data.acct_sta_cd,
    pa_data.acct_setup_dt,

    -- Org hierarchy
    client_grp.dba_nm,
    client_grp.leg_nm,
    client_grp.corp_id,
    client_grp.mkt_cd,
    client_grp.acct_gcc_strat_seg,

    -- Contact details
    contact.first_nm,
    contact.mid_nm,
    contact.lst_nm,
    contact.indie_id_type_cd,
    contact.source_acct_no,

    -- Credit/limit
    CAST(cm_profile.mkt_cd AS INT64)    AS mkt_rating,
    mexico_auth.tpf_corp_id,
    credit_risk.dcsn_cd,
    credit_risk.jrny_ts,

    -- BCA/MCA
    bca_src.ica_mca,
    bca_src.ica_1_ica_11,
    bca_src.bca,

    -- Rewards (shared source with cmdl_card_main)
    rewards_src.rewards_acct_prfl_prim_id,
    rewards_src.prog_tier,
    rewards_src.mr_status,

    -- Transactions
    unbilled.trans_am,
    unbilled.trans_dt,

    CURRENT_DATE() AS rec_insert_dt,
    CURRENT_DATE() AS rec_update_dt

FROM pa_data

-- ── JOIN CHAIN ───────────────────────────────────────────
INNER JOIN ctc_app      ON pa_data.cq_id          = ctc_app.cq_id
INNER JOIN contact      ON ctc_app.ctc_id          = contact.ctc_id
INNER JOIN client_grp   ON pa_data.clnt_orgn_id    = client_grp.clnt_orgn_id
INNER JOIN gdr_load     ON gdr_load.cg_id          = pa_data.clnt_orgn_id
INNER JOIN perm_data    ON pa_data.ctc_id          = perm_data.ctc_id
LEFT  JOIN cm_profile   ON pa_data.clnt_orgn_id    = cm_profile.clnt_orgn_id
                        AND pa_data.card_acct_no   = cm_profile.card_acct_no
LEFT  JOIN bca_src      ON pa_data.clnt_orgn_id    = bca_src.clnt_orgn_id
LEFT  JOIN credit_risk  ON pa_data.card_acct_no    = credit_risk.cm15
LEFT  JOIN mexico_auth  ON pa_data.tpf_corp_id     = mexico_auth.tpf_corp_id
LEFT  JOIN unbilled     ON pa_data.clnt_orgn_id    = unbilled.clnt_orgn_id
LEFT  JOIN rewards_src  ON loyalty_src.instmt_prfl_prim_id = rewards_src.rewards_acct_prfl_prim_id
LEFT  JOIN ica_mca_tmp  ON ica_mca_tmp.ica_mca     = bca_src.ica_mca   -- hierarchical 11-level
LEFT  JOIN loc_calc     ON pa_data.clnt_orgn_id    = loc_calc.clnt_orgn_id
;
