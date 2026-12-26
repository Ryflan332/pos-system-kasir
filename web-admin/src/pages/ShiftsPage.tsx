import React, { useEffect, useState } from 'react';
import { Info, Plus, X } from 'lucide-react';
import { api, formatRupiah } from '../lib/api';

interface Shift {
  id: number;
  user_name: string;
  opening_balance: string;
  closing_balance: string | null;
  total_sales: string;
  total_expenses: string;
  gross_revenue: string;
  net_revenue: string;
  net_profit: string;
  opened_at: string;
  closed_at: string | null;
  status: 'open' | 'closed';
}

export default function ShiftsPage() {
  const [shifts, setShifts] = useState<Shift[]>([]);
  const [activeShift, setActiveShift] = useState<Shift | null>(null);
  const [openingBalance, setOpeningBalance] = useState('100000');
  const [error, setError] = useState('');

  const loadData = async () => {
    const [listRes, activeRes] = await Promise.all([
      api.get<{ shifts: Shift[] }>('/shifts'),
      api.get<{ shift: Shift | null }>('/shifts/active'),
    ]);
    setShifts(listRes.data.shifts);
    setActiveShift(activeRes.data.shift);
  };

  useEffect(() => {
    loadData();
  }, []);

  const handleOpenShift = async (e: React.FormEvent) => {
    e.preventDefault();
    setError('');
    try {
      await api.post('/shifts/open', { opening_balance: Number(openingBalance) });
      await loadData();
    } catch (err: unknown) {
      setError(
        (err as { response?: { data?: { error?: string } } })?.response?.data?.error ||
          'Gagal membuka shift'
      );
    }
  };

  const handleCloseShift = async () => {
    setError('');
    try {
      await api.post('/shifts/close', {});
      await loadData();
    } catch (err: unknown) {
      setError(
        (err as { response?: { data?: { error?: string } } })?.response?.data?.error ||
          'Gagal menutup shift'
      );
    }
  };

  const shiftOpen = Boolean(activeShift);

  return (
    <div className="space-y-5">
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div>
          <h1 className="text-2xl sm:text-3xl font-semibold tracking-tight text-slate-900">
            Status Shift Penjualan
          </h1>
          <p className="text-sm text-slate-500 mt-1">Open Shift • Close Shift • Status Shift</p>

          <div className="mt-3">
            {shiftOpen ? (
              <span className="inline-flex items-center gap-2 rounded-full border border-emerald-200 bg-emerald-50 px-3 py-1.5 text-sm font-medium text-emerald-700">
                <span className="h-2 w-2 rounded-full bg-emerald-500" />
                Shift Open (#{activeShift?.id} • {activeShift?.user_name})
              </span>
            ) : (
              <span className="inline-flex items-center gap-2 rounded-full border border-rose-200 bg-rose-50 px-3 py-1.5 text-sm font-medium text-rose-700">
                <span className="h-2 w-2 rounded-full bg-rose-500" />
                Shift Closed
              </span>
            )}
          </div>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          {!shiftOpen ? (
            <form onSubmit={handleOpenShift} className="flex flex-wrap items-center gap-2">
              <input
                type="number"
                value={openingBalance}
                onChange={(e) => setOpeningBalance(e.target.value)}
                required
                placeholder="Saldo awal"
                className="w-40 rounded-2xl border border-slate-200 bg-white px-3.5 py-2.5 text-sm outline-none focus:ring-2 focus:ring-slate-900/10"
              />
              <button
                type="submit"
                className="inline-flex items-center gap-2 px-4 py-2.5 rounded-2xl text-sm font-semibold bg-emerald-600 text-white hover:bg-emerald-500 transition shadow-sm"
              >
                <Plus className="w-4 h-4" />
                Open Shift
              </button>
            </form>
          ) : (
            <button
              onClick={handleCloseShift}
              className="inline-flex items-center gap-2 px-4 py-2.5 rounded-2xl text-sm font-semibold bg-rose-600 text-white hover:bg-rose-500 transition shadow-sm"
            >
              <X className="w-4 h-4" />
              Close Shift
            </button>
          )}
        </div>
      </div>

      {error && (
        <div className="p-3.5 rounded-2xl bg-rose-50 border border-rose-200 text-rose-700 text-sm">
          {error}
        </div>
      )}

      <div className="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm">
        <div className="flex items-start gap-3">
          <Info className="w-5 h-5 text-slate-500 mt-0.5 shrink-0" />
          <div className="text-sm text-slate-600">
            <div className="font-semibold text-slate-900">Catatan</div>
            <ul className="list-disc pl-5 mt-2 space-y-1">
              <li>Kasir tidak bisa transaksi jika shift belum dibuka.</li>
              <li>Hanya boleh ada 1 shift berstatus Open secara bersamaan.</li>
              <li>Saat Close Shift, total penjualan, pengeluaran, dan laba bersih dihitung otomatis.</li>
            </ul>
          </div>
        </div>
      </div>

      <div className="rounded-2xl border border-slate-200 bg-white shadow-sm overflow-x-auto">
        <table className="w-full text-sm">
          <thead className="bg-slate-50 text-slate-600 border-b border-slate-200">
            <tr>
              <th className="px-4 py-3 text-left font-medium">ID</th>
              <th className="px-4 py-3 text-left font-medium">Kasir</th>
              <th className="px-4 py-3 text-left font-medium">Status</th>
              <th className="px-4 py-3 text-right font-medium">Penjualan</th>
              <th className="px-4 py-3 text-right font-medium">Pengeluaran</th>
              <th className="px-4 py-3 text-right font-medium">Pendapatan Bersih</th>
              <th className="px-4 py-3 text-right font-medium">Laba Bersih</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-slate-100">
            {shifts.map((s) => (
              <tr key={s.id} className="hover:bg-slate-50/60">
                <td className="px-4 py-3 font-medium">#{s.id}</td>
                <td className="px-4 py-3">{s.user_name}</td>
                <td className="px-4 py-3">
                  <span
                    className={`inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full text-xs font-medium border ${
                      s.status === 'open'
                        ? 'bg-emerald-50 border-emerald-200 text-emerald-700'
                        : 'bg-slate-100 border-slate-200 text-slate-700'
                    }`}
                  >
                    {s.status === 'open' ? 'Open' : 'Closed'}
                  </span>
                </td>
                <td className="px-4 py-3 text-right tabular-nums">{formatRupiah(s.total_sales)}</td>
                <td className="px-4 py-3 text-right tabular-nums text-rose-600">
                  {formatRupiah(s.total_expenses)}
                </td>
                <td className="px-4 py-3 text-right tabular-nums">{formatRupiah(s.net_revenue)}</td>
                <td className="px-4 py-3 text-right font-semibold tabular-nums text-emerald-700">
                  {formatRupiah(s.net_profit)}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}
