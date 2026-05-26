# Retool ERP Modules

[![Retool](https://img.shields.io/badge/Built_with-Retool-3D3D3D?logo=retool&logoColor=white)](https://retool.com)
[![PostgreSQL](https://img.shields.io/badge/Database-PostgreSQL-4169E1?logo=postgresql&logoColor=white)](https://www.postgresql.org)
[![JavaScript](https://img.shields.io/badge/Transformers-JavaScript-F7DF1E?logo=javascript&logoColor=black)](https://developer.mozilla.org/en-US/docs/Web/JavaScript)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Internal ERP dashboards for a multi-platform resale operation. Covers the full business lifecycle — from receiving Amazon truckload manifests through listing on multiple marketplaces to fulfillment and financial analytics. The system includes **20+ SQL queries**, **8 JavaScript transformers/actions**, and manages inventory, orders, sales analytics, and operations monitoring.

> **Note:** This repository contains the SQL queries, JavaScript transformers, and documentation that power Retool dashboards. Since Retool is a low-code platform, the visual components (tables, charts, forms) are configured within Retool's UI and are not represented as code here.

---

## Dashboard Screenshots

| Module | Description |
|--------|-------------|
| **Inventory Overview** | Searchable table of all items with LPN tracking, listing status badges, enrichment progress indicators, and batch filtering. Cards at the top show total items, available stock, and items needing enrichment. |
| **Order Management** | Active orders sorted by urgency with color-coded SLA indicators. Status breakdown cards (pending, confirmed, shipped) and one-click access to shipping queue. |
| **Revenue Dashboard** | Daily revenue line chart with 7-day and 30-day rolling averages overlaid. Platform toggle for filtering. Stat cards showing today's revenue, MTD total, and growth percentage. |
| **Margin Analysis** | Margin distribution histogram with drill-down by batch, platform, or category. Color-coded margin labels and detailed cost breakdown per item. |
| **Pricing Optimizer** | Side-by-side current vs. suggested prices with confidence indicators. Strategy selector (aggressive, conservative, dynamic) and bulk update actions. |
| **Conversion Funnel** | Funnel visualization showing listed → viewed → favorited → messaged → sold flow, segmented by platform and category. |

---

## Module Overview

| Module | Queries | Transformers | Purpose |
|--------|---------|-------------|---------|
| **Inventory** | 4 | 2 | Item tracking, batch analysis, enrichment pipeline, stock valuation |
| **Orders** | 4 | 2 | Order management, shipping queue, status tracking, order lifecycle |
| **Sales** | 4 | 2 | Revenue analysis, monthly P&L, margins, platform comparison |
| **Operations** | 4 | 1 | Listing performance, scraping pipeline, enrichment progress, account health |
| **Analytics** | 4 | 1 | Conversion funnel, sales velocity, category insights, price optimization |

---

## Key Metrics Tracked

- **Inventory**: Total items, availability rate, enrichment completion, stock valuation (multi-method)
- **Orders**: Active orders, SLA compliance (ship within 48h), order lifecycle duration
- **Revenue**: Daily/monthly revenue, rolling averages, YTD totals, MoM growth
- **Margins**: Gross margin per item/batch/platform, ROI per truckload, cost breakdown
- **Engagement**: Views, favorites, conversations per listing, conversion rates
- **Velocity**: Average days to sell by category/price range, sell-through rates
- **Health**: Platform ban rates, cancellation rates, shipping SLA adherence

---

## Repository Structure

```
retool-erp-modules/
├── sql/
│   ├── inventory/          # 4 queries: overview, batch, enrichment, valuation
│   ├── orders/             # 4 queries: active, status, shipments, timeline
│   ├── sales/              # 4 queries: revenue, monthly P&L, margins, platforms
│   ├── operations/         # 4 queries: listings, scraping, enrichment, health
│   └── analytics/          # 4 queries: funnel, velocity, categories, pricing
├── js/
│   ├── transformers/       # 5 transformers: currency, badges, margins, dates, CSV
│   ├── actions/            # 3 actions: bulk pricing, shipping, enrichment
│   └── validators/         # 2 validators: LPN format, price rules
├── docs/
│   ├── architecture.md     # System architecture and data flow
│   └── module_guide.md     # Detailed guide per dashboard module
├── .gitignore
└── README.md
```

---

## SQL Highlights

The queries make extensive use of PostgreSQL features:

- **CTEs** for multi-step aggregations and readable query composition
- **Window functions** (`ROW_NUMBER`, `RANK`, `NTILE`, `LAG`, running `SUM`) for rankings, trends, and comparisons
- **`FILTER (WHERE ...)`** clauses for conditional aggregation without `CASE` nesting
- **`PERCENTILE_CONT`** for median calculations in valuation and velocity analysis
- **Parameterized variables** (`{{ variable }}`) for Retool's template engine
- **`CASE` expressions** for status mapping and dynamic column behavior
- **Date arithmetic** with `INTERVAL`, `EXTRACT`, and `DATE_TRUNC` for time-based analysis

---

## JavaScript Highlights

Transformers and actions are designed for Retool's runtime:

- **`Intl.NumberFormat`** for locale-aware currency formatting (EUR/USD)
- **JSDoc** annotations for self-documenting code
- **Batch processing** with configurable chunk sizes for API calls
- **Error handling** with detailed result summaries (success/skipped/failed)
- **Excel-compatible CSV export** with UTF-8 BOM and proper escaping

---

## Design Decisions

### Why Retool?

1. **Speed of iteration**: Building dashboards with drag-and-drop components while writing custom SQL/JS where needed offers the best balance between flexibility and velocity for a small team.
2. **Direct database access**: Retool connects directly to PostgreSQL, eliminating the need for a separate API layer for read operations.
3. **Built-in permissions**: Retool's role-based access control handles user management without custom auth code.
4. **Cost-effective**: For internal tooling with <10 users, Retool's free tier covers the use case.

### Query Optimization Strategies

- **Pagination**: All list queries use `LIMIT/OFFSET` with configurable page sizes to avoid loading full tables.
- **Conditional filtering**: Filters use `{{ filter }} = 'all' OR column = {{ filter }}` pattern so a single query handles both filtered and unfiltered states.
- **Indexed columns**: Queries are designed around indexed columns (`lpn`, `id_a2z`, `platform`, `status`, `created_at`).
- **Aggregate pre-computation**: Heavy aggregations (monthly P&L, category performance) use CTEs to compute intermediate results once.

### Real-time vs. Batch Analytics

| Type | Queries | Refresh |
|------|---------|---------|
| **Real-time** | Active orders, shipping queue, account health | 2–5 min auto-refresh |
| **Near-real-time** | Inventory overview, enrichment progress | 5–10 min auto-refresh |
| **Batch** | Revenue, margins, funnel, velocity, pricing | On-demand with optional caching |

The split is intentional: operational queries (orders, shipping) need freshness for SLA compliance, while analytical queries (margins, funnel) can tolerate staleness to reduce database load.

---

## Related Repositories

| Repository | Description |
|------------|-------------|
| [reusalia-backend](https://github.com/AspiranteD/reusalia-backend) | FastAPI backend: REST API, scraping pipelines, AI enrichment |
| [inventory-management-system](https://github.com/AspiranteD/inventory-management-system) | React + TypeScript frontend for inventory management |

---

## License

MIT
