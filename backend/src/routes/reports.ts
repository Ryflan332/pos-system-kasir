import { Router, Response } from 'express';
import { query } from '../db';
import { authenticate, AuthRequest, requireRole } from '../middleware/auth';

const router = Router();
router.use(authenticate);

function buildDateFilter(range: string, startDate?: string, endDate?: string): {
  clause: string;
  params: unknown[];
} {
  if (range === 'week') {
    return { clause: `>= DATE_TRUNC('week', NOW())`, params: [] };
  }
  if (range === 'month') {
    return { clause: `>= DATE_TRUNC('month', NOW())`, params: [] };
  }
  if (range === 'custom' && startDate && endDate) {
    return { clause: `BETWEEN $1::date AND ($2::date + INTERVAL '1 day' - INTERVAL '1 second')`, params: [startDate, endDate] };
  }
  // default: today
  return { clause: `>= DATE_TRUNC('day', NOW())`, params: [] };
}

// Dashboard (Admin & Kasir) — strictly isolated to the active open shift
router.get('/dashboard', requireRole('admin', 'kasir'), async (_req: AuthRequest, res: Response) => {
  try {
    const activeShiftRes = await query(
      `SELECT s.*, u.name AS user_name
       FROM shifts s
       JOIN users u ON u.id = s.user_id
       WHERE s.status = 'open'
       LIMIT 1`
    );

    const activeShift = activeShiftRes.rows[0] || null;
    if (!activeShift) {
      res.json({
        activeShift: null,
        salesToday: 0,
        expensesToday: 0,
        profitToday: 0,
        totalTransactionsToday: 0,
        totalDineIn: 0,
        totalTakeAway: 0,
        totalCash: 0,
        totalQris: 0,
        cashRefund: 0,
        qrisRefund: 0,
        totalRefund: 0,
        topProducts: [],
      });
      return;
    }

    const shiftId = activeShift.id;

    const salesShiftRes = await query<{
      total_sales: string;
      total_transactions: string;
      total_dine_in: string;
      total_take_away: string;
      total_cash: string;
      total_qris: string;
    }>(
      `SELECT
         COALESCE(SUM(total_amount), 0) AS total_sales,
         COUNT(*) AS total_transactions,
         COALESCE(SUM(CASE WHEN order_type = 'dine_in' THEN total_amount ELSE 0 END), 0) AS total_dine_in,
         COALESCE(SUM(CASE WHEN order_type = 'take_away' THEN total_amount ELSE 0 END), 0) AS total_take_away,
         COALESCE(SUM(CASE WHEN payment_method = 'cash' THEN total_amount ELSE 0 END), 0) AS total_cash,
         COALESCE(SUM(CASE WHEN payment_method = 'qris' THEN total_amount ELSE 0 END), 0) AS total_qris
       FROM transactions
       WHERE shift_id = $1
         AND status = 'completed'
         AND payment_status = 'paid'`,
      [shiftId]
    );

    const cogsShiftRes = await query<{ total_cost: string }>(
      `SELECT COALESCE(SUM(td.qty * td.production_cost_at_transaction), 0) AS total_cost
       FROM transaction_details td
       JOIN transactions t ON t.id = td.transaction_id
       WHERE t.shift_id = $1
         AND t.status = 'completed'
         AND t.payment_status = 'paid'`,
      [shiftId]
    );

    const expensesShiftRes = await query<{ total_expenses: string }>(
      `SELECT COALESCE(SUM(amount), 0) AS total_expenses
       FROM expenses
       WHERE shift_id = $1`,
      [shiftId]
    );

    const refundsShiftRes = await query<{
      cash_refund: string;
      qris_refund: string;
    }>(
      `SELECT
         COALESCE(SUM(CASE WHEN method = 'cash' THEN total_amount ELSE 0 END), 0) AS cash_refund,
         COALESCE(SUM(CASE WHEN method = 'qris' THEN total_amount ELSE 0 END), 0) AS qris_refund
       FROM refunds
       WHERE shift_id = $1`,
      [shiftId]
    );

    const topProductsRes = await query(
      `SELECT p.id, p.name, SUM(td.qty)::int AS total_qty, SUM(td.subtotal)::numeric AS total_revenue
       FROM transaction_details td
       JOIN transactions t ON t.id = td.transaction_id
       JOIN products p ON p.id = td.product_id
       WHERE t.shift_id = $1
         AND t.status = 'completed'
         AND t.payment_status = 'paid'
       GROUP BY p.id, p.name
       ORDER BY total_qty DESC
       LIMIT 5`,
      [shiftId]
    );

    const sales = salesShiftRes.rows[0];
    const totalSales = Number(sales.total_sales);
    const totalCost = Number(cogsShiftRes.rows[0].total_cost);
    const totalExpenses = Number(expensesShiftRes.rows[0].total_expenses);
    const cashRefund = Number(refundsShiftRes.rows[0].cash_refund);
    const qrisRefund = Number(refundsShiftRes.rows[0].qris_refund);
    const totalRefund = cashRefund + qrisRefund;
    const profitToday = totalSales - totalRefund - totalCost - totalExpenses;

    res.json({
      activeShift,
      salesToday: totalSales,
      expensesToday: totalExpenses,
      profitToday,
      totalTransactionsToday: Number(sales.total_transactions),
      totalDineIn: Number(sales.total_dine_in),
      totalTakeAway: Number(sales.total_take_away),
      totalCash: Number(sales.total_cash),
      totalQris: Number(sales.total_qris),
      cashRefund,
      qrisRefund,
      totalRefund,
      topProducts: topProductsRes.rows,
    });
  } catch (err) {
    console.error('Dashboard report error:', err);
    res.status(500).json({ error: 'Gagal memuat data dashboard' });
  }
});

