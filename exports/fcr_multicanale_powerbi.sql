-- Combined FCR multichannel dataset for Power BI
-- Each scenario mirrors the existing standalone query and now exposes both a machine readable
-- scenario_code and the original Italian calculation label (calculation_name) for clarity in Power BI

WITH
-- Digital to Digital -------------------------------------------------------
d2d_observation AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_touchpoint IN ('Social Network', 'Web - Chat')
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  ) AS observation
),

d2d_subsequent AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_touchpoint IN ('Social Network', 'Web - Chat')
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  ) AS subsequent
),

d2d_contacts AS (
  SELECT
    op.fk_call_id AS original_contact_id,
    op.annomese,
    COUNT(DISTINCT sc.fk_call_id) AS subsequent_count
  FROM d2d_observation op
  LEFT JOIN d2d_subsequent sc
    ON op.cdc_customer_code = sc.cdc_customer_code
   AND (
        (TRUNC(sc.dte_contact_start_date) > TRUNC(op.dte_contact_start_date)
         AND TRUNC(sc.dte_contact_start_date) < DATEADD(day, 8, TRUNC(op.dte_contact_start_date)))
        OR (TRUNC(sc.dte_contact_start_date) = TRUNC(op.dte_contact_start_date)
            AND sc.dte_contact_start_date > op.dte_contact_start_date)
       )
  GROUP BY op.fk_call_id, op.annomese
),

d2d_fcr AS (
  SELECT
    original_contact_id,
    annomese,
    CASE WHEN subsequent_count = 0 THEN 1 ELSE 0 END AS is_resolved
  FROM d2d_contacts
),

d2d_result AS (
  SELECT
    'digital_to_digital' AS scenario_code,
    'FCR multicanale Digital to Digital' AS calculation_name,
    annomese,
    COUNT(DISTINCT original_contact_id) AS total_contacts,
    COUNT(original_contact_id) AS total_contacts_nodist,
    SUM(is_resolved) AS resolved_contacts,
    ROUND(SUM(is_resolved) * 100.0 / COUNT(DISTINCT original_contact_id), 2) AS fcr_percentage,
    COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS unresolved_contacts,
    COUNT(DISTINCT original_contact_id) - COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS resolved_contacts_diff
  FROM d2d_fcr
  GROUP BY annomese
),

-- Physical to Physical -----------------------------------------------------
p2p_observation AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_global_channel = 'Physical'
        AND lds_contact_touchpoint IN ('Agent', 'Store Agent')
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  ) AS observation
),

p2p_subsequent AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_global_channel = 'Physical'
        AND lds_contact_touchpoint IN ('Agent', 'Store Agent')
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  ) AS subsequent
),

p2p_contacts AS (
  SELECT
    op.fk_call_id AS original_contact_id,
    op.annomese,
    COUNT(DISTINCT sc.fk_call_id) AS subsequent_count
  FROM p2p_observation op
  LEFT JOIN p2p_subsequent sc
    ON op.cdc_customer_code = sc.cdc_customer_code
   AND (
        (TRUNC(sc.dte_contact_start_date) > TRUNC(op.dte_contact_start_date)
         AND TRUNC(sc.dte_contact_start_date) < DATEADD(day, 8, TRUNC(op.dte_contact_start_date)))
        OR (TRUNC(sc.dte_contact_start_date) = TRUNC(op.dte_contact_start_date)
            AND sc.dte_contact_start_date > op.dte_contact_start_date)
       )
  GROUP BY op.fk_call_id, op.annomese
),

p2p_fcr AS (
  SELECT
    original_contact_id,
    annomese,
    CASE WHEN subsequent_count = 0 THEN 1 ELSE 0 END AS is_resolved
  FROM p2p_contacts
),

p2p_result AS (
  SELECT
    'physical_to_physical' AS scenario_code,
    'FCR multicanale Physical to Physical' AS calculation_name,
    annomese,
    COUNT(DISTINCT original_contact_id) AS total_contacts,
    COUNT(original_contact_id) AS total_contacts_nodist,
    SUM(is_resolved) AS resolved_contacts,
    ROUND(SUM(is_resolved) * 100.0 / COUNT(DISTINCT original_contact_id), 2) AS fcr_percentage,
    COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS unresolved_contacts,
    COUNT(DISTINCT original_contact_id) - COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS resolved_contacts_diff
  FROM p2p_fcr
  GROUP BY annomese
),

