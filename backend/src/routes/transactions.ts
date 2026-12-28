import { Router, Response } from 'express';
import axios from 'axios';
import { v4 as uuidv4 } from 'uuid';
import { z } from 'zod';
import { query, withTransaction } from '../db';
import { authenticate, AuthRequest, requireRole } from '../middleware/auth';

const router = Router();
router.use(authenticate);

const cartItemSchema = z.object({
  product_id: z.number().int().positive(),
  qty: z.number().int().positive(),
  price_at_transaction: z.number().min(0).optional(),
});

const createTxSchema = z.object({
  idempotency_key: z.string().min(8).max(100),
  order_type: z.enum(['dine_in', 'take_away']).default('take_away'),
  items: z.array(cartItemSchema).min(1),
  hold: z.boolean().optional().default(false),
  payment_method: z.enum(['cash', 'qris']).optional(),
  cash_received: z.number().min(0).optional(),
  notes: z.string().optional().nullable(),
  discount_amount: z.number().min(0).optional().default(0),
  tax_percent: z.number().min(0).max(100).optional().default(0),
});

const updateTxSchema = z.object({
  order_type: z.enum(['dine_in', 'take_away']).optional(),
  items: z.array(cartItemSchema).min(1),
  notes: z.string().optional().nullable(),
  discount_amount: z.number().min(0).optional().default(0),
  tax_percent: z.number().min(0).max(100).optional().default(0),
});

const refundTxSchema = z.object({
  method: z.enum(['cash', 'qris']),
  notes: z.string().min(1),
  items: z
    .array(
      z.object({
        product_id: z.number().int().positive(),
        qty: z.number().int().positive(),
      })
    )
    .min(1),
});

const payCashSchema = z.object({
  cash_received: z.number().min(0),
});

function generateInvoiceNumber(): string {
  const now = new Date();
  const y = now.getFullYear();
  const m = String(now.getMonth() + 1).padStart(2, '0');
  const d = String(now.getDate()).padStart(2, '0');
  const rand = Math.floor(1000 + Math.random() * 9000);
  return `INV-${y}${m}${d}-${rand}`;
}

async function getActiveShiftId(): Promise<number | null> {
  const res = await query<{ id: number }>(`SELECT id FROM shifts WHERE status = 'open' LIMIT 1`);
  return res.rows[0]?.id ?? null;
}

interface TransactionRow {
  id: number;
  shift_id: number;
  user_id: number;
  invoice_number: string;
  idempotency_key: string;
  order_type: string;
  status: string;
  total_amount: string;
  cash_received: string | null;
  change_amount: string | null;
  payment_method: string | null;
  payment_status: string;
  payment_reference: string | null;
  payment_gateway: string | null;
  qris_string: string | null;
  qris_amount: string | null;
  expired_at: string | null;
  paid_at: string | null;
  cashier_name: string;
}

async function getTransactionWithDetails(txId: number) {
  const txRes = await query<TransactionRow>(
    `SELECT t.*, u.name AS cashier_name
     FROM transactions t
     JOIN users u ON u.id = t.user_id
     WHERE t.id = $1`,
    [txId]
  );
  if (txRes.rows.length === 0) return null;

  const detailsRes = await query(
    `SELECT td.*, p.name AS product_name
     FROM transaction_details td
     JOIN products p ON p.id = td.product_id
     WHERE td.transaction_id = $1
     ORDER BY td.id ASC`,
    [txId]
  );

  return {
    ...txRes.rows[0],
    items: detailsRes.rows,
  };
}