// Sales Report (Admin & Kasir; supports ?shift_id=ID or ?scope=active_shift)
router.get('/sales', requireRole('admin', 'kasir'), async (req: AuthRequest, res: Response) => {
  try {
    const range = (req.query.range as string) || 'today';
    const scope = req.query.scope as string | undefined;
    let shiftId = req.query.shift_id ? Number(req.query.shift_id) : undefined;

    if (scope === 'active_shift' && !shiftId) {
      const activeRes = await query<{ id: number }>(
        `SELECT id FROM shifts WHERE status = 'open' LIMIT 1`
      );
      if (activeRes.rows.length === 0) {
        res.json({
          range: 'active_shift',
          shiftId: null,
          totalTransactions: 0,
          totalSales: 0,
          totalRefund: 0,
          totalProductsSold: 0,
          totalExpenses: 0,
          totalDineIn: 0,
          totalTakeAway: 0,
          totalCash: 0,
          totalQris: 0,
        });
        return;
      }
      shiftId = activeRes.rows[0].id;
    }

    const startDate = req.query.startDate as string | undefined;
    const endDate = req.query.endDate as string | undefined;
    const filter = shiftId
      ? { clause: '', params: [shiftId] as unknown[], isShift: true }
      : { ...buildDateFilter(range, startDate, endDate), isShift: false };

    const txWhere = filter.isShift
      ? `shift_id = $1`
      : `created_at ${filter.clause}`;
    const tdWhere = filter.isShift
      ? `t.shift_id = $1`
      : `t.created_at ${filter.clause}`;
    const expWhere = filter.isShift
      ? `shift_id = $1`
      : `created_at ${filter.clause}`;
    const refWhere = filter.isShift
      ? `shift_id = $1`
      : `created_at ${filter.clause}`;

    const txSummaryRes = await query<{
      total_transactions: string;
      total_sales: string;
      total_dine_in: string;
      total_take_away: string;
      total_cash: string;
      total_qris: string;
    }>(
      `SELECT
         COUNT(*) AS total_transactions,
         COALESCE(SUM(total_amount), 0) AS total_sales,
         COALESCE(SUM(CASE WHEN order_type = 'dine_in' THEN total_amount ELSE 0 END), 0) AS total_dine_in,
         COALESCE(SUM(CASE WHEN order_type = 'take_away' THEN total_amount ELSE 0 END), 0) AS total_take_away,
         COALESCE(SUM(CASE WHEN payment_method = 'cash' THEN total_amount ELSE 0 END), 0) AS total_cash,
         COALESCE(SUM(CASE WHEN payment_method = 'qris' THEN total_amount ELSE 0 END), 0) AS total_qris
       FROM transactions
       WHERE status = 'completed' AND payment_status = 'paid' AND ${txWhere}`,
      filter.params
    );

    const qtyRes = await query<{ total_products_sold: string }>(
      `SELECT COALESCE(SUM(td.qty), 0) AS total_products_sold
       FROM transaction_details td
       JOIN transactions t ON t.id = td.transaction_id
       WHERE t.status = 'completed' AND t.payment_status = 'paid' AND ${tdWhere}`,
      filter.params
    );

    const expRes = await query<{ total_expenses: string }>(
      `SELECT COALESCE(SUM(amount), 0) AS total_expenses
       FROM expenses
       WHERE ${expWhere}`,
      filter.params
    );

    const refRes = await query<{ total_refund: string }>(
      `SELECT COALESCE(SUM(total_amount), 0) AS total_refund
       FROM refunds
       WHERE ${refWhere}`,
      filter.params
    );

    const topProductsRes = await query(
      `SELECT p.id, p.name, SUM(td.qty)::int AS total_qty, SUM(td.subtotal)::numeric AS total_revenue
       FROM transaction_details td
       JOIN transactions t ON t.id = td.transaction_id
       JOIN products p ON p.id = td.product_id
       WHERE t.status = 'completed' AND t.payment_status = 'paid' AND ${tdWhere}
       GROUP BY p.id, p.name
       ORDER BY total_qty DESC
       LIMIT 5`,
      filter.params
    );

    const row = txSummaryRes.rows[0];
    res.json({
      range: filter.isShift ? `shift:${shiftId}` : range,
      shiftId: shiftId ?? null,
      totalTransactions: Number(row.total_transactions),
      totalSales: Number(row.total_sales),
      totalRefund: Number(refRes.rows[0].total_refund),
      totalProductsSold: Number(qtyRes.rows[0].total_products_sold),
      totalExpenses: Number(expRes.rows[0].total_expenses),
      totalDineIn: Number(row.total_dine_in),
      totalTakeAway: Number(row.total_take_away),
      totalCash: Number(row.total_cash),
      totalQris: Number(row.total_qris),
      topProducts: topProductsRes.rows,
    });
  } catch (err) {
    console.error('Sales report error:', err);
    res.status(500).json({ error: 'Gagal memuat laporan penjualan' });
  }
});