-- Physical to Phone & Physical --------------------------------------------
p2pp_observation AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_global_channel = 'Physical'
        AND lds_contact_touchpoint IN ('Agent', 'Store Agent')
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  ) AS observation
),

p2pp_subsequent AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_touchpoint = 'Phone Agent'
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  )
  UNION ALL
  SELECT DISTINCT
    pk_interaction_id AS fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM br_global_it.vw_bt_global_interaction_italy_free
  WHERE sds_direction = '001-INBOUND'
    AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    AND lds_contact_global_channel = 'Physical'
    AND lds_contact_touchpoint IN ('Agent', 'Store Agent')
    AND cdc_customer_code IS NOT NULL
    AND cdc_customer_code <> '***'
    AND mds_company = '001-ENEL ENERGIA'
),

p2pp_contacts AS (
  SELECT
    op.fk_call_id AS original_contact_id,
    op.annomese,
    COUNT(DISTINCT sc.fk_call_id) AS subsequent_count
  FROM p2pp_observation op
  LEFT JOIN p2pp_subsequent sc
    ON op.cdc_customer_code = sc.cdc_customer_code
   AND (
        (TRUNC(sc.dte_contact_start_date) > TRUNC(op.dte_contact_start_date)
         AND TRUNC(sc.dte_contact_start_date) < DATEADD(day, 8, TRUNC(op.dte_contact_start_date)))
        OR (TRUNC(sc.dte_contact_start_date) = TRUNC(op.dte_contact_start_date)
            AND sc.dte_contact_start_date > op.dte_contact_start_date)
       )
  GROUP BY op.fk_call_id, op.annomese
),

p2pp_fcr AS (
  SELECT
    original_contact_id,
    annomese,
    CASE WHEN subsequent_count = 0 THEN 1 ELSE 0 END AS is_resolved
  FROM p2pp_contacts
),

p2pp_result AS (
  SELECT
    'physical_to_phone_physical' AS scenario_code,
    'FCR multicanale Physical to Phone & Physical' AS calculation_name,
    annomese,
    COUNT(DISTINCT original_contact_id) AS total_contacts,
    COUNT(original_contact_id) AS total_contacts_nodist,
    SUM(is_resolved) AS resolved_contacts,
    ROUND(SUM(is_resolved) * 100.0 / COUNT(DISTINCT original_contact_id), 2) AS fcr_percentage,
    COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS unresolved_contacts,
    COUNT(DISTINCT original_contact_id) - COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS resolved_contacts_diff
  FROM p2pp_fcr
  GROUP BY annomese
),

-- Digital to Phone & Digital & Physical -----------------------------------
d2pdp_observation AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_touchpoint IN ('Social Network', 'Web - Chat')
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  ) AS observation
),

d2pdp_subsequent AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_touchpoint = 'Phone Agent'
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  )
  UNION ALL
  SELECT DISTINCT
    pk_interaction_id AS fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM br_global_it.vw_bt_global_interaction_italy_free
  WHERE sds_direction = '001-INBOUND'
    AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    AND lds_contact_touchpoint IN ('Social Network', 'Web - Chat')
    AND cdc_customer_code IS NOT NULL
    AND cdc_customer_code <> '***'
    AND mds_company = '001-ENEL ENERGIA'
  UNION ALL
  SELECT
    cdc_customer_code || '-' || TRUNC(dte_contact_start_date::date) AS fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT
      lds_country,
      mds_company,
      pk_interaction_id,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
      TRUNC(dte_contact_start_date::date) AS dte_contact_start_date,
      lds_contact_global_channel AS channel,
      lds_contact_touchpoint,
      lds_contact_sub_channel,
      fk_call_id,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      lds_contact_local_channel,
      ROW_NUMBER() OVER (
        PARTITION BY TRUNC(dte_contact_start_date::date), cdc_customer_code
        ORDER BY dte_contact_start_date
      ) AS rn
    FROM br_global_it.vw_bt_global_interaction_italy_free
    WHERE sds_direction = '001-INBOUND'
      AND lds_contact_global_channel = 'Physical'
      AND lds_contact_touchpoint IN ('Agent', 'Store Agent')
      AND cdc_customer_code IS NOT NULL
      AND cdc_customer_code <> '***'
      AND mds_company = '001-ENEL ENERGIA'
      AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
  ) AS physical_interaction_partition
  WHERE rn = 1
),