// List transactions (supports ?status=pending for Hold Orders)
router.get('/', requireRole('admin', 'kasir'), async (req: AuthRequest, res: Response) => {
  try {
    const status = req.query.status as string | undefined;
    const shiftId = req.query.shift_id ? Number(req.query.shift_id) : undefined;

    const conditions: string[] = [];
    const params: unknown[] = [];

    if (status) {
      params.push(status);
      conditions.push(`t.status = $${params.length}`);
    }
    if (shiftId) {
      params.push(shiftId);
      conditions.push(`t.shift_id = $${params.length}`);
    }

    const where = conditions.length > 0 ? `WHERE ${conditions.join(' AND ')}` : '';
    const result = await query(
      `SELECT t.*, u.name AS cashier_name
       FROM transactions t
       JOIN users u ON u.id = t.user_id
       ${where}
       ORDER BY t.created_at DESC
       LIMIT 100`,
      params
    );
    res.json({ transactions: result.rows });
  } catch (err) {
    console.error('List transactions error:', err);
    res.status(500).json({ error: 'Gagal mengambil daftar transaksi' });
  }
});

router.get('/:id', requireRole('admin', 'kasir'), async (req: AuthRequest, res: Response) => {
  const txId = Number(req.params.id);
  try {
    const tx = await getTransactionWithDetails(txId);
    if (!tx) {
      res.status(404).json({ error: 'Transaksi tidak ditemukan' });
      return;
    }
    res.json({ transaction: tx });
  } catch (err) {
    console.error('Get transaction error:', err);
    res.status(500).json({ error: 'Gagal mengambil detail transaksi' });
  }
});

