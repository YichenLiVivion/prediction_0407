CREATE OR REPLACE VIEW `sales_prediction.xgboost_prediction_dashboard_view` AS
WITH
  -- ==============================================================
  -- [1] 未来のシナリオデータ作成（XGBoost用）
  -- 過去1年分（25年4月〜26年3月）の施策・流入元データを
  -- そのまま翌年（26年4月〜27年3月）に1年シフトさせ、「ベースシナリオ」とします。
  -- ※アップサイドを見たい時は、ここのデータを意図的に増やして検証できます。
  -- ==============================================================
  future_scenario AS (
    SELECT
      DATE_ADD(target_month, INTERVAL 1 YEAR) AS target_month,
      EXTRACT(MONTH FROM DATE_ADD(target_month, INTERVAL 1 YEAR)) AS month_of_year,
      CAST(workno AS STRING) AS workno_cat,
      CAST(brand_id AS STRING) AS brand_id_cat,
      CAST(campaign_id AS STRING) AS campaign_id_cat,
      work_floor,
      work_type_large_name,
      CAST(monopoly AS STRING) AS monopoly_cat,
      CAST(coupon_id AS STRING) AS coupon_id_cat,
      ad_utm_medium
    FROM `sales_prediction.monthly_actual_metrics_ver2`
    WHERE target_month >= '2025-04-01' AND target_month < '2026-04-01'
  ),

  -- ==============================================================
  -- [2] XGBoostモデルによる予測（GMV & 初課金UU）
  -- ML.PREDICTを使ってシナリオデータを評価し、月ごとにSUMで丸めます
  -- ==============================================================
  xgb_gmv_total AS (SELECT CAST(target_month AS DATE) AS target_month, SUM(predicted_gmv_total) AS val FROM ML.PREDICT(MODEL `sales_prediction.model_gmv_total_xgb`, TABLE future_scenario) GROUP BY 1),
  xgb_gmv_ja AS (SELECT CAST(target_month AS DATE) AS target_month, SUM(predicted_gmv_ja) AS val FROM ML.PREDICT(MODEL `sales_prediction.model_gmv_ja_xgb`, TABLE future_scenario) GROUP BY 1),
  xgb_gmv_non_ja AS (SELECT CAST(target_month AS DATE) AS target_month, SUM(predicted_gmv_non_ja) AS val FROM ML.PREDICT(MODEL `sales_prediction.model_gmv_non_ja_xgb`, TABLE future_scenario) GROUP BY 1),
  xgb_first_uu_total AS (SELECT CAST(target_month AS DATE) AS target_month, SUM(predicted_first_purchase_uu_total) AS val FROM ML.PREDICT(MODEL `sales_prediction.model_first_purchase_uu_total_xgb`, TABLE future_scenario) GROUP BY 1),
  xgb_first_uu_ja AS (SELECT CAST(target_month AS DATE) AS target_month, SUM(predicted_first_purchase_uu_ja) AS val FROM ML.PREDICT(MODEL `sales_prediction.model_first_purchase_uu_ja_xgb`, TABLE future_scenario) GROUP BY 1),
  xgb_first_uu_non_ja AS (SELECT CAST(target_month AS DATE) AS target_month, SUM(predicted_first_purchase_uu_non_ja) AS val FROM ML.PREDICT(MODEL `sales_prediction.model_first_purchase_uu_non_ja_xgb`, TABLE future_scenario) GROUP BY 1),

  xgb_forecasts AS (
    SELECT 
      t1.target_month, '見込み' AS data_type,
      t1.val AS gmv_total, t2.val AS gmv_ja, t3.val AS gmv_non_ja,
      t4.val AS first_purchase_uu_total, t5.val AS first_purchase_uu_ja, t6.val AS first_purchase_uu_non_ja
    FROM xgb_gmv_total t1
    JOIN xgb_gmv_ja t2 USING(target_month)
    JOIN xgb_gmv_non_ja t3 USING(target_month)
    JOIN xgb_first_uu_total t4 USING(target_month)
    JOIN xgb_first_uu_ja t5 USING(target_month)
    JOIN xgb_first_uu_non_ja t6 USING(target_month)
  ),

  -- ==============================================================
  -- [3] ARIMAモデルによる予測（全体UU、新規会員UU、みん翻）
  -- ※これらは特徴量（流入元など）を使わないため、従来通りML.FORECASTを使用
  -- ==============================================================
  arima_raw AS (
    SELECT CAST(forecast_timestamp AS DATE) AS target_month, forecast_value AS tu_tot, NULL AS tu_ja, NULL AS tu_nja, NULL AS nu_tot, NULL AS nu_ja, NULL AS nu_nja, NULL AS mw_tot FROM ML.FORECAST(MODEL `sales_prediction.model_total_purchase_uu_total`, STRUCT(12 AS horizon)) UNION ALL
    SELECT CAST(forecast_timestamp AS DATE), NULL, forecast_value, NULL, NULL, NULL, NULL, NULL FROM ML.FORECAST(MODEL `sales_prediction.model_total_purchase_uu_ja`, STRUCT(12 AS horizon)) UNION ALL
    SELECT CAST(forecast_timestamp AS DATE), NULL, NULL, forecast_value, NULL, NULL, NULL, NULL FROM ML.FORECAST(MODEL `sales_prediction.model_total_purchase_uu_non_ja`, STRUCT(12 AS horizon)) UNION ALL
    SELECT CAST(forecast_timestamp AS DATE), NULL, NULL, NULL, forecast_value, NULL, NULL, NULL FROM ML.FORECAST(MODEL `sales_prediction.model_new_member_uu_total`, STRUCT(12 AS horizon)) UNION ALL
    SELECT CAST(forecast_timestamp AS DATE), NULL, NULL, NULL, NULL, forecast_value, NULL, NULL FROM ML.FORECAST(MODEL `sales_prediction.model_new_member_uu_ja`, STRUCT(12 AS horizon)) UNION ALL
    SELECT CAST(forecast_timestamp AS DATE), NULL, NULL, NULL, NULL, NULL, forecast_value, NULL FROM ML.FORECAST(MODEL `sales_prediction.model_new_member_uu_non_ja`, STRUCT(12 AS horizon)) UNION ALL
    SELECT CAST(forecast_timestamp AS DATE), NULL, NULL, NULL, NULL, NULL, NULL, forecast_value FROM ML.FORECAST(MODEL `sales_prediction.model_minhon_work_count_total`, STRUCT(12 AS horizon))
  ),
  arima_forecasts AS (
    SELECT target_month,
      SUM(tu_tot) AS total_purchase_uu_total, SUM(tu_ja) AS total_purchase_uu_ja, SUM(tu_nja) AS total_purchase_uu_non_ja,
      SUM(nu_tot) AS new_member_uu_total, SUM(nu_ja) AS new_member_uu_ja, SUM(nu_nja) AS new_member_uu_non_ja,
      SUM(mw_tot) AS minhon_work_count_total
    FROM arima_raw GROUP BY 1
  ),

  -- XGBoostとARIMAの「見込み」データを結合
  forecasts AS (
    SELECT 
      x.target_month, x.data_type,
      x.gmv_total, x.gmv_ja, x.gmv_non_ja,
      a.total_purchase_uu_total, a.total_purchase_uu_ja, a.total_purchase_uu_non_ja,
      x.first_purchase_uu_total, x.first_purchase_uu_ja, x.first_purchase_uu_non_ja,
      a.new_member_uu_total, a.new_member_uu_ja, a.new_member_uu_non_ja,
      a.minhon_work_count_total
    FROM xgb_forecasts x
    JOIN arima_forecasts a USING(target_month)
  ),

  -- ==============================================================
  -- [4] 実績値の取得（重複レコードへの対処）
  -- ==============================================================
  actuals AS (
    SELECT 
      CAST(target_month AS DATE) AS target_month, 
      '実績' AS data_type, 
      SUM(gmv_total) AS gmv_total, SUM(gmv_ja) AS gmv_ja, SUM(gmv_non_ja) AS gmv_non_ja, 
      SUM(total_purchase_uu_total) AS total_purchase_uu_total, SUM(total_purchase_uu_ja) AS total_purchase_uu_ja, SUM(total_purchase_uu_non_ja) AS total_purchase_uu_non_ja, 
      SUM(first_purchase_uu_total) AS first_purchase_uu_total, SUM(first_purchase_uu_ja) AS first_purchase_uu_ja, SUM(first_purchase_uu_non_ja) AS first_purchase_uu_non_ja, 
      
      -- 【重要】新規会員UUとみん翻作品数は、ステップ1のJOINによって
      -- 全ての行に重複コピーされてしまっているため、SUMではなく「MAX」で月合計を取得します。
      MAX(new_member_uu_total) AS new_member_uu_total, 
      MAX(new_member_uu_ja) AS new_member_uu_ja, 
      MAX(new_member_uu_non_ja) AS new_member_uu_non_ja, 
      MAX(minhon_work_count_total) AS minhon_work_count_total
    FROM `sales_prediction.monthly_actual_metrics_ver2`
    GROUP BY 1, 2
  ),

  -- ==============================================================
  -- [5] 統合とLAG計算（昨対比・海外比率など）
  -- ==============================================================
  combined AS (
    SELECT * FROM actuals UNION ALL SELECT * FROM forecasts
  ),
  metrics_with_lag AS (
    SELECT
      *,
      LAG(gmv_total, 12) OVER(ORDER BY target_month) AS gmv_total_last_year,
      LAG(first_purchase_uu_total, 12) OVER(ORDER BY target_month) AS first_purchase_uu_total_last_year
    FROM combined
  )