d2pdp_contacts AS (
  SELECT
    op.fk_call_id AS original_contact_id,
    op.annomese,
    COUNT(DISTINCT sc.fk_call_id) AS subsequent_count
  FROM d2pdp_observation op
  LEFT JOIN d2pdp_subsequent sc
    ON op.cdc_customer_code = sc.cdc_customer_code
   AND (
        (TRUNC(sc.dte_contact_start_date) > TRUNC(op.dte_contact_start_date)
         AND TRUNC(sc.dte_contact_start_date) < DATEADD(day, 8, TRUNC(op.dte_contact_start_date)))
        OR (TRUNC(sc.dte_contact_start_date) = TRUNC(op.dte_contact_start_date)
            AND sc.dte_contact_start_date > op.dte_contact_start_date)
       )
  GROUP BY op.fk_call_id, op.annomese
),

d2pdp_fcr AS (
  SELECT
    original_contact_id,
    annomese,
    CASE WHEN subsequent_count = 0 THEN 1 ELSE 0 END AS is_resolved
  FROM d2pdp_contacts
),

d2pdp_result AS (
  SELECT
    'digital_to_phone_digital_physical' AS scenario_code,
    'FCR multicanale Digital to Phone & Digital & Physical' AS calculation_name,
    annomese,
    COUNT(DISTINCT original_contact_id) AS total_contacts,
    COUNT(original_contact_id) AS total_contacts_nodist,
    SUM(is_resolved) AS resolved_contacts,
    ROUND(SUM(is_resolved) * 100.0 / COUNT(DISTINCT original_contact_id), 2) AS fcr_percentage,
    COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS unresolved_contacts,
    COUNT(DISTINCT original_contact_id) - COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS resolved_contacts_diff
  FROM d2pdp_fcr
  GROUP BY annomese
),

-- Phone to Physical Digital Phone -----------------------------------------
ptpdp_observation AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_touchpoint = 'Phone Agent'
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  ) AS observation
),

ptpdp_subsequent AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_touchpoint = 'Phone Agent'
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  )
  UNION ALL
  SELECT DISTINCT
    pk_interaction_id AS fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM br_global_it.vw_bt_global_interaction_italy_free
  WHERE sds_direction = '001-INBOUND'
    AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    AND lds_contact_touchpoint IN ('Social Network', 'Web - Chat')
    AND cdc_customer_code IS NOT NULL
    AND cdc_customer_code <> '***'
    AND mds_company = '001-ENEL ENERGIA'
  UNION ALL
  SELECT
    cdc_customer_code || '-' || TRUNC(dte_contact_start_date::date) AS fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT
      lds_country,
      mds_company,
      pk_interaction_id,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
      TRUNC(dte_contact_start_date::date) AS dte_contact_start_date,
      lds_contact_global_channel AS channel,
      lds_contact_touchpoint,
      lds_contact_sub_channel,
      fk_call_id,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      lds_contact_local_channel,
      ROW_NUMBER() OVER (
        PARTITION BY TRUNC(dte_contact_start_date::date), cdc_customer_code
        ORDER BY dte_contact_start_date
      ) AS rn
    FROM br_global_it.vw_bt_global_interaction_italy_free
    WHERE sds_direction = '001-INBOUND'
      AND lds_contact_global_channel = 'Physical'
      AND lds_contact_touchpoint IN ('Agent', 'Store Agent')
      AND cdc_customer_code IS NOT NULL
      AND cdc_customer_code <> '***'
      AND mds_company = '001-ENEL ENERGIA'
      AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
  ) AS physical_interaction_partition
  WHERE rn = 1
),