// Create Transaction (Immediate Cash or Hold Order)
router.post('/', requireRole('admin', 'kasir'), async (req: AuthRequest, res: Response) => {
  const parsed = createTxSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Data transaksi tidak valid', details: parsed.error.flatten() });
    return;
  }

  const data = parsed.data;

  try {
    // 1. Idempotency check
    const existing = await query<{ id: number }>(
      'SELECT id FROM transactions WHERE idempotency_key = $1',
      [data.idempotency_key]
    );
    if (existing.rows.length > 0) {
      const fullTx = await getTransactionWithDetails(existing.rows[0].id);
      res.status(200).json({ transaction: fullTx, idempotent: true });
      return;
    }

    // 2. Enforce Active Shift Rule
    const activeShiftId = await getActiveShiftId();
    if (!activeShiftId) {
      res.status(400).json({
        error: 'Tidak ada shift aktif. Buka shift terlebih dahulu sebelum melakukan transaksi.',
      });
      return;
    }

    const createdTxId = await withTransaction(async (client) => {
      // Load product prices from DB (never trust client original_price or modify master selling_price)
      const productIds = data.items.map((i) => i.product_id);
      const productsRes = await client.query<{
        id: number;
        name: string;
        selling_price: string;
        production_cost: string;
        stock: number | null;
        is_active: boolean;
      }>(
        'SELECT id, name, selling_price, production_cost, stock, is_active FROM products WHERE id = ANY($1::int[])',
        [productIds]
      );

      const productMap = new Map(productsRes.rows.map((p) => [p.id, p]));
      let totalAmount = 0;

      const resolvedItems = data.items.map((item) => {
        const prod = productMap.get(item.product_id);
        if (!prod || !prod.is_active) {
          throw new Error(`Produk ID ${item.product_id} tidak ditemukan atau nonaktif`);
        }
        const originalPrice = Number(prod.selling_price);
        const priceAtTx = item.price_at_transaction ?? originalPrice;
        const subtotal = priceAtTx * item.qty;
        totalAmount += subtotal;

        return {
          product_id: item.product_id,
          qty: item.qty,
          original_price: originalPrice,
          price_at_transaction: priceAtTx,
          production_cost_at_transaction: Number(prod.production_cost),
          subtotal,
          hasStock: prod.stock !== null,
        };
      });

      const discountAmount = Math.min(totalAmount, data.discount_amount ?? 0);
      const afterDiscount = Math.max(0, totalAmount - discountAmount);
      const taxPercent = data.tax_percent ?? 0;
      const taxAmount = Math.round(afterDiscount * (taxPercent / 100));
      totalAmount = afterDiscount + taxAmount;

      let status: 'pending' | 'completed' = 'pending';
      let paymentStatus: 'pending' | 'paid' = 'pending';
      let cashReceived: number | null = null;
      let changeAmount: number | null = null;
      let paidAt: Date | null = null;
      const paymentMethod = data.hold ? null : data.payment_method ?? null;

      if (!data.hold && paymentMethod === 'cash') {
        if (data.cash_received === undefined || data.cash_received < totalAmount) {
          throw new Error(
            `Uang diterima kurang. Total: Rp ${totalAmount.toLocaleString('id-ID')}`
          );
        }
        cashReceived = data.cash_received;
        changeAmount = cashReceived - totalAmount;
        status = 'completed';
        paymentStatus = 'paid';
        paidAt = new Date();
      }

      const invoiceNumber = generateInvoiceNumber();

      const txInsert = await client.query<{ id: number }>(
        `INSERT INTO transactions (
          shift_id, user_id, invoice_number, idempotency_key, order_type,
          status, total_amount, discount_amount, tax_percent, tax_amount,
          cash_received, change_amount, payment_method, payment_status, paid_at, notes
        ) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16)
        RETURNING id`,
        [
          activeShiftId,
          req.user!.id,
          invoiceNumber,
          data.idempotency_key,
          data.order_type,
          status,
          totalAmount,
          discountAmount,
          taxPercent,
          taxAmount,
          cashReceived,
          changeAmount,
          paymentMethod,
          paymentStatus,
          paidAt,
          data.notes ?? null,
        ]
      );

      const txId = txInsert.rows[0].id;

      for (const item of resolvedItems) {
        await client.query(
          `INSERT INTO transaction_details (
            transaction_id, product_id, qty, original_price,
            price_at_transaction, production_cost_at_transaction, subtotal
          ) VALUES ($1, $2, $3, $4, $5, $6, $7)`,
          [
            txId,
            item.product_id,
            item.qty,
            item.original_price,
            item.price_at_transaction,
            item.production_cost_at_transaction,
            item.subtotal,
          ]
        );

        if (item.hasStock && status === 'completed') {
          await client.query(
            'UPDATE products SET stock = GREATEST(0, stock - $1) WHERE id = $2 AND stock IS NOT NULL',
            [item.qty, item.product_id]
          );
        }
      }

      return { txId, invoiceNumber, totalAmount, shouldAttachQris: !data.hold && paymentMethod === 'qris' };
    });

    if (createdTxId.shouldAttachQris) {
      await attachDynamicQris(createdTxId.txId, createdTxId.invoiceNumber, createdTxId.totalAmount);
    }

    const fullTx = await getTransactionWithDetails(createdTxId.txId);
    res.status(201).json({ transaction: fullTx });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : 'Gagal membuat transaksi';
    if (message.includes('Uang diterima kurang') || message.includes('Produk ID')) {
      res.status(400).json({ error: message });
      return;
    }
    console.error('Create transaction error:', err);
    res.status(500).json({ error: 'Gagal memproses transaksi' });
  }
});

