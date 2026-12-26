import bcrypt from 'bcryptjs';
import { pool, withTransaction } from './db';

async function seed() {
  console.log('Seeding initial POS data...');

  await withTransaction(async (client) => {
    // 1. Roles
    const rolesData = [
      { name: 'admin', description: 'Full system access' },
      { name: 'kasir', description: 'POS, Hold Order, Payment, Expenses, Daily Report, Printer' },
      { name: 'petugas', description: 'Expenses and Personal Shift Report' },
    ];

    for (const r of rolesData) {
      await client.query(
        `INSERT INTO roles (name, description)
         VALUES ($1, $2)
         ON CONFLICT (name) DO NOTHING`,
        [r.name, r.description]
      );
    }

    const rolesRes = await client.query<{ id: number; name: string }>('SELECT id, name FROM roles');
    const roleMap = new Map(rolesRes.rows.map((r) => [r.name, r.id]));

    // 2. Users (1 admin, 1 kasir, 1 petugas)
    const passwordHash = await bcrypt.hash('password123', 10);
    const usersData = [
      { name: 'Admin Utama', email: 'admin@poskasir.id', role: 'admin' },
      { name: 'Kasir Shift 1', email: 'kasir@poskasir.id', role: 'kasir' },
      { name: 'Petugas Dapur', email: 'petugas@poskasir.id', role: 'petugas' },
    ];

    for (const u of usersData) {
      const roleId = roleMap.get(u.role);
      if (!roleId) throw new Error(`Missing role ${u.role}`);
      await client.query(
        `INSERT INTO users (role_id, name, email, password_hash)
         VALUES ($1, $2, $3, $4)
         ON CONFLICT (email) DO NOTHING`,
        [roleId, u.name, u.email, passwordHash]
      );
    }

    // 3. 10 Sample Products (Warteg, RM Padang, Cafe, Angkringan)
    const existingProducts = await client.query<{ count: string }>('SELECT COUNT(*) FROM products');
    if (Number(existingProducts.rows[0].count) === 0) {
      const productsData = [
        { name: 'Nasi Putih', production_cost: 2000, selling_price: 5000, stock: 100 },
        { name: 'Ayam Goreng Lengkuas', production_cost: 8000, selling_price: 15000, stock: 40 },
        { name: 'Rendang Sapi Padang', production_cost: 12000, selling_price: 22000, stock: 25 },
        { name: 'Sayur Asem', production_cost: 2500, selling_price: 6000, stock: 30 },
        { name: 'Tempe Orek', production_cost: 1500, selling_price: 4000, stock: 50 },
        { name: 'Telor Balado', production_cost: 3000, selling_price: 6000, stock: 45 },
        { name: 'Es Teh Manis', production_cost: 1000, selling_price: 4000, stock: null },
        { name: 'Kopi Susu Gula Aren', production_cost: 6000, selling_price: 15000, stock: null },
        { name: 'Sate Usus Angkringan', production_cost: 1500, selling_price: 3500, stock: 60 },
        { name: 'Soto Ayam Lamongan', production_cost: 9000, selling_price: 18000, stock: 25 },
      ];

      for (const p of productsData) {
        await client.query(
          `INSERT INTO products (name, production_cost, selling_price, stock, is_active)
           VALUES ($1, $2, $3, $4, TRUE)`,
          [p.name, p.production_cost, p.selling_price, p.stock]
        );
      }
    }
  });

  console.log('Seed completed successfully.');
  console.log('Default credentials (password: password123):');
  console.log('  admin@poskasir.id | kasir@poskasir.id | petugas@poskasir.id');
}

seed()
  .then(async () => {
    await pool.end();
    process.exit(0);
  })
  .catch(async (err) => {
    console.error('Seed failed:', err);
    await pool.end();
    process.exit(1);
  });
