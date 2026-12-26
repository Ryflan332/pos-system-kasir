-- 002_ui_features.sql: Notes for shifts & transactions, plus refunds support

ALTER TABLE shifts ADD COLUMN IF NOT EXISTS opening_note TEXT;
ALTER TABLE shifts ADD COLUMN IF NOT EXISTS closing_note TEXT;

ALTER TABLE transactions ADD COLUMN IF NOT EXISTS notes TEXT;
ALTER TABLE transactions ADD COLUMN IF NOT EXISTS refunded_amount NUMERIC(14, 2) NOT NULL DEFAULT 0;

CREATE TABLE IF NOT EXISTS refunds (
    id SERIAL PRIMARY KEY,
    transaction_id INTEGER NOT NULL REFERENCES transactions(id) ON DELETE RESTRICT,
    shift_id INTEGER REFERENCES shifts(id) ON DELETE SET NULL,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
    method VARCHAR(20) NOT NULL CHECK (method IN ('cash', 'qris')),
    total_amount NUMERIC(14, 2) NOT NULL CHECK (total_amount > 0),
    notes TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_refunds_tx_id ON refunds(transaction_id);
CREATE INDEX IF NOT EXISTS idx_refunds_shift_id ON refunds(shift_id);
CREATE INDEX IF NOT EXISTS idx_refunds_created_at ON refunds(created_at);

CREATE TABLE IF NOT EXISTS refund_items (
    id SERIAL PRIMARY KEY,
    refund_id INTEGER NOT NULL REFERENCES refunds(id) ON DELETE CASCADE,
    product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
    qty INTEGER NOT NULL CHECK (qty > 0),
    price_at_transaction NUMERIC(14, 2) NOT NULL,
    subtotal NUMERIC(14, 2) NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_refund_items_refund_id ON refund_items(refund_id);