// Edit Hold Order
router.put('/:id', requireRole('admin', 'kasir'), async (req: AuthRequest, res: Response) => {
  const txId = Number(req.params.id);
  const parsed = updateTxSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Data pembaruan order tidak valid' });
    return;
  }

  try {
    await withTransaction(async (client) => {
      const txRes = await client.query<{ status: string }>(
        'SELECT status FROM transactions WHERE id = $1 FOR UPDATE',
        [txId]
      );
      if (txRes.rows.length === 0) throw new Error('NOT_FOUND');
      if (txRes.rows[0].status !== 'pending') throw new Error('NOT_PENDING');

      const productIds = parsed.data.items.map((i) => i.product_id);
      const productsRes = await client.query<{
        id: number;
        selling_price: string;
        production_cost: string;
        is_active: boolean;
      }>(
        'SELECT id, selling_price, production_cost, is_active FROM products WHERE id = ANY($1::int[])',
        [productIds]
      );
      const productMap = new Map(productsRes.rows.map((p) => [p.id, p]));

      await client.query('DELETE FROM transaction_details WHERE transaction_id = $1', [txId]);

      let totalAmount = 0;
      for (const item of parsed.data.items) {
        const prod = productMap.get(item.product_id);
        if (!prod || !prod.is_active) throw new Error(`Produk ID ${item.product_id} tidak valid`);
        const originalPrice = Number(prod.selling_price);
        const priceAtTx = item.price_at_transaction ?? originalPrice;
        const subtotal = priceAtTx * item.qty;
        totalAmount += subtotal;

        await client.query(
          `INSERT INTO transaction_details (
            transaction_id, product_id, qty, original_price,
            price_at_transaction, production_cost_at_transaction, subtotal
          ) VALUES ($1, $2, $3, $4, $5, $6, $7)`,
          [
            txId,
            item.product_id,
            item.qty,
            originalPrice,
            priceAtTx,
            Number(prod.production_cost),
            subtotal,
          ]
        );
      }

      const discountAmount = Math.min(totalAmount, parsed.data.discount_amount ?? 0);
      const afterDiscount = Math.max(0, totalAmount - discountAmount);
      const taxPercent = parsed.data.tax_percent ?? 0;
      const taxAmount = Math.round(afterDiscount * (taxPercent / 100));
      totalAmount = afterDiscount + taxAmount;

      await client.query(
        `UPDATE transactions
         SET total_amount = $1,
             discount_amount = $2,
             tax_percent = $3,
             tax_amount = $4,
             order_type = COALESCE($5, order_type),
             notes = COALESCE($6, notes),
             updated_at = NOW()
         WHERE id = $7`,
        [
          totalAmount,
          discountAmount,
          taxPercent,
          taxAmount,
          parsed.data.order_type ?? null,
          parsed.data.notes ?? null,
          txId,
        ]
      );
    });

    const updatedTx = await getTransactionWithDetails(txId);
    res.json({ transaction: updatedTx });
  } catch (err: unknown) {
    const msg = err instanceof Error ? err.message : '';
    if (msg === 'NOT_FOUND') {
      res.status(404).json({ error: 'Order tidak ditemukan' });
      return;
    }
    if (msg === 'NOT_PENDING') {
      res.status(400).json({ error: 'Hanya order berstatus pending yang dapat diubah' });
      return;
    }
    console.error('Update hold order error:', err);
    res.status(500).json({ error: 'Gagal mengubah order' });
  }
});

// Delete / Cancel Hold Order
router.delete('/:id', requireRole('admin', 'kasir'), async (req: AuthRequest, res: Response) => {
  const txId = Number(req.params.id);
  try {
    const result = await query(
      `DELETE FROM transactions WHERE id = $1 AND status = 'pending' RETURNING id`,
      [txId]
    );
    if (result.rows.length === 0) {
      res.status(404).json({ error: 'Hold order pending tidak ditemukan' });
      return;
    }
    res.json({ deleted: true, id: txId });
  } catch (err) {
    console.error('Delete hold order error:', err);
    res.status(500).json({ error: 'Gagal menghapus hold order' });
  }
});

