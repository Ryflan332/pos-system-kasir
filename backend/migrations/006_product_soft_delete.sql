-- 006_product_soft_delete.sql: Allow deleting products cleanly even if referenced by historical transactions

ALTER TABLE products
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;