// Profit Report (Admin only for full profit report)
router.get('/profit', requireRole('admin'), async (req: AuthRequest, res: Response) => {
  try {
    const range = (req.query.range as string) || 'today';
    const startDate = req.query.startDate as string | undefined;
    const endDate = req.query.endDate as string | undefined;
    const { clause, params } = buildDateFilter(range, startDate, endDate);

    // Uses price_at_transaction * qty for total sales
    const revenueRes = await query<{ total_sales: string; total_production_cost: string }>(
      `SELECT
         COALESCE(SUM(td.qty * td.price_at_transaction), 0) AS total_sales,
         COALESCE(SUM(td.qty * td.production_cost_at_transaction), 0) AS total_production_cost
       FROM transaction_details td
       JOIN transactions t ON t.id = td.transaction_id
       WHERE t.status = 'completed' AND t.payment_status = 'paid' AND t.created_at ${clause}`,
      params
    );

    const expRes = await query<{ total_expenses: string }>(
      `SELECT COALESCE(SUM(amount), 0) AS total_expenses
       FROM expenses
       WHERE created_at ${clause}`,
      params
    );

    const totalSales = Number(revenueRes.rows[0].total_sales);
    const totalProductionCost = Number(revenueRes.rows[0].total_production_cost);
    const totalExpenses = Number(expRes.rows[0].total_expenses);

    const grossRevenue = totalSales;
    const netRevenue = totalSales - totalProductionCost;
    const netProfit = netRevenue - totalExpenses;

    res.json({
      range,
      grossRevenue,
      totalProductionCost,
      netRevenue,
      totalExpenses,
      netProfit,
    });
  } catch (err) {
    console.error('Profit report error:', err);
    res.status(500).json({ error: 'Gagal memuat laporan laba' });
  }
});