// Pay Pending Order with Cash
router.post('/:id/pay-cash', requireRole('admin', 'kasir'), async (req: AuthRequest, res: Response) => {
  const txId = Number(req.params.id);
  const parsed = payCashSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Nominal uang diterima tidak valid' });
    return;
  }

  try {
    await withTransaction(async (client) => {
      const txRes = await client.query<{ total_amount: string; status: string }>(
        'SELECT total_amount, status FROM transactions WHERE id = $1 FOR UPDATE',
        [txId]
      );
      if (txRes.rows.length === 0) throw new Error('NOT_FOUND');
      const tx = txRes.rows[0];
      if (tx.status !== 'pending') throw new Error('NOT_PENDING');

      const total = Number(tx.total_amount);
      if (parsed.data.cash_received < total) {
        throw new Error(`Uang diterima kurang. Total tagihan Rp ${total.toLocaleString('id-ID')}`);
      }

      const change = parsed.data.cash_received - total;
      await client.query(
        `UPDATE transactions
         SET status = 'completed',
             payment_method = 'cash',
             payment_status = 'paid',
             cash_received = $1,
             change_amount = $2,
             paid_at = NOW(),
             updated_at = NOW()
         WHERE id = $3`,
        [parsed.data.cash_received, change, txId]
      );
    });

    const fullTx = await getTransactionWithDetails(txId);
    res.json({ transaction: fullTx });
  } catch (err: unknown) {
    const msg = err instanceof Error ? err.message : '';
    if (msg === 'NOT_FOUND') {
      res.status(404).json({ error: 'Transaksi tidak ditemukan' });
      return;
    }
    if (msg === 'NOT_PENDING') {
      res.status(400).json({ error: 'Transaksi sudah selesai atau dibatalkan' });
      return;
    }
    if (msg.includes('Uang diterima kurang')) {
      res.status(400).json({ error: msg });
      return;
    }
    console.error('Pay cash error:', err);
    res.status(500).json({ error: 'Gagal memproses pembayaran tunai' });
  }
});

async function attachDynamicQris(txId: number, invoiceNumber: string, totalAmount: number) {
  const amount = Math.round(totalAmount);
  const serverKey = process.env.MIDTRANS_SERVER_KEY || '';
  const isProd = process.env.MIDTRANS_IS_PRODUCTION === 'true';
  const hasRealKey = serverKey && !serverKey.includes('XXXX');

  let qrisString = '';
  let paymentReference = `MID-${invoiceNumber}-${uuidv4().slice(0, 6)}`;
  const expiredAt = new Date(Date.now() + 15 * 60 * 1000);

  if (hasRealKey) {
    const baseUrl = isProd ? 'https://api.midtrans.com' : 'https://api.sandbox.midtrans.com';
    const authHeader = Buffer.from(`${serverKey}:`).toString('base64');
    const midtransRes = await axios.post(
      `${baseUrl}/v2/charge`,
      {
        payment_type: 'qris',
        transaction_details: {
          order_id: invoiceNumber,
          gross_amount: amount,
        },
        qris: { acquirer: 'gopay' },
      },
      {
        headers: {
          Authorization: `Basic ${authHeader}`,
          'Content-Type': 'application/json',
        },
      }
    );

    qrisString = midtransRes.data?.qr_string || '';
    paymentReference = midtransRes.data?.transaction_id || paymentReference;
  } else {
    qrisString = `00020101021226670016COM.MIDTRANS.WWW01189360091430000000000215${invoiceNumber}0303UMI51440014ID.CO.QRIS.WWW0215ID10200000000010303UMI520458125303360540${amount}5802ID5912POS KASIR ID6007JAKARTA6105101106304ABCD`;
  }

  await query(
    `UPDATE transactions
     SET payment_method = 'qris',
         payment_status = 'pending',
         payment_gateway = 'midtrans',
         payment_reference = $1,
         qris_string = $2,
         qris_amount = $3,
         expired_at = $4,
         updated_at = NOW()
     WHERE id = $5`,
    [paymentReference, qrisString, amount, expiredAt, txId]
  );
}

// Generate Dynamic QRIS via Midtrans Core API
router.post('/:id/pay-qris', requireRole('admin', 'kasir'), async (req: AuthRequest, res: Response) => {
  const txId = Number(req.params.id);
  try {
    const txRes = await query<{
      id: number;
      invoice_number: string;
      total_amount: string;
      status: string;
      payment_status: string;
    }>('SELECT id, invoice_number, total_amount, status, payment_status FROM transactions WHERE id = $1', [
      txId,
    ]);

    if (txRes.rows.length === 0) {
      res.status(404).json({ error: 'Transaksi tidak ditemukan' });
      return;
    }

    const tx = txRes.rows[0];
    if (tx.status !== 'pending') {
      res.status(400).json({ error: 'Transaksi tidak dalam status pending' });
      return;
    }

    await attachDynamicQris(txId, tx.invoice_number, Number(tx.total_amount));

    const updated = await getTransactionWithDetails(txId);
    res.json({ transaction: updated });
  } catch (err) {
    console.error('Pay QRIS error:', err);
    res.status(500).json({ error: 'Gagal membuat QRIS dinamis' });
  }
});

