import { Router, Response } from 'express';
import { z } from 'zod';
import { query } from '../db';
import { authenticate, AuthRequest, requireRole } from '../middleware/auth';

const router = Router();
router.use(authenticate);

const settingsSchema = z.object({
  store_name: z.string().min(1).max(160),
  store_address: z.string().max(500).default(''),
  store_phone: z.string().max(60).default(''),
  receipt_footer: z.string().max(500).default('Terima kasih atas kunjungan Anda!'),
  default_tax_percent: z.number().min(0).max(100).default(0),
});

router.get('/', async (_req: AuthRequest, res: Response) => {
  try {
    await query('INSERT INTO store_settings (id) VALUES (1) ON CONFLICT (id) DO NOTHING');
    const result = await query('SELECT * FROM store_settings WHERE id = 1');
    res.json({ settings: result.rows[0] });
  } catch (err) {
    console.error('Get settings error:', err);
    res.status(500).json({ error: 'Gagal memuat pengaturan toko' });
  }
});

router.put('/', requireRole('admin'), async (req: AuthRequest, res: Response) => {
  const parsed = settingsSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Data pengaturan toko tidak valid' });
    return;
  }

  const s = parsed.data;
  try {
    const result = await query(
      `INSERT INTO store_settings (id, store_name, store_address, store_phone, receipt_footer, default_tax_percent, updated_at)
       VALUES (1, $1, $2, $3, $4, $5, NOW())
       ON CONFLICT (id) DO UPDATE
       SET store_name = EXCLUDED.store_name,
           store_address = EXCLUDED.store_address,
           store_phone = EXCLUDED.store_phone,
           receipt_footer = EXCLUDED.receipt_footer,
           default_tax_percent = EXCLUDED.default_tax_percent,
           updated_at = NOW()
       RETURNING *`,
      [s.store_name, s.store_address, s.store_phone, s.receipt_footer, s.default_tax_percent]
    );
    res.json({ settings: result.rows[0] });
  } catch (err) {
    console.error('Update settings error:', err);
    res.status(500).json({ error: 'Gagal menyimpan pengaturan toko' });
  }
});

export default router;
