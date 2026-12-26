-- 004_shift_pershift_breakdown.sql: Store per-shift cash_sales, qris_sales, production_cost, and transaction_count

ALTER TABLE shifts
    ADD COLUMN IF NOT EXISTS cash_sales NUMERIC(14, 2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS qris_sales NUMERIC(14, 2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS total_production_cost NUMERIC(14, 2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS transaction_count INTEGER NOT NULL DEFAULT 0;