// Poll payment status
router.get(
  '/:id/payment-status',
  requireRole('admin', 'kasir'),
  async (req: AuthRequest, res: Response) => {
    const txId = Number(req.params.id);
    try {
      const tx = await getTransactionWithDetails(txId);
      if (!tx) {
        res.status(404).json({ error: 'Transaksi tidak ditemukan' });
        return;
      }

      if (
        tx.payment_status === 'pending' &&
        tx.expired_at &&
        new Date(tx.expired_at).getTime() < Date.now()
      ) {
        await query(
          `UPDATE transactions SET payment_status = 'expired', updated_at = NOW() WHERE id = $1`,
          [txId]
        );
        tx.payment_status = 'expired';
      }

      res.json({
        id: tx.id,
        invoice_number: tx.invoice_number,
        status: tx.status,
        payment_status: tx.payment_status,
        paid_at: tx.paid_at,
        transaction: tx,
      });
    } catch (err) {
      console.error('Check payment status error:', err);
      res.status(500).json({ error: 'Gagal memeriksa status pembayaran' });
    }
  }
);

// Cancel pending QRIS payment
router.post(
  '/:id/cancel-payment',
  requireRole('admin', 'kasir'),
  async (req: AuthRequest, res: Response) => {
    const txId = Number(req.params.id);
    try {
      const result = await query(
        `UPDATE transactions
         SET payment_status = 'cancelled',
             status = 'cancelled',
             updated_at = NOW()
         WHERE id = $1 AND payment_status = 'pending'
         RETURNING *`,
        [txId]
      );
      if (result.rows.length === 0) {
        res.status(404).json({ error: 'Pembayaran pending tidak ditemukan' });
        return;
      }
      res.json({ transaction: result.rows[0] });
    } catch (err) {
      console.error('Cancel payment error:', err);
      res.status(500).json({ error: 'Gagal membatalkan pembayaran' });
    }
  }
);

// Sandbox-only helper to simulate QRIS webhook completion during local testing
router.post(
  '/:id/simulate-qris-paid',
  requireRole('admin', 'kasir'),
  async (req: AuthRequest, res: Response) => {
    if (process.env.MIDTRANS_IS_PRODUCTION === 'true') {
      res.status(403).json({ error: 'Simulasi dinonaktifkan di mode produksi' });
      return;
    }
    const txId = Number(req.params.id);
    try {
      await query(
        `UPDATE transactions
         SET payment_status = 'paid',
             status = 'completed',
             paid_at = NOW(),
             updated_at = NOW()
         WHERE id = $1 AND payment_method = 'qris'`,
        [txId]
      );
      const tx = await getTransactionWithDetails(txId);
      res.json({ transaction: tx });
    } catch (err) {
      console.error('Simulate QRIS paid error:', err);
      res.status(500).json({ error: 'Gagal simulasi pembayaran QRIS' });
    }
  }
);

