# ProcessIQ — Business Questions Catalog

This document lists all **75 business questions** answered by the SQL analytics queries and process intelligence metrics in the platform.

---

## Revenue Analytics (Q1–Q10)

| # | Business Question | SQL File |
|---|------------------|----------|
| Q1 | What is the monthly revenue trend? | `01_revenue_analytics.sql` |
| Q2 | What is the quarter-over-quarter revenue growth? | `01_revenue_analytics.sql` |
| Q3 | What is the cumulative (running total) revenue? | `01_revenue_analytics.sql` |
| Q4 | What are the top 10 revenue-generating product categories? | `01_revenue_analytics.sql` |
| Q5 | What is the average order value (AOV) by month? | `01_revenue_analytics.sql` |
| Q6 | What is the revenue breakdown by payment type? | `01_revenue_analytics.sql` |
| Q7 | What is the revenue contribution by state? | `01_revenue_analytics.sql` |
| Q8 | What percentage of total revenue does the top 20% of orders produce? | `01_revenue_analytics.sql` |
| Q9 | What is the freight-to-revenue ratio by category? | `01_revenue_analytics.sql` |
| Q10 | What is the daily revenue with 7-day moving average? | `01_revenue_analytics.sql` |

---

## Customer Analytics (Q11–Q20)

| # | Business Question | SQL File |
|---|------------------|----------|
| Q11 | How are customers segmented by RFM (Recency, Frequency, Monetary)? | `02_customer_analytics.sql` |
| Q12 | What is the Customer Lifetime Value (CLV) distribution? | `02_customer_analytics.sql` |
| Q13 | Who are the top 20 customers by total spend? | `02_customer_analytics.sql` |
| Q14 | How many new vs. returning customers per month? | `02_customer_analytics.sql` |
| Q15 | What does the customer cohort retention look like? | `02_customer_analytics.sql` |
| Q16 | What is the customer acquisition trend? | `02_customer_analytics.sql` |
| Q17 | What is the average customer lifespan (days between first and last order)? | `02_customer_analytics.sql` |
| Q18 | How are customers distributed across states? | `02_customer_analytics.sql` |
| Q19 | What is the order frequency distribution? | `02_customer_analytics.sql` |
| Q20 | What defines the profile of top 5% spenders? | `02_customer_analytics.sql` |

---

## Product Analytics (Q21–Q28)

| # | Business Question | SQL File |
|---|------------------|----------|
| Q21 | What are the top 15 products by units sold? | `03_product_analytics.sql` |
| Q22 | How do product categories perform on revenue, units, AOV, and reviews? | `03_product_analytics.sql` |
| Q23 | What is the cumulative revenue contribution by product (Pareto)? | `03_product_analytics.sql` |
| Q24 | What is the monthly revenue trend for the top 5 categories? | `03_product_analytics.sql` |
| Q25 | Which products have the highest freight-to-price ratio? | `03_product_analytics.sql` |
| Q26 | How does product weight correlate with review scores? | `03_product_analytics.sql` |
| Q27 | Which categories frequently appear together in multi-category orders? | `03_product_analytics.sql` |
| Q28 | What is the month-over-month growth by category? | `03_product_analytics.sql` |

---

## Seller Analytics (Q29–Q35)

| # | Business Question | SQL File |
|---|------------------|----------|
| Q29 | Who are the top 20 sellers by revenue? | `04_seller_analytics.sql` |
| Q30 | What is the seller performance scorecard (orders, revenue, delivery, reviews)? | `04_seller_analytics.sql` |
| Q31 | What is the seller fulfillment rate (on-time vs. late shipments)? | `04_seller_analytics.sql` |
| Q32 | How concentrated is revenue among sellers (Pareto)? | `04_seller_analytics.sql` |
| Q33 | What is the monthly active seller trend? | `04_seller_analytics.sql` |
| Q34 | Which sellers have churned (inactive >90 days)? | `04_seller_analytics.sql` |
| Q35 | How is seller revenue distributed by state? | `04_seller_analytics.sql` |

---

## Payment Analytics (Q36–Q41)

| # | Business Question | SQL File |
|---|------------------|----------|
| Q36 | What is the payment method distribution and revenue share? | `05_payment_analytics.sql` |
| Q37 | How do installment counts affect average payment value? | `05_payment_analytics.sql` |
| Q38 | What is the purchase-to-approval delay by payment type? | `05_payment_analytics.sql` |
| Q39 | What is the monthly payment trend by type? | `05_payment_analytics.sql` |
| Q40 | What is the impact of vouchers on order value and reviews? | `05_payment_analytics.sql` |
| Q41 | How many orders use multiple payment methods? | `05_payment_analytics.sql` |

---

## Review Analytics (Q42–Q46)

