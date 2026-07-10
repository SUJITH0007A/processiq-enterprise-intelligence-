# ProcessIQ — DAX Measures

All measures are stored in a disconnected `_Measures` table organized by **Display Folders** matching the report pages.

---

## Core / Revenue Measures

```dax
// Total Revenue (product + freight)
Total Revenue =
SUMX(
    Fact_OrderItems,
    Fact_OrderItems[price] + Fact_OrderItems[freight_value]
)

// Product Revenue (excluding freight)
Product Revenue =
SUM(Fact_OrderItems[price])

// Freight Revenue
Freight Revenue =
SUM(Fact_OrderItems[freight_value])

// Total Orders
Total Orders =
DISTINCTCOUNT(Fact_Orders[order_id])

// Average Order Value
AOV =
DIVIDE([Total Revenue], [Total Orders], 0)

// Total Customers
Total Customers =
DISTINCTCOUNT(Dim_Customers[customer_unique_id])

// Revenue per Customer
Revenue per Customer =
DIVIDE([Total Revenue], [Total Customers], 0)
```

---

## Time Intelligence Measures

```dax
// Revenue Previous Month
Revenue PM =
CALCULATE([Total Revenue], DATEADD(Dim_Date[Date], -1, MONTH))

// Revenue Month-over-Month Growth %
Revenue MoM % =
VAR CurrentRev = [Total Revenue]
VAR PrevRev = [Revenue PM]
RETURN DIVIDE(CurrentRev - PrevRev, PrevRev, 0)

// Revenue Previous Year
Revenue PY =
CALCULATE([Total Revenue], SAMEPERIODLASTYEAR(Dim_Date[Date]))

// Revenue Year-over-Year Growth %
Revenue YoY % =
VAR CurrentRev = [Total Revenue]
VAR PrevRev = [Revenue PY]
RETURN DIVIDE(CurrentRev - PrevRev, PrevRev, 0)

// Revenue YTD
Revenue YTD =
TOTALYTD([Total Revenue], Dim_Date[Date])

// Revenue MTD
Revenue MTD =
TOTALMTD([Total Revenue], Dim_Date[Date])

// Running Total Revenue
Running Total Revenue =
CALCULATE(
    [Total Revenue],
    FILTER(
        ALL(Dim_Date[Date]),
        Dim_Date[Date] <= MAX(Dim_Date[Date])
    )
)

// Orders Previous Month
Orders PM =
CALCULATE([Total Orders], DATEADD(Dim_Date[Date], -1, MONTH))

// Orders MoM Growth %
Orders MoM % =
DIVIDE([Total Orders] - [Orders PM], [Orders PM], 0)
```

---

## Customer Measures

```dax
// New Customers (first order in the current period)
New Customers =
VAR CurrentDates = VALUES(Dim_Date[Date])
VAR MinDate = MIN(Dim_Date[Date])
RETURN
COUNTROWS(
    FILTER(
        VALUES(Dim_Customers[customer_unique_id]),
        CALCULATE(MIN(Fact_Orders[order_purchase_timestamp])) >= MinDate
    )
)

// Returning Customers
Returning Customers =
[Total Customers] - [New Customers]

// Repeat Purchase Rate
Repeat Purchase Rate =
VAR CustomersMultipleOrders =
    COUNTROWS(
        FILTER(
            SUMMARIZE(Fact_Orders, Dim_Customers[customer_unique_id], "Orders", [Total Orders]),
            [Orders] > 1
        )
    )
RETURN DIVIDE(CustomersMultipleOrders, [Total Customers], 0)

// Average Review Score
Avg Review Score =
AVERAGE(Fact_OrderReviews[review_score])

// Customer Satisfaction (% scoring 4 or 5)
Customer Satisfaction % =
DIVIDE(
    COUNTROWS(FILTER(Fact_OrderReviews, Fact_OrderReviews[review_score] >= 4)),
    COUNTROWS(Fact_OrderReviews),
    0
)

// Negative Review %
Negative Review % =
DIVIDE(
    COUNTROWS(FILTER(Fact_OrderReviews, Fact_OrderReviews[review_score] <= 2)),
    COUNTROWS(Fact_OrderReviews),
    0
)
```

---

## Delivery & Process Intelligence Measures

```dax
// Average Delivery Days (Purchase → Customer)
Avg Delivery Days =
AVERAGE(Fact_Orders[delivery_days])

// SLA Compliance Rate
SLA Compliance % =
DIVIDE(
    COUNTROWS(FILTER(Fact_Orders, Fact_Orders[sla_met] = TRUE)),
    COUNTROWS(FILTER(Fact_Orders, Fact_Orders[sla_met] <> BLANK())),
    0
)

// Late Deliveries Count
Late Deliveries =
COUNTROWS(FILTER(Fact_Orders, Fact_Orders[sla_met] = FALSE))

// Late Delivery %
Late Delivery % =
DIVIDE(
    [Late Deliveries],
    COUNTROWS(FILTER(Fact_Orders, Fact_Orders[sla_met] <> BLANK())),
    0
)

// Average Approval Hours
Avg Approval Hours =
AVERAGE(Fact_Orders[approval_hours])

// On-Time Deliveries
On-Time Deliveries =
COUNTROWS(FILTER(Fact_Orders, Fact_Orders[sla_met] = TRUE))

// Delivered Orders
Delivered Orders =
CALCULATE([Total Orders], Fact_Orders[order_status] = "delivered")

// Canceled Orders
Canceled Orders =
CALCULATE([Total Orders], Fact_Orders[order_status] = "canceled")

// Cancellation Rate
Cancellation Rate =
DIVIDE([Canceled Orders], [Total Orders], 0)

// Order-to-Delivery Cycle Time (median via PERCENTILE.INC)
Median Delivery Days =
PERCENTILE.INC(Fact_Orders[delivery_days], 0.5)

// SLA Compliance PM (for trend comparison)
SLA Compliance PM =
CALCULATE([SLA Compliance %], DATEADD(Dim_Date[Date], -1, MONTH))

// SLA Trend (improvement indicator)
SLA Trend =
[SLA Compliance %] - [SLA Compliance PM]
```

