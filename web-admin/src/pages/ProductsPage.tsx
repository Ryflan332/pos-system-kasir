import React, { useEffect, useState } from 'react';
import { Plus, Power } from 'lucide-react';
import { api, formatRupiah } from '../lib/api';

interface Product {
  id: number;
  name: string;
  production_cost: string;
  selling_price: string;
  stock: number | null;
  is_active: boolean;
}

export default function ProductsPage() {
  const [products, setProducts] = useState<Product[]>([]);
  const [showForm, setShowForm] = useState(false);
  const [editing, setEditing] = useState<Product | null>(null);
  const [name, setName] = useState('');
  const [productionCost, setProductionCost] = useState('');
  const [sellingPrice, setSellingPrice] = useState('');
  const [stock, setStock] = useState('');

  const loadProducts = async () => {
    const res = await api.get<{ products: Product[] }>('/products?includeInactive=true');
    setProducts(res.data.products);
  };

  useEffect(() => {
    loadProducts();
  }, []);

  const openCreate = () => {
    setEditing(null);
    setName('');
    setProductionCost('');
    setSellingPrice('');
    setStock('');
    setShowForm(true);
  };

  const openEdit = (p: Product) => {
    setEditing(p);
    setName(p.name);
    setProductionCost(String(Number(p.production_cost)));
    setSellingPrice(String(Number(p.selling_price)));
    setStock(p.stock === null ? '' : String(p.stock));
    setShowForm(true);
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    const payload = {
      name,
      production_cost: Number(productionCost),
      selling_price: Number(sellingPrice),
      stock: stock === '' ? null : Number(stock),
    };
    if (editing) {
      await api.put(`/products/${editing.id}`, payload);
    } else {
      await api.post('/products', payload);
    }
    setShowForm(false);
    await loadProducts();
  };

  const handleToggle = async (id: number) => {
    await api.patch(`/products/${id}/toggle`);
    await loadProducts();
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl sm:text-3xl font-semibold tracking-tight text-slate-900">
            Manajemen Produk
          </h1>
          <p className="text-sm text-slate-500 mt-1">
            Harga master fleksibel • dapat diedit di keranjang kasir tanpa mengubah master
          </p>
        </div>
        <button
          onClick={openCreate}
          className="inline-flex items-center gap-2 px-4 py-2.5 rounded-2xl bg-slate-900 hover:bg-slate-800 text-white text-sm font-medium shadow-sm transition"
        >
          <Plus className="w-4 h-4" />
          Tambah Produk
        </button>
      </div>

      {showForm && (
        <form
          onSubmit={handleSave}
          className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm grid grid-cols-1 md:grid-cols-4 gap-4"
        >
          <input
            placeholder="Nama Produk"
            value={name}
            onChange={(e) => setName(e.target.value)}
            required
            className="px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm outline-none focus:ring-2 focus:ring-slate-900/10"
          />
          <input
            type="number"
            placeholder="Biaya Produksi (HPP)"
            value={productionCost}
            onChange={(e) => setProductionCost(e.target.value)}
            required
            className="px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm outline-none focus:ring-2 focus:ring-slate-900/10"
          />
          <input
            type="number"
            placeholder="Harga Jual"
            value={sellingPrice}
            onChange={(e) => setSellingPrice(e.target.value)}
            required
            className="px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm outline-none focus:ring-2 focus:ring-slate-900/10"
          />
          <div className="flex gap-2">
            <input
              type="number"
              placeholder="Stok (opsional)"
              value={stock}
              onChange={(e) => setStock(e.target.value)}
              className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm outline-none focus:ring-2 focus:ring-slate-900/10"
            />
            <button
              type="submit"
              className="px-4 py-2.5 rounded-xl bg-slate-900 text-white text-sm font-medium hover:bg-slate-800"
            >
              Simpan
            </button>
            <button
              type="button"
              onClick={() => setShowForm(false)}
              className="px-3 py-2.5 rounded-xl border border-slate-200 bg-white text-sm hover:bg-slate-50"
            >
              Batal
            </button>
          </div>
        </form>
      )}

      <div className="rounded-2xl border border-slate-200 bg-white shadow-sm overflow-x-auto">
        <table className="w-full text-sm">
          <thead className="bg-slate-50 text-slate-600 border-b border-slate-200">
            <tr>
              <th className="px-4 py-3 text-left font-medium">Nama Produk</th>
              <th className="px-4 py-3 text-right font-medium">Biaya Produksi</th>
              <th className="px-4 py-3 text-right font-medium">Harga Jual</th>
              <th className="px-4 py-3 text-right font-medium">Stok</th>
              <th className="px-4 py-3 text-center font-medium">Status</th>
              <th className="px-4 py-3 text-right font-medium">Aksi</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-slate-100">
            {products.map((p) => (
              <tr key={p.id} className="hover:bg-slate-50/60">
                <td className="px-4 py-3 font-medium text-slate-900">{p.name}</td>
                <td className="px-4 py-3 text-right text-slate-600 tabular-nums">
                  {formatRupiah(p.production_cost)}
                </td>
                <td className="px-4 py-3 text-right font-semibold tabular-nums text-slate-900">
                  {formatRupiah(p.selling_price)}
                </td>
                <td className="px-4 py-3 text-right tabular-nums">{p.stock ?? '-'}</td>
                <td className="px-4 py-3 text-center">
                  <span
                    className={`inline-flex px-2.5 py-0.5 rounded-full text-xs font-medium border ${
                      p.is_active
                        ? 'bg-emerald-50 border-emerald-200 text-emerald-700'
                        : 'bg-slate-100 border-slate-200 text-slate-600'
                    }`}
                  >
                    {p.is_active ? 'Aktif' : 'Nonaktif'}
                  </span>
                </td>
                <td className="px-4 py-3 text-right space-x-2">
                  <button
                    onClick={() => openEdit(p)}
                    className="px-3 py-1.5 rounded-xl border border-slate-200 bg-white hover:bg-slate-50 text-xs font-medium"
                  >
                    Edit
                  </button>
                  <button
                    onClick={() => handleToggle(p.id)}
                    className="inline-flex items-center gap-1 px-3 py-1.5 rounded-xl border border-amber-200 bg-amber-50 hover:bg-amber-100 text-amber-800 text-xs font-medium"
                  >
                    <Power className="w-3 h-3" />
                    {p.is_active ? 'Nonaktifkan' : 'Aktifkan'}
                  </button>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}