-- 最終フォーマット計算
SELECT
  target_month,
  data_type,

  ROUND(gmv_total) AS gmv_total, ROUND(gmv_ja) AS gmv_ja, ROUND(gmv_non_ja) AS gmv_non_ja,
  SAFE_DIVIDE(gmv_non_ja, gmv_total) AS gmv_overseas_ratio,
  SAFE_DIVIDE(gmv_total, gmv_total_last_year) AS gmv_yoy_ratio,

  ROUND(new_member_uu_total) AS new_member_uu_total, ROUND(new_member_uu_ja) AS new_member_uu_ja, ROUND(new_member_uu_non_ja) AS new_member_uu_non_ja,
  SAFE_DIVIDE(new_member_uu_non_ja, new_member_uu_total) AS new_member_uu_overseas_ratio,

  ROUND(first_purchase_uu_total) AS first_purchase_uu_total, ROUND(first_purchase_uu_ja) AS first_purchase_uu_ja, ROUND(first_purchase_uu_non_ja) AS first_purchase_uu_non_ja,
  SAFE_DIVIDE(first_purchase_uu_non_ja, first_purchase_uu_total) AS first_purchase_uu_overseas_ratio,
  SAFE_DIVIDE(first_purchase_uu_total, first_purchase_uu_total_last_year) AS first_purchase_uu_yoy_ratio,

  SAFE_DIVIDE(first_purchase_uu_total, total_purchase_uu_total) AS first_purchase_rate_total,
  SAFE_DIVIDE(first_purchase_uu_ja, total_purchase_uu_ja) AS first_purchase_rate_ja,
  SAFE_DIVIDE(first_purchase_uu_non_ja, total_purchase_uu_non_ja) AS first_purchase_rate_non_ja,

  ROUND(minhon_work_count_total) AS minhon_work_count_total
FROM metrics_with_lag
ORDER BY target_month;