ptpdp_contacts AS (
  SELECT
    op.fk_call_id AS original_contact_id,
    op.annomese,
    COUNT(DISTINCT sc.fk_call_id) AS subsequent_count
  FROM ptpdp_observation op
  LEFT JOIN ptpdp_subsequent sc
    ON op.cdc_customer_code = sc.cdc_customer_code
   AND (
        (TRUNC(sc.dte_contact_start_date) > TRUNC(op.dte_contact_start_date)
         AND TRUNC(sc.dte_contact_start_date) < DATEADD(day, 8, TRUNC(op.dte_contact_start_date)))
        OR (TRUNC(sc.dte_contact_start_date) = TRUNC(op.dte_contact_start_date)
            AND sc.dte_contact_start_date > op.dte_contact_start_date)
       )
  GROUP BY op.fk_call_id, op.annomese
),

ptpdp_fcr AS (
  SELECT
    original_contact_id,
    annomese,
    CASE WHEN subsequent_count = 0 THEN 1 ELSE 0 END AS is_resolved
  FROM ptpdp_contacts
),

ptpdp_result AS (
  SELECT
    'phone_to_physical_digital_phone' AS scenario_code,
    'FCR multicanale Phone to Physical Digital Phone' AS calculation_name,
    annomese,
    COUNT(DISTINCT original_contact_id) AS total_contacts,
    COUNT(original_contact_id) AS total_contacts_nodist,
    SUM(is_resolved) AS resolved_contacts,
    ROUND(SUM(is_resolved) * 100.0 / COUNT(DISTINCT original_contact_id), 2) AS fcr_percentage,
    COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS unresolved_contacts,
    COUNT(DISTINCT original_contact_id) - COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS resolved_contacts_diff
  FROM ptpdp_fcr
  GROUP BY annomese
),

-- Phone to Phone & Digital -------------------------------------------------
ptpd_observation AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_touchpoint = 'Phone Agent'
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  ) AS observation
),

ptpd_subsequent AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_touchpoint = 'Phone Agent'
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  )
  UNION ALL
  SELECT DISTINCT
    pk_interaction_id AS fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM br_global_it.vw_bt_global_interaction_italy_free
  WHERE sds_direction = '001-INBOUND'
    AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    AND lds_contact_touchpoint IN ('Social Network', 'Web - Chat')
    AND cdc_customer_code IS NOT NULL
    AND cdc_customer_code <> '***'
    AND mds_company = '001-ENEL ENERGIA'
),

ptpd_contacts AS (
  SELECT
    op.fk_call_id AS original_contact_id,
    op.annomese,
    COUNT(DISTINCT sc.fk_call_id) AS subsequent_count
  FROM ptpd_observation op
  LEFT JOIN ptpd_subsequent sc
    ON op.cdc_customer_code = sc.cdc_customer_code
   AND (
        (TRUNC(sc.dte_contact_start_date) > TRUNC(op.dte_contact_start_date)
         AND TRUNC(sc.dte_contact_start_date) < DATEADD(day, 8, TRUNC(op.dte_contact_start_date)))
        OR (TRUNC(sc.dte_contact_start_date) = TRUNC(op.dte_contact_start_date)
            AND sc.dte_contact_start_date > op.dte_contact_start_date)
       )
  GROUP BY op.fk_call_id, op.annomese
),

ptpd_fcr AS (
  SELECT
    original_contact_id,
    annomese,
    CASE WHEN subsequent_count = 0 THEN 1 ELSE 0 END AS is_resolved
  FROM ptpd_contacts
),

ptpd_result AS (
  SELECT
    'phone_to_phone_digital' AS scenario_code,
    'FCR multicanale Phone to Phone & Digital' AS calculation_name,
    annomese,
    COUNT(DISTINCT original_contact_id) AS total_contacts,
    COUNT(original_contact_id) AS total_contacts_nodist,
    SUM(is_resolved) AS resolved_contacts,
    ROUND(SUM(is_resolved) * 100.0 / COUNT(DISTINCT original_contact_id), 2) AS fcr_percentage,
    COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS unresolved_contacts,
    COUNT(DISTINCT original_contact_id) - COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS resolved_contacts_diff
  FROM ptpd_fcr
  GROUP BY annomese
),

-- Physical to Phone & Digital & Physical (duplicate logic for clarity) ------
p2pdp_observation AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_global_channel = 'Physical'
        AND lds_contact_touchpoint IN ('Agent', 'Store Agent')
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  ) AS observation
),