// Personal Shift Report (Petugas & Kasir)
router.get('/my-shift', requireRole('petugas', 'kasir', 'admin'), async (req: AuthRequest, res: Response) => {
  try {
    const shiftRes = await query(
      `SELECT * FROM shifts WHERE status = 'open' LIMIT 1`
    );
    const activeShift = shiftRes.rows[0] || null;

    if (!activeShift) {
      res.json({ activeShift: null, myExpenses: [], totalMyExpenses: 0 });
      return;
    }

    const expensesRes = await query<{ id: number; title: string; amount: string; notes: string | null; created_at: string }>(
      `SELECT id, title, amount, notes, created_at
       FROM expenses
       WHERE shift_id = $1 AND user_id = $2
       ORDER BY created_at DESC`,
      [activeShift.id, req.user!.id]
    );

    const totalMyExpenses = expensesRes.rows.reduce((sum, e) => sum + Number(e.amount), 0);
    res.json({
      activeShift,
      myExpenses: expensesRes.rows,
      totalMyExpenses,
    });
  } catch (err) {
    console.error('My shift report error:', err);
    res.status(500).json({ error: 'Gagal memuat laporan shift pribadi' });
  }
});

// Admin Dashboard KPIs + 30-day, 12-month, 5-year revenue charts
router.get('/admin-dashboard', requireRole('admin'), async (_req: AuthRequest, res: Response) => {
  try {
    const [prodRes, pendingRes, todayRes, dailyRes, monthlyRes, yearlyRes, lowStockRes] = await Promise.all([
      query<{ count: string }>('SELECT COUNT(*) FROM products WHERE is_active = TRUE'),
      query<{ count: string }>(`SELECT COUNT(*) FROM transactions WHERE status = 'pending'`),
      query<{ total: string }>(
        `SELECT COALESCE(SUM(total_amount - COALESCE(refunded_amount, 0)), 0) AS total
         FROM transactions
         WHERE status = 'completed' AND payment_status = 'paid'
           AND created_at >= DATE_TRUNC('day', NOW())`
      ),
      query<{ day: string; total: string }>(
        `SELECT TO_CHAR(d::date, 'YYYY-MM-DD') AS day,
                COALESCE(SUM(t.total_amount - COALESCE(t.refunded_amount, 0)), 0) AS total
         FROM generate_series(CURRENT_DATE - INTERVAL '29 days', CURRENT_DATE, INTERVAL '1 day') d
         LEFT JOIN transactions t
           ON DATE(t.created_at) = d::date
          AND t.status = 'completed'
          AND t.payment_status = 'paid'
         GROUP BY d::date
         ORDER BY d::date ASC`
      ),
      query<{ month: string; total: string }>(
        `SELECT TO_CHAR(m::date, 'YYYY-MM') AS month,
                COALESCE(SUM(t.total_amount - COALESCE(t.refunded_amount, 0)), 0) AS total
         FROM generate_series(DATE_TRUNC('month', CURRENT_DATE) - INTERVAL '11 months', DATE_TRUNC('month', CURRENT_DATE), INTERVAL '1 month') m
         LEFT JOIN transactions t
           ON DATE_TRUNC('month', t.created_at) = m::date
          AND t.status = 'completed'
          AND t.payment_status = 'paid'
         GROUP BY m::date
         ORDER BY m::date ASC`
      ),
      query<{ year: string; total: string }>(
        `SELECT TO_CHAR(y::date, 'YYYY') AS year,
                COALESCE(SUM(t.total_amount - COALESCE(t.refunded_amount, 0)), 0) AS total
         FROM generate_series(DATE_TRUNC('year', CURRENT_DATE) - INTERVAL '4 years', DATE_TRUNC('year', CURRENT_DATE), INTERVAL '1 year') y
         LEFT JOIN transactions t
           ON DATE_TRUNC('year', t.created_at) = y::date
          AND t.status = 'completed'
          AND t.payment_status = 'paid'
         GROUP BY y::date
         ORDER BY y::date ASC`
      ),
      query(
        `SELECT id, name, sku, stock, min_stock
         FROM products
         WHERE is_active = TRUE AND deleted_at IS NULL AND stock IS NOT NULL AND stock <= min_stock
         ORDER BY stock ASC, id ASC
         LIMIT 10`
      ),
    ]);

    res.json({
      productCount: Number(prodRes.rows[0].count),
      pendingOrders: Number(pendingRes.rows[0].count),
      salesToday: Number(todayRes.rows[0].total),
      dailySeries: dailyRes.rows.map((r) => ({ label: r.day, value: Number(r.total) })),
      monthlySeries: monthlyRes.rows.map((r) => ({ label: r.month, value: Number(r.total) })),
      yearlySeries: yearlyRes.rows.map((r) => ({ label: r.year, value: Number(r.total) })),
      lowStockProducts: lowStockRes.rows,
    });
  } catch (err) {
    console.error('Admin dashboard error:', err);
    res.status(500).json({ error: 'Gagal memuat Admin Dashboard' });
  }
});

