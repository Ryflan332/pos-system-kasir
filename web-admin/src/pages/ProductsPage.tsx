import React, { useEffect, useState } from 'react';
import { Edit3, Plus, Power, Search, Trash2 } from 'lucide-react';
import { api, formatRupiah } from '../lib/api';
import { useToast } from '../context/ToastContext';

interface Product {
  id: number;
  name: string;
  category_id: number | null;
  category_name: string | null;
  track_stock: 'inherit' | 'on' | 'off';
  sku: string | null;
  barcode: string | null;
  production_cost: string;
  selling_price: string;
  stock: number | null;
  min_stock: number;
  is_active: boolean;
}

interface Category {
  id: number;
  name: string;
  default_track_stock: boolean;
}

export default function ProductsPage() {
  const toast = useToast();
  const [products, setProducts] = useState<Product[]>([]);
  const [categories, setCategories] = useState<Category[]>([]);
  const [search, setSearch] = useState('');
  const [showForm, setShowForm] = useState(true);
  const [editing, setEditing] = useState<Product | null>(null);

  const [categoryId, setCategoryId] = useState('');
  const [trackStock, setTrackStock] = useState<'inherit' | 'on' | 'off'>('inherit');
  const [sku, setSku] = useState('');
  const [barcode, setBarcode] = useState('');
  const [name, setName] = useState('');
  const [productionCost, setProductionCost] = useState('0');
  const [sellingPrice, setSellingPrice] = useState('0');
  const [stock, setStock] = useState('0');
  const [minStock, setMinStock] = useState('5');

  const loadData = async (q = search) => {
    const pUrl = q.trim()
      ? `/products?includeInactive=true&q=${encodeURIComponent(q.trim())}`
      : '/products?includeInactive=true';
    const [pRes, cRes] = await Promise.all([
      api.get<{ products: Product[] }>(pUrl),
      api.get<{ categories: Category[] }>('/categories'),
    ]);
    setProducts(pRes.data.products);
    setCategories(cRes.data.categories);
  };

  useEffect(() => {
    loadData('');
  }, []);

  const resetForm = () => {
    setEditing(null);
    setCategoryId('');
    setTrackStock('inherit');
    setSku('');
    setBarcode('');
    setName('');
    setProductionCost('0');
    setSellingPrice('0');
    setStock('0');
    setMinStock('5');
  };

  const formatIdrInput = (raw: string) => {
    const digits = raw.replace(/\D/g, '');
    if (!digits) return '';
    return new Intl.NumberFormat('id-ID').format(Number(digits));
  };

  const parseIdrInput = (raw: string) => Number(raw.replace(/\D/g, '')) || 0;

  const openEdit = (p: Product) => {
    setEditing(p);
    setShowForm(true);
    setCategoryId(p.category_id ? String(p.category_id) : '');
    setTrackStock(p.track_stock || 'inherit');
    setSku(p.sku || '');
    setBarcode(p.barcode || '');
    setName(p.name);
    setProductionCost(formatIdrInput(String(Math.round(Number(p.production_cost)))));
    setSellingPrice(formatIdrInput(String(Math.round(Number(p.selling_price)))));
    setStock(p.stock === null ? '' : String(p.stock));
    setMinStock(String(p.min_stock ?? 5));
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    const payload = {
      name,
      category_id: categoryId ? Number(categoryId) : null,
      track_stock: trackStock,
      sku: sku.trim() || null,
      barcode: barcode.trim() || null,
      production_cost: parseIdrInput(productionCost),
      selling_price: parseIdrInput(sellingPrice),
      stock: trackStock === 'off' || stock === '' ? null : Number(stock),
      min_stock: Number(minStock) || 5,
    };
    try {
      if (editing) {
        await api.put(`/products/${editing.id}`, payload);
        toast.success('Produk berhasil diperbarui');
      } else {
        await api.post('/products', payload);
        toast.success('Produk berhasil ditambahkan');
      }
      resetForm();
      await loadData();
    } catch (err: unknown) {
      const msg =
        (err as { response?: { data?: { error?: string } } })?.response?.data?.error ||
        'Gagal menyimpan produk.';
      toast.error(msg);
    }
  };

  const handleDelete = async (id: number) => {
    const previous = products;
    setProducts((prev) => prev.filter((item) => item.id !== id));
    try {
      await api.delete(`/products/${id}`);
      toast.info('Produk berhasil dihapus');
      await loadData();
    } catch (err: unknown) {
      setProducts(previous);
      const msg =
        (err as { response?: { data?: { error?: string } } })?.response?.data?.error ||
        'Gagal menghapus produk.';
      toast.error(msg);
    }
  };

  const handleToggle = async (p: Product) => {
    const previous = products;
    setProducts((prev) =>
      prev.map((item) => (item.id === p.id ? { ...item, is_active: !p.is_active } : item))
    );
    try {
      await api.patch(`/products/${p.id}/toggle`);
      toast.info(p.is_active ? 'Produk dinonaktifkan' : 'Produk diaktifkan');
      await loadData();
    } catch (err: unknown) {
      setProducts(previous);
      const msg =
        (err as { response?: { data?: { error?: string } } })?.response?.data?.error ||
        'Gagal mengubah status produk.';
      toast.error(msg);
    }
  };

  return (
    <div className="space-y-5">
      <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-4">
          <div>
            <h1 className="text-2xl font-semibold tracking-tight text-slate-900">Manage Products</h1>
            <p className="text-xs text-slate-500 mt-1">CRUD - (Create - Delete - Update)</p>
          </div>
          <button
            onClick={() => {
              if (editing) {
                resetForm();
                setShowForm(true);
              } else {
                setShowForm(!showForm);
              }
            }}
            className="inline-flex items-center gap-2 px-4 py-2.5 rounded-2xl bg-slate-900 hover:bg-slate-800 text-white text-sm font-medium"
          >
            <Plus className="w-4 h-4" />
            {showForm ? 'Tutup Form' : 'Tambah'}
          </button>
        </div>
        <div className="relative">
          <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            value={search}
            onChange={(e) => {
              setSearch(e.target.value);
              loadData(e.target.value);
            }}
            placeholder="Cari SKU / nama..."
            className="w-full pl-10 pr-4 py-2.5 rounded-xl border border-slate-200 text-sm"
          />
        </div>
      </div>

      {showForm && (
        <form onSubmit={handleSave} className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm space-y-4">
          <div className="flex items-center justify-between border-b border-slate-100 pb-3">
            <h2 className="text-base font-bold text-slate-900">
              {editing ? 'Edit Produk' : 'Tambah Produk'}
            </h2>
            <span className="px-2.5 py-0.5 rounded-full text-xs bg-slate-100 border border-slate-200 text-slate-600">
              Form
            </span>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">Kategori</label>
              <select
                value={categoryId}
                onChange={(e) => setCategoryId(e.target.value)}
                className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm bg-white"
              >
                <option value="">-Kategori Default-</option>
                {categories.map((c) => (
                  <option key={c.id} value={c.id}>
                    {c.name}
                  </option>
                ))}
              </select>
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">Track Stock</label>
              <select
                value={trackStock}
                onChange={(e) => setTrackStock(e.target.value as 'inherit' | 'on' | 'off')}
                className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm bg-white"
              >
                <option value="inherit">Ikuti default kategori</option>
                <option value="on">ON (Lacak Stok)</option>
                <option value="off">OFF (Tanpa Stok)</option>
              </select>
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">SKU</label>
              <input
                value={sku}
                onChange={(e) => setSku(e.target.value)}
                placeholder="KOP-009"
                className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm font-mono"
              />
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">Barcode</label>
              <input
                value={barcode}
                onChange={(e) => setBarcode(e.target.value)}
                placeholder="89912345..."
                className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm font-mono"
              />
            </div>
            <div className="md:col-span-2">
              <label className="block text-xs font-semibold text-slate-700 mb-1">Name *</label>
              <input
                value={name}
                onChange={(e) => setName(e.target.value)}
                required
                placeholder="Contoh: Es Kopi Susu Aren"
                className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
              />
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">Biaya Produksi</label>
              <div className="relative">
                <span className="absolute left-3.5 top-1/2 -translate-y-1/2 text-sm font-semibold text-slate-500">
                  Rp
                </span>
                <input
                  type="text"
                  inputMode="numeric"
                  value={productionCost}
                  onFocus={() => {
                    if (productionCost === '0') setProductionCost('');
                  }}
                  onChange={(e) => setProductionCost(formatIdrInput(e.target.value))}
                  placeholder="0"
                  required
                  className="w-full pl-10 pr-3.5 py-2.5 rounded-xl border border-slate-200 text-sm font-semibold tabular-nums"
                />
              </div>
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">Harga Jual</label>
              <div className="relative">
                <span className="absolute left-3.5 top-1/2 -translate-y-1/2 text-sm font-semibold text-slate-500">
                  Rp
                </span>
                <input
                  type="text"
                  inputMode="numeric"
                  value={sellingPrice}
                  onFocus={() => {
                    if (sellingPrice === '0') setSellingPrice('');
                  }}
                  onChange={(e) => setSellingPrice(formatIdrInput(e.target.value))}
                  placeholder="0"
                  required
                  className="w-full pl-10 pr-3.5 py-2.5 rounded-xl border border-slate-200 text-sm font-semibold tabular-nums"
                />
              </div>
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">Stock</label>
              <input
                type="number"
                value={stock}
                onFocus={() => {
                  if (stock === '0') setStock('');
                }}
                onChange={(e) => setStock(e.target.value)}
                placeholder="0"
                className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
              />
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">Minimum Stock</label>
              <input
                type="number"
                value={minStock}
                onChange={(e) => setMinStock(e.target.value)}
                className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
              />
            </div>
          </div>

          <div className="flex gap-2">
            {editing && (
              <button
                type="button"
                onClick={resetForm}
                className="px-4 py-2.5 rounded-2xl border border-slate-200 text-sm font-medium"
              >
                Batal
              </button>
            )}
            <button
              type="submit"
              className="flex-1 py-2.5 rounded-2xl bg-slate-900 hover:bg-slate-800 text-white text-sm font-semibold"
            >
              {editing ? 'Update' : 'Simpan'}
            </button>
          </div>
        </form>
      )}

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        {products.map((p) => (
          <div key={p.id} className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm space-y-3">
            <div className="flex items-start justify-between gap-2">
              <div>
                <div className="flex items-center gap-2 text-xs">
                  <span className="px-2 py-0.5 rounded-full bg-slate-100 border border-slate-200 font-mono">
                    {p.sku || `PRD-${p.id}`}
                  </span>
                  <span className="text-slate-500">{p.category_name || 'Default'}</span>
                  <span
                    className={`px-2 py-0.5 rounded-full text-[11px] font-medium border ${
                      p.is_active
                        ? 'bg-emerald-50 border-emerald-200 text-emerald-700'
                        : 'bg-rose-50 border-rose-200 text-rose-700'
                    }`}
                  >
                    {p.is_active ? 'Aktif' : 'Nonaktif'}
                  </span>
                </div>
                <h3 className="text-base font-bold text-slate-900 mt-1.5">{p.name}</h3>
                {p.barcode && (
                  <p className="text-xs font-mono text-slate-500 mt-0.5">Barcode: {p.barcode}</p>
                )}
              </div>
              <div className="text-right">
                <div className="text-base font-bold text-slate-900 tabular-nums">
                  {formatRupiah(p.selling_price)}
                </div>
                <div className="mt-1">
                  {p.stock === null ? (
                    <span className="px-2.5 py-0.5 rounded-full text-xs bg-slate-100 border border-slate-200 text-slate-600">
                      No Stock
                    </span>
                  ) : (
                    <span
                      className={`px-2.5 py-0.5 rounded-full text-xs font-medium border ${
                        p.stock <= (p.min_stock ?? 5)
                          ? 'bg-amber-50 border-amber-200 text-amber-700'
                          : 'bg-emerald-50 border-emerald-200 text-emerald-700'
                      }`}
                    >
                      Stok: {p.stock}
                    </span>
                  )}
                </div>
              </div>
            </div>
            <div className="pt-3 border-t border-slate-100 flex flex-wrap justify-end gap-2">
              <button
                onClick={() => handleToggle(p)}
                className={`inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl border text-xs font-medium ${
                  p.is_active
                    ? 'border-amber-200 bg-amber-50 text-amber-800 hover:bg-amber-100'
                    : 'border-emerald-200 bg-emerald-50 text-emerald-700 hover:bg-emerald-100'
                }`}
              >
                <Power className="w-3.5 h-3.5" />
                {p.is_active ? 'Nonaktifkan' : 'Aktifkan'}
              </button>
              <button
                onClick={() => openEdit(p)}
                className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl border border-slate-200 text-xs font-medium hover:bg-slate-50"
              >
                <Edit3 className="w-3.5 h-3.5" />
                Edit
              </button>
              <button
                onClick={() => handleDelete(p.id)}
                className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl border border-rose-200 text-rose-600 text-xs font-medium hover:bg-rose-50"
              >
                <Trash2 className="w-3.5 h-3.5" />
                Delete
              </button>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}
