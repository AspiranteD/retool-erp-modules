# Module Guide

A detailed guide for each Retool dashboard module, covering purpose, key queries, and usage patterns.

---

## 1. Inventory Module

### Inventory Overview
**Query**: `sql/inventory/items_overview.sql`

Primary dashboard for browsing all physical items. Combines item data with listing status, engagement metrics, and enrichment progress in a single searchable view.

**Key features:**
- Full-text search across LPN, ASIN, and description
- Filter by availability status and batch code
- Color-coded enrichment status (Complete / Partial / Pending)
- Paginated results with configurable page size

**Retool components:**
- Table with custom column renderers (status badges, currency formatting)
- Filter bar with select inputs for batch and availability
- Search input with debounced query trigger

### Batch Analysis
**Query**: `sql/inventory/items_by_truckload.sql`

Analyzes inventory at the truckload/batch level. Calculates ROI, sell-through rates, and cost-per-item for each batch.

**Key metrics:**
- ROI percentage per batch
- Sell-through rate
- Revenue vs. cost comparison
- Available vs. sold breakdown

### Enrichment Pipeline
**Query**: `sql/inventory/items_needing_enrichment.sql`
**Action**: `js/actions/trigger_enrichment.js`

Identifies items missing AI-generated data and allows batch triggering of the enrichment process.

**Workflow:**
1. Filter by enrichment type (description, category, price)
2. Select items needing enrichment
3. Trigger batch enrichment via API
4. Monitor progress via `enrichment_progress.sql`

### Stock Valuation
**Query**: `sql/inventory/stock_valuation.sql`

Calculates total inventory value using multiple valuation methods (cost, retail, AI-suggested, listed price, conservative minimum).

**Use cases:**
- Financial reporting and P&L preparation
- Insurance valuation
- Identifying high-value and low-value inventory segments

---

## 2. Orders Module

### Order Management
**Query**: `sql/orders/active_orders.sql`
**Supporting**: `sql/orders/orders_by_status.sql`

Central hub for managing active orders. Shows urgency levels based on time since order placement.

**Key features:**
- Urgency color coding (CRITICAL > 48h, WARNING > 24h)
- Platform and status filtering
- Quick access to buyer details and tracking info
- Status summary cards at the top of the dashboard

### Shipping Queue
**Query**: `sql/orders/pending_shipments.sql`
**Action**: `js/actions/mark_shipped.js`

Prioritized queue of orders needing shipment. Supports bulk shipping actions with tracking numbers.

**Workflow:**
1. Review queue sorted by urgency
2. Print shipping labels (external system)
3. Enter tracking numbers (single or bulk CSV)
4. Mark as shipped → updates order status and notifies buyer

### Order Timeline
**Query**: `sql/orders/order_timeline.sql`

Detailed lifecycle view for individual orders, showing every state transition with timestamps and time between steps.

**Access:** Opened as a modal from the Order Management table when clicking an order row.

---

## 3. Sales Module

### Revenue Dashboard
**Query**: `sql/sales/daily_revenue.sql`

Daily revenue tracking with 7-day and 30-day rolling averages, cumulative totals, and day-over-day growth.

**Retool components:**
- Line chart: daily revenue + rolling averages
- Stat cards: today's revenue, 7d average, 30d total
- Platform toggle for filtered view

### Financial Overview
**Query**: `sql/sales/monthly_summary.sql`
**Supporting**: `sql/inventory/stock_valuation.sql`

Monthly P&L with full cost breakdown (COGS, platform fees, shipping) and year-to-date running totals.

**Key metrics:**
- Net profit margin per month
- YTD revenue and profit
- Month-over-month growth percentage
- Cost breakdown by category

### Margin Analysis
**Query**: `sql/sales/margin_analysis.sql`
**Transformer**: `js/transformers/calculate_margins.js`

Deep-dive into profit margins with grouping by item, batch, platform, or condition.

**Features:**
- Margin distribution histogram
- Filter by margin range (min/max percentage)
- Color-coded margin labels (High > 30%, Medium 10–30%, Low < 10%)