// Admin Detailed Report (Daily + Monthly)
router.get('/admin-summary', requireRole('admin'), async (req: AuthRequest, res: Response) => {
  try {
    const date = (req.query.date as string) || new Date().toISOString().slice(0, 10);
    const month = (req.query.month as string) || date.slice(0, 7);

    const [prodRes, pendingRes, dailySalesRes, dailyExpRes, monthlySalesRes, monthlyCogsRes, monthlyExpRes] =
      await Promise.all([
        query<{ count: string }>('SELECT COUNT(*) FROM products WHERE is_active = TRUE'),
        query<{ count: string }>(`SELECT COUNT(*) FROM transactions WHERE status = 'pending'`),
        query<{ gross: string; cogs: string }>(
          `SELECT
             COALESCE(SUM(td.qty * td.price_at_transaction), 0) AS gross,
             COALESCE(SUM(td.qty * td.production_cost_at_transaction), 0) AS cogs
           FROM transaction_details td
           JOIN transactions t ON t.id = td.transaction_id
           WHERE t.status = 'completed' AND t.payment_status = 'paid'
             AND DATE(t.created_at) = $1::date`,
          [date]
        ),
        query<{ total: string }>(
          `SELECT COALESCE(SUM(amount), 0) AS total FROM expenses WHERE DATE(created_at) = $1::date`,
          [date]
        ),
        query<{ gross: string; refunds: string }>(
          `SELECT
             COALESCE(SUM(total_amount), 0) AS gross,
             COALESCE(SUM(COALESCE(refunded_amount, 0)), 0) AS refunds
           FROM transactions
           WHERE status = 'completed' AND payment_status = 'paid'
             AND TO_CHAR(created_at, 'YYYY-MM') = $1`,
          [month]
        ),
        query<{ cogs: string }>(
          `SELECT COALESCE(SUM(td.qty * td.production_cost_at_transaction), 0) AS cogs
           FROM transaction_details td
           JOIN transactions t ON t.id = td.transaction_id
           WHERE t.status = 'completed' AND t.payment_status = 'paid'
             AND TO_CHAR(t.created_at, 'YYYY-MM') = $1`,
          [month]
        ),
        query<{ total: string }>(
          `SELECT COALESCE(SUM(amount), 0) AS total
           FROM expenses
           WHERE TO_CHAR(created_at, 'YYYY-MM') = $1`,
          [month]
        ),
      ]);

    const dGross = Number(dailySalesRes.rows[0].gross);
    const dCogs = Number(dailySalesRes.rows[0].cogs);
    const dExp = Number(dailyExpRes.rows[0].total);
    const dNet = dGross - dCogs - dExp;

    const mGross = Number(monthlySalesRes.rows[0].gross);
    const mRefunds = Number(monthlySalesRes.rows[0].refunds);
    const mNetSales = mGross - mRefunds;
    const mCogs = Number(monthlyCogsRes.rows[0].cogs);
    const mExp = Number(monthlyExpRes.rows[0].total);
    const mNet = mNetSales - mCogs - mExp;

    res.json({
      date,
      month,
      productCount: Number(prodRes.rows[0].count),
      pendingOrders: Number(pendingRes.rows[0].count),
      daily: {
        grossRevenue: dGross,
        netRevenue: dNet,
        cogs: dCogs,
        expenses: dExp,
      },
      monthly: {
        grossRevenue: mGross,
        netRevenue: mNet,
        refunds: mRefunds,
        netSales: mNetSales,
      },
    });
  } catch (err) {
    console.error('Admin summary error:', err);
    res.status(500).json({ error: 'Gagal memuat Laporan Admin' });
  }
});

