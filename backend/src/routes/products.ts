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
});

// Admin & Kasir can view products; Petugas is forbidden from Product Management
router.get('/', requireRole('admin', 'kasir'), async (req: AuthRequest, res: Response) => {
  try {
    const includeInactive = req.query.includeInactive === 'true' && req.user?.role === 'admin';
    const sql = includeInactive
      ? 'SELECT * FROM products ORDER BY id ASC'
      : 'SELECT * FROM products WHERE is_active = TRUE ORDER BY id ASC';
    const result = await query(sql);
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

  const { name, production_cost, selling_price, stock, is_active } = parsed.data;
  try {
    const result = await query(
      `INSERT INTO products (name, production_cost, selling_price, stock, is_active)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING *`,
      [name, production_cost, selling_price, stock ?? null, is_active]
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
           updated_at = NOW()
       WHERE id = $6
       RETURNING *`,
      [
        fields.name ?? current.name,
        fields.production_cost ?? current.production_cost,
        fields.selling_price ?? current.selling_price,
        fields.stock !== undefined ? fields.stock : current.stock,
        fields.is_active ?? current.is_active,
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

export default router;
