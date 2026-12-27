# Binance Trader Performance Analytics — dbt + DuckDB

Analytics engineering capstone: reconstructing per-trader performance for top Binance
futures traders from public leaderboard data — and verifying the result against the
metrics the data source publishes itself.

> **Status:** extract, seed, staging, intermediate and mart layers done.
> Verification and findings in progress.

## The brief

Copy-trading leaderboards rank traders by PnL. A single number hides a lot: how much of
the profit came from a handful of lucky trades, how deep the account went underwater,
how much of the "profit" was eaten by fees and funding.

The goal is to rebuild that picture from raw position data — hourly, per position, per
trader — and prove the numbers are right.

## Data source

- **Kopyon API** (Binance Smart Money leaderboard) — public trader rankings, closed
  position history, trader profiles, daily PnL / ROI / balance series.
  20 traders, all symbols, window **2026-01-01 → 2026-09-30**.
- **Binance public klines API** — hourly OHLCV for 8 symbols (BTC, ETH, SOL, AAVE, TWT,
  BNB, LTC, XRP, all USDT-quoted).

Both sources are public and the extraction is reproducible from a pinned date window.

**Snapshot taken: `2026-10-28T12:55:17Z`** — the moment the last successful extraction
ran. The source exposes trader profiles and open positions as live state, not history,
so those two seeds are cross-sectional and carry the timestamp in a `snapshot_at`
column. Windowed seeds carry no such column, by design.

## Scope decisions

### Open positions are a separate layer, not a join target

The source serves open positions from an endpoint that shares no key with position
history:

- **No identity.** History rows carry `positionId`; open-position rows do not — only
  symbol, side and entry price, so any link is a heuristic over a float.
- **Different grain.** A history row is a realised episode; an open row is a live
  remainder. A partially closed position exists in both, split across the two
  endpoints, so a join yields 1:1 rows that must be de-duplicated and a double-counted
  margin if summed naively.
- **Different time semantics.** History is filtered by close/update time inside the
  window; the snapshot is unwindowed and its response carries no timestamp at all.
  A time join is meaningless, identity is unreliable.
- **Tiny overlap.** 80 open rows across 20 traders, 3 of which intersect history, 13 in
  approved symbols.

Joining them would add an unverifiable step to a project whose whole value is
verification. The snapshot therefore stays a dated cross-sectional layer — margin load,
distance to liquidation, concentration, unrealised share — and is never mixed into
windowed facts.

Doing it properly requires scheduled snapshots plus an SCD2 over positions: an iteration
on top of the current window, not a missing piece.

### Approved symbols

Hourly mark-to-market needs candles, so it is restricted to an approved symbol list in
`seeds/symbols.csv`. Position-level analysis (PnL recomputation, trader metrics,
reconciliation) runs over every symbol regardless. Coverage of the approved list is
25.6% of positions and is reported alongside every MTM figure rather than hidden.

### Trader selection

Candidates come from the source's own PnL leaderboard, ordered by 90-day PnL
descending, with the 7-day and 30-day boards appended as fallback pools and
deduplicated. Names that are not ASCII-safe are dropped so the repo stays
readable. Each candidate is then extracted and kept only if it holds at least 50
closed positions inside the window; the scan stops at 20.

Two consequences worth stating:

- The ranking is a **90-day trailing** measure taken at snapshot time, while the
  window is nine months. A trader can rank high on the last quarter and still be
  deeply negative across the window — one accepted trader finishes at
  −309,616 USDT. The sample is biased toward end-of-window form, not toward
  window PnL.
- Ranking is by absolute PnL, not risk-adjusted return, so a high-leverage
  trader qualifies on size alone.

### Known data gaps

Two of twenty traders have a small gap (single-digit rows) where the upstream refuses to
serve specific records; this is reproducible and documented rather than patched over.
Two traders expose no orders at all.

Order history is retained upstream for roughly nine weeks and then rolls off, so the
orders seed covers September only. It is reference-only: no windowed fact depends on it.

Partially closed positions are approximated in the MTM layer — their surviving size is
marked from the hour of the partial close, inferred from `updated_at`, because the
broker sets `closed_at` only on full closure. One approved-symbol position is affected.

