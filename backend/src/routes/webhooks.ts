import { Router, Request, Response } from 'express';
import crypto from 'crypto';
import { query } from '../db';

const router = Router();

router.post('/midtrans', async (req: Request, res: Response) => {
  try {
    const {
      order_id,
      status_code,
      gross_amount,
      signature_key,
      transaction_status,
      transaction_id,
    } = req.body || {};

    if (!order_id || !transaction_status) {
      res.status(400).json({ error: 'Payload webhook Midtrans tidak lengkap' });
      return;
    }

    const serverKey = process.env.MIDTRANS_SERVER_KEY || '';
    if (serverKey && !serverKey.includes('XXXX') && signature_key) {
      const expectedSig = crypto
        .createHash('sha512')
        .update(`${order_id}${status_code}${gross_amount}${serverKey}`)
        .digest('hex');

      if (expectedSig !== signature_key) {
        res.status(403).json({ error: 'Signature Midtrans tidak valid' });
        return;
      }
    }

    if (transaction_status === 'settlement' || transaction_status === 'capture') {
      await query(
        `UPDATE transactions
         SET payment_status = 'paid',
             status = 'completed',
             payment_reference = COALESCE($1, payment_reference),
             paid_at = NOW(),
             updated_at = NOW()
         WHERE invoice_number = $2`,
        [transaction_id ?? null, order_id]
      );
    } else if (transaction_status === 'expire') {
      await query(
        `UPDATE transactions
         SET payment_status = 'expired', updated_at = NOW()
         WHERE invoice_number = $1 AND payment_status = 'pending'`,
        [order_id]
      );
    } else if (transaction_status === 'cancel' || transaction_status === 'deny') {
      await query(
        `UPDATE transactions
         SET payment_status = 'cancelled', status = 'cancelled', updated_at = NOW()
         WHERE invoice_number = $1 AND payment_status = 'pending'`,
        [order_id]
      );
    }

    res.json({ received: true });
  } catch (err) {
    console.error('Midtrans webhook error:', err);
    res.status(500).json({ error: 'Gagal memproses webhook Midtrans' });
  }
});

export default router;
