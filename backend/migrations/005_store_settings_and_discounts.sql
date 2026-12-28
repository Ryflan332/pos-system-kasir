-- 005_store_settings_and_discounts.sql: Store profile/receipt settings + transaction discount & tax

CREATE TABLE IF NOT EXISTS store_settings (
    id INTEGER PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    store_name VARCHAR(160) NOT NULL DEFAULT 'POS Kasir UMKM',
    store_address TEXT NOT NULL DEFAULT 'Jl. Usaha Mandiri No. 1',
    store_phone VARCHAR(60) NOT NULL DEFAULT '0812-0000-0000',
    receipt_footer TEXT NOT NULL DEFAULT 'Terima kasih atas kunjungan Anda!',
    default_tax_percent NUMERIC(5, 2) NOT NULL DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO store_settings (id) VALUES (1) ON CONFLICT (id) DO NOTHING;

ALTER TABLE transactions
    ADD COLUMN IF NOT EXISTS discount_amount NUMERIC(14, 2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS tax_percent NUMERIC(5, 2) NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS tax_amount NUMERIC(14, 2) NOT NULL DEFAULT 0;
