# ProcessIQ — Power Query Transformations

Complete Power Query M code for connecting to PostgreSQL and shaping each table for the star schema data model.

---

## Connection Parameters

Create a **Parameter Group** in Power BI for reusable connection settings:

```m
// Parameter: DB_Server
"localhost" meta [IsParameterQuery=true, Type="Text", IsParameterQueryRequired=true]

// Parameter: DB_Name
"processiq" meta [IsParameterQuery=true, Type="Text", IsParameterQueryRequired=true]
```

---

## Dim_Date — Calendar Table (Generated)

```m
let
    StartDate = #date(2016, 1, 1),
    EndDate = #date(2018, 12, 31),
    DayCount = Duration.Days(EndDate - StartDate) + 1,
    DateList = List.Dates(StartDate, DayCount, #duration(1, 0, 0, 0)),
    ToTable = Table.FromList(DateList, Splitter.SplitByNothing(), {"Date"}, null, ExtraValues.Error),
    ChangedType = Table.TransformColumnTypes(ToTable, {{"Date", type date}}),

    AddYear = Table.AddColumn(ChangedType, "Year", each Date.Year([Date]), Int64.Type),
    AddQuarter = Table.AddColumn(AddYear, "Quarter", each Date.QuarterOfYear([Date]), Int64.Type),
    AddMonthNum = Table.AddColumn(AddQuarter, "MonthNumber", each Date.Month([Date]), Int64.Type),
    AddMonthName = Table.AddColumn(AddMonthNum, "MonthName", each Date.MonthName([Date]), type text),
    AddWeekNum = Table.AddColumn(AddMonthName, "WeekNumber", each Date.WeekOfYear([Date]), Int64.Type),
    AddDayOfWeek = Table.AddColumn(AddWeekNum, "DayOfWeek", each Date.DayOfWeek([Date], Day.Monday) + 1, Int64.Type),
    AddDayName = Table.AddColumn(AddDayOfWeek, "DayName", each Date.DayOfWeekName([Date]), type text),
    AddIsWeekend = Table.AddColumn(AddDayName, "IsWeekend", each Date.DayOfWeek([Date], Day.Monday) >= 5, type logical),
    AddYearMonth = Table.AddColumn(AddIsWeekend, "YearMonth",
        each Text.From(Date.Year([Date])) & "-" & Text.PadStart(Text.From(Date.Month([Date])), 2, "0"),
        type text),
    AddDateKey = Table.AddColumn(AddYearMonth, "DateKey",
        each Date.Year([Date]) * 10000 + Date.Month([Date]) * 100 + Date.Day([Date]),
        Int64.Type),
    AddQuarterLabel = Table.AddColumn(AddDateKey, "QuarterLabel",
        each "Q" & Text.From(Date.QuarterOfYear([Date])) & " " & Text.From(Date.Year([Date])),
        type text)
in
    AddQuarterLabel
```

---

## Fact_Orders

```m
let
    Source = PostgreSQL.Database(DB_Server, DB_Name),
    analytics_orders = Source{[Schema="analytics", Item="orders"]}[Data],

    // Remove unnecessary columns
    RemovedCols = Table.RemoveColumns(analytics_orders, {}),

    // Set types explicitly
    TypedTable = Table.TransformColumnTypes(RemovedCols, {
        {"order_id", type text},
        {"customer_id", type text},
        {"order_status", type text},
        {"order_purchase_timestamp", type datetime},
        {"order_approved_at", type datetime},
        {"order_delivered_carrier_date", type datetime},
        {"order_delivered_customer_date", type datetime},
        {"order_estimated_delivery_date", type datetime}
    }),

    // Add date key for Dim_Date relationship
    AddDateKey = Table.AddColumn(TypedTable, "order_date_key",
        each Date.From([order_purchase_timestamp]), type date),

    // Add delivery duration (days)
    AddDeliveryDays = Table.AddColumn(AddDateKey, "delivery_days",
        each if [order_delivered_customer_date] <> null and [order_purchase_timestamp] <> null
             then Duration.TotalDays([order_delivered_customer_date] - [order_purchase_timestamp])
             else null,
        type number),

    // Add SLA flag
    AddSLAMet = Table.AddColumn(AddDeliveryDays, "sla_met",
        each if [order_delivered_customer_date] <> null and [order_estimated_delivery_date] <> null
             then [order_delivered_customer_date] <= [order_estimated_delivery_date]
             else null,
        type logical),

    // Add approval hours
    AddApprovalHours = Table.AddColumn(AddSLAMet, "approval_hours",
        each if [order_approved_at] <> null and [order_purchase_timestamp] <> null
             then Duration.TotalHours([order_approved_at] - [order_purchase_timestamp])
             else null,
        type number)
in
    AddApprovalHours
```

---

## Fact_OrderItems

```m
let
    Source = PostgreSQL.Database(DB_Server, DB_Name),
    analytics_order_items = Source{[Schema="analytics", Item="order_items"]}[Data],

    TypedTable = Table.TransformColumnTypes(analytics_order_items, {
        {"order_id", type text},
        {"order_item_id", Int64.Type},
        {"product_id", type text},
        {"seller_id", type text},
        {"shipping_limit_date", type datetime},
        {"price", Currency.Type},
        {"freight_value", Currency.Type}
    }),

    // Add total item value
    AddTotalValue = Table.AddColumn(TypedTable, "total_item_value",
        each [price] + [freight_value], Currency.Type)
in
    AddTotalValue
```

---

## Fact_OrderPayments