---

## Seller Measures

```dax
// Total Sellers
Total Sellers =
DISTINCTCOUNT(Fact_OrderItems[seller_id])

// Active Sellers (at least 1 order in period)
Active Sellers =
CALCULATE(
    DISTINCTCOUNT(Fact_OrderItems[seller_id]),
    Fact_Orders[order_status] = "delivered"
)

// Avg Revenue per Seller
Revenue per Seller =
DIVIDE([Product Revenue], [Active Sellers], 0)

// Avg Items per Seller
Items per Seller =
DIVIDE(COUNTROWS(Fact_OrderItems), [Active Sellers], 0)

// Seller SLA Compliance
Seller SLA % =
VAR SellerContext = SELECTEDVALUE(Dim_Sellers[seller_id])
RETURN
IF(
    SellerContext <> BLANK(),
    CALCULATE([SLA Compliance %], FILTER(Fact_OrderItems, Fact_OrderItems[seller_id] = SellerContext)),
    [SLA Compliance %]
)
```

---

## Product Measures

```dax
// Total Units Sold
Units Sold =
COUNTROWS(Fact_OrderItems)

// Average Unit Price
Avg Unit Price =
AVERAGE(Fact_OrderItems[price])

// Total Products
Total Products =
DISTINCTCOUNT(Fact_OrderItems[product_id])

// Freight to Revenue Ratio
Freight Ratio % =
DIVIDE([Freight Revenue], [Product Revenue], 0)

// Category Revenue Rank
Category Revenue Rank =
IF(
    ISINSCOPE(Dim_Categories[product_category_name_english]),
    RANKX(ALL(Dim_Categories[product_category_name_english]), [Product Revenue], , DESC, Dense)
)
```

---

## Payment Measures

```dax
// Total Payment Value
Total Payments =
SUM(Fact_OrderPayments[payment_value])

// Average Payment Value
Avg Payment Value =
AVERAGE(Fact_OrderPayments[payment_value])

// Average Installments
Avg Installments =
AVERAGE(Fact_OrderPayments[payment_installments])

// Credit Card Share
Credit Card % =
DIVIDE(
    CALCULATE(SUM(Fact_OrderPayments[payment_value]), Fact_OrderPayments[payment_type] = "Credit Card"),
    [Total Payments],
    0
)

// Boleto Share
Boleto % =
DIVIDE(
    CALCULATE(SUM(Fact_OrderPayments[payment_value]), Fact_OrderPayments[payment_type] = "Boleto"),
    [Total Payments],
    0
)

// Payment Method Count per Order
Avg Payment Methods =
AVERAGEX(
    VALUES(Fact_OrderPayments[order_id]),
    CALCULATE(DISTINCTCOUNT(Fact_OrderPayments[payment_type]))
)
```

---

## Review Measures

```dax
// 5-Star Reviews
Five Star Reviews =
COUNTROWS(FILTER(Fact_OrderReviews, Fact_OrderReviews[review_score] = 5))

// 1-Star Reviews
One Star Reviews =
COUNTROWS(FILTER(Fact_OrderReviews, Fact_OrderReviews[review_score] = 1))

// Review Response Time (avg days)
Avg Response Days =
AVERAGE(Fact_OrderReviews[response_days])

// NPS Proxy (Promoters - Detractors / Total)
NPS Proxy =
VAR Promoters = COUNTROWS(FILTER(Fact_OrderReviews, Fact_OrderReviews[review_score] >= 4))
VAR Detractors = COUNTROWS(FILTER(Fact_OrderReviews, Fact_OrderReviews[review_score] <= 2))
VAR Total = COUNTROWS(Fact_OrderReviews)
RETURN DIVIDE(Promoters - Detractors, Total, 0) * 100

// Review Volume
Total Reviews =
COUNTROWS(Fact_OrderReviews)

// % Reviewed (orders with at least one review)
Review Rate =
DIVIDE(
    CALCULATE(DISTINCTCOUNT(Fact_OrderReviews[order_id])),
    [Total Orders],
    0
)
```

---

## KPI Formatting

| Measure | Format | Decimal Places |
|---------|--------|----------------|
| Total Revenue | $ #,##0 | 0 |
| AOV | $ #,##0.00 | 2 |
| Revenue MoM % | 0.0% | 1 |
| SLA Compliance % | 0.0% | 1 |
| Avg Delivery Days | #,##0.0 | 1 |
| Avg Review Score | 0.00 | 2 |
| NPS Proxy | +#,##0;-#,##0 | 0 |
