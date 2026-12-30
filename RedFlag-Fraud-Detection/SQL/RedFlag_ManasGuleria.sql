-- ============================================================
-- REDFLAG – THE FRAUD FILES
-- SQL Fraud Detection Project
-- Database: redflag
-- Table: transactions
-- Dataset rows verified in MySQL Workbench: 200,594
-- ============================================================

USE redflag;

-- ------------------------------------------------------------
-- DATASET OVERVIEW / BASIC VALIDATION
-- ------------------------------------------------------------
SELECT COUNT(*) AS total_transactions FROM transactions;

SELECT COUNT(DISTINCT user_id) AS total_users
FROM transactions;

SELECT MIN(txn_time) AS first_transaction,
       MAX(txn_time) AS last_transaction
FROM transactions;

SELECT txn_type, COUNT(*) AS total
FROM transactions
GROUP BY txn_type
ORDER BY total DESC;

SELECT status, COUNT(*) AS total
FROM transactions
GROUP BY status
ORDER BY total DESC;

SELECT payment_mode, COUNT(*) AS total
FROM transactions
GROUP BY payment_mode
ORDER BY total DESC;

SELECT city, COUNT(*) AS total
FROM transactions
GROUP BY city
ORDER BY total DESC;


-- ============================================================
-- P1: VELOCITY FRAUD
-- Find users with 30 or more transactions on a single day.
-- ============================================================
SELECT
    user_id,
    DATE(txn_time) AS transaction_date,
    COUNT(*) AS total_transactions,
    SUM(amount) AS total_amount
FROM transactions
GROUP BY user_id, DATE(txn_time)
HAVING COUNT(*) >= 30
ORDER BY total_transactions DESC;


-- ============================================================
-- P2: ROUND-AMOUNT CLUSTERING
-- Find users with 15 or more transactions at listed round amounts.
-- ============================================================
SELECT
    user_id,
    COUNT(*) AS round_transaction_count,
    SUM(amount) AS total_amount
FROM transactions
WHERE amount IN (100, 200, 500, 1000, 2000, 5000, 10000)
GROUP BY user_id
HAVING COUNT(*) >= 15
ORDER BY round_transaction_count DESC;


-- ============================================================
-- P3: CARD TESTING
-- Find 30 or more transactions below 10 by a user on one day.
-- ============================================================
SELECT
    user_id,
    DATE(txn_time) AS transaction_date,
    COUNT(*) AS small_transaction_count,
    SUM(amount) AS total_amount
FROM transactions
WHERE amount < 10
GROUP BY user_id, DATE(txn_time)
HAVING COUNT(*) >= 30
ORDER BY small_transaction_count DESC;


-- ============================================================
-- P4: FAILED TRANSACTIONS (SIMPLIFIED PROXY)
-- This query counts users with 20+ FAILED transactions.
-- It does NOT prove that failed attempts were followed by success.
-- ============================================================
SELECT
    user_id,
    COUNT(*) AS failed_transaction_count,
    SUM(amount) AS total_failed_amount
FROM transactions
WHERE status = 'FAILED'
GROUP BY user_id
HAVING COUNT(*) >= 20
ORDER BY failed_transaction_count DESC;


-- ============================================================
-- P5: ODD-HOUR CONCENTRATION
-- At least 30 transactions and at least 80% from 02:00 to 04:59.
-- ============================================================
SELECT
    user_id,
    COUNT(*) AS total_transactions,
    SUM(CASE WHEN HOUR(txn_time) BETWEEN 2 AND 4 THEN 1 ELSE 0 END)
        AS odd_hour_transactions,
    ROUND(
        SUM(CASE WHEN HOUR(txn_time) BETWEEN 2 AND 4 THEN 1 ELSE 0 END)
        * 100.0 / COUNT(*), 2
    ) AS odd_hour_percentage
FROM transactions
GROUP BY user_id
HAVING COUNT(*) >= 30
   AND odd_hour_percentage >= 80
ORDER BY odd_hour_percentage DESC;


-- ============================================================
-- P6: MULE ACCOUNTS (SIMPLIFIED PROXY)
-- Counts users with 8+ CREDIT transactions.
-- This is an initial screening query, not a complete pass-through
-- analysis of credits followed by debits.
-- ============================================================
SELECT
    user_id,
    COUNT(*) AS credit_transactions,
    SUM(amount) AS total_credit_amount
FROM transactions
WHERE txn_type = 'CREDIT'
GROUP BY user_id
HAVING COUNT(*) >= 8
ORDER BY credit_transactions DESC;


-- ============================================================
-- P7: REFUND ABUSE
-- At least 20 transactions and refund share greater than 40%.
-- ============================================================
SELECT
    user_id,
    COUNT(*) AS total_transactions,
    SUM(CASE WHEN txn_type = 'REFUND' THEN 1 ELSE 0 END)
        AS refund_count,
    ROUND(
        SUM(CASE WHEN txn_type = 'REFUND' THEN 1 ELSE 0 END)
        * 100.0 / COUNT(*), 2
    ) AS refund_percentage
FROM transactions
GROUP BY user_id
HAVING COUNT(*) >= 20
   AND refund_percentage > 40
