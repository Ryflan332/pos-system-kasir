import { useCallback, useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import {
  BarChart3,
  CheckCircle2,
  Layers,
  Package,
  ReceiptText,
  RefreshCw,
  Users,
  X,
} from 'lucide-react';
import { api, formatRupiah } from '../lib/api';
import LineChartCard from '../components/LineChartCard';

interface SeriesPoint {
  label: string;
  value: number;
}

interface LowStockItem {
  id: number;
  name: string;
  sku: string | null;
  stock: number;
  min_stock: number;
}

interface AdminDashboardData {
  productCount: number;
  pendingOrders: number;
  salesToday: number;
  dailySeries: SeriesPoint[];
  monthlySeries: SeriesPoint[];
  yearlySeries: SeriesPoint[];
  lowStockProducts?: LowStockItem[];
}

export default function DashboardPage() {
  const [data, setData] = useState<AdminDashboardData | null>(null);
  const [loading, setLoading] = useState(true);
  const [lastSync, setLastSync] = useState('—');
  const [showBanner, setShowBanner] = useState(true);

  const fetchDashboard = useCallback(async () => {
    try {
      const res = await api.get<AdminDashboardData>('/reports/admin-dashboard');
      setData(res.data);
      setLastSync(new Date().toLocaleTimeString('id-ID'));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    fetchDashboard();
    const timer = setInterval(fetchDashboard, 5000);
    window.addEventListener('focus', fetchDashboard);
    return () => {
      clearInterval(timer);
      window.removeEventListener('focus', fetchDashboard);
    };
  }, [fetchDashboard]);

  if (loading) return <p className="text-slate-500 text-sm">Memuat dashboard...</p>;
  if (!data) return <p className="text-rose-600 text-sm">Gagal memuat data dashboard.</p>;

  const now = new Date();
  const ddmm = `${String(now.getDate()).padStart(2, '0')}/${String(now.getMonth() + 1).padStart(2, '0')}`;

  return (
    <div className="space-y-5">
      {/* Hero Header Card (Admin Dashboard.png) */}
      <div className="rounded-3xl border border-slate-200 bg-white shadow-sm overflow-hidden">
        <div className="p-5 sm:p-6 flex flex-col gap-4 lg:flex-row lg:items-center lg:justify-between">
          <div className="flex items-center gap-3.5 min-w-0">
            <div className="h-12 w-12 rounded-2xl bg-slate-900 text-white flex flex-col items-center justify-center shadow-sm shrink-0">
              <span className="text-sm font-bold leading-none">A</span>
              <span className="text-[10px] text-slate-300 mt-0.5">{ddmm}</span>
            </div>
            <div className="min-w-0">
              <h1 className="text-2xl sm:text-3xl font-semibold tracking-tight text-slate-900 truncate">
                Admin Dashboard
              </h1>
              <p className="text-sm text-slate-500 mt-0.5">
                Pendapatan Realtime • Users • Laporan • Pending Orders
              </p>
            </div>
          </div>

          <button
            type="button"
            onClick={fetchDashboard}
            className="inline-flex items-center justify-center gap-2 rounded-2xl bg-slate-900 px-5 py-3 text-sm font-medium text-white shadow-sm hover:bg-slate-800 transition"
          >
            <RefreshCw className="w-4 h-4" />
            Refresh
          </button>
        </div>

        <div className="px-5 sm:px-6 py-3 border-t border-slate-200 bg-slate-50 flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2 text-xs">
          <span className="inline-flex items-center gap-2 text-slate-600">
            <span className="h-2 w-2 rounded-full bg-emerald-500 animate-pulse" />
            Auto refresh pendapatan: <strong className="font-medium">10 detik</strong>
          </span>
          <span className="text-slate-500">Last sync: {lastSync}</span>
        </div>
      </div>

      {showBanner && (
        <div className="rounded-2xl border border-emerald-200 bg-emerald-50 px-4 py-3 flex items-center justify-between text-sm text-emerald-800">
          <span className="flex items-center gap-2">
            <CheckCircle2 className="w-4 h-4 text-emerald-600" />
            Ringkasan kasir &amp; stok produk siap dipantau.
          </span>
          <button onClick={() => setShowBanner(false)}>
            <X className="w-4 h-4" />
          </button>
        </div>
      )}

      {/* 3 KPI Cards */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm">
          <div className="flex items-start justify-between">
            <div>
              <div className="text-xs font-medium text-slate-500">Total Produk</div>
              <div className="mt-2 text-3xl font-bold tabular-nums text-slate-900">
                {data.productCount}
              </div>
              <div className="mt-1 text-xs text-slate-500">Jumlah item produk terdaftar</div>
            </div>
            <div className="h-10 w-10 rounded-xl border border-slate-200 bg-slate-50 grid place-items-center">
              <Package className="w-5 h-5 text-slate-700" />
            </div>
          </div>
          <div className="mt-4 pt-3 border-t border-slate-100">
            <Link to="/products" className="text-sm font-semibold text-slate-900 hover:underline">
              Kelola Produk →
            </Link>
          </div>
        </div>

        <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm overflow-hidden relative">
          <div className="absolute inset-x-0 top-0 h-1 bg-emerald-600" />
          <div className="flex items-start justify-between gap-2">
            <div>
              <div className="text-xs font-medium text-slate-500">Pendapatan Hari Ini (Realtime)</div>
              <div className="mt-2 text-3xl font-bold tabular-nums text-slate-900">
                {formatRupiah(data.salesToday)}
              </div>
              <div className="mt-1 text-xs text-slate-500">Akumulasi transaksi lunas hari ini</div>
            </div>
            <span className="px-2.5 py-1 rounded-full text-xs font-medium border border-emerald-200 bg-emerald-50 text-emerald-700 shrink-0">
              Auto refresh
            </span>
          </div>
          <div className="mt-4 pt-3 border-t border-slate-100">
            <Link to="/reports" className="text-sm font-semibold text-emerald-700 hover:underline">
              Lihat Laporan →
            </Link>
          </div>
        </div>

        <div className="rounded-3xl border border-amber-200 bg-amber-50/40 p-5 shadow-sm overflow-hidden relative">
          <div className="absolute inset-x-0 top-0 h-1 bg-amber-500" />
          <div className="flex items-start justify-between">
            <div>
              <div className="text-xs font-medium text-slate-600">Pending Orders</div>
              <div className="mt-2 text-3xl font-bold tabular-nums text-slate-900">
                {data.pendingOrders}
              </div>
              <div className="mt-1 text-xs text-slate-500">Transaksi belum selesai</div>
            </div>
            <div className="h-10 w-10 rounded-xl border border-amber-200 bg-white grid place-items-center">
              <ReceiptText className="w-5 h-5 text-amber-600" />
            </div>
          </div>
          <div className="mt-4 pt-3 border-t border-amber-200/60">
            <Link to="/users" className="text-sm font-semibold text-slate-900 hover:underline">
              Kelola Users →
            </Link>
          </div>
        </div>
      </div>

      {/* 3 Revenue Charts */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-4">
        <LineChartCard
          title="Pendapatan Harian"
          badge="30 hari terakhir"
          points={data.dailySeries.map((p) => ({ label: p.label.slice(8, 10), value: p.value }))}
          color="#10b981"
        />
        <LineChartCard
          title="Pendapatan Bulanan"
          badge="12 bulan terakhir"
          points={data.monthlySeries}
          color="#0f172a"
        />
        <LineChartCard
          title="Pendapatan Tahunan"
          badge="5 tahun terakhir"
          points={data.yearlySeries}
          color="#059669"
        />
      </div>

      {/* Low Stock Alert */}
      {data.lowStockProducts && data.lowStockProducts.length > 0 && (
        <div className="rounded-3xl border border-amber-200 bg-amber-50/50 p-5 shadow-sm space-y-3">
          <div className="flex items-center justify-between">
            <div>
              <h2 className="text-base font-bold text-amber-900">
                Peringatan Stok Menipis ({data.lowStockProducts.length})
              </h2>
              <p className="text-xs text-amber-700">Segera restock produk di bawah batas minimum</p>
            </div>
            <Link
              to="/products"
              className="px-3 py-1.5 rounded-xl bg-amber-600 text-white text-xs font-semibold hover:bg-amber-700"
            >
              Kelola Stok →
            </Link>
          </div>
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-2.5">
            {data.lowStockProducts.map((item) => (
              <div
                key={item.id}
                className="rounded-2xl border border-amber-200 bg-white px-3.5 py-2.5 flex items-center justify-between text-sm"
              >
                <div className="min-w-0 pr-2">
                  <div className="font-semibold text-slate-900 truncate">{item.name}</div>
                  <div className="text-[11px] font-mono text-slate-500">
                    {item.sku || `PRD-${item.id}`} • Min: {item.min_stock}
                  </div>
                </div>
                <span className="px-2.5 py-0.5 rounded-full text-xs font-bold bg-rose-50 border border-rose-200 text-rose-700 shrink-0">
                  Sisa {item.stock}
                </span>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Quick Actions */}
      <div className="space-y-3">
        <div>
          <h2 className="text-lg font-bold text-slate-900">Quick Actions</h2>
          <p className="text-xs text-slate-500">Shortcut ke menu admin</p>
        </div>
        <div className="grid grid-cols-2 lg:grid-cols-4 gap-4">
          <Link to="/products" className="rounded-2xl border border-slate-200 bg-white p-4 shadow-sm hover:border-slate-300 transition">
            <div className="h-9 w-9 rounded-xl border border-slate-200 bg-slate-50 grid place-items-center mb-3">
              <Package className="w-4 h-4 text-slate-800" />
            </div>
            <div className="font-bold text-sm text-slate-900">Manage Products</div>
            <div className="text-xs text-slate-500">CRUD Produk</div>
          </Link>
          <Link to="/users" className="rounded-2xl border border-slate-200 bg-white p-4 shadow-sm hover:border-slate-300 transition">
            <div className="h-9 w-9 rounded-xl border border-slate-200 bg-slate-50 grid place-items-center mb-3">
              <Users className="w-4 h-4 text-slate-800" />
            </div>
            <div className="font-bold text-sm text-slate-900">Manage Users</div>
            <div className="text-xs text-slate-500">CRUD User &amp; Role</div>
          </Link>
          <Link to="/categories" className="rounded-2xl border border-slate-200 bg-white p-4 shadow-sm hover:border-slate-300 transition">
            <div className="h-9 w-9 rounded-xl border border-slate-200 bg-slate-50 grid place-items-center mb-3">
              <Layers className="w-4 h-4 text-slate-800" />
            </div>
            <div className="font-bold text-sm text-slate-900">Manage Categories</div>
            <div className="text-xs text-slate-500">CRUD Kategori</div>
          </Link>
          <Link to="/reports" className="rounded-2xl border border-slate-200 bg-white p-4 shadow-sm hover:border-slate-300 transition">
            <div className="h-9 w-9 rounded-xl border border-emerald-200 bg-emerald-50 grid place-items-center mb-3">
              <BarChart3 className="w-4 h-4 text-emerald-700" />
            </div>
            <div className="font-bold text-sm text-slate-900">Reports</div>
            <div className="text-xs text-slate-500">Stat + Profit/Loss</div>
          </Link>
        </div>
      </div>
    </div>
  );
}