```m
let
    Source = PostgreSQL.Database(DB_Server, DB_Name),
    analytics_payments = Source{[Schema="analytics", Item="order_payments"]}[Data],

    TypedTable = Table.TransformColumnTypes(analytics_payments, {
        {"order_id", type text},
        {"payment_sequential", Int64.Type},
        {"payment_type", type text},
        {"payment_installments", Int64.Type},
        {"payment_value", Currency.Type}
    }),

    // Capitalize payment type for display
    CapitalizeType = Table.TransformColumns(TypedTable, {
        {"payment_type", each Text.Proper(Text.Replace(_, "_", " ")), type text}
    })
in
    CapitalizeType
```

---

## Fact_OrderReviews

```m
let
    Source = PostgreSQL.Database(DB_Server, DB_Name),
    analytics_reviews = Source{[Schema="analytics", Item="order_reviews"]}[Data],

    TypedTable = Table.TransformColumnTypes(analytics_reviews, {
        {"review_id", type text},
        {"order_id", type text},
        {"review_score", Int64.Type},
        {"review_comment_title", type text},
        {"review_comment_message", type text},
        {"review_creation_date", type datetime},
        {"review_answer_timestamp", type datetime}
    }),

    // Add response time in days
    AddResponseDays = Table.AddColumn(TypedTable, "response_days",
        each if [review_answer_timestamp] <> null and [review_creation_date] <> null
             then Duration.TotalDays([review_answer_timestamp] - [review_creation_date])
             else null,
        type number),

    // Add satisfaction level
    AddSatisfaction = Table.AddColumn(AddResponseDays, "satisfaction_level",
        each if [review_score] >= 4 then "Satisfied"
             else if [review_score] = 3 then "Neutral"
             else "Dissatisfied",
        type text)
in
    AddSatisfaction
```

---

## Dim_Customers

```m
let
    Source = PostgreSQL.Database(DB_Server, DB_Name),
    analytics_customers = Source{[Schema="analytics", Item="customers"]}[Data],

    TypedTable = Table.TransformColumnTypes(analytics_customers, {
        {"customer_id", type text},
        {"customer_unique_id", type text},
        {"customer_zip_code_prefix", type text},
        {"customer_city", type text},
        {"customer_state", type text}
    }),

    // Proper case city names
    ProperCity = Table.TransformColumns(TypedTable, {
        {"customer_city", Text.Proper, type text}
    })
in
    ProperCity
```

---

## Dim_Products

```m
let
    Source = PostgreSQL.Database(DB_Server, DB_Name),
    analytics_products = Source{[Schema="analytics", Item="products"]}[Data],

    TypedTable = Table.TransformColumnTypes(analytics_products, {
        {"product_id", type text},
        {"product_category_name", type text},
        {"product_name_length", Int64.Type},
        {"product_description_length", Int64.Type},
        {"product_photos_qty", Int64.Type},
        {"product_weight_g", Int64.Type},
        {"product_length_cm", Int64.Type},
        {"product_height_cm", Int64.Type},
        {"product_width_cm", Int64.Type}
    }),

    // Add weight category
    AddWeightCat = Table.AddColumn(TypedTable, "weight_category",
        each if [product_weight_g] = null then "Unknown"
             else if [product_weight_g] < 500 then "Light"
             else if [product_weight_g] < 2000 then "Medium"
             else if [product_weight_g] < 10000 then "Heavy"
             else "Very Heavy",
        type text)
in
    AddWeightCat
```

---

## Dim_Sellers

```m
let
    Source = PostgreSQL.Database(DB_Server, DB_Name),
    analytics_sellers = Source{[Schema="analytics", Item="sellers"]}[Data],

    TypedTable = Table.TransformColumnTypes(analytics_sellers, {
        {"seller_id", type text},
        {"seller_zip_code_prefix", type text},
        {"seller_city", type text},
        {"seller_state", type text}
    }),

    ProperCity = Table.TransformColumns(TypedTable, {
        {"seller_city", Text.Proper, type text}
    })
in
    ProperCity
```

---

## Dim_Categories

```m
let
    Source = PostgreSQL.Database(DB_Server, DB_Name),
    analytics_cats = Source{[Schema="analytics", Item="product_category_translation"]}[Data],

    TypedTable = Table.TransformColumnTypes(analytics_cats, {
        {"product_category_name", type text},
        {"product_category_name_english", type text}
    }),

    ProperEnglish = Table.TransformColumns(TypedTable, {
        {"product_category_name_english", each Text.Proper(Text.Replace(_, "_", " ")), type text}
    })
in
    ProperEnglish
```

---

## Dim_Geography (Aggregated)

```m
let
    Source = PostgreSQL.Database(DB_Server, DB_Name),
    analytics_geo = Source{[Schema="analytics", Item="geolocation"]}[Data],

    // Aggregate to one row per ZIP code (average lat/lng)
    Grouped = Table.Group(analytics_geo, {"geolocation_zip_code_prefix", "geolocation_state"}, {
        {"lat", each List.Average([geolocation_lat]), type number},
        {"lng", each List.Average([geolocation_lng]), type number},
        {"city", each List.First([geolocation_city]), type text}
    }),

    Renamed = Table.RenameColumns(Grouped, {
        {"geolocation_zip_code_prefix", "zip_code_prefix"},
        {"geolocation_state", "state"}
    }),

    ProperCity = Table.TransformColumns(Renamed, {
        {"city", Text.Proper, type text}
    })
in
    ProperCity
```
