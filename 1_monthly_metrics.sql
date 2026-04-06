CREATE OR REPLACE TABLE `sales_prediction.monthly_actual_metrics_ver2` AS
WITH
  sales_metrics AS (
    SELECT
      DATE_TRUNC(sales_date, MONTH) AS target_month,
      
      -- 新しく追加した特徴量（機械学習の要因分析用）
      workno,
      brand_id,
      campaign_id,
      work_floor,
      work_type_large_name,
      monopoly,
      coupon_id,
      ad_utm_medium,

      -- GMV実績
      SUM(sales_price) AS gmv_total,
      SUM(IF(payment_language = '日本語', sales_price, 0)) AS gmv_ja,
      SUM(IF(payment_language != '日本語' OR payment_language IS NULL, sales_price, 0)) AS gmv_non_ja,
      
      -- 全体課金UU
      COUNT(DISTINCT customer_id) AS total_purchase_uu_total,
      COUNT(DISTINCT IF(payment_language = '日本語', customer_id, NULL)) AS total_purchase_uu_ja,
      COUNT(DISTINCT IF(payment_language != '日本語' OR payment_language IS NULL, customer_id, NULL)) AS total_purchase_uu_non_ja,
      
      -- 初課金UU実績
      COUNT(DISTINCT IF(ad_tracking_type = 'first', customer_id, NULL)) AS first_purchase_uu_total,
      COUNT(DISTINCT IF(ad_tracking_type = 'first' AND payment_language = '日本語', customer_id, NULL)) AS first_purchase_uu_ja,
      COUNT(DISTINCT IF(ad_tracking_type = 'first' AND (payment_language != '日本語' OR payment_language IS NULL), customer_id, NULL)) AS first_purchase_uu_non_ja

    FROM `vivion-analysis.share_vivion_analysis.sales_all`
    WHERE imposed IN (1, 2)
      AND sales_price > 0
      AND sales_date >= '2023-04-01'
      AND sales_date < '2026-04-01'
    -- 追加した特徴量を含めてグループ化
    GROUP BY 1, 2, 3, 4, 5, 6, 7, 8, 9
  ),
  member_metrics AS (
    SELECT
      DATE_TRUNC(regist_date, MONTH) AS target_month,
      
      -- 新規会員UU実績
      COUNT(DISTINCT customer_id) AS new_member_uu_total,
      COUNT(DISTINCT IF(regist_lang = '日本語', customer_id, NULL)) AS new_member_uu_ja,
      COUNT(DISTINCT IF(regist_lang != '日本語' OR regist_lang IS NULL, customer_id, NULL)) AS new_member_uu_non_ja

    FROM `vivion-analysis.share_vivion_analysis.member_all`
    WHERE regist_date >= '2023-04-01'
      AND regist_date < '2026-04-01'
    GROUP BY 1
  ),
  work_metrics AS (
    SELECT
      DATE_TRUNC(regist_date, MONTH) AS target_month,
      
      -- みん翻作品数実績（言語区分なし、全体のみ）
      COUNT(DISTINCT workno) AS minhon_work_count_total
    FROM `vivion-analysis.share_vivion_analysis.work_all`
    WHERE work_translation = 'みん翻'
      AND regist_date >= '2023-04-01'
      AND regist_date < '2026-04-01'
    GROUP BY 1
  )
SELECT
  COALESCE(s.target_month, m.target_month, w.target_month) AS target_month,
  
  -- 特徴量を出力
  s.workno,
  s.brand_id,
  s.campaign_id,
  s.work_floor,
  s.work_type_large_name,
  s.monopoly,
  s.coupon_id,
  s.ad_utm_medium,

  -- GMV
  s.gmv_total,
  s.gmv_ja,
  s.gmv_non_ja,
  
  -- 全体課金UU
  s.total_purchase_uu_total,
  s.total_purchase_uu_ja,
  s.total_purchase_uu_non_ja,
  
  -- 初課金UU
  s.first_purchase_uu_total,
  s.first_purchase_uu_ja,
  s.first_purchase_uu_non_ja,
  
  -- 新規会員UU
  m.new_member_uu_total,
  m.new_member_uu_ja,
  m.new_member_uu_non_ja,

  -- みん翻作品数
  w.minhon_work_count_total

FROM sales_metrics s
FULL OUTER JOIN member_metrics m ON s.target_month = m.target_month
FULL OUTER JOIN work_metrics w ON COALESCE(s.target_month, m.target_month) = w.target_month;