## Approach

    raw API + OHLCV  →  seeds / sources  →  staging  →  intermediate  →  marts

Staging is 1:1 with the raw layer (cast, rename, dedupe). Business logic lives in
intermediate. Marts hold the facts and dimensions.

A cross-symbol hourly close-price matrix (`int_close_h1`) lives in intermediate and is
shared by the MTM models, so the timeline and the price series have one definition.

Surrogate keys are generated in dbt with `dbt_utils.generate_surrogate_key`, not in
Python: the same `positionId` genuinely appears twice with opposite `side`, so the
broker id alone is not unique.

## Correctness

Four accounting formulas are reproduced exactly from raw position data:

| Metric | Formula |
| --- | --- |
| `gross_pnl` | `(close_price − entry_price) × closed_volume × sign(side)` |
| `net_pnl` | `gross_pnl − trading_fee + funding_pnl − liquidation_fee` |
| `margin` | `entry_price × closed_volume / leverage` |
| `roi` | `net_pnl / margin` |

`roi` reproduces from `net_pnl` and margin for single-close closed positions. For
partially closed ones the source computes it against a denominator it does not expose,
so those rows are excluded from the roi reconciliation rather than failed.

Recomputed values are reconciled against the source's own published daily PnL series
(one point per day per trader, cumulative and period-relative, so compared by
differencing). Matching an external system — not just being self-consistent — is the
point.

## Findings

Sample: 18 of 20 traders produced closed positions in the window; three of them
have fewer than three trades, so per-trade ratios on those are degenerate and
are called out where they matter.

- **Profit is carried by a thin tail.** The top 5% of a trader's trades produce a
  median 62% of their net PnL. For 5 of 18 traders the top 5% is profitable while
  the account as a whole is negative — the share drops below zero because the rest
  of the book loses more than the tail earns.
- **Most traders never recover their worst drawdown.** Of the 13 traders that had
  any drawdown at all, 8 finished with a recovery factor below 1 and the median is
  0.65. Six traders closed the window net negative. Five never had a drawdown, all
  of them on small samples.
- **Costs take a median 16% of gross profit.** Fees plus funding eat a median 16%
  of gross profit, and one trader's costs exceed gross profit outright at 2.19×.
  For 3 traders funding was net income, so their cost share is negative.
- **Liquidations are rare and concentrated.** 22 liquidated trades across the
  window, on two traders: 20 on the worst performer (−309,616 USDT) and 2 on
  another that also finished negative. No trader survived a liquidation into
  profit.
- **The source's own ROI is not reproducible.** On the one partially closed
  position, broker `roi` divides by a denominator the API never exposes;
  `roi_on_margin`, recomputed from `net_pnl` and `margin`, does not.

18 of the 20 traders produced closed positions inside the window; the other 2
appear only in `open_positions` and carry no realized PnL.

## Stack

`dbt-core` + `dbt-duckdb`, DuckDB 1.3.x (pinned — the VS Code extension cannot read the
2.x storage format), Python 3, `dbt_utils`, `dbt_expectations`.

## Roadmap

- [x] API reconnaissance: routes, pagination, rate limits, history depth
- [x] Config layer + repo hygiene
- [x] Extraction scripts (window chunking, cursor pagination, page-size fallback)
- [x] Seeds with snapshot dating
- [x] Source definitions and seed tests
- [x] Staging layer
- [x] Position-level PnL recomputation + reconciliation tests
- [x] Daily reconciliation against the source's published series
- [x] Hourly mark-to-market equity curve
- [ ] `dbt docs` + GitHub Action

## Running it

    uv venv && uv pip install -r requirements.txt
    export KOPYON_API_KEY=...

    make build            # full refresh: APIs, seeds, load, dbt build
    make build-offline    # committed parquet and seeds only, no API key
    make rebuild          # wipe DuckDB and rebuild offline
    make db               # SQL shell on the dev database

If you query the database from a client that is not `make db`, start the
session with `SET TimeZone='UTC';`. Model results do not depend on the session
zone, but raw timestamp columns render in it.