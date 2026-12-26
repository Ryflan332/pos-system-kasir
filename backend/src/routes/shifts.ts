import { Router, Response } from 'express';
import { z } from 'zod';
import { query, withTransaction } from '../db';
import { authenticate, AuthRequest, requireRole } from '../middleware/auth';

const router = Router();
router.use(authenticate);

const openShiftSchema = z.object({
  opening_balance: z.number().min(0).default(0),
  notes: z.string().optional().nullable(),
});

const closeShiftSchema = z.object({
  closing_balance: z.number().min(0).optional(),
  notes: z.string().optional().nullable(),
});

router.get('/', requireRole('admin', 'kasir'), async (_req: AuthRequest, res: Response) => {
  try {
    const result = await query(
      `SELECT s.*, u.name AS user_name, u.email AS user_email
       FROM shifts s
       JOIN users u ON u.id = s.user_id
       ORDER BY s.opened_at DESC
       LIMIT 50`
    );
    res.json({ shifts: result.rows });
  } catch (err) {
    console.error('Get shifts error:', err);
    res.status(500).json({ error: 'Gagal mengambil daftar shift' });
  }
});

router.get('/active', async (_req: AuthRequest, res: Response) => {
  try {
    const result = await query(
      `SELECT s.*, u.name AS user_name
       FROM shifts s
       JOIN users u ON u.id = s.user_id
       WHERE s.status = 'open'
       LIMIT 1`
    );
    res.json({ shift: result.rows[0] || null });
  } catch (err) {
    console.error('Get active shift error:', err);
    res.status(500).json({ error: 'Gagal memeriksa shift aktif' });
  }
});

router.post('/open', requireRole('admin', 'kasir'), async (req: AuthRequest, res: Response) => {
  const parsed = openShiftSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Saldo awal tidak valid' });
    return;
  }

  try {
    const existing = await query(`SELECT id FROM shifts WHERE status = 'open' LIMIT 1`);
    if (existing.rows.length > 0) {
      res.status(409).json({
        error: 'Masih ada shift yang sedang terbuka. Tutup shift aktif terlebih dahulu.',
      });
      return;
    }

    const result = await query(
      `INSERT INTO shifts (user_id, opening_balance, opening_note, status)
       VALUES ($1, $2, $3, 'open')
       RETURNING *`,
      [req.user!.id, parsed.data.opening_balance, parsed.data.notes ?? null]
    );
    res.status(201).json({ shift: result.rows[0] });
  } catch (err: unknown) {
    const pgErr = err as { code?: string };
    if (pgErr.code === '23505') {
      res.status(409).json({ error: 'Hanya boleh ada 1 shift berstatus open secara bersamaan.' });
      return;
    }
    console.error('Open shift error:', err);
    res.status(500).json({ error: 'Gagal membuka shift' });
  }
});

router.post('/close', requireRole('admin', 'kasir'), async (req: AuthRequest, res: Response) => {
  const parsed = closeShiftSchema.safeParse(req.body || {});
  if (!parsed.success) {
    res.status(400).json({ error: 'Input tutup shift tidak valid' });
    return;
  }

  try {
    const closedShift = await withTransaction(async (client) => {
      const activeRes = await client.query<{ id: number; opening_balance: string }>(
        `SELECT id, opening_balance FROM shifts WHERE status = 'open' FOR UPDATE`
      );
      if (activeRes.rows.length === 0) {
        return null;
      }
      const shift = activeRes.rows[0];

      // Total Penjualan (completed & paid)
      const salesRes = await client.query<{ total_sales: string; cash_sales: string }>(
        `SELECT
           COALESCE(SUM(total_amount), 0) AS total_sales,
           COALESCE(SUM(CASE WHEN payment_method = 'cash' THEN total_amount ELSE 0 END), 0) AS cash_sales
         FROM transactions
         WHERE shift_id = $1 AND status = 'completed' AND payment_status = 'paid'`,
        [shift.id]
      );

      // Total Biaya Produksi from transaction_details
      const cogsRes = await client.query<{ total_cost: string }>(
        `SELECT COALESCE(SUM(td.qty * td.production_cost_at_transaction), 0) AS total_cost
         FROM transaction_details td
         JOIN transactions t ON t.id = td.transaction_id
         WHERE t.shift_id = $1 AND t.status = 'completed' AND t.payment_status = 'paid'`,
        [shift.id]
      );

      // Total Pengeluaran
      const expenseRes = await client.query<{ total_expenses: string }>(
        `SELECT COALESCE(SUM(amount), 0) AS total_expenses
         FROM expenses
         WHERE shift_id = $1`,
        [shift.id]
      );

      const totalSales = Number(salesRes.rows[0].total_sales);
      const cashSales = Number(salesRes.rows[0].cash_sales);
      const totalProductionCost = Number(cogsRes.rows[0].total_cost);
      const totalExpenses = Number(expenseRes.rows[0].total_expenses);

      const grossRevenue = totalSales;
      const netRevenue = totalSales - totalProductionCost;
      const netProfit = netRevenue - totalExpenses;
      const computedClosingBalance = Number(shift.opening_balance) + cashSales - totalExpenses;
      const closingBalance = parsed.data.closing_balance ?? computedClosingBalance;

      const updated = await client.query(
        `UPDATE shifts
         SET status = 'closed',
             closed_at = NOW(),
             closing_balance = $1,
             closing_note = $2,
             total_sales = $3,
             total_expenses = $4,
             gross_revenue = $5,
             net_revenue = $6,
             net_profit = $7
         WHERE id = $8
         RETURNING *`,
        [
          closingBalance,
          parsed.data.notes ?? null,
          totalSales,
          totalExpenses,
          grossRevenue,
          netRevenue,
          netProfit,
          shift.id,
        ]
      );

      return updated.rows[0];
    });

    if (!closedShift) {
      res.status(404).json({ error: 'Tidak ada shift aktif yang dapat ditutup' });
      return;
    }

    res.json({ shift: closedShift });
  } catch (err) {
    console.error('Close shift error:', err);
    res.status(500).json({ error: 'Gagal menutup shift' });
  }
});

export default router;
