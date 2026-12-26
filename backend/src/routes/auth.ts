import { Router, Response } from 'express';
import bcrypt from 'bcryptjs';
import { z } from 'zod';
import { query } from '../db';
import { authenticate, AuthRequest, RoleName, signToken } from '../middleware/auth';

const router = Router();

const loginSchema = z.object({
  email: z.string().email(),
  password: z.string().min(1),
});

const registerSchema = z.object({
  name: z.string().min(2).max(120),
  email: z.string().email(),
  password: z.string().min(6),
  role: z.enum(['admin', 'kasir', 'petugas']).optional().default('kasir'),
});

router.post('/login', async (req, res: Response) => {
  const parsed = loginSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Email dan password wajib diisi dengan benar' });
    return;
  }

  const { email, password } = parsed.data;
  try {
    const result = await query<{
      id: number;
      name: string;
      email: string;
      password_hash: string;
      is_active: boolean;
      role: RoleName;
    }>(
      `SELECT u.id, u.name, u.email, u.password_hash, u.is_active, r.name AS role
       FROM users u
       JOIN roles r ON r.id = u.role_id
       WHERE u.email = $1`,
      [email.toLowerCase()]
    );

    if (result.rows.length === 0) {
      res.status(401).json({ error: 'Email atau password salah' });
      return;
    }

    const user = result.rows[0];
    if (!user.is_active) {
      res.status(403).json({ error: 'Akun dinonaktifkan. Hubungi Admin.' });
      return;
    }

    const valid = await bcrypt.compare(password, user.password_hash);
    if (!valid) {
      res.status(401).json({ error: 'Email atau password salah' });
      return;
    }

    const payload = {
      id: user.id,
      email: user.email,
      name: user.name,
      role: user.role,
    };

    const token = signToken(payload);
    res.json({ token, user: payload });
  } catch (err) {
    console.error('Login error:', err);
    res.status(500).json({ error: 'Terjadi kesalahan server saat login' });
  }
});

router.post('/register', async (req, res: Response) => {
  const parsed = registerSchema.safeParse(req.body);
  if (!parsed.success) {
    res.status(400).json({ error: 'Data registrasi tidak valid', details: parsed.error.flatten() });
    return;
  }

  const { name, email, password, role } = parsed.data;
  try {
    const roleRes = await query<{ id: number; name: RoleName }>(
      'SELECT id, name FROM roles WHERE name = $1',
      [role]
    );
    if (roleRes.rows.length === 0) {
      res.status(400).json({ error: 'Role tidak ditemukan' });
      return;
    }

    const passwordHash = await bcrypt.hash(password, 10);
    const insertRes = await query<{ id: number; name: string; email: string }>(
      `INSERT INTO users (role_id, name, email, password_hash)
       VALUES ($1, $2, $3, $4)
       RETURNING id, name, email`,
      [roleRes.rows[0].id, name, email.toLowerCase(), passwordHash]
    );

    const newUser = insertRes.rows[0];
    const payload = {
      id: newUser.id,
      email: newUser.email,
      name: newUser.name,
      role: roleRes.rows[0].name,
    };
    const token = signToken(payload);
    res.status(201).json({ token, user: payload });
  } catch (err: unknown) {
    const pgErr = err as { code?: string };
    if (pgErr.code === '23505') {
      res.status(409).json({ error: 'Email sudah terdaftar' });
      return;
    }
    console.error('Register error:', err);
    res.status(500).json({ error: 'Gagal mendaftarkan akun' });
  }
});

router.get('/me', authenticate, (req: AuthRequest, res: Response) => {
  res.json({ user: req.user });
});

export default router;
