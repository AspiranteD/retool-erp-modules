# Architecture

## Overview

The Retool ERP system is a set of interconnected dashboards that provide real-time visibility into a multi-platform resale operation. All modules connect to a single PostgreSQL database and share a common data model centered around physical items (LPN-based tracking).

## Data Flow

```
┌─────────────────────────────────────────────────────────────────────┐
│                        DATA SOURCES                                 │
│                                                                     │
│  Amazon Manifests ──► physical_item ◄── Scraping Pipeline           │
│  (CSV import)         (LPN-based)       (ASIN → price/description)  │
│                            │                                        │
│                            ▼                                        │
│                       truckloads                                    │
│                    (batch tracking)                                  │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│                     POSTGRESQL DATABASE                              │
│                                                                     │
│  ┌──────────────┐  ┌──────────┐  ┌────────┐  ┌──────────────────┐  │
│  │ physical_item│  │ listing  │  │ orders │  │   truckloads     │  │
│  │              │──│          │──│        │  │                  │  │
│  │ lpn (PK)     │  │ lpn (FK) │  │lpn (FK)│  │ id_a2z (PK)     │  │
│  │ asin         │  │ platform │  │platform│  │ manifest_date    │  │
│  │ condition    │  │ title    │  │ status │  │ total_cost       │  │
│  │ scraped_price│  │sale_price│  │ buyer  │  │                  │  │
│  │ ai_*         │  │ views    │  │tracking│  │                  │  │
│  └──────────────┘  └──────────┘  └────────┘  └──────────────────┘  │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│                      RETOOL MODULES                                  │
│                                                                     │
│  ┌─────────────┐  ┌─────────────┐  ┌──────────────┐                │
│  │  Inventory   │  │   Orders    │  │    Sales     │                │
│  │  Overview    │  │  Management │  │  Analytics   │                │
│  │  Batch View  │  │  Ship Queue │  │  Margins     │                │
│  │  Enrichment  │  │  Timeline   │  │  Platforms   │                │
│  │  Valuation   │  │  Status     │  │  Revenue     │                │
│  └─────────────┘  └─────────────┘  └──────────────┘                │
│                                                                     │
│  ┌──────────────┐  ┌──────────────┐                                 │
│  │  Operations   │  │  Analytics   │                                │
│  │  Listings     │  │  Funnel      │                                │
│  │  Scraping     │  │  Velocity    │                                │
│  │  Enrichment   │  │  Categories  │                                │
│  │  Acct Health  │  │  Pricing     │                                │
│  └──────────────┘  └──────────────┘                                 │
└─────────────────────────────────────────────────────────────────────┘
```

## Module Dependency Map

Modules share queries and transformers through Retool's resource system:

```
Inventory Overview ─────────┐
     │                      │
     ├── items_overview.sql │
     ├── format_currency.js │
     ├── status_badges.js   ├──► Shared: date_helpers.js
     └── date_helpers.js    │           csv_export.js
                            │           format_currency.js
Order Management ───────────┤
     │                      │
     ├── active_orders.sql  │
     ├── pending_shipments  │
     ├── mark_shipped.js    │
     └── status_badges.js   │
                            │
Sales Analytics ────────────┤
     │                      │
     ├── daily_revenue.sql  │
     ├── monthly_summary    │
     ├── calculate_margins  │
     └── format_currency.js │
                            │
Pricing Optimizer ──────────┘
     │
     ├── price_optimization.sql
     ├── bulk_price_update.js
     └── price_validator.js
```

## Database Schema

The system relies on four core tables:

| Table | Primary Key | Purpose |
|-------|-------------|---------|
| `physical_item` | `lpn` | Physical inventory items from Amazon truckload manifests |
| `listing` | `id` (+ `lpn` FK) | Marketplace listings on Wallapop, eBay, Vinted, etc. |
| `orders` | `id` (+ `lpn` FK) | Sales orders across all platforms |
| `truckloads` | `id` (+ `id_a2z`) | Batch/truckload metadata and acquisition costs |

Key relationships:
- **physical_item → listing**: One item can have multiple listings (one per platform)
- **physical_item → orders**: One item produces one order when sold
- **physical_item → truckloads**: Many items belong to one truckload batch

## Refresh Intervals and Caching

| Module | Refresh Strategy | Interval | Rationale |
|--------|-----------------|----------|-----------|
| Inventory Overview | Auto-refresh | 5 min | Balance between freshness and DB load |
| Active Orders | Auto-refresh | 2 min | Time-sensitive; buyers expect fast response |
| Shipping Queue | Auto-refresh | 2 min | SLA compliance requires near-real-time |
| Daily Revenue | On-demand + cache | 15 min | Aggregation query is expensive |
| Monthly Summary | On-demand | — | Accessed infrequently, always fresh |
| Listings Performance | Auto-refresh | 10 min | Views/favorites update slowly |
| Enrichment Progress | Auto-refresh | 5 min | Monitor pipeline progress |
| Price Optimization | On-demand | — | Computationally heavy, run manually |
| Conversion Funnel | On-demand + cache | 30 min | Historical data, rarely changes |

### Caching Strategy

- **Query-level caching**: Retool's built-in query caching (TTL per query) for expensive aggregations
- **Prepared statements**: All queries use parameterized variables (`{{ }}`) which PostgreSQL caches execution plans for
- **Materialized views**: Consider for `category_performance` and `conversion_funnel` if dataset grows beyond 100K items

## Security

- All database connections use Retool's encrypted resource credentials (never exposed in queries)
- Row-level access is managed through Retool's permission groups
- API actions (`bulk_price_update`, `mark_shipped`) authenticate via the backend API, not directly to the database
- Retool template variables are parameterized by Retool's query engine, preventing SQL injection