ORDER BY refund_percentage DESC;


-- ============================================================
-- P8: MERCHANT COLLUSION
-- Compare top-five user transaction value with each merchant total.
-- ============================================================
WITH user_merchant AS (
    SELECT merchant_id, user_id, SUM(amount) AS user_amount
    FROM transactions
    GROUP BY merchant_id, user_id
),
ranked_users AS (
    SELECT
        merchant_id,
        user_id,
        user_amount,
        ROW_NUMBER() OVER (
            PARTITION BY merchant_id
            ORDER BY user_amount DESC
        ) AS rn
    FROM user_merchant
),
merchant_totals AS (
    SELECT merchant_id, SUM(user_amount) AS total_amount
    FROM user_merchant
    GROUP BY merchant_id
),
top_five AS (
    SELECT merchant_id, SUM(user_amount) AS top_five_amount
    FROM ranked_users
    WHERE rn <= 5
    GROUP BY merchant_id
)
SELECT
    t.merchant_id,
    m.total_amount,
    t.top_five_amount,
    ROUND(t.top_five_amount * 100.0 / m.total_amount, 2)
        AS concentration_percentage
FROM top_five t
JOIN merchant_totals m ON t.merchant_id = m.merchant_id
WHERE t.top_five_amount / m.total_amount > 0.60
ORDER BY concentration_percentage DESC;


-- ============================================================
-- P9: JUST-UNDER-THRESHOLD / STRUCTURING
-- Find users with 10+ transactions exactly equal to 9,999.
-- ============================================================
SELECT
    user_id,
    COUNT(*) AS suspicious_transactions,
    SUM(amount) AS total_amount
FROM transactions
WHERE amount = 9999
GROUP BY user_id
HAVING COUNT(*) >= 10
ORDER BY suspicious_transactions DESC;


-- ============================================================
-- P10: DORMANT-THEN-ACTIVE
-- Detect a 90+ day gap between consecutive transactions and count
-- transactions from that reactivation point onward.
-- NOTE: counts all later transactions, not only a fixed post-gap
-- observation window.
-- ============================================================
WITH ordered_txns AS (
    SELECT
        user_id,
        txn_time,
        LAG(txn_time) OVER (
            PARTITION BY user_id ORDER BY txn_time
        ) AS previous_txn
    FROM transactions
),
reactivations AS (
    SELECT user_id, txn_time AS reactivation_time
    FROM ordered_txns
    WHERE previous_txn IS NOT NULL
      AND DATEDIFF(txn_time, previous_txn) >= 90
)
SELECT
    r.user_id,
    r.reactivation_time,
    COUNT(t.txn_id) AS transactions_after_reactivation
FROM reactivations r
JOIN transactions t
  ON t.user_id = r.user_id
 AND t.txn_time >= r.reactivation_time
GROUP BY r.user_id, r.reactivation_time
HAVING COUNT(t.txn_id) >= 15
ORDER BY transactions_after_reactivation DESC;


-- ============================================================
-- P11: VELOCITY SPIKE
-- Peak monthly count >= 20 and >= 5 times the user's average
-- monthly count across months in which the user transacted.
-- ============================================================
WITH monthly_counts AS (
    SELECT
        user_id,
        DATE_FORMAT(txn_time, '%Y-%m') AS transaction_month,
        COUNT(*) AS monthly_transactions
    FROM transactions
    GROUP BY user_id, DATE_FORMAT(txn_time, '%Y-%m')
),
user_stats AS (
    SELECT
        user_id,
        MAX(monthly_transactions) AS peak_monthly_count,
        AVG(monthly_transactions) AS average_monthly_count
    FROM monthly_counts
    GROUP BY user_id
)
SELECT
    user_id,
    peak_monthly_count,
    ROUND(average_monthly_count, 2) AS average_monthly_count
FROM user_stats
WHERE peak_monthly_count >= 20
  AND peak_monthly_count >= 5 * average_monthly_count
ORDER BY peak_monthly_count DESC;


-- ============================================================
-- P12: GEOGRAPHIC IMPOSSIBILITY
-- Find consecutive transactions in different cities within 60 min.
-- This flags candidates; actual travel feasibility needs city
-- distances and transport context to confirm.
-- ============================================================
WITH location_changes AS (
    SELECT
        user_id,
        txn_id,
        txn_time,
        city,
        LAG(city) OVER (
            PARTITION BY user_id ORDER BY txn_time
        ) AS previous_city,
        LAG(txn_time) OVER (
            PARTITION BY user_id ORDER BY txn_time
        ) AS previous_time
    FROM transactions
)
SELECT
    user_id,
    previous_city,
    city AS current_city,
    previous_time,
    txn_time AS current_time,
    TIMESTAMPDIFF(MINUTE, previous_time, txn_time)
        AS time_difference_minutes
FROM location_changes
WHERE previous_city IS NOT NULL
  AND city <> previous_city
  AND TIMESTAMPDIFF(MINUTE, previous_time, txn_time) BETWEEN 0 AND 60
ORDER BY time_difference_minutes ASC;

-- END OF REDFLAG FRAUD DETECTION QUERIES
