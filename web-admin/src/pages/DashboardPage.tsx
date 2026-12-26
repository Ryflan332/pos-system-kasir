import { useCallback, useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { RefreshCw, LayoutGrid, Package, TrendingUp, Wallet } from 'lucide-react';
import { api, formatRupiah } from '../lib/api';

interface DashboardData {
  activeShift: { id: number; user_name: string; opening_balance: string; opened_at: string } | null;
  salesToday: number;
  expensesToday: number;
  profitToday: number;
  totalTransactionsToday: number;
  totalDineIn: number;
  totalTakeAway: number;
  totalCash: number;
  totalQris: number;
  topProducts: { id: number; name: string; total_qty: number; total_revenue: string }[];
}

export default function DashboardPage() {
  const [data, setData] = useState<DashboardData | null>(null);
  const [loading, setLoading] = useState(true);
  const [lastSync, setLastSync] = useState<string>('—');

  const fetchDashboard = useCallback(async () => {
    try {
      const res = await api.get<DashboardData>('/reports/dashboard');
      setData(res.data);
      setLastSync(new Date().toLocaleTimeString('id-ID'));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    fetchDashboard();
    const timer = setInterval(fetchDashboard, 10000);
    return () => clearInterval(timer);
  }, [fetchDashboard]);

  if (loading) return <p className="text-slate-500 text-sm">Memuat dashboard...</p>;
  if (!data) return <p className="text-rose-600 text-sm">Gagal memuat data dashboard.</p>;

  const todayLabel = new Date().toISOString().slice(0, 10);

  return (
    <div className="space-y-6">
      {/* Header Hero Card (matched to admin/dashboard.blade.php) */}
      <div className="rounded-3xl border border-slate-200 bg-white shadow-sm overflow-hidden">
        <div className="p-5 sm:p-6">
          <div className="flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">
            <div className="flex items-center gap-3 min-w-0">
              <div className="h-11 w-11 rounded-2xl bg-slate-900 text-white grid place-items-center shadow-sm shrink-0">
                <LayoutGrid className="w-5 h-5" />
              </div>
              <div className="min-w-0">
                <h1 className="text-xl sm:text-2xl md:text-3xl font-semibold tracking-tight text-slate-900 truncate">
                  Admin Dashboard
                </h1>
                <p className="text-sm text-slate-500 mt-1">
                  Pendapatan Realtime • Shift • Produk • Laporan
                </p>
              </div>
            </div>

            <div className="flex flex-col sm:flex-row sm:items-center gap-3">
              <div className="rounded-2xl border border-slate-200 bg-white px-4 py-2.5 shadow-sm flex items-center gap-3">
                <div className="h-9 w-9 rounded-xl bg-slate-900 text-white grid place-items-center text-sm font-semibold">
                  {data.activeShift ? 'ON' : 'OFF'}
                </div>
                <div className="text-sm leading-tight">
                  <div className="text-xs text-slate-500">Tanggal • Shift</div>
                  <div className="font-semibold text-slate-900">
                    {todayLabel} • {data.activeShift ? `#${data.activeShift.id}` : 'Closed'}
                  </div>
                </div>
              </div>

              <button
                type="button"
                onClick={fetchDashboard}
                className="inline-flex items-center justify-center gap-2 rounded-2xl border border-slate-200 bg-slate-900 px-4 py-3 text-sm font-medium text-white shadow-sm hover:bg-slate-800 transition active:scale-[.99]"
              >
                <RefreshCw className="w-4 h-4" />
                Refresh
              </button>
            </div>
          </div>
        </div>

        <div className="px-5 sm:px-6 py-3 border-t border-slate-200 bg-slate-50 flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2">
          <div className="text-xs text-slate-600">
            <span className="inline-flex items-center gap-2">
              <span className="h-2 w-2 rounded-full bg-emerald-500 animate-pulse" />
              Auto refresh pendapatan: <span className="font-medium">10 detik</span>
            </span>
          </div>
          <div className="text-xs text-slate-500">Last sync: {lastSync}</div>
        </div>
      </div>

      {/* KPI Cards */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm overflow-hidden relative">
          <div className="absolute inset-x-0 top-0 h-1 bg-emerald-600" />
          <div className="absolute -right-14 -top-14 h-40 w-40 rounded-full bg-emerald-500/10" />
          <div className="relative flex items-start justify-between gap-3">
            <div>
              <div className="text-xs font-medium text-slate-500">Penjualan Hari Ini (Realtime)</div>
              <div className="mt-2 text-3xl font-semibold tabular-nums text-slate-900">
                {formatRupiah(data.salesToday)}
              </div>
              <div className="mt-2 flex items-center gap-2 text-xs text-slate-500">
                <span className="inline-flex items-center gap-1.5 rounded-full border border-emerald-200 bg-emerald-50 px-2.5 py-0.5 text-emerald-700">
                  <span className="h-2 w-2 rounded-full bg-emerald-500 animate-pulse" />
                  {data.totalTransactionsToday} Transaksi
                </span>
              </div>
            </div>
            <div className="h-12 w-12 rounded-2xl border border-slate-200 bg-slate-50 grid place-items-center">
              <TrendingUp className="w-5 h-5 text-emerald-700" />
            </div>
          </div>
          <div className="mt-5 pt-4 border-t border-slate-100">
            <Link to="/reports" className="inline-flex items-center gap-2 text-sm font-medium text-slate-900 hover:underline">
              Lihat Laporan →
            </Link>
          </div>
        </div>

        <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm overflow-hidden relative">
          <div className="absolute inset-x-0 top-0 h-1 bg-slate-900/80" />
          <div className="absolute -right-14 -top-14 h-40 w-40 rounded-full bg-slate-900/5" />
          <div className="relative flex items-start justify-between gap-3">
            <div>
              <div className="text-xs font-medium text-slate-500">Laba Hari Ini</div>
              <div className="mt-2 text-3xl font-semibold tabular-nums text-slate-900">
                {formatRupiah(data.profitToday)}
              </div>
              <div className="mt-2 text-xs text-slate-500">
                Cash: {formatRupiah(data.totalCash)} • QRIS: {formatRupiah(data.totalQris)}
              </div>
            </div>
            <div className="h-12 w-12 rounded-2xl border border-slate-200 bg-slate-50 grid place-items-center">
              <Wallet className="w-5 h-5 text-slate-700" />
            </div>
          </div>
          <div className="mt-5 pt-4 border-t border-slate-100">
            <Link to="/shifts" className="inline-flex items-center gap-2 text-sm font-medium text-slate-900 hover:underline">
              Status Shift →
            </Link>
          </div>
        </div>

        <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm overflow-hidden relative">
          <div className="absolute inset-x-0 top-0 h-1 bg-rose-600" />
          <div className="absolute -right-14 -top-14 h-40 w-40 rounded-full bg-rose-500/10" />
          <div className="relative flex items-start justify-between gap-3">
            <div>
              <div className="text-xs font-medium text-slate-500">Pengeluaran Hari Ini</div>
              <div className="mt-2 text-3xl font-semibold tabular-nums text-rose-700">
                {formatRupiah(data.expensesToday)}
              </div>
              <div className="mt-2 text-xs text-slate-500">
                Dine In: {formatRupiah(data.totalDineIn)} • Take Away: {formatRupiah(data.totalTakeAway)}
              </div>
            </div>
            <div className="h-12 w-12 rounded-2xl border border-slate-200 bg-slate-50 grid place-items-center">
              <Package className="w-5 h-5 text-rose-600" />
            </div>
          </div>
          <div className="mt-5 pt-4 border-t border-slate-100">
            <Link to="/products" className="inline-flex items-center gap-2 text-sm font-medium text-slate-900 hover:underline">
              Kelola Produk →
            </Link>
          </div>
        </div>
      </div>

      {/* Top Products */}
      <div className="rounded-3xl border border-slate-200 bg-white shadow-sm overflow-hidden">
        <div className="px-6 py-4 border-b border-slate-200 flex items-center justify-between">
          <h3 className="text-base font-semibold text-slate-900">Produk Terlaris Hari Ini</h3>
          <span className="text-xs text-slate-500">Top 5</span>
        </div>
        {data.topProducts.length === 0 ? (
          <p className="p-6 text-sm text-slate-500">Belum ada transaksi selesai hari ini.</p>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-sm">
              <thead className="bg-slate-50 text-slate-600 border-b border-slate-200">
                <tr>
                  <th className="px-6 py-3 text-left font-medium">Nama Produk</th>
                  <th className="px-6 py-3 text-right font-medium">Qty Terjual</th>
                  <th className="px-6 py-3 text-right font-medium">Total Pendapatan</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100">
                {data.topProducts.map((p) => (
                  <tr key={p.id} className="hover:bg-slate-50/60">
                    <td className="px-6 py-3 font-medium text-slate-900">{p.name}</td>
                    <td className="px-6 py-3 text-right tabular-nums">{p.total_qty}</td>
                    <td className="px-6 py-3 text-right font-semibold tabular-nums text-slate-900">
                      {formatRupiah(p.total_revenue)}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  );
}
