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

// Dashboard (Admin & Kasir)
router.get('/dashboard', requireRole('admin', 'kasir'), async (_req: AuthRequest, res: Response) => {
  try {
    const activeShiftRes = await query(
      `SELECT s.*, u.name AS user_name
       FROM shifts s
       JOIN users u ON u.id = s.user_id
       WHERE s.status = 'open'
       LIMIT 1`
    );

    const salesTodayRes = await query<{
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
       WHERE status = 'completed'
         AND payment_status = 'paid'
         AND created_at >= DATE_TRUNC('day', NOW())`
    );

    const cogsTodayRes = await query<{ total_cost: string }>(
      `SELECT COALESCE(SUM(td.qty * td.production_cost_at_transaction), 0) AS total_cost
       FROM transaction_details td
       JOIN transactions t ON t.id = td.transaction_id
       WHERE t.status = 'completed'
         AND t.payment_status = 'paid'
         AND t.created_at >= DATE_TRUNC('day', NOW())`
    );

    const expensesTodayRes = await query<{ total_expenses: string }>(
      `SELECT COALESCE(SUM(amount), 0) AS total_expenses
       FROM expenses
       WHERE created_at >= DATE_TRUNC('day', NOW())`
    );

    const refundsTodayRes = await query<{
      cash_refund: string;
      qris_refund: string;
    }>(
      `SELECT
         COALESCE(SUM(CASE WHEN method = 'cash' THEN total_amount ELSE 0 END), 0) AS cash_refund,
         COALESCE(SUM(CASE WHEN method = 'qris' THEN total_amount ELSE 0 END), 0) AS qris_refund
       FROM refunds
       WHERE created_at >= DATE_TRUNC('day', NOW())`
    );

    const topProductsRes = await query(
      `SELECT p.id, p.name, SUM(td.qty)::int AS total_qty, SUM(td.subtotal)::numeric AS total_revenue
       FROM transaction_details td
       JOIN transactions t ON t.id = td.transaction_id
       JOIN products p ON p.id = td.product_id
       WHERE t.status = 'completed'
         AND t.payment_status = 'paid'
         AND t.created_at >= DATE_TRUNC('day', NOW())
       GROUP BY p.id, p.name
       ORDER BY total_qty DESC
       LIMIT 5`
    );

    const sales = salesTodayRes.rows[0];
    const totalSales = Number(sales.total_sales);
    const totalCost = Number(cogsTodayRes.rows[0].total_cost);
    const totalExpenses = Number(expensesTodayRes.rows[0].total_expenses);
    const cashRefund = Number(refundsTodayRes.rows[0].cash_refund);
    const qrisRefund = Number(refundsTodayRes.rows[0].qris_refund);
    const totalRefund = cashRefund + qrisRefund;
    const profitToday = totalSales - totalRefund - totalCost - totalExpenses;

    res.json({
      activeShift: activeShiftRes.rows[0] || null,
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

// Sales Report (Admin & Kasir; uses price_at_transaction)
router.get('/sales', requireRole('admin', 'kasir'), async (req: AuthRequest, res: Response) => {
  try {
    const range = (req.query.range as string) || 'today';
    const startDate = req.query.startDate as string | undefined;
    const endDate = req.query.endDate as string | undefined;
    const { clause, params } = buildDateFilter(range, startDate, endDate);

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
       WHERE status = 'completed' AND payment_status = 'paid' AND created_at ${clause}`,
      params
    );

    const qtyRes = await query<{ total_products_sold: string }>(
      `SELECT COALESCE(SUM(td.qty), 0) AS total_products_sold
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

    const refRes = await query<{ total_refund: string }>(
      `SELECT COALESCE(SUM(total_amount), 0) AS total_refund
       FROM refunds
       WHERE created_at ${clause}`,
      params
    );

    const row = txSummaryRes.rows[0];
    res.json({
      range,
      totalTransactions: Number(row.total_transactions),
      totalSales: Number(row.total_sales),
      totalRefund: Number(refRes.rows[0].total_refund),
      totalProductsSold: Number(qtyRes.rows[0].total_products_sold),
      totalExpenses: Number(expRes.rows[0].total_expenses),
      totalDineIn: Number(row.total_dine_in),
      totalTakeAway: Number(row.total_take_away),
      totalCash: Number(row.total_cash),
      totalQris: Number(row.total_qris),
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

export default router;
