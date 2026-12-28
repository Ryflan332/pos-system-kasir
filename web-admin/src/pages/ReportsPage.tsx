import { useEffect, useState } from 'react';
import { Download, Printer, RefreshCw } from 'lucide-react';
import { api, formatRupiah } from '../lib/api';
import LineChartCard from '../components/LineChartCard';

interface AdminSummary {
  date: string;
  month: string;
  productCount: number;
  pendingOrders: number;
  daily: {
    grossRevenue: number;
    netRevenue: number;
    cogs: number;
    expenses: number;
  };
  monthly: {
    grossRevenue: number;
    netRevenue: number;
    refunds: number;
    netSales: number;
  };
}

export default function ReportsPage() {
  const today = new Date().toISOString().slice(0, 10);
  const [date, setDate] = useState(today);
  const [month, setMonth] = useState(today.slice(0, 7));
  const [monthsCount, setMonthsCount] = useState(12);
  const [summary, setSummary] = useState<AdminSummary | null>(null);
  const [chartPoints, setChartPoints] = useState<{ label: string; value: number }[]>([]);

  const loadAll = async () => {
    const [sumRes, chartRes] = await Promise.all([
      api.get<AdminSummary>(`/reports/admin-summary?date=${date}&month=${month}`),
      api.get<{ series: { label: string; value: number }[] }>(`/reports/monthly-net?months=${monthsCount}`),
    ]);
    setSummary(sumRes.data);
    setChartPoints(chartRes.data.series);
  };

  useEffect(() => {
    loadAll();
  }, [monthsCount]);

  const exportCsv = () => {
    if (!summary) return;
    const rows = [
      ['Laporan Admin POS Kasir', `Tanggal: ${summary.date}`, `Bulan: ${summary.month}`],
      [],
      ['Bagian', 'Metrik', 'Nilai'],
      ['Ringkasan Umum', 'Jumlah Produk', summary.productCount],
      ['Ringkasan Umum', 'Transaksi Pending', summary.pendingOrders],
      ['Pendapatan Harian', 'Pendapatan Kotor', summary.daily.grossRevenue],
      ['Pendapatan Harian', 'HPP (COGS)', summary.daily.cogs],
      ['Pendapatan Harian', 'Pengeluaran', summary.daily.expenses],
      ['Pendapatan Harian', 'Pendapatan Bersih', summary.daily.netRevenue],
      ['Pendapatan Bulanan', 'Pendapatan Kotor', summary.monthly.grossRevenue],
      ['Pendapatan Bulanan', 'Refund', summary.monthly.refunds],
      ['Pendapatan Bulanan', 'Net Sales', summary.monthly.netSales],
      ['Pendapatan Bulanan', 'Pendapatan Bersih', summary.monthly.netRevenue],
    ];
    const csvContent = '\uFEFF' + rows.map((r) => r.join(',')).join('\n');
    const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `laporan-admin-${summary.date}.csv`;
    a.click();
    URL.revokeObjectURL(url);
  };

  return (
    <div className="space-y-5">
      <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl sm:text-3xl font-semibold tracking-tight text-slate-900">
            Laporan Admin
          </h1>
          <p className="text-xs font-mono text-slate-500 mt-1">Laporan -&gt; Query -&gt; Database</p>
        </div>
        <div className="flex flex-wrap gap-2 print:hidden">
          <button
            type="button"
            onClick={exportCsv}
            disabled={!summary}
            className="inline-flex items-center gap-2 px-4 py-2 rounded-2xl border border-slate-200 bg-white hover:bg-slate-50 text-sm font-medium disabled:opacity-50"
          >
            <Download className="w-4 h-4" />
            Export Excel (CSV)
          </button>
          <button
            type="button"
            onClick={() => window.print()}
            className="inline-flex items-center gap-2 px-4 py-2 rounded-2xl bg-slate-900 hover:bg-slate-800 text-white text-sm font-medium"
          >
            <Printer className="w-4 h-4" />
            Cetak / PDF
          </button>
        </div>
      </div>

      {/* Filter Card (Laporan Admin.png) */}
      <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm space-y-3">
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-3 items-end">
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">
              Tanggal (Harian)
            </label>
            <input
              type="date"
              value={date}
              onChange={(e) => setDate(e.target.value)}
              className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
            />
          </div>
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">
              Bulan (Bulanan)
            </label>
            <input
              type="month"
              value={month}
              onChange={(e) => setMonth(e.target.value)}
              className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
            />
          </div>
          <button
            onClick={loadAll}
            className="w-full py-2.5 rounded-2xl bg-slate-900 hover:bg-slate-800 text-white text-sm font-semibold"
          >
            Terapkan
          </button>
        </div>
        <p className="text-xs text-slate-500">
          *Pilih tanggal untuk laporan harian, pilih bulan untuk ringkasan bulanan.
        </p>
      </div>

      {summary && (
        <>
          {/* Ringkasan Umum */}
          <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm space-y-3">
            <div className="flex items-center justify-between">
              <h2 className="text-base font-bold text-slate-900">Ringkasan Umum</h2>
              <span className="px-2.5 py-1 rounded-full text-xs bg-slate-100 border border-slate-200">
                {summary.date}
              </span>
            </div>
            <div className="grid grid-cols-1 md:grid-cols-3 gap-3">
              <div className="rounded-2xl border border-slate-200 p-4">
                <p className="text-xs text-slate-500">Jumlah Produk</p>
                <p className="text-2xl font-bold mt-1">{summary.productCount}</p>
              </div>
              <div className="rounded-2xl border border-amber-200 bg-amber-50 p-4">
                <p className="text-xs text-amber-700">Transaksi Pending</p>
                <p className="text-2xl font-bold mt-1">{summary.pendingOrders}</p>
              </div>
              <div className="rounded-2xl border border-emerald-200 bg-emerald-50 p-4">
                <p className="text-xs text-emerald-700">Pendapatan Harian (Ringkas)</p>
                <p className="text-2xl font-bold mt-1">{formatRupiah(summary.daily.grossRevenue)}</p>
              </div>
            </div>
          </div>

          <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
            {/* Pendapatan Harian */}
            <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm space-y-3">
              <div className="flex items-center justify-between">
                <h2 className="text-base font-bold text-slate-900">Pendapatan Harian</h2>
                <span className="px-2.5 py-0.5 rounded-full text-xs bg-emerald-50 border border-emerald-200 text-emerald-700">
                  Harian
                </span>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div className="rounded-2xl border border-slate-200 p-3.5">
                  <p className="text-xs text-slate-500">Pendapatan Kotor</p>
                  <p className="text-lg font-bold mt-1">{formatRupiah(summary.daily.grossRevenue)}</p>
                </div>
                <div className="rounded-2xl border border-emerald-200 bg-emerald-50 p-3.5">
                  <p className="text-xs text-emerald-700">Pendapatan Bersih</p>
                  <p className="text-lg font-bold text-emerald-700 mt-1">
                    {formatRupiah(summary.daily.netRevenue)}
                  </p>
                </div>
                <div className="rounded-2xl border border-slate-200 p-3.5">
                  <p className="text-xs text-slate-500">HPP (COGS)</p>
                  <p className="text-lg font-bold mt-1">{formatRupiah(summary.daily.cogs)}</p>
                </div>
                <div className="rounded-2xl border border-slate-200 p-3.5">
                  <p className="text-xs text-slate-500">Pengeluaran</p>
                  <p className="text-lg font-bold text-rose-600 mt-1">
                    {formatRupiah(summary.daily.expenses)}
                  </p>
                </div>
              </div>
              <p className="text-xs font-mono text-slate-500 pt-2 border-t border-slate-100">
                Profit = Revenue - COGS - Expenses
              </p>
            </div>

            {/* Pendapatan Bulanan */}
            <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm space-y-3">
              <div className="flex items-center justify-between">
                <div>
                  <h2 className="text-base font-bold text-slate-900">Pendapatan Bulanan</h2>
                  <p className="text-xs font-mono text-slate-500">Periode: {summary.month}</p>
                </div>
                <span className="px-2.5 py-0.5 rounded-full text-xs bg-slate-100 border border-slate-200 text-slate-700">
                  Bulanan
                </span>
              </div>
              <div className="grid grid-cols-2 gap-3">
                <div className="rounded-2xl border border-slate-200 p-3.5">
                  <p className="text-xs text-slate-500">Pendapatan Kotor</p>
                  <p className="text-lg font-bold mt-1">{formatRupiah(summary.monthly.grossRevenue)}</p>
                </div>
                <div className="rounded-2xl border border-emerald-200 bg-emerald-50 p-3.5">
                  <p className="text-xs text-emerald-700">Pendapatan Bersih</p>
                  <p className="text-lg font-bold text-emerald-700 mt-1">
                    {formatRupiah(summary.monthly.netRevenue)}
                  </p>
                </div>
                <div className="rounded-2xl border border-slate-200 p-3.5">
                  <p className="text-xs text-slate-500">Refund</p>
                  <p className="text-lg font-bold text-rose-600 mt-1">
                    {formatRupiah(summary.monthly.refunds)}
                  </p>
                </div>
                <div className="rounded-2xl border border-slate-200 p-3.5">
                  <p className="text-xs text-slate-500">Net Sales</p>
                  <p className="text-lg font-bold mt-1">{formatRupiah(summary.monthly.netSales)}</p>
                </div>
              </div>
            </div>
          </div>
        </>
      )}

      {/* Grafik Pendapatan Bulanan (Bersih) */}
      <LineChartCard
        title="Grafik Pendapatan Bulanan (Bersih)"
        subtitle={`Endpoint: GET /api/reports/monthly-net?months=${monthsCount}`}
        points={chartPoints}
        color="#10b981"
        headerExtra={
          <div className="flex flex-wrap items-center gap-2">
            <select
              value={monthsCount}
              onChange={(e) => setMonthsCount(Number(e.target.value))}
              className="px-3.5 py-2 rounded-xl border border-slate-200 text-sm bg-white"
            >
              <option value={6}>6 bulan</option>
              <option value={12}>12 bulan</option>
              <option value={24}>24 bulan</option>
            </select>
            <button
              onClick={loadAll}
              className="inline-flex items-center gap-2 px-4 py-2 rounded-xl bg-slate-900 text-white text-sm font-medium"
            >
              <RefreshCw className="w-4 h-4" />
              Muat Ulang
            </button>
          </div>
        }
      />
    </div>
  );
}