// Monthly Net Revenue Chart
router.get('/monthly-net', requireRole('admin'), async (req: AuthRequest, res: Response) => {
  try {
    const months = Math.min(24, Math.max(3, Number(req.query.months) || 12));
    const result = await query<{ month: string; gross: string; cogs: string; exp: string }>(
      `WITH m_series AS (
         SELECT generate_series(
           DATE_TRUNC('month', CURRENT_DATE) - ($1::int - 1) * INTERVAL '1 month',
           DATE_TRUNC('month', CURRENT_DATE),
           INTERVAL '1 month'
         )::date AS m
       ),
       sales AS (
         SELECT DATE_TRUNC('month', t.created_at)::date AS m,
                COALESCE(SUM(t.total_amount - COALESCE(t.refunded_amount, 0)), 0) AS gross
         FROM transactions t
         WHERE t.status = 'completed' AND t.payment_status = 'paid'
         GROUP BY 1
       ),
       cogs AS (
         SELECT DATE_TRUNC('month', t.created_at)::date AS m,
                COALESCE(SUM(td.qty * td.production_cost_at_transaction), 0) AS cogs
         FROM transaction_details td
         JOIN transactions t ON t.id = td.transaction_id
         WHERE t.status = 'completed' AND t.payment_status = 'paid'
         GROUP BY 1
       ),
       exp AS (
         SELECT DATE_TRUNC('month', e.created_at)::date AS m,
                COALESCE(SUM(e.amount), 0) AS exp
         FROM expenses e
         GROUP BY 1
       )
       SELECT TO_CHAR(ms.m, 'YYYY-MM') AS month,
              COALESCE(s.gross, 0) AS gross,
              COALESCE(c.cogs, 0) AS cogs,
              COALESCE(x.exp, 0) AS exp
       FROM m_series ms
       LEFT JOIN sales s ON s.m = ms.m
       LEFT JOIN cogs c ON c.m = ms.m
       LEFT JOIN exp x ON x.m = ms.m
       ORDER BY ms.m ASC`,
      [months]
    );

    res.json({
      months,
      series: result.rows.map((r) => ({
        label: r.month,
        value: Number(r.gross) - Number(r.cogs) - Number(r.exp),
      })),
    });
  } catch (err) {
    console.error('Monthly net chart error:', err);
    res.status(500).json({ error: 'Gagal memuat grafik pendapatan bulanan' });
  }
});

export default router;
