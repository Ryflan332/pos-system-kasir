import { Router, Response } from 'express';
import { z } from 'zod';
import { query } from '../db';
import { authenticate, AuthRequest, requireRole } from '../middleware/auth';

const router = Router();
router.use(authenticate);

const productSchema = z.object({
  name: z.string().min(1).max(160),
  production_cost: z.number().min(0),
  selling_price: z.number().min(0),
  stock: z.number().int().min(0).nullable().optional(),
  is_active: z.boolean().optional().default(true),
  category_id: z.number().int().positive().nullable().optional(),
  track_stock: z.enum(['inherit', 'on', 'off']).optional().default('inherit'),
  sku: z.string().max(64).nullable().optional(),
  barcode: z.string().max(64).nullable().optional(),
  min_stock: z.number().int().min(0).optional().default(5),
});

// Admin & Kasir can view products; Petugas is forbidden from Product Management
router.get('/', requireRole('admin', 'kasir'), async (req: AuthRequest, res: Response) => {
  try {
    const includeInactive = req.query.includeInactive === 'true' && req.user?.role === 'admin';
    const search = (req.query.q as string | undefined)?.trim();

    const conditions: string[] = ['p.deleted_at IS NULL'];
    const params: unknown[] = [];

    if (!includeInactive) {
      conditions.push('p.is_active = TRUE');
    }
    if (search) {
      params.push(`%${search}%`);
      conditions.push(`(p.name ILIKE $${params.length} OR p.sku ILIKE $${params.length} OR p.barcode ILIKE $${params.length})`);
    }

    const where = conditions.length > 0 ? `WHERE ${conditions.join(' AND ')}` : '';
    const sql = `
      SELECT p.*, c.name AS category_name, c.default_track_stock AS category_default_track_stock
      FROM products p
      LEFT JOIN categories c ON c.id = p.category_id
      ${where}
      ORDER BY p.id DESC
    `;
    const result = await query(sql, params);
    res.json({ products: result.rows });
  } catch (err) {
    console.error('Get products error:', err);
    res.status(500).json({ error: 'Gagal mengambil data produk' });
  }
});

router.post('/', requireRole('admin'), async (req: AuthRequest, res: Response) => {
  const parsed = productSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Data produk tidak valid', details: parsed.error.flatten() });
    return;
  }

  const d = parsed.data;
  try {
    const result = await query(
      `INSERT INTO products (
         name, production_cost, selling_price, stock, is_active,
         category_id, track_stock, sku, barcode, min_stock
       )
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
       RETURNING *`,
      [
        d.name,
        d.production_cost,
        d.selling_price,
        d.stock ?? null,
        d.is_active,
        d.category_id ?? null,
        d.track_stock,
        d.sku?.trim() || null,
        d.barcode?.trim() || null,
        d.min_stock,
      ]
    );
    res.status(201).json({ product: result.rows[0] });
  } catch (err) {
    console.error('Create product error:', err);
    res.status(500).json({ error: 'Gagal membuat produk' });
  }
});

router.put('/:id', requireRole('admin'), async (req: AuthRequest, res: Response) => {
  const parsed = productSchema.partial().safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Data produk tidak valid' });
    return;
  }

  const id = Number(req.params.id);
  const fields = parsed.data;
  try {
    const existing = await query('SELECT * FROM products WHERE id = $1', [id]);
    if (existing.rows.length === 0) {
      res.status(404).json({ error: 'Produk tidak ditemukan' });
      return;
    }

    const current = existing.rows[0];
    const result = await query(
      `UPDATE products
       SET name = $1,
           production_cost = $2,
           selling_price = $3,
           stock = $4,
           is_active = $5,
           category_id = $6,
           track_stock = $7,
           sku = $8,
           barcode = $9,
           min_stock = $10,
           updated_at = NOW()
       WHERE id = $11
       RETURNING *`,
      [
        fields.name ?? current.name,
        fields.production_cost ?? current.production_cost,
        fields.selling_price ?? current.selling_price,
        fields.stock !== undefined ? fields.stock : current.stock,
        fields.is_active ?? current.is_active,
        fields.category_id !== undefined ? fields.category_id : current.category_id,
        fields.track_stock ?? current.track_stock,
        fields.sku !== undefined ? (fields.sku?.trim() || null) : current.sku,
        fields.barcode !== undefined ? (fields.barcode?.trim() || null) : current.barcode,
        fields.min_stock ?? current.min_stock,
        id,
      ]
    );
    res.json({ product: result.rows[0] });
  } catch (err) {
    console.error('Update product error:', err);
    res.status(500).json({ error: 'Gagal memperbarui produk' });
  }
});

router.patch('/:id/toggle', requireRole('admin'), async (req: AuthRequest, res: Response) => {
  const id = Number(req.params.id);
  try {
    const result = await query(
      `UPDATE products
       SET is_active = NOT is_active, updated_at = NOW()
       WHERE id = $1
       RETURNING *`,
      [id]
    );
    if (result.rows.length === 0) {
      res.status(404).json({ error: 'Produk tidak ditemukan' });
      return;
    }
    res.json({ product: result.rows[0] });
  } catch (err) {
    console.error('Toggle product error:', err);
    res.status(500).json({ error: 'Gagal mengubah status produk' });
  }
});

router.delete('/:id', requireRole('admin'), async (req: AuthRequest, res: Response) => {
  const id = Number(req.params.id);
  try {
    const usedTx = await query('SELECT 1 FROM transaction_details WHERE product_id = $1 LIMIT 1', [id]);
    const usedRef = await query('SELECT 1 FROM refund_items WHERE product_id = $1 LIMIT 1', [id]);
    if (usedTx.rows.length > 0 || usedRef.rows.length > 0) {
      const updated = await query(
        'UPDATE products SET is_active = FALSE, deleted_at = NOW(), updated_at = NOW() WHERE id = $1 RETURNING id',
        [id]
      );
      if (updated.rows.length === 0) {
        res.status(404).json({ error: 'Produk tidak ditemukan' });
        return;
      }
      res.json({ deleted: true, archived: true, id });
      return;
    }

    const result = await query('DELETE FROM products WHERE id = $1 RETURNING id', [id]);
    if (result.rows.length === 0) {
      res.status(404).json({ error: 'Produk tidak ditemukan' });
      return;
    }
    res.json({ deleted: true, id });
  } catch (err) {
    console.error('Delete product error:', err);
    res.status(500).json({ error: 'Gagal menghapus produk' });
  }
});

export default router;
