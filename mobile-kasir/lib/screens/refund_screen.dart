import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/bluetooth_printer_service.dart';
import '../theme/app_theme.dart';
import '../utils/format_rupiah.dart';
import '../widgets/ui_kit.dart';

class RefundScreen extends StatefulWidget {
  final Map<String, dynamic> transaction;
  const RefundScreen({super.key, required this.transaction});

  @override
  State<RefundScreen> createState() => _RefundScreenState();
}

class _RefundScreenState extends State<RefundScreen> {
  late List<dynamic> _items;
  late List<int> _refundQtys;
  String _refundMethod = 'cash';
  final _noteCtrl = TextEditingController();
  bool _autoPrint = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _items = (widget.transaction['items'] as List<dynamic>?) ?? [];
    _refundQtys = List<int>.filled(_items.length, 0);
    if (_items.isNotEmpty) {
      _refundQtys[0] = 1;
    }
    final origMethod = (widget.transaction['payment_method'] ?? 'cash').toString();
    _refundMethod = origMethod == 'qris' ? 'qris' : 'cash';
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  num get _totalRefund {
    num total = 0;
    for (int i = 0; i < _items.length; i++) {
      final price = num.tryParse(_items[i]['price_at_transaction']?.toString() ?? '0') ?? 0;
      total += price * _refundQtys[i];
    }
    return total;
  }

  void _clearAll() {
    setState(() {
      for (int i = 0; i < _refundQtys.length; i++) {
        _refundQtys[i] = 0;
      }
    });
  }

  Future<void> _submitRefund() async {
    if (_totalRefund <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih minimal 1 item untuk di-refund')),
      );
      return;
    }
    if (_noteCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Catatan refund wajib diisi')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final refundItems = <Map<String, dynamic>>[];
      for (int i = 0; i < _items.length; i++) {
        if (_refundQtys[i] > 0) {
          refundItems.add({
            'product_id': _items[i]['product_id'],
            'qty': _refundQtys[i],
          });
        }
      }
      await ApiService.post('/transactions/${widget.transaction['id']}/refund', {
        'method': _refundMethod,
        'notes': _noteCtrl.text.trim(),
        'items': refundItems,
      });

      if (_autoPrint) {
        await BluetoothPrinterService.printTransactionReceipt(widget.transaction)
            .catchError((_) {});
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Refund berhasil diproses & disimpan')),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final invoice = (widget.transaction['invoice_number'] ?? '-').toString();
    final origMethod = (widget.transaction['payment_method'] ?? 'cash').toString().toUpperCase();

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            Text('Refund', style: AppTheme.serifTitle(size: 26)),
            const SizedBox(height: 4),
            Text(
              'Refund transaksi: $invoice',
              style: const TextStyle(fontSize: 13, color: AppColors.muted),
            ),
            const SizedBox(height: 14),

            // Original Method Card
            AppCard(
              backgroundColor: AppColors.purpleLight.withValues(alpha: 0.45),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'METODE PEMBAYARAN ASLI',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.muted,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            StatusPill.green(
                              origMethod == 'CASH' ? 'CASH / TUNAI' : origMethod,
                              showDot: false,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Total Asli: ${formatRupiah(widget.transaction['total_amount'])}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontStyle: FontStyle.italic,
                                color: AppColors.slate700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text(
                        'STATUS',
                        style: TextStyle(fontSize: 10.5, color: AppColors.muted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        (widget.transaction['payment_status'] ?? 'PAID').toString().toUpperCase(),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Daftar Item Refund Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Daftar Item Refund',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                      GestureDetector(
                        onTap: _clearAll,
                        child: const Text(
                          'KOSONGKAN SEMUA',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.redDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (int i = 0; i < _items.length; i++) ...[
                    _RefundItemRow(
                      name: (_items[i]['product_name'] ?? 'Produk').toString(),
                      maxQty: (_items[i]['qty'] as num?)?.toInt() ?? 1,
                      price: num.tryParse(_items[i]['price_at_transaction']?.toString() ?? '0') ?? 0,
                      qty: _refundQtys[i],
                      onChanged: (val) => setState(() => _refundQtys[i] = val),
                    ),
                    if (i < _items.length - 1) const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Total & Action Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.ink,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TOTAL DANA PENGEMBALIAN',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.hint,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          formatRupiah(_totalRefund),
                          style: const TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'METODE PENGEMBALIAN',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _RefundMethodCard(
                          label: 'Cash / Tunai',
                          icon: Icons.payments_outlined,
                          selected: _refundMethod == 'cash',
                          onTap: () => setState(() => _refundMethod = 'cash'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _RefundMethodCard(
                          label: 'QRIS / E-Wallet',
                          icon: Icons.qr_code_2_rounded,
                          selected: _refundMethod == 'qris',
                          onTap: () => setState(() => _refundMethod = 'qris'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Catatan Refund *',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _noteCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Kenapa di-refund? (Misal: Barang rusak / Batal)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value: _autoPrint,
                          activeColor: AppColors.red,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                          onChanged: (v) => setState(() => _autoPrint = v ?? true),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _autoPrint = !_autoPrint),
                            child: const Text(
                              'Cetak struk pengembalian secara otomatis',
                              style: TextStyle(fontSize: 12.5, color: AppColors.ink),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton.icon(
                      onPressed: _submitting ? null : _submitRefund,
                      style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                      icon: const Icon(Icons.assignment_return_outlined, size: 18),
                      label: Text(
                        _submitting ? 'Memproses...' : 'Proses & Simpan Refund',
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text(
                        'BATAL',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RefundItemRow extends StatelessWidget {
  final String name;
  final int maxQty;
  final num price;
  final int qty;
  final ValueChanged<int> onChanged;

  const _RefundItemRow({
    required this.name,
    required this.maxQty,
    required this.price,
    required this.qty,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tersedia untuk refund: $maxQty',
                      style: const TextStyle(fontSize: 12, color: AppColors.green),
                    ),
                  ],
                ),
              ),
              Text(
                formatRupiah(price),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'JUMLAH YANG DIKEMBALIKAN',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.muted),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.redBorder, width: 1.3),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: qty > 0 ? () => onChanged(qty - 1) : null,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        child: Icon(Icons.remove, size: 16, color: AppColors.redDark),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        '$qty',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AppColors.redDark,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: qty < maxQty ? () => onChanged(qty + 1) : null,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        child: Icon(Icons.add, size: 16, color: AppColors.redDark),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RefundMethodCard extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _RefundMethodCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? AppColors.redBg.withValues(alpha: 0.35) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppColors.red : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: selected ? AppColors.redDark : AppColors.ink),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.redDark : AppColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