| # | Business Question | SQL File |
|---|------------------|----------|
| Q42 | What is the review score distribution? | `06_review_analytics.sql` |
| Q43 | What is the average review score by product category? | `06_review_analytics.sql` |
| Q44 | What is the review response time trend? | `06_review_analytics.sql` |
| Q45 | How does delivery performance correlate with review scores? | `06_review_analytics.sql` |
| Q46 | What is the monthly review score trend? | `06_review_analytics.sql` |

---

## Geographical Analytics (Q47–Q52)

| # | Business Question | SQL File |
|---|------------------|----------|
| Q47 | What is the revenue and order volume by state? | `07_geographical_analytics.sql` |
| Q48 | What are the top 20 cities by revenue? | `07_geographical_analytics.sql` |
| Q49 | How do cross-state shipments compare to intra-state? | `07_geographical_analytics.sql` |
| Q50 | What is the delivery performance by state? | `07_geographical_analytics.sql` |
| Q51 | What are the top product categories in each state? | `07_geographical_analytics.sql` |
| Q52 | Which states are growing fastest (QoQ revenue growth)? | `07_geographical_analytics.sql` |

---

## Process Intelligence (PI-01 to PI-23)

| # | Business Question | SQL File |
|---|------------------|----------|
| PI-01 | What is the full order lifecycle duration breakdown? | `01_order_lifecycle.sql` |
| PI-02 | What are the aggregated lifecycle KPIs (avg, median, P95)? | `01_order_lifecycle.sql` |
| PI-03 | What does the order status funnel look like? | `01_order_lifecycle.sql` |
| PI-04 | How is the lifecycle trend changing month-over-month? | `01_order_lifecycle.sql` |
| PI-05 | What is the SLA compliance with severity classification? | `02_delivery_performance.sql` |
| PI-06 | What is the root cause of late deliveries (which stage)? | `02_delivery_performance.sql` |
| PI-07 | What is the gap between estimated and actual delivery? | `02_delivery_performance.sql` |
| PI-08 | What is the SLA compliance by state? | `02_delivery_performance.sql` |
| PI-09 | What is the delivery time distribution? | `02_delivery_performance.sql` |
| PI-10 | Which lifecycle stage is the biggest bottleneck? | `03_bottleneck_analysis.sql` |
| PI-11 | For each order, what is the bottleneck stage? | `03_bottleneck_analysis.sql` |
| PI-12 | How are bottlenecks trending over time? | `03_bottleneck_analysis.sql` |
| PI-13 | How do bottlenecks impact customer satisfaction? | `03_bottleneck_analysis.sql` |
| PI-14 | Does the day of the week affect waiting times? | `03_bottleneck_analysis.sql` |
| PI-15 | How long does payment approval take by payment method? | `04_payment_process.sql` |
| PI-16 | Do more installments lead to slower delivery? | `04_payment_process.sql` |
| PI-17 | What is the monthly payment processing efficiency trend? | `04_payment_process.sql` |
| PI-18 | How does boleto compare to credit card in the full process? | `04_payment_process.sql` |
| PI-19 | What are the customer journey touchpoints per order? | `05_customer_journey.sql` |
| PI-20 | What is the repeat purchase behaviour distribution? | `05_customer_journey.sql` |
| PI-21 | What is the average time between repeat purchases? | `05_customer_journey.sql` |
| PI-22 | Which customers are at risk of churning? | `05_customer_journey.sql` |
| PI-23 | How do review scores evolve across a customer's orders? | `05_customer_journey.sql` |

---

## SQL Techniques Used

| Technique | Queries Using It |
|-----------|-----------------|
| JOIN (INNER, LEFT) | All queries |
| CTE (WITH) | Q2, Q3, Q5, Q8, Q11, Q12, Q14–Q20, Q23–Q24, Q27–Q28, Q32–Q34, Q40–Q41, PI-01–PI-23 |
| Window Functions | Q2, Q3, Q5, Q7, Q8, Q11, Q14, Q16, Q20, Q22–Q23, Q28–Q29, Q33, Q39, Q42, Q46, PI-04, PI-11, PI-20–PI-23 |
| RANK / DENSE_RANK / ROW_NUMBER | Q4, Q7, Q13, Q21–Q22, Q29, Q48, Q51, PI-08 |
| LAG / LEAD | Q2, Q10, Q28, Q33, Q46, PI-04, PI-17, PI-20–PI-21 |
| CASE | Q6, Q8–Q9, Q14, Q19–Q20, Q25–Q26, Q37, Q41, Q45, PI-01–PI-23 |
| NTILE | Q8, Q11, Q32 |
| PERCENTILE_CONT | Q17, Q38, Q44, Q50, PI-02, PI-10, PI-15, PI-21 |
| Subquery | Q4, Q5, Q24, Q34, Q49, PI-03 |
| COUNT FILTER | Q30–Q31, Q45, Q50, PI-05–PI-06, PI-08, PI-12–PI-18 |
