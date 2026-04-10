-- ==========================================
-- 新ステップ2：多変量モデル（XGBoost）の構築
-- ==========================================

-- 1. GMVモデル（全体・日本語・日本語以外）
CREATE OR REPLACE MODEL `sales_prediction.model_gmv_total_xgb`
OPTIONS(model_type='BOOSTED_TREE_REGRESSOR', input_label_cols=['gmv_total']) AS
SELECT
  EXTRACT(MONTH FROM target_month) AS month_of_year, -- 季節性を学習させるため月を抽出
  CAST(workno AS STRING) AS workno_cat,
  CAST(brand_id AS STRING) AS brand_id_cat,
  CAST(campaign_id AS STRING) AS campaign_id_cat,
  work_floor,
  work_type_large_name,
  CAST(monopoly AS STRING) AS monopoly_cat,
  CAST(coupon_id AS STRING) AS coupon_id_cat,
  ad_utm_medium,
  gmv_total
FROM `sales_prediction.monthly_actual_metrics_ver2`
WHERE gmv_total IS NOT NULL;

CREATE OR REPLACE MODEL `sales_prediction.model_gmv_ja_xgb`
OPTIONS(model_type='BOOSTED_TREE_REGRESSOR', input_label_cols=['gmv_ja']) AS
SELECT
  EXTRACT(MONTH FROM target_month) AS month_of_year,
  CAST(workno AS STRING) AS workno_cat, CAST(brand_id AS STRING) AS brand_id_cat, CAST(campaign_id AS STRING) AS campaign_id_cat, work_floor, work_type_large_name, CAST(monopoly AS STRING) AS monopoly_cat, CAST(coupon_id AS STRING) AS coupon_id_cat, ad_utm_medium,
  gmv_ja
FROM `sales_prediction.monthly_actual_metrics_ver2`
WHERE gmv_ja IS NOT NULL;

CREATE OR REPLACE MODEL `sales_prediction.model_gmv_non_ja_xgb`
OPTIONS(model_type='BOOSTED_TREE_REGRESSOR', input_label_cols=['gmv_non_ja']) AS
SELECT
  EXTRACT(MONTH FROM target_month) AS month_of_year,
  CAST(workno AS STRING) AS workno_cat, CAST(brand_id AS STRING) AS brand_id_cat, CAST(campaign_id AS STRING) AS campaign_id_cat, work_floor, work_type_large_name, CAST(monopoly AS STRING) AS monopoly_cat, CAST(coupon_id AS STRING) AS coupon_id_cat, ad_utm_medium,
  gmv_non_ja
FROM `sales_prediction.monthly_actual_metrics_ver2`
WHERE gmv_non_ja IS NOT NULL;

-- 2. 初課金UUモデル（全体・日本語・日本語以外）
CREATE OR REPLACE MODEL `sales_prediction.model_first_purchase_uu_total_xgb`
OPTIONS(model_type='BOOSTED_TREE_REGRESSOR', input_label_cols=['first_purchase_uu_total']) AS
SELECT
  EXTRACT(MONTH FROM target_month) AS month_of_year,
  CAST(workno AS STRING) AS workno_cat, CAST(brand_id AS STRING) AS brand_id_cat, CAST(campaign_id AS STRING) AS campaign_id_cat, work_floor, work_type_large_name, CAST(monopoly AS STRING) AS monopoly_cat, CAST(coupon_id AS STRING) AS coupon_id_cat, ad_utm_medium,
  first_purchase_uu_total
FROM `sales_prediction.monthly_actual_metrics_ver2`
WHERE first_purchase_uu_total IS NOT NULL;

CREATE OR REPLACE MODEL `sales_prediction.model_first_purchase_uu_ja_xgb`
OPTIONS(model_type='BOOSTED_TREE_REGRESSOR', input_label_cols=['first_purchase_uu_ja']) AS
SELECT
  EXTRACT(MONTH FROM target_month) AS month_of_year,
  CAST(workno AS STRING) AS workno_cat, CAST(brand_id AS STRING) AS brand_id_cat, CAST(campaign_id AS STRING) AS campaign_id_cat, work_floor, work_type_large_name, CAST(monopoly AS STRING) AS monopoly_cat, CAST(coupon_id AS STRING) AS coupon_id_cat, ad_utm_medium,
  first_purchase_uu_ja
FROM `sales_prediction.monthly_actual_metrics_ver2`
WHERE first_purchase_uu_ja IS NOT NULL;

CREATE OR REPLACE MODEL `sales_prediction.model_first_purchase_uu_non_ja_xgb`
OPTIONS(model_type='BOOSTED_TREE_REGRESSOR', input_label_cols=['first_purchase_uu_non_ja']) AS
SELECT
  EXTRACT(MONTH FROM target_month) AS month_of_year,
  CAST(workno AS STRING) AS workno_cat, CAST(brand_id AS STRING) AS brand_id_cat, CAST(campaign_id AS STRING) AS campaign_id_cat, work_floor, work_type_large_name, CAST(monopoly AS STRING) AS monopoly_cat, CAST(coupon_id AS STRING) AS coupon_id_cat, ad_utm_medium,
  first_purchase_uu_non_ja
FROM `sales_prediction.monthly_actual_metrics_ver2`
WHERE first_purchase_uu_non_ja IS NOT NULL;
