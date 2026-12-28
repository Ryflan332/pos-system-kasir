import React, { useEffect, useState } from 'react';
import { Save, Store } from 'lucide-react';
import { api } from '../lib/api';
import { useToast } from '../context/ToastContext';

export default function SettingsPage() {
  const toast = useToast();
  const [storeName, setStoreName] = useState('POS Kasir UMKM');
  const [storeAddress, setStoreAddress] = useState('');
  const [storePhone, setStorePhone] = useState('');
  const [receiptFooter, setReceiptFooter] = useState('');
  const [defaultTax, setDefaultTax] = useState('0');
  const [saving, setSaving] = useState(false);

  useEffect(() => {
    api.get<{ settings: Record<string, unknown> }>('/settings').then((res) => {
      const s = res.data.settings;
      if (s) {
        setStoreName(String(s.store_name ?? 'POS Kasir UMKM'));
        setStoreAddress(String(s.store_address ?? ''));
        setStorePhone(String(s.store_phone ?? ''));
        setReceiptFooter(String(s.receipt_footer ?? ''));
        setDefaultTax(String(Number(s.default_tax_percent ?? 0)));
      }
    });
  }, []);

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    try {
      await api.put('/settings', {
        store_name: storeName.trim(),
        store_address: storeAddress.trim(),
        store_phone: storePhone.trim(),
        receipt_footer: receiptFooter.trim(),
        default_tax_percent: Number(defaultTax) || 0,
      });
      toast.success('Pengaturan toko & struk berhasil disimpan');
    } catch {
      toast.error('Gagal menyimpan pengaturan toko');
    } finally {
      setSaving(false);
    }
  };

  return (
    <div className="space-y-5">
      <div className="rounded-3xl border border-slate-200 bg-white p-5 shadow-sm flex items-center gap-3.5">
        <div className="h-11 w-11 rounded-2xl bg-slate-900 text-white grid place-items-center shrink-0">
          <Store className="w-5 h-5" />
        </div>
        <div>
          <h1 className="text-2xl font-semibold tracking-tight text-slate-900">
            Pengaturan Toko &amp; Struk
          </h1>
          <p className="text-xs text-slate-500 mt-0.5">
            Otomatis tercetak di header &amp; footer struk Bluetooth Thermal ESC/POS
          </p>
        </div>
      </div>

      <form onSubmit={handleSave} className="rounded-3xl border border-slate-200 bg-white p-6 shadow-sm space-y-4">
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">Nama Toko / Usaha *</label>
            <input
              value={storeName}
              onChange={(e) => setStoreName(e.target.value)}
              required
              className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
            />
          </div>
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">No. HP / WhatsApp</label>
            <input
              value={storePhone}
              onChange={(e) => setStorePhone(e.target.value)}
              className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
            />
          </div>
          <div className="md:col-span-2">
            <label className="block text-xs font-semibold text-slate-700 mb-1">Alamat Toko</label>
            <input
              value={storeAddress}
              onChange={(e) => setStoreAddress(e.target.value)}
              className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
            />
          </div>
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">Footer Struk (misal WiFi / IG)</label>
            <input
              value={receiptFooter}
              onChange={(e) => setReceiptFooter(e.target.value)}
              className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
            />
          </div>
          <div>
            <label className="block text-xs font-semibold text-slate-700 mb-1">Pajak Default (%)</label>
            <input
              type="number"
              min="0"
              max="100"
              step="0.5"
              value={defaultTax}
              onChange={(e) => setDefaultTax(e.target.value)}
              className="w-full px-3.5 py-2.5 rounded-xl border border-slate-200 text-sm"
            />
          </div>
        </div>

        <button
          type="submit"
          disabled={saving}
          className="inline-flex items-center gap-2 px-5 py-2.5 rounded-2xl bg-slate-900 hover:bg-slate-800 text-white text-sm font-semibold disabled:opacity-60"
        >
          <Save className="w-4 h-4" />
          {saving ? 'Menyimpan...' : 'Simpan Pengaturan'}
        </button>
      </form>
    </div>
  );
}
