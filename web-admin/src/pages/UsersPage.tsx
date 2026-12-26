import React, { useEffect, useState } from 'react';
import { Edit3, Plus, Trash2 } from 'lucide-react';
import { api } from '../lib/api';
import { useToast } from '../context/ToastContext';

interface UserRow {
  id: number;
  name: string;
  email: string;
  role: 'admin' | 'kasir' | 'petugas';
  is_active: boolean;
}

export default function UsersPage() {
  const toast = useToast();
  const [users, setUsers] = useState<UserRow[]>([]);
  const [showForm, setShowForm] = useState(false);
  const [editing, setEditing] = useState<UserRow | null>(null);
  const [name, setName] = useState('');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [role, setRole] = useState<'admin' | 'kasir' | 'petugas'>('kasir');

  const load = async () => {
    const res = await api.get<{ users: UserRow[] }>('/users');
    setUsers(res.data.users);
  };

  useEffect(() => {
    load();
  }, []);

  const openCreate = () => {
    setEditing(null);
    setName('');
    setEmail('');
    setPassword('');
    setRole('kasir');
    setShowForm(true);
  };

  const openEdit = (u: UserRow) => {
    setEditing(u);
    setName(u.name);
    setEmail(u.email);
    setPassword('');
    setRole(u.role);
    setShowForm(true);
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    if (editing) {
      await api.put(`/users/${editing.id}`, {
        name,
        email,
        role,
        ...(password.trim() ? { password: password.trim() } : {}),
      });
      toast.success('User berhasil diperbarui');
    } else {
      await api.post('/users', { name, email, password, role });
      toast.success('User baru berhasil ditambahkan');
    }
    setShowForm(false);
    await load();
  };

  const handleToggle = async (id: number) => {
    await api.patch(`/users/${id}/toggle`);
    toast.info('Status user diperbarui');
    await load();
  };

  const handleDelete = async (id: number) => {
    await api.delete(`/users/${id}`);
    toast.info('User dihapus');
    await load();
  };

  return (
    <div className="space-y-5">
      <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-semibold tracking-tight text-slate-900">Manage Users</h1>
          <p className="text-xs text-slate-500 mt-1">CRUD User & Role (Admin • Kasir • Petugas)</p>
        </div>
        <button
          onClick={openCreate}
          className="inline-flex items-center gap-2 px-4 py-2.5 rounded-2xl bg-slate-900 hover:bg-slate-800 text-white text-sm font-medium"
        >
          <Plus className="w-4 h-4" />
          Tambah
        </button>
      </div>

      {showForm && (
        <form onSubmit={handleSave} className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm grid grid-cols-1 md:grid-cols-4 gap-3">
          <input
            value={name}
            onChange={(e) => setName(e.target.value)}
            required
            placeholder="Nama Lengkap"
            className="px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
          />
          <input
            type="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            required
            placeholder="Email"
            className="px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
          />
          <input
            type="password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            required={!editing}
            placeholder={editing ? 'Password baru (opsional)' : 'Password (min 6)'}
            className="px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
          />
          <div className="flex gap-2">
            <select
              value={role}
              onChange={(e) => setRole(e.target.value as 'admin' | 'kasir' | 'petugas')}
              className="flex-1 px-3 py-2.5 rounded-xl border border-slate-200 text-sm bg-white"
            >
              <option value="admin">Admin</option>
              <option value="kasir">Kasir</option>
              <option value="petugas">Petugas</option>
            </select>
            <button type="submit" className="px-4 py-2.5 rounded-xl bg-slate-900 text-white text-sm font-medium">
              Simpan
            </button>
          </div>
        </form>
      )}

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        {users.map((u) => (
          <div key={u.id} className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm space-y-3">
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="h-10 w-10 rounded-full bg-slate-900 text-white grid place-items-center font-semibold">
                  {u.name.charAt(0).toUpperCase()}
                </div>
                <div>
                  <h3 className="font-bold text-slate-900">{u.name}</h3>
                  <p className="text-xs text-slate-500">{u.email}</p>
                </div>
              </div>
              <span className="px-2.5 py-1 rounded-full text-xs font-semibold bg-slate-100 border border-slate-200 uppercase">
                {u.role}
              </span>
            </div>
            <div className="pt-3 border-t border-slate-100 flex items-center justify-between">
              <span
                className={`px-2.5 py-0.5 rounded-full text-xs font-medium border ${
                  u.is_active
                    ? 'bg-emerald-50 border-emerald-200 text-emerald-700'
                    : 'bg-rose-50 border-rose-200 text-rose-700'
                }`}
              >
                {u.is_active ? 'Active' : 'Nonaktif'}
              </span>
              <div className="flex gap-2">
                <button
                  onClick={() => openEdit(u)}
                  className="inline-flex items-center gap-1 px-3 py-1.5 rounded-xl border border-slate-200 text-xs font-medium"
                >
                  <Edit3 className="w-3.5 h-3.5" />
                  Edit
                </button>
                <button
                  onClick={() => handleToggle(u.id)}
                  className="px-3 py-1.5 rounded-xl border border-slate-200 text-xs font-medium"
                >
                  {u.is_active ? 'Nonaktifkan' : 'Aktifkan'}
                </button>
                <button
                  onClick={() => handleDelete(u.id)}
                  className="p-1.5 rounded-xl border border-rose-200 text-rose-600 hover:bg-rose-50"
                >
                  <Trash2 className="w-3.5 h-3.5" />
                </button>
              </div>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}
