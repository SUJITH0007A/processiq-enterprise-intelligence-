# ProcessIQ — Power BI Report Design

Detailed specifications for all 10 report pages including layout, visuals, slicers, interactions, tooltips, drill-through, and bookmarks.

---

## Global Design System

| Element | Specification |
|---------|--------------|
| **Theme** | Custom dark theme — charcoal background (#1E1E2E), accent teal (#00D4AA), warning amber (#FFB347), error rose (#FF6B6B) |
| **Font** | Segoe UI (headings: Semibold, body: Regular) |
| **Card Style** | Rounded corners (8px), subtle shadow, semi-transparent fill |
| **Navigation** | Left sidebar with page icons + labels, active page highlighted in teal |
| **Slicers** | Top bar: Year, Quarter, Month, State — synced across all pages |

### Global Slicers (Sync Group)

| Slicer | Type | Table.Column | Pages |
|--------|------|-------------|-------|
| Year | Dropdown | Dim_Date[Year] | All |
| Quarter | Buttons | Dim_Date[QuarterLabel] | All |
| Month | Dropdown | Dim_Date[MonthName] | All |
| State | Dropdown | Dim_Customers[customer_state] | All |
| Order Status | Buttons | Fact_Orders[order_status] | 1, 2, 5 |

---

## Page 1 — Executive Dashboard

**Purpose**: High-level KPI overview for C-suite. Everything above the fold, no scrolling.

### KPI Cards (Top Row — 5 cards)

| Card | Measure | Format | Conditional Formatting |
|------|---------|--------|----------------------|
| Total Revenue | `[Total Revenue]` | $#,##0 | — |
| Total Orders | `[Total Orders]` | #,##0 | — |
| Avg Order Value | `[AOV]` | $#,##0.00 | — |
| SLA Compliance | `[SLA Compliance %]` | 0.0% | Green ≥95%, Amber ≥90%, Red <90% |
| Avg Review Score | `[Avg Review Score]` | 0.00 / 5 | Green ≥4.0, Amber ≥3.0, Red <3.0 |

### Visuals

| Position | Visual Type | Data | Notes |
|----------|------------|------|-------|
| Left 60% | Line Chart | X: Dim_Date[YearMonth], Y: [Total Revenue], Secondary Y: [Total Orders] | Dual axis |
| Right 40% top | Donut Chart | Values: [Total Revenue], Legend: Fact_OrderPayments[payment_type] | Payment method split |
| Right 40% bottom | Stacked Bar | Y: Dim_Customers[customer_state] (Top 10), X: [Total Revenue] | Horizontal bar |
| Bottom left | KPI Visual | Value: [Revenue MoM %], Trend: Dim_Date[YearMonth] | Arrow indicator |
| Bottom right | Card Grid | `[Total Customers]`, `[Late Delivery %]`, `[Cancellation Rate]` | Small multi-cards |

### Bookmarks
- **Revenue View**: Highlights revenue line chart
- **Operations View**: Swaps to SLA and delivery KPIs

---

## Page 2 — Sales Analytics

**Purpose**: Deep-dive into revenue trends, growth, and composition.

### Visuals

| Visual | Type | Config |
|--------|------|--------|
| Revenue Trend | Area Chart | X: YearMonth, Y: [Total Revenue], with [Revenue PM] as reference line |
| Revenue Growth | Clustered Bar | X: YearMonth, Y: [Revenue MoM %] |
| Revenue by Category | Treemap | Groups: Category, Size: [Product Revenue] |
| AOV Trend | Combo Chart | Columns: [Total Orders], Line: [AOV] |
| Top 10 Products | Table | Columns: Product ID, Category, [Product Revenue], [Units Sold], [Avg Review Score] |
| Running Revenue | Line | X: Date, Y: [Running Total Revenue] |

### Drill-Through
- Click any category → opens **Page 4 (Product Analytics)** filtered to that category

### Tooltips
- Hover on Revenue Trend data point → custom tooltip page showing: Revenue, Orders, AOV, Growth % for that month

---

## Page 3 — Customer Analytics

**Purpose**: Customer segmentation, lifetime value, and retention insights.

### Visuals

| Visual | Type | Config |
|--------|------|--------|
| RFM Segmentation | Scatter Plot | X: Frequency (F Score), Y: Monetary (M Score), Size: Recency, Color: Segment |
| Customer Distribution | Filled Map | Location: State, Color: [Total Customers] |
| New vs Returning | Stacked Area | X: YearMonth, Y: [New Customers] + [Returning Customers] |
| CLV Distribution | Histogram | Values: CLV buckets (from SQL view), Frequency |
| Customer Frequency | Donut | Values: Frequency bucket counts |
| Top 10 Customers | Table | customer_unique_id, State, [Total Orders], [Total Revenue], [Avg Review Score] |

### Drill-Through
- Click customer segment → opens filtered table of customers in that segment

---

## Page 4 — Product Analytics

**Purpose**: Product and category performance deep-dive.

### Visuals

| Visual | Type | Config |
|--------|------|--------|
| Category Performance | Matrix | Rows: Category, Values: [Product Revenue], [Units Sold], [Avg Unit Price], [Avg Review Score] |
| Top Products | Bar Chart | Y: Product ID (Top 15), X: [Units Sold] |
| Category Trend | Line | X: YearMonth, Y: [Product Revenue], Legend: Top 5 Categories |
| Freight Ratio | Scatter | X: [Product Revenue], Y: [Freight Ratio %], Size: [Units Sold] |
| Product Weight Analysis | Clustered Bar | X: Weight Category, Y: [Avg Review Score] |
| Category Growth | Waterfall | Categories: Top 10 categories, Y: [Revenue MoM %] |

---

## Page 5 — Delivery Analytics

**Purpose**: End-to-end delivery process performance.

### KPI Cards

| Card | Measure |
|------|---------|
| Avg Delivery Days | `[Avg Delivery Days]` |
| SLA Compliance | `[SLA Compliance %]` |
| Late Deliveries | `[Late Deliveries]` |
| Median Delivery Days | `[Median Delivery Days]` |

### Visuals

| Visual | Type | Config |
|--------|------|--------|
| Delivery Funnel | Funnel | Stages: Total → Approved → Shipped → Delivered |
| Delivery Time Distribution | Histogram | Values: delivery_days, Bins: 5-day buckets |
| SLA Trend | Line + Target | X: YearMonth, Y: [SLA Compliance %], Target line at 95% |
| Late Delivery Root Cause | Donut | Values from PI-06 query (Approval/Processing/Transit) |
| Delivery by State | Map | Color: [Avg Delivery Days], bubble size: [Total Orders] |
| SLA by State | Matrix | Rows: State, Values: [SLA Compliance %], [Avg Delivery Days], conditional formatting |

---

## Page 6 — Seller Analytics

**Purpose**: Seller performance benchmarking and management.

### Visuals

| Visual | Type | Config |
|--------|------|--------|
| Seller Scorecard | Table | seller_id, State, Orders, Revenue, [SLA %], [Avg Review Score], conditional format |
| Top Sellers | Bar | Y: Seller ID (Top 20), X: Revenue |
| Seller Fulfillment | Gauge | Value: [On-Time %], Target: 95% |
| Active Sellers Trend | Area | X: YearMonth, Y: [Active Sellers] |
| Seller Revenue Concentration | Pareto (Line + Bar) | Sorted by revenue, cumulative % line |
| Seller State Distribution | Filled Map | Location: seller_state, Size: seller count, Color: revenue |

### Drill-Through
- Click seller_id → drill-through page with seller-specific KPIs, order timeline, review scores

---

## Page 7 — Payment Analytics

**Purpose**: Payment method insights and processing efficiency.

### Visuals

| Visual | Type | Config |
|--------|------|--------|
| Payment Method Split | Donut | Legend: payment_type, Values: [Total Payments] |
| Payment Trend | Stacked Area | X: YearMonth, Y: [Total Payments], Legend: payment_type |
| Installment Analysis | Clustered Bar | X: installment bucket, Y: [Avg Payment Value] |
| Approval Time by Method | Bar + Error | Y: payment_type, X: [Avg Approval Hours], error bars for P95 |
| Multi-Payment Orders | Pie | Segments: Single / Two / Three+ methods |
| Voucher Impact | Comparison Cards | With Voucher vs Without: AOV, Review Score side-by-side |

---

## Page 8 — Review Analytics

**Purpose**: Customer satisfaction analysis and trends.

### Visuals

| Visual | Type | Config |
|--------|------|--------|
| Score Distribution | Bar | X: review_score (1-5), Y: count, colored by satisfaction_level |
| Monthly Score Trend | Line + Band | X: YearMonth, Y: [Avg Review Score], band: ±1 std dev |
| Score by Category | Heatmap (Matrix) | Rows: Category, Columns: Score (1-5), Values: count, conditional color |
| Delivery vs. Review | Scatter | X: [Avg Delivery Days], Y: [Avg Review Score], bubble: order count |
| Response Time Trend | Line | X: YearMonth, Y: [Avg Response Days] |
| NPS Proxy | KPI Card + Gauge | Value: [NPS Proxy], Gauge range: -100 to 100, color zones |

---

## Page 9 — Process Intelligence Dashboard

**Purpose**: Celonis-inspired process mining view. The flagship page.

### Visuals

| Visual | Type | Config |
|--------|------|--------|
| Process Flow | Sankey / Custom Visual | Stages: Purchase → Approved → Shipped → Delivered, with branch to Canceled |
| Bottleneck Indicator | 3-Gauge Set | Approval hours, Processing hours, Transit hours — highlight the largest |
| Cycle Time Trend | Line | X: YearMonth, Y: Avg Total Days, with stages stacked |
| Bottleneck Root Cause | 100% Stacked Bar | X: Month, Y: % of orders bottlenecked at each stage |
| Day-of-Week Analysis | Heatmap | X: Day of week, Y: [Avg Approval Hours] + [Avg Total Days] |
| SLA Performance | KPI Card | [SLA Compliance %] with sparkline, conditional arrow |
| Late Delivery Impact | Scatter | X: Days Late, Y: Review Score, color: delivery_status |

### Bookmarks
- **Overview**: Shows KPI cards + flow diagram
- **Deep Dive**: Shows bottleneck analysis + trend charts

---

## Page 10 — Executive Insights

**Purpose**: Narrative-driven page with key takeaways and recommendations.

### Visuals

| Visual | Type | Config |
|--------|------|--------|
| Key Metrics Summary | Multi-row Card | Revenue, Orders, Customers, SLA, Avg Score — with MoM indicators |
| Top Findings | Text Box (Rich Text) | Bullet-pointed insights auto-derived from KPIs |
| Revenue Forecast | Line + Forecast | X: Date, Y: [Total Revenue], Power BI built-in forecast |
| Action Items Matrix | Table | Area, Issue, Impact, Recommendation |
| Performance Scorecard | Matrix | Rows: Domain (Sales/Delivery/Satisfaction), Cols: Current, Previous, Target, Status icons |

---

## Navigation Design

```
┌──────────────────────────────────────────────┐
│ [Logo]  ProcessIQ                            │
│                                              │
│  📊  Executive Dashboard                     │
│  💰  Sales Analytics                         │
│  👥  Customer Analytics                      │
│  📦  Product Analytics                       │
│  🚚  Delivery Analytics                      │
│  🏪  Seller Analytics                        │
│  💳  Payment Analytics                       │
│  ⭐  Review Analytics                        │
│  ⚙️  Process Intelligence                    │
│  📋  Executive Insights                      │
│                                              │
│  ─────────────────                           │
│  🔖  Bookmarks                               │
│  ❓  Help                                    │
└──────────────────────────────────────────────┘
```

### Implementation Notes

1. Create **Buttons** (Shape type) for each page link
2. Assign **Page Navigation** action to each button
3. Use **Selection Pane** to manage visibility states for bookmarks
4. Create a **Tooltip Page** (hidden, sized 320×240px) for hover-over details
5. Set up **Drill-Through** pages as hidden pages with back buttons
