import { Router, Response } from 'express';
import { z } from 'zod';
import { query } from '../db';
import { authenticate, AuthRequest, requireRole } from '../middleware/auth';

const router = Router();
router.use(authenticate);

const categorySchema = z.object({
  name: z.string().min(1).max(120),
  slug: z.string().max(140).optional().nullable(),
  sort_order: z.number().int().optional().default(0),
  parent_id: z.number().int().positive().nullable().optional(),
  default_track_stock: z.boolean().optional().default(true),
  is_active: z.boolean().optional().default(true),
});

function toSlug(input: string): string {
  return input
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9\s-]/g, '')
    .replace(/\s+/g, '-')
    .replace(/-+/g, '-');
}

router.get('/', requireRole('admin', 'kasir'), async (req: AuthRequest, res: Response) => {
  try {
    const search = (req.query.q as string | undefined)?.trim();
    const params: unknown[] = [];
    let where = '';
    if (search) {
      params.push(`%${search}%`);
      where = `WHERE c.name ILIKE $1 OR c.slug ILIKE $1`;
    }

    const result = await query(
      `SELECT c.*, p.name AS parent_name
       FROM categories c
       LEFT JOIN categories p ON p.id = c.parent_id
       ${where}
       ORDER BY c.sort_order ASC, c.id ASC`,
      params
    );
    res.json({ categories: result.rows });
  } catch (err) {
    console.error('Get categories error:', err);
    res.status(500).json({ error: 'Gagal mengambil data kategori' });
  }
});

router.post('/', requireRole('admin'), async (req: AuthRequest, res: Response) => {
  const parsed = categorySchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Data kategori tidak valid', details: parsed.error.flatten() });
    return;
  }

  const { name, slug, sort_order, parent_id, default_track_stock, is_active } = parsed.data;
  const finalSlug = slug && slug.trim() ? toSlug(slug) : toSlug(name);
  if (!finalSlug) {
    res.status(400).json({ error: 'Nama atau slug kategori tidak valid' });
    return;
  }

  try {
    const result = await query(
      `INSERT INTO categories (name, slug, sort_order, parent_id, default_track_stock, is_active)
       VALUES ($1, $2, $3, $4, $5, $6)
       RETURNING *`,
      [name.trim(), finalSlug, sort_order, parent_id ?? null, default_track_stock, is_active]
    );
    res.status(201).json({ category: result.rows[0] });
  } catch (err: unknown) {
    const pgErr = err as { code?: string };
    if (pgErr.code === '23505') {
      res.status(409).json({ error: 'Slug kategori sudah digunakan' });
      return;
    }
    console.error('Create category error:', err);
    res.status(500).json({ error: 'Gagal membuat kategori' });
  }
});

router.put('/:id', requireRole('admin'), async (req: AuthRequest, res: Response) => {
  const id = Number(req.params.id);
  const parsed = categorySchema.partial().safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Data kategori tidak valid' });
    return;
  }

  try {
    const existing = await query('SELECT * FROM categories WHERE id = $1', [id]);
    if (existing.rows.length === 0) {
      res.status(404).json({ error: 'Kategori tidak ditemukan' });
      return;
    }
    const cur = existing.rows[0];
    const nextName = parsed.data.name?.trim() ?? cur.name;
    const nextSlug =
      parsed.data.slug !== undefined
        ? parsed.data.slug && parsed.data.slug.trim()
          ? toSlug(parsed.data.slug)
          : toSlug(nextName)
        : cur.slug;

    const result = await query(
      `UPDATE categories
       SET name = $1,
           slug = $2,
           sort_order = $3,
           parent_id = $4,
           default_track_stock = $5,
           is_active = $6,
           updated_at = NOW()
       WHERE id = $7
       RETURNING *`,
      [
        nextName,
        nextSlug,
        parsed.data.sort_order ?? cur.sort_order,
        parsed.data.parent_id !== undefined ? parsed.data.parent_id : cur.parent_id,
        parsed.data.default_track_stock ?? cur.default_track_stock,
        parsed.data.is_active ?? cur.is_active,
        id,
      ]
    );
    res.json({ category: result.rows[0] });
  } catch (err: unknown) {
    const pgErr = err as { code?: string };
    if (pgErr.code === '23505') {
      res.status(409).json({ error: 'Slug kategori sudah digunakan' });
      return;
    }
    console.error('Update category error:', err);
    res.status(500).json({ error: 'Gagal memperbarui kategori' });
  }
});

router.delete('/:id', requireRole('admin'), async (req: AuthRequest, res: Response) => {
  const id = Number(req.params.id);
  try {
    const result = await query('DELETE FROM categories WHERE id = $1 RETURNING id', [id]);
    if (result.rows.length === 0) {
      res.status(404).json({ error: 'Kategori tidak ditemukan' });
      return;
    }
    res.json({ deleted: true, id });
  } catch (err) {
    console.error('Delete category error:', err);
    res.status(500).json({ error: 'Gagal menghapus kategori' });
  }
});

export default router;