// Process Refund for a paid transaction
router.post(
  '/:id/refund',
  requireRole('admin', 'kasir'),
  async (req: AuthRequest, res: Response) => {
    const txId = Number(req.params.id);
    const parsed = refundTxSchema.safeParse(req.body);
    if (!parsed.success) {
      res.status(400).json({ error: 'Data refund tidak valid (catatan dan minimal 1 item wajib diisi)' });
      return;
    }

    try {
      const result = await withTransaction(async (client) => {
        const txRes = await client.query<{
          id: number;
          shift_id: number;
          payment_status: string;
          total_amount: string;
          refunded_amount: string;
        }>(
          `SELECT id, shift_id, payment_status, total_amount, refunded_amount
           FROM transactions
           WHERE id = $1
           FOR UPDATE`,
          [txId]
        );
        if (txRes.rows.length === 0) throw new Error('NOT_FOUND');
        const tx = txRes.rows[0];
        if (tx.payment_status !== 'paid') throw new Error('NOT_PAID');

        const detailsRes = await client.query<{
          product_id: number;
          qty: number;
          price_at_transaction: string;
        }>(
          `SELECT product_id, qty, price_at_transaction
           FROM transaction_details
           WHERE transaction_id = $1`,
          [txId]
        );
        const detailMap = new Map(detailsRes.rows.map((d) => [d.product_id, d]));

        const prevRefundRes = await client.query<{ product_id: number; refunded_qty: string }>(
          `SELECT ri.product_id, COALESCE(SUM(ri.qty), 0) AS refunded_qty
           FROM refund_items ri
           JOIN refunds r ON r.id = ri.refund_id
           WHERE r.transaction_id = $1
           GROUP BY ri.product_id`,
          [txId]
        );
        const prevRefundMap = new Map(
          prevRefundRes.rows.map((r) => [r.product_id, Number(r.refunded_qty)])
        );

        let refundTotal = 0;
        const resolvedItems: Array<{
          product_id: number;
          qty: number;
          price_at_transaction: number;
          subtotal: number;
        }> = [];

        for (const item of parsed.data.items) {
          const detail = detailMap.get(item.product_id);
          if (!detail) {
            throw new Error(`Produk ID ${item.product_id} tidak ada di transaksi ini`);
          }
          const alreadyRefunded = prevRefundMap.get(item.product_id) ?? 0;
          const remainingQty = detail.qty - alreadyRefunded;
          if (item.qty > remainingQty) {
            throw new Error(
              `Jumlah refund melebihi sisa item tersedia (maksimal ${remainingQty})`
            );
          }
          const price = Number(detail.price_at_transaction);
          const subtotal = price * item.qty;
          refundTotal += subtotal;
          resolvedItems.push({
            product_id: item.product_id,
            qty: item.qty,
            price_at_transaction: price,
            subtotal,
          });
        }

        const activeShiftId = (await getActiveShiftId()) ?? tx.shift_id;
        const refundInsert = await client.query(
          `INSERT INTO refunds (transaction_id, shift_id, user_id, method, total_amount, notes)
           VALUES ($1, $2, $3, $4, $5, $6)
           RETURNING *`,
          [txId, activeShiftId, req.user!.id, parsed.data.method, refundTotal, parsed.data.notes]
        );
        const refund = refundInsert.rows[0];

        for (const item of resolvedItems) {
          await client.query(
            `INSERT INTO refund_items (refund_id, product_id, qty, price_at_transaction, subtotal)
             VALUES ($1, $2, $3, $4, $5)`,
            [refund.id, item.product_id, item.qty, item.price_at_transaction, item.subtotal]
          );
          await client.query(
            `UPDATE products SET stock = stock + $1 WHERE id = $2 AND stock IS NOT NULL`,
            [item.qty, item.product_id]
          );
        }

        await client.query(
          `UPDATE transactions
           SET refunded_amount = refunded_amount + $1,
               updated_at = NOW()
           WHERE id = $2`,
          [refundTotal, txId]
        );

        return refund;
      });

      const fullTx = await getTransactionWithDetails(txId);
      res.status(201).json({ refund: result, transaction: fullTx });
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : 'Gagal memproses refund';
      if (msg === 'NOT_FOUND') {
        res.status(404).json({ error: 'Transaksi tidak ditemukan' });
        return;
      }
      if (msg === 'NOT_PAID') {
        res.status(400).json({ error: 'Hanya transaksi yang sudah lunas yang bisa di-refund' });
        return;
      }
      if (msg.includes('Produk ID') || msg.includes('Jumlah refund')) {
        res.status(400).json({ error: msg });
        return;
      }
      console.error('Refund error:', err);
      res.status(500).json({ error: 'Gagal memproses refund' });
    }
  }
);

export default router;
