import React, { useEffect, useState } from 'react';
import { CheckCircle2, Edit3, Plus, Search, Trash2, X } from 'lucide-react';
import { api } from '../lib/api';
import { useToast } from '../context/ToastContext';

interface Category {
  id: number;
  name: string;
  slug: string;
  sort_order: number;
  parent_id: number | null;
  parent_name: string | null;
  default_track_stock: boolean;
  is_active: boolean;
}

export default function CategoriesPage() {
  const toast = useToast();
  const [categories, setCategories] = useState<Category[]>([]);
  const [search, setSearch] = useState('');
  const [showForm, setShowForm] = useState(false);
  const [editing, setEditing] = useState<Category | null>(null);
  const [banner, setBanner] = useState('');

  const [name, setName] = useState('');
  const [slug, setSlug] = useState('');
  const [sortOrder, setSortOrder] = useState('0');
  const [parentId, setParentId] = useState<string>('');
  const [defaultTrackStock, setDefaultTrackStock] = useState(true);
  const [isActive, setIsActive] = useState(true);

  const load = async (q = search) => {
    const path = q.trim() ? `/categories?q=${encodeURIComponent(q.trim())}` : '/categories';
    const res = await api.get<{ categories: Category[] }>(path);
    setCategories(res.data.categories);
  };

  useEffect(() => {
    load();
  }, []);

  const openCreate = () => {
    setEditing(null);
    setName('');
    setSlug('');
    setSortOrder('0');
    setParentId('');
    setDefaultTrackStock(true);
    setIsActive(true);
    setShowForm(true);
  };

  const openEdit = (c: Category) => {
    setEditing(c);
    setName(c.name);
    setSlug(c.slug);
    setSortOrder(String(c.sort_order));
    setParentId(c.parent_id ? String(c.parent_id) : '');
    setDefaultTrackStock(c.default_track_stock);
    setIsActive(c.is_active);
    setShowForm(true);
  };

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    const payload = {
      name,
      slug: slug.trim() || null,
      sort_order: Number(sortOrder) || 0,
      parent_id: parentId ? Number(parentId) : null,
      default_track_stock: defaultTrackStock,
      is_active: isActive,
    };
    try {
      if (editing) {
        await api.put(`/categories/${editing.id}`, payload);
        toast.success('Kategori berhasil diperbarui');
      } else {
        await api.post('/categories', payload);
        toast.success('Kategori berhasil ditambahkan');
      }
      setShowForm(false);
      await load();
    } catch (err: unknown) {
      const msg =
        (err as { response?: { data?: { error?: string } } })?.response?.data?.error ||
        'Gagal menyimpan kategori. Pastikan login sebagai Admin.';
      toast.error(msg);
    }
  };

  const handleDelete = async (id: number) => {
    try {
      await api.delete(`/categories/${id}`);
      toast.info('Kategori berhasil dihapus');
      await load();
    } catch (err: unknown) {
      const msg =
        (err as { response?: { data?: { error?: string } } })?.response?.data?.error ||
        'Gagal menghapus kategori.';
      toast.error(msg);
    }
  };

  return (
    <div className="space-y-5">
      <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight text-slate-900">Manage Categories</h1>
          <p className="text-xs text-slate-500 mt-1">CRUD ( Create Update Delete )</p>
        </div>
        <button
          onClick={openCreate}
          className="inline-flex items-center gap-2 px-4 py-2.5 rounded-2xl bg-slate-900 hover:bg-slate-800 text-white text-sm font-medium"
        >
          <Plus className="w-4 h-4" />
          Tambah
        </button>
      </div>

      {banner && (
        <div className="rounded-2xl border border-emerald-200 bg-emerald-50 px-4 py-3 flex items-center justify-between text-sm text-emerald-800">
          <span className="flex items-center gap-2">
            <CheckCircle2 className="w-4 h-4 text-emerald-600" />
            {banner}
          </span>
          <button onClick={() => setBanner('')}>
            <X className="w-4 h-4" />
          </button>
        </div>
      )}

      {showForm && (
        <form onSubmit={handleSubmit} className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm space-y-4">
          <div className="flex items-center justify-between">
            <h2 className="text-lg font-semibold text-slate-900">
              {editing ? 'Edit Category' : 'Tambah Category'}
            </h2>
            <button
              type="button"
              onClick={() => setShowForm(false)}
              className={`px-3 py-1.5 rounded-xl text-xs font-medium ${
                editing ? 'bg-rose-600 text-white' : 'border border-slate-200 text-slate-700'
              }`}
            >
              Kembali
            </button>
          </div>
          <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">Name *</label>
              <input
                value={name}
                onChange={(e) => setName(e.target.value)}
                required
                placeholder="Contoh: Minuman Dingin"
                className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
              />
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">Slug (optional)</label>
              <input
                value={slug}
                onChange={(e) => setSlug(e.target.value)}
                placeholder="kosongkan untuk auto"
                className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm font-mono"
              />
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">Sort Order</label>
              <input
                type="number"
                value={sortOrder}
                onChange={(e) => setSortOrder(e.target.value)}
                className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
              />
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-700 mb-1">Parent (optional)</label>
              <select
                value={parentId}
                onChange={(e) => setParentId(e.target.value)}
                className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm bg-white"
              >
                <option value="">- none -</option>
                {categories
                  .filter((c) => !editing || c.id !== editing.id)
                  .map((c) => (
                    <option key={c.id} value={c.id}>
                      {c.name}
                    </option>
                  ))}
              </select>
            </div>
          </div>
          <div className="flex flex-wrap gap-4">
            <label className="flex items-center gap-2 px-4 py-2.5 rounded-xl border border-slate-200 text-sm font-medium cursor-pointer">
              <input
                type="checkbox"
                checked={defaultTrackStock}
                onChange={(e) => setDefaultTrackStock(e.target.checked)}
              />
              Default Track Stock
            </label>
            <label className="flex items-center gap-2 px-4 py-2.5 rounded-xl border border-slate-200 text-sm font-medium cursor-pointer">
              <input
                type="checkbox"
                checked={isActive}
                onChange={(e) => setIsActive(e.target.checked)}
              />
              Active
            </label>
          </div>
          <button
            type="submit"
            className="w-full py-2.5 rounded-2xl bg-slate-900 hover:bg-slate-800 text-white text-sm font-semibold"
          >
            {editing ? 'Update' : 'Simpan'}
          </button>
        </form>
      )}

      <div className="rounded-2xl border border-slate-200 bg-white p-4 shadow-sm flex flex-wrap gap-2">
        <div className="relative flex-1 min-w-[200px]">
          <Search className="w-4 h-4 text-slate-400 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <input
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Cari kategori (name/slug)..."
            className="w-full pl-10 pr-3.5 py-2 rounded-xl border border-slate-200 text-sm"
          />
        </div>
        <button
          onClick={() => load(search)}
          className="px-4 py-2 rounded-xl bg-slate-900 text-white text-sm font-medium"
        >
          Cari
        </button>
        <button
          onClick={() => {
            setSearch('');
            load('');
          }}
          className="px-4 py-2 rounded-xl border border-slate-200 bg-white text-sm font-medium"
        >
          Reset
        </button>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        {categories.map((c) => (
          <div key={c.id} className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm space-y-3">
            <div className="flex items-start justify-between">
              <div>
                <h3 className="text-base font-bold text-slate-900">{c.name}</h3>
                <p className="text-xs font-mono text-slate-500">/{c.slug}</p>
              </div>
              <span className="px-2.5 py-1 rounded-full text-xs bg-slate-100 border border-slate-200 text-slate-700">
                Order: {c.sort_order}
              </span>
            </div>
            <div className="flex flex-wrap gap-2">
              <span
                className={`px-2.5 py-0.5 rounded-full text-xs font-medium border ${
                  c.default_track_stock
                    ? 'bg-emerald-50 border-emerald-200 text-emerald-700'
                    : 'bg-amber-50 border-amber-200 text-amber-700'
                }`}
              >
                Default Stock: {c.default_track_stock ? 'ON' : 'OFF'}
              </span>
              <span
                className={`px-2.5 py-0.5 rounded-full text-xs font-medium border ${
                  c.is_active
                    ? 'bg-emerald-50 border-emerald-200 text-emerald-700'
                    : 'bg-slate-100 border-slate-200 text-slate-600'
                }`}
              >
                Active: {c.is_active ? 'Yes' : 'No'}
              </span>
            </div>
            <div className="pt-3 border-t border-slate-100 flex justify-end gap-2">
              <button
                onClick={() => openEdit(c)}
                className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl border border-slate-200 text-xs font-medium hover:bg-slate-50"
              >
                <Edit3 className="w-3.5 h-3.5" />
                Edit
              </button>
              <button
                onClick={() => handleDelete(c.id)}
                className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl border border-rose-200 text-rose-600 text-xs font-medium hover:bg-rose-50"
              >
                <Trash2 className="w-3.5 h-3.5" />
                Hapus
              </button>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}
