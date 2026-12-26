import { Router, Response } from 'express';
import bcrypt from 'bcryptjs';
import { z } from 'zod';
import { query } from '../db';
import { authenticate, AuthRequest, requireRole } from '../middleware/auth';

const router = Router();
router.use(authenticate, requireRole('admin'));

const createUserSchema = z.object({
  name: z.string().min(2).max(120),
  email: z.string().email(),
  password: z.string().min(6),
  role: z.enum(['admin', 'kasir', 'petugas']),
});

router.get('/', async (_req: AuthRequest, res: Response) => {
  try {
    const result = await query(
      `SELECT u.id, u.name, u.email, u.is_active, u.created_at, r.name AS role
       FROM users u
       JOIN roles r ON r.id = u.role_id
       ORDER BY u.id ASC`
    );
    res.json({ users: result.rows });
  } catch (err) {
    console.error('List users error:', err);
    res.status(500).json({ error: 'Gagal mengambil data pengguna' });
  }
});

router.get('/roles', async (_req: AuthRequest, res: Response) => {
  try {
    const result = await query('SELECT * FROM roles ORDER BY id ASC');
    res.json({ roles: result.rows });
  } catch (err) {
    console.error('List roles error:', err);
    res.status(500).json({ error: 'Gagal mengambil data role' });
  }
});

router.post('/', async (req: AuthRequest, res: Response) => {
  const parsed = createUserSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Data pengguna tidak valid' });
    return;
  }

  try {
    const roleRes = await query<{ id: number }>('SELECT id FROM roles WHERE name = $1', [
      parsed.data.role,
    ]);
    if (roleRes.rows.length === 0) {
      res.status(400).json({ error: 'Role tidak valid' });
      return;
    }

    const passwordHash = await bcrypt.hash(parsed.data.password, 10);
    const result = await query(
      `INSERT INTO users (role_id, name, email, password_hash)
       VALUES ($1, $2, $3, $4)
       RETURNING id, name, email, is_active, created_at`,
      [roleRes.rows[0].id, parsed.data.name, parsed.data.email.toLowerCase(), passwordHash]
    );
    res.status(201).json({ user: { ...result.rows[0], role: parsed.data.role } });
  } catch (err: unknown) {
    const pgErr = err as { code?: string };
    if (pgErr.code === '23505') {
      res.status(409).json({ error: 'Email sudah digunakan' });
      return;
    }
    console.error('Create user error:', err);
    res.status(500).json({ error: 'Gagal membuat pengguna' });
  }
});

router.patch('/:id/toggle', async (req: AuthRequest, res: Response) => {
  const id = Number(req.params.id);
  try {
    const result = await query(
      `UPDATE users SET is_active = NOT is_active, updated_at = NOW()
       WHERE id = $1
       RETURNING id, name, email, is_active`,
      [id]
    );
    if (result.rows.length === 0) {
      res.status(404).json({ error: 'Pengguna tidak ditemukan' });
      return;
    }
    res.json({ user: result.rows[0] });
  } catch (err) {
    console.error('Toggle user error:', err);
    res.status(500).json({ error: 'Gagal mengubah status pengguna' });
  }
});

export default router;
