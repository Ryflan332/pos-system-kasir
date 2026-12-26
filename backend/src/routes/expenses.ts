import { Router, Response } from 'express';
import { z } from 'zod';
import { query } from '../db';
import { authenticate, AuthRequest, requireRole } from '../middleware/auth';

const router = Router();
router.use(authenticate);

const expenseSchema = z.object({
  title: z.string().min(1).max(160),
  amount: z.number().min(0),
  notes: z.string().optional().nullable(),
});

router.get('/', requireRole('admin', 'kasir', 'petugas'), async (req: AuthRequest, res: Response) => {
  try {
    const isPetugas = req.user?.role === 'petugas';
    const sql = isPetugas
      ? `SELECT e.*, u.name AS user_name
         FROM expenses e
         JOIN users u ON u.id = e.user_id
         WHERE e.user_id = $1
         ORDER BY e.created_at DESC
         LIMIT 100`
      : `SELECT e.*, u.name AS user_name
         FROM expenses e
         JOIN users u ON u.id = e.user_id
         ORDER BY e.created_at DESC
         LIMIT 100`;

    const result = await query(sql, isPetugas ? [req.user!.id] : []);
    res.json({ expenses: result.rows });
  } catch (err) {
    console.error('Get expenses error:', err);
    res.status(500).json({ error: 'Gagal mengambil data pengeluaran' });
  }
});

router.post('/', requireRole('admin', 'kasir', 'petugas'), async (req: AuthRequest, res: Response) => {
  const parsed = expenseSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Data pengeluaran tidak valid' });
    return;
  }

  try {
    const shiftRes = await query<{ id: number }>(
      `SELECT id FROM shifts WHERE status = 'open' LIMIT 1`
    );
    if (shiftRes.rows.length === 0) {
      res.status(400).json({
        error: 'Tidak ada shift aktif. Buka shift terlebih dahulu sebelum mencatat pengeluaran.',
      });
      return;
    }

    const result = await query(
      `INSERT INTO expenses (shift_id, user_id, title, amount, notes)
       VALUES ($1, $2, $3, $4, $5)
       RETURNING *`,
      [
        shiftRes.rows[0].id,
        req.user!.id,
        parsed.data.title,
        parsed.data.amount,
        parsed.data.notes ?? null,
      ]
    );
    res.status(201).json({ expense: result.rows[0] });
  } catch (err) {
    console.error('Create expense error:', err);
    res.status(500).json({ error: 'Gagal mencatat pengeluaran' });
  }
});

router.delete('/:id', requireRole('admin', 'kasir', 'petugas'), async (req: AuthRequest, res: Response) => {
  const expenseId = Number(req.params.id);
  if (!Number.isInteger(expenseId) || expenseId <= 0) {
    res.status(400).json({ error: 'ID pengeluaran tidak valid' });
    return;
  }

  try {
    const isPetugas = req.user?.role === 'petugas';
    const sql = isPetugas
      ? `DELETE FROM expenses WHERE id = $1 AND user_id = $2 RETURNING id`
      : `DELETE FROM expenses WHERE id = $1 RETURNING id`;
    const params = isPetugas ? [expenseId, req.user!.id] : [expenseId];
    const result = await query(sql, params);
    if (result.rows.length === 0) {
      res.status(404).json({ error: 'Pengeluaran tidak ditemukan' });
      return;
    }
    res.json({ deleted: true, id: expenseId });
  } catch (err) {
    console.error('Delete expense error:', err);
    res.status(500).json({ error: 'Gagal menghapus pengeluaran' });
  }
});

export default router;
