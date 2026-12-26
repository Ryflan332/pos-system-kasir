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

const updateUserSchema = z.object({
  name: z.string().min(2).max(120).optional(),
  email: z.string().email().optional(),
  password: z.string().min(6).optional(),
  role: z.enum(['admin', 'kasir', 'petugas']).optional(),
  is_active: z.boolean().optional(),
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

router.put('/:id', async (req: AuthRequest, res: Response) => {
  const id = Number(req.params.id);
  const parsed = updateUserSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Data pengguna tidak valid' });
    return;
  }

  try {
    const existing = await query<{
      id: number;
      role_id: number;
      name: string;
      email: string;
      password_hash: string;
      is_active: boolean;
    }>('SELECT * FROM users WHERE id = $1', [id]);
    if (existing.rows.length === 0) {
      res.status(404).json({ error: 'Pengguna tidak ditemukan' });
      return;
    }
    const cur = existing.rows[0];

    let roleId = cur.role_id;
    if (parsed.data.role) {
      const roleRes = await query<{ id: number }>('SELECT id FROM roles WHERE name = $1', [
        parsed.data.role,
      ]);
      if (roleRes.rows.length > 0) roleId = roleRes.rows[0].id;
    }

    const passwordHash = parsed.data.password
      ? await bcrypt.hash(parsed.data.password, 10)
      : cur.password_hash;

    const result = await query(
      `UPDATE users
       SET role_id = $1,
           name = $2,
           email = $3,
           password_hash = $4,
           is_active = $5,
           updated_at = NOW()
       WHERE id = $6
       RETURNING id, name, email, is_active, created_at`,
      [
        roleId,
        parsed.data.name ?? cur.name,
        (parsed.data.email ?? cur.email).toLowerCase(),
        passwordHash,
        parsed.data.is_active ?? cur.is_active,
        id,
      ]
    );

    const roleNameRes = await query<{ name: string }>('SELECT name FROM roles WHERE id = $1', [roleId]);
    res.json({ user: { ...result.rows[0], role: roleNameRes.rows[0]?.name } });
  } catch (err: unknown) {
    const pgErr = err as { code?: string };
    if (pgErr.code === '23505') {
      res.status(409).json({ error: 'Email sudah digunakan' });
      return;
    }
    console.error('Update user error:', err);
    res.status(500).json({ error: 'Gagal memperbarui pengguna' });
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

router.delete('/:id', async (req: AuthRequest, res: Response) => {
  const id = Number(req.params.id);
  if (req.user?.id === id) {
    res.status(400).json({ error: 'Tidak dapat menghapus akun Anda sendiri' });
    return;
  }
  try {
    const result = await query('DELETE FROM users WHERE id = $1 RETURNING id', [id]);
    if (result.rows.length === 0) {
      res.status(404).json({ error: 'Pengguna tidak ditemukan' });
      return;
    }
    res.json({ deleted: true, id });
  } catch (err) {
    console.error('Delete user error:', err);
    res.status(400).json({ error: 'Pengguna sudah memiliki riwayat transaksi/shift; nonaktifkan saja.' });
  }
});

export default router;