p2pdp_subsequent AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_touchpoint = 'Phone Agent'
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  )
  UNION ALL
  SELECT DISTINCT
    pk_interaction_id AS fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM br_global_it.vw_bt_global_interaction_italy_free
  WHERE sds_direction = '001-INBOUND'
    AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    AND lds_contact_touchpoint IN ('Social Network', 'Web - Chat')
    AND cdc_customer_code IS NOT NULL
    AND cdc_customer_code <> '***'
    AND mds_company = '001-ENEL ENERGIA'
  UNION ALL
  SELECT
    cdc_customer_code || '-' || TRUNC(dte_contact_start_date::date) AS fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT
      lds_country,
      mds_company,
      pk_interaction_id,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
      TRUNC(dte_contact_start_date::date) AS dte_contact_start_date,
      lds_contact_global_channel AS channel,
      lds_contact_touchpoint,
      lds_contact_sub_channel,
      fk_call_id,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      lds_contact_local_channel,
      ROW_NUMBER() OVER (
        PARTITION BY TRUNC(dte_contact_start_date::date), cdc_customer_code
        ORDER BY dte_contact_start_date
      ) AS rn
    FROM br_global_it.vw_bt_global_interaction_italy_free
    WHERE sds_direction = '001-INBOUND'
      AND lds_contact_global_channel = 'Physical'
      AND lds_contact_touchpoint IN ('Agent', 'Store Agent')
      AND cdc_customer_code IS NOT NULL
      AND cdc_customer_code <> '***'
      AND mds_company = '001-ENEL ENERGIA'
      AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
  ) AS physical_interaction_partition
  WHERE rn = 1
),

p2pdp_contacts AS (
  SELECT
    op.fk_call_id AS original_contact_id,
    op.annomese,
    COUNT(DISTINCT sc.fk_call_id) AS subsequent_count
  FROM p2pdp_observation op
  LEFT JOIN p2pdp_subsequent sc
    ON op.cdc_customer_code = sc.cdc_customer_code
   AND (
        (TRUNC(sc.dte_contact_start_date) > TRUNC(op.dte_contact_start_date)
         AND TRUNC(sc.dte_contact_start_date) < DATEADD(day, 8, TRUNC(op.dte_contact_start_date)))
        OR (TRUNC(sc.dte_contact_start_date) = TRUNC(op.dte_contact_start_date)
            AND sc.dte_contact_start_date > op.dte_contact_start_date)
       )
  GROUP BY op.fk_call_id, op.annomese
),

p2pdp_fcr AS (
  SELECT
    original_contact_id,
    annomese,
    CASE WHEN subsequent_count = 0 THEN 1 ELSE 0 END AS is_resolved
  FROM p2pdp_contacts
),

p2pdp_result AS (
  SELECT
    'physical_to_phone_digital_physical' AS scenario_code,
    'FCR multicanale Physical to Phone & Digital & Physical' AS calculation_name,
    annomese,
    COUNT(DISTINCT original_contact_id) AS total_contacts,
    COUNT(original_contact_id) AS total_contacts_nodist,
    SUM(is_resolved) AS resolved_contacts,
    ROUND(SUM(is_resolved) * 100.0 / COUNT(DISTINCT original_contact_id), 2) AS fcr_percentage,
    COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS unresolved_contacts,
    COUNT(DISTINCT original_contact_id) - COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS resolved_contacts_diff
  FROM p2pdp_fcr
  GROUP BY annomese
),

-- Digital to Phone & Digital ----------------------------------------------
d2pd_observation AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_touchpoint IN ('Social Network', 'Web - Chat')
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  ) AS observation
),

