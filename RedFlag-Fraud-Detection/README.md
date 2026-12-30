# RedFlag – The Fraud Files

## Project overview
RedFlag is a SQL-based transaction screening project using a fictional Indian payment platform dataset named PayFast. It applies twelve rule-based patterns to flag potentially suspicious transaction activity for further review.

## Dataset and database
- MySQL database: `redflag`
- Table: `transactions`
- Rows verified in the user's MySQL Workbench screenshot: **200,594**
- Transaction types visible in the supplied screenshot:
  - DEBIT: 196,852
  - REFUND: 3,404
  - CREDIT: 338
- Dataset period described in the project setup: January–June 2024.
- The original dataset is intentionally not included in this repository.

## Tools and SQL features
- MySQL / MySQL Workbench
- `SELECT`, `WHERE`, `GROUP BY`, `HAVING`, `ORDER BY`
- Aggregate functions: `COUNT`, `SUM`, `AVG`, `MIN`, `MAX`
- Conditional aggregation using `CASE`
- Common Table Expressions (CTEs)
- Window functions: `LAG`, `ROW_NUMBER`
- Date/time functions: `DATE`, `HOUR`, `DATEDIFF`, `TIMESTAMPDIFF`, `DATE_FORMAT`

## Fraud patterns
| ID | Pattern | Main screening rule |
|---|---|---|
| P1 | Velocity Fraud | 30+ transactions by a user on one day |
| P2 | Round-Amount Clustering | 15+ transactions at listed round amounts |
| P3 | Card Testing | 30+ transactions below 10 by a user on one day |
| P4 | Failed Transactions | 20+ failed transactions per user (simplified proxy) |
| P5 | Odd-Hour Concentration | 30+ transactions and 80%+ between 02:00–04:59 |
| P6 | Mule Accounts | 8+ CREDIT transactions per user (simplified proxy) |
| P7 | Refund Abuse | 20+ transactions and refund share above 40% |
| P8 | Merchant Collusion | Top five users account for more than 60% of merchant value |
| P9 | Just-Under-Threshold | 10+ transactions exactly equal to 9,999 |
| P10 | Dormant-Then-Active | 90+ day gap, followed by 15+ transactions |
| P11 | Velocity Spike | Peak month >= 20 and >= 5x average active-month count |
| P12 | Geographic Impossibility | Consecutive transactions in different cities within 60 minutes |

## Important interpretation notes
- These rules produce **alerts / candidates**, not proof of fraud. Results require investigation and context.
- P4 currently counts failed transactions only. A full failed-then-succeeded pattern should link failed and later successful attempts for the same user (and ideally the same payment context).
- P6 currently counts CREDIT transactions only. A stronger mule-account test should examine credits followed by outgoing DEBIT transactions within a defined time window.
- P10 counts transactions from the reactivation timestamp onward, not within a fixed follow-up period.
- P11 averages months in which a user has at least one transaction; months with zero transactions are not included.
- P12 detects different-city changes within an hour. Without geographic distance or travel-time data, it is a candidate flag rather than proof of impossible travel.
- The project brief's expected suspect counts are reference values, not values to hard-code. Differences can result from exact rule interpretation and dataset details.

## Project structure
```text
RedFlag-Fraud-Detection/
├── SQL/
│   └── RedFlag_ManasGuleria.sql
├── Screenshots/
│   ├── 01_Database_And_Row_Count.webp
│   ├── 02_Transaction_Type_Summary.webp
│   ├── 03_P1_Velocity_Fraud.webp
│   └── 04_P2_Round_Amount.webp
├── Documentation/
│   └── Project_Notes.md
└── README.md
```

## How to run
1. Import the supplied SQL dataset into MySQL so that database `redflag` and table `transactions` exist.
2. Open `SQL/RedFlag_ManasGuleria.sql` in MySQL Workbench.
3. Confirm the active connection and run the script in sections. The script assumes MySQL 8.0+ for CTEs and window functions.
4. Review each result grid and save additional screenshots for P3–P12 as you execute them.
5. Do not treat a flagged user or merchant as confirmed fraud without review.

## Current evidence
The supplied screenshots show:
- The `redflag.transactions` table exists.
- `SELECT COUNT(*) FROM transactions` returned 200,594.
- Transaction type counts: DEBIT 196,852; REFUND 3,404; CREDIT 338.
- P1 returned multiple user/date groups with 30+ transactions.
- P2 returned multiple users with 15+ transactions at the listed round amounts.

## Conclusion
The project demonstrates how SQL aggregation, conditional logic, CTEs, and window functions can be used to screen transaction data for suspicious patterns and support fraud-risk investigation.
