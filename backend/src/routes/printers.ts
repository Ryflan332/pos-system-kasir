import { Router, Response } from 'express';
import { z } from 'zod';
import { query } from '../db';
import { authenticate, AuthRequest, requireRole } from '../middleware/auth';

const router = Router();
router.use(authenticate, requireRole('admin', 'kasir'));

const printerSchema = z.object({
  name: z.string().min(1).max(120),
  mac_address: z.string().min(4).max(64),
  paper_size: z.enum(['58mm', '80mm']).default('58mm'),
  is_default: z.boolean().optional().default(true),
});

router.get('/', async (_req: AuthRequest, res: Response) => {
  try {
    const result = await query('SELECT * FROM printers ORDER BY is_default DESC, id DESC');
    res.json({ printers: result.rows });
  } catch (err) {
    console.error('List printers error:', err);
    res.status(500).json({ error: 'Gagal mengambil daftar printer' });
  }
});

router.post('/', async (req: AuthRequest, res: Response) => {
  const parsed = printerSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Data printer tidak valid' });
    return;
  }

  const { name, mac_address, paper_size, is_default } = parsed.data;
  try {
    if (is_default) {
      await query('UPDATE printers SET is_default = FALSE');
    }

    const result = await query(
      `INSERT INTO printers (name, mac_address, paper_size, is_default)
       VALUES ($1, $2, $3, $4)
       ON CONFLICT (mac_address) DO UPDATE
       SET name = EXCLUDED.name,
           paper_size = EXCLUDED.paper_size,
           is_default = EXCLUDED.is_default,
           updated_at = NOW()
       RETURNING *`,
      [name, mac_address, paper_size, is_default]
    );

    res.status(201).json({ printer: result.rows[0] });
  } catch (err) {
    console.error('Save printer error:', err);
    res.status(500).json({ error: 'Gagal menyimpan konfigurasi printer' });
  }
});

export default router;