d2pd_subsequent AS (
  SELECT
    fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM (
    SELECT DISTINCT
      'Phone' AS channel,
      lds_contact_sub_channel AS sub_channel,
      lds_contact_local_channel AS local_channel,
      dte_contact_start_date,
      cdc_customer_code,
      cdc_pod_id,
      fk_asset_id,
      pk_interaction_id,
      fk_call_id,
      lds_contact_touchpoint,
      TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth
    FROM (
      SELECT DISTINCT
        lds_contact_global_channel,
        lds_contact_sub_channel,
        lds_contact_local_channel,
        dte_contact_start_date,
        cdc_customer_code,
        cdc_pod_id,
        fk_asset_id,
        pk_interaction_id,
        fk_call_id,
        lds_contact_touchpoint,
        TO_CHAR(dte_contact_start_date::date, 'YYYY-MM') AS yearmonth,
        ROW_NUMBER() OVER (
          PARTITION BY fk_call_id, TO_CHAR(dte_contact_start_date::date, 'YYYY-MM')
          ORDER BY fk_call_id, dte_contact_start_date DESC
        ) AS rn
      FROM br_global_it.vw_bt_global_interaction_italy_free
      WHERE sds_direction IN ('001-INBOUND', NULL)
        AND mds_company = '001-ENEL ENERGIA'
        AND lds_contact_touchpoint = 'Phone Agent'
        AND cdc_customer_code IS NOT NULL
        AND cdc_customer_code <> '***'
        AND fk_call_id IS NOT NULL
        AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    ) AS phone_interactions
    WHERE rn = 1
  )
  UNION ALL
  SELECT DISTINCT
    pk_interaction_id AS fk_call_id,
    cdc_customer_code,
    dte_contact_start_date,
    TO_CHAR(dte_contact_start_date, 'YYYYMM') AS annomese
  FROM br_global_it.vw_bt_global_interaction_italy_free
  WHERE sds_direction = '001-INBOUND'
    AND TO_CHAR(dte_contact_start_date, 'YYYYMM') LIKE '2025%'
    AND lds_contact_touchpoint IN ('Social Network', 'Web - Chat')
    AND cdc_customer_code IS NOT NULL
    AND cdc_customer_code <> '***'
    AND mds_company = '001-ENEL ENERGIA'
),

d2pd_contacts AS (
  SELECT
    op.fk_call_id AS original_contact_id,
    op.annomese,
    COUNT(DISTINCT sc.fk_call_id) AS subsequent_count
  FROM d2pd_observation op
  LEFT JOIN d2pd_subsequent sc
    ON op.cdc_customer_code = sc.cdc_customer_code
   AND (
        (TRUNC(sc.dte_contact_start_date) > TRUNC(op.dte_contact_start_date)
         AND TRUNC(sc.dte_contact_start_date) < DATEADD(day, 8, TRUNC(op.dte_contact_start_date)))
        OR (TRUNC(sc.dte_contact_start_date) = TRUNC(op.dte_contact_start_date)
            AND sc.dte_contact_start_date > op.dte_contact_start_date)
       )
  GROUP BY op.fk_call_id, op.annomese
),

d2pd_fcr AS (
  SELECT
    original_contact_id,
    annomese,
    CASE WHEN subsequent_count = 0 THEN 1 ELSE 0 END AS is_resolved
  FROM d2pd_contacts
),

d2pd_result AS (
  SELECT
    'digital_to_phone_digital' AS scenario_code,
    'FCR multicanale Digital to Phone & Digital' AS calculation_name,
    annomese,
    COUNT(DISTINCT original_contact_id) AS total_contacts,
    COUNT(original_contact_id) AS total_contacts_nodist,
    SUM(is_resolved) AS resolved_contacts,
    ROUND(SUM(is_resolved) * 100.0 / COUNT(DISTINCT original_contact_id), 2) AS fcr_percentage,
    COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS unresolved_contacts,
    COUNT(DISTINCT original_contact_id) - COUNT(CASE WHEN is_resolved = 0 THEN 1 END) AS resolved_contacts_diff
  FROM d2pd_fcr
  GROUP BY annomese
)

SELECT
  scenario_code,
  calculation_name,
  annomese,
  total_contacts,
  total_contacts_nodist,
  resolved_contacts,
  fcr_percentage,
  unresolved_contacts,
  resolved_contacts_diff
FROM (
  SELECT * FROM d2d_result
  UNION ALL SELECT * FROM p2p_result
  UNION ALL SELECT * FROM p2pp_result
  UNION ALL SELECT * FROM d2pdp_result
  UNION ALL SELECT * FROM ptpdp_result
  UNION ALL SELECT * FROM ptpd_result
  UNION ALL SELECT * FROM p2pdp_result
  UNION ALL SELECT * FROM d2pd_result
) AS combined_results
ORDER BY calculation_name, annomese;