### Platform Comparison
**Query**: `sql/sales/platform_comparison.sql`

Side-by-side comparison of all selling platforms across revenue, fees, completion rates, and engagement metrics.

---

## 4. Operations Module

### Listing Performance
**Query**: `sql/operations/listings_performance.sql`

Tracks engagement metrics (views, favorites, conversations) per listing with performance quartile ranking.

**Features:**
- Views-per-day velocity metric
- Favorite rate and conversation rate calculations
- Performance tier labels (TOP 25%, ABOVE AVG, etc.)
- Sortable by multiple engagement metrics

### Scraping Pipeline
**Query**: `sql/operations/scraping_status.sql`

Monitors the Amazon data scraping pipeline: which items need scraping, which have errors, and recommended retry actions.

**Status flow:** `PENDING → IN_PROGRESS → COMPLETE / ERROR → RETRY_NEEDED → MANUAL_REVIEW`

### Enrichment Dashboard
**Query**: `sql/operations/enrichment_progress.sql`
**Action**: `js/actions/trigger_enrichment.js`

Progress tracking for the AI enrichment pipeline. Shows completion percentages per batch for each enrichment type.

**Retool components:**
- Progress bars per batch
- Batch-level completion percentage
- Pipeline status indicators (NOT_STARTED / IN_PROGRESS / COMPLETE)

### Account Health
**Query**: `sql/operations/account_health.sql`

Monitors platform account health indicators: ban rates, cancellation rates, shipping SLA compliance.

**Alert thresholds:**
- AT_RISK: ban rate > 10% or cancellation rate > 15%
- WARNING: any banned listings or avg ship time > 48h
- HEALTHY: all metrics within acceptable ranges

---

## 5. Analytics Module

### Conversion Funnel
**Query**: `sql/analytics/conversion_funnel.sql`

Full conversion funnel analysis from listing to sale: listed → viewed → favorited → messaged → sold.

**Features:**
- Funnel visualization per platform and category
- Step-by-step conversion rates
- Category ranking by overall conversion rate

### Sales Velocity
**Query**: `sql/analytics/time_to_sell.sql`

Analyzes how quickly items sell, segmented by category, price range, condition, and platform.

**Velocity labels:**
- FAST_MOVER: ≤ 3 days
- NORMAL: 4–7 days
- SLOW: 8–14 days
- VERY_SLOW: 15–30 days
- STALE: > 30 days

### Category Insights
**Query**: `sql/analytics/category_performance.sql`

Comprehensive category analysis with composite scoring based on revenue, sell-through rate, and velocity.

**Category tiers:**
- STAR: high revenue + high sell-through
- HIGH_DEMAND: high sell-through regardless of revenue
- HIGH_VALUE: high revenue per item
- SLOW_MOVER: low velocity
- STANDARD: baseline performance

### Pricing Optimizer
**Query**: `sql/analytics/price_optimization.sql`
**Action**: `js/actions/bulk_price_update.js`
**Validator**: `js/validators/price_validator.js`

AI-assisted price optimization with three strategies (aggressive, conservative, dynamic) and bulk update capabilities.

**Workflow:**
1. Select pricing strategy
2. Review suggested prices vs. current prices
3. Validate with price_validator constraints
4. Select items to update
5. Execute bulk price update via API

---

## Shared Components

### Transformers (used across modules)

| Transformer | Used By | Purpose |
|-------------|---------|---------|
| `format_currency.js` | All modules | EUR/USD formatting with compact notation |
| `status_badges.js` | Inventory, Orders, Operations | Color-coded status labels |
| `calculate_margins.js` | Sales, Analytics | Margin calculation with fees |
| `date_helpers.js` | All modules | Relative time, business days, formatting |
| `csv_export.js` | All modules | UTF-8 CSV export with Excel BOM |

### Validators (used in forms)

| Validator | Used By | Purpose |
|-----------|---------|---------|
| `lpn_validator.js` | Inventory forms | LPN format validation |
| `price_validator.js` | Pricing, Listing forms | Price range and margin validation |
