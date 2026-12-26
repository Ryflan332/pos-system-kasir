import { useEffect, useState } from 'react';
import { api, formatRupiah } from '../lib/api';
import { useAuth } from '../context/AuthContext';

interface SalesReport {
  totalTransactions: number;
  totalSales: number;
  totalProductsSold: number;
  totalExpenses: number;
  totalDineIn: number;
  totalTakeAway: number;
  totalCash: number;
  totalQris: number;
}

interface ProfitReport {
  grossRevenue: number;
  totalProductionCost: number;
  netRevenue: number;
  totalExpenses: number;
  netProfit: number;
}

export default function ReportsPage() {
  const { user } = useAuth();
  const [range, setRange] = useState<'today' | 'week' | 'month' | 'custom'>('today');
  const [startDate, setStartDate] = useState('');
  const [endDate, setEndDate] = useState('');
  const [sales, setSales] = useState<SalesReport | null>(null);
  const [profit, setProfit] = useState<ProfitReport | null>(null);

  const loadReports = async () => {
    const params = new URLSearchParams({ range });
    if (range === 'custom' && startDate && endDate) {
      params.set('startDate', startDate);
      params.set('endDate', endDate);
    }

    const salesRes = await api.get<SalesReport>(`/reports/sales?${params.toString()}`);
    setSales(salesRes.data);

    if (user?.role === 'admin') {
      const profitRes = await api.get<ProfitReport>(`/reports/profit?${params.toString()}`);
      setProfit(profitRes.data);
    }
  };

  useEffect(() => {
    if (range !== 'custom' || (startDate && endDate)) {
      loadReports();
    }
  }, [range, startDate, endDate]);

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl sm:text-3xl font-semibold tracking-tight text-slate-900">
            Laporan Penjualan & Laba
          </h1>
          <p className="text-sm text-slate-500 mt-1">
            Perhitungan akurat berdasarkan price_at_transaction
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          {(['today', 'week', 'month', 'custom'] as const).map((r) => (
            <button
              key={r}
              onClick={() => setRange(r)}
              className={`px-4 py-2 rounded-2xl text-sm font-medium transition ${
                range === r
                  ? 'bg-slate-900 text-white shadow-sm'
                  : 'border border-slate-200 bg-white text-slate-700 hover:bg-slate-50'
              }`}
            >
              {r === 'today'
                ? 'Hari Ini'
                : r === 'week'
                ? 'Minggu Ini'
                : r === 'month'
                ? 'Bulan Ini'
                : 'Custom'}
            </button>
          ))}
          {range === 'custom' && (
            <div className="flex items-center gap-2">
              <input
                type="date"
                value={startDate}
                onChange={(e) => setStartDate(e.target.value)}
                className="px-3 py-2 rounded-xl border border-slate-200 bg-white text-sm"
              />
              <input
                type="date"
                value={endDate}
                onChange={(e) => setEndDate(e.target.value)}
                className="px-3 py-2 rounded-xl border border-slate-200 bg-white text-sm"
              />
            </div>
          )}
        </div>
      </div>

      {sales && (
        <div className="rounded-3xl border border-slate-200 bg-white p-6 shadow-sm space-y-4">
          <h3 className="text-base font-semibold text-slate-900">Ringkasan Penjualan</h3>
          <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
            <div className="rounded-2xl border border-slate-200 p-4">
              <p className="text-xs text-slate-500">Total Transaksi</p>
              <p className="text-2xl font-semibold tabular-nums mt-1">{sales.totalTransactions}</p>
            </div>
            <div className="rounded-2xl border border-slate-200 p-4">
              <p className="text-xs text-slate-500">Total Penjualan</p>
              <p className="text-2xl font-semibold tabular-nums text-emerald-700 mt-1">
                {formatRupiah(sales.totalSales)}
              </p>
            </div>
            <div className="rounded-2xl border border-slate-200 p-4">
              <p className="text-xs text-slate-500">Total Produk Terjual</p>
              <p className="text-2xl font-semibold tabular-nums mt-1">
                {sales.totalProductsSold} item
              </p>
            </div>
            <div className="rounded-2xl border border-slate-200 p-4">
              <p className="text-xs text-slate-500">Total Pengeluaran</p>
              <p className="text-2xl font-semibold tabular-nums text-rose-600 mt-1">
                {formatRupiah(sales.totalExpenses)}
              </p>
            </div>
            <div className="rounded-2xl border border-slate-200 bg-slate-50 p-4">
              <p className="text-xs text-slate-500">Total Dine In</p>
              <p className="text-lg font-semibold tabular-nums mt-1">
                {formatRupiah(sales.totalDineIn)}
              </p>
            </div>
            <div className="rounded-2xl border border-slate-200 bg-slate-50 p-4">
              <p className="text-xs text-slate-500">Total Take Away</p>
              <p className="text-lg font-semibold tabular-nums mt-1">
                {formatRupiah(sales.totalTakeAway)}
              </p>
            </div>
            <div className="rounded-2xl border border-slate-200 bg-slate-50 p-4">
              <p className="text-xs text-slate-500">Total Cash</p>
              <p className="text-lg font-semibold tabular-nums mt-1">
                {formatRupiah(sales.totalCash)}
              </p>
            </div>
            <div className="rounded-2xl border border-slate-200 bg-slate-50 p-4">
              <p className="text-xs text-slate-500">Total QRIS</p>
              <p className="text-lg font-semibold tabular-nums text-slate-900 mt-1">
                {formatRupiah(sales.totalQris)}
              </p>
            </div>
          </div>
        </div>
      )}

      {profit && (
        <div className="rounded-3xl border border-slate-200 bg-white p-6 shadow-sm space-y-4">
          <h3 className="text-base font-semibold text-slate-900">Profit / Loss</h3>
          <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div className="rounded-2xl border border-slate-200 bg-white p-5">
              <p className="text-sm text-slate-500">Pendapatan Kotor (Revenue)</p>
              <p className="text-3xl font-semibold tabular-nums text-slate-900 mt-1">
                {formatRupiah(profit.grossRevenue)}
              </p>
            </div>
            <div className="rounded-2xl border border-slate-200 bg-white p-5">
              <p className="text-sm text-slate-500">Pendapatan Bersih (Revenue - HPP)</p>
              <p className="text-3xl font-semibold tabular-nums text-slate-900 mt-1">
                {formatRupiah(profit.netRevenue)}
              </p>
              <p className="text-xs text-slate-500 mt-1">
                HPP: {formatRupiah(profit.totalProductionCost)}
              </p>
            </div>
            <div className="rounded-2xl border border-emerald-200 bg-emerald-50/50 p-5">
              <p className="text-sm text-emerald-700">Laba Bersih (Profit)</p>
              <p className="text-3xl font-semibold tabular-nums text-emerald-700 mt-1">
                {formatRupiah(profit.netProfit)}
              </p>
              <p className="text-xs text-emerald-600 mt-1">
                Pengeluaran: {formatRupiah(profit.totalExpenses)}
              </p>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
