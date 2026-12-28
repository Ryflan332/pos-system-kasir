import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/bluetooth_printer_service.dart';
import '../services/offline_service.dart';
import '../theme/app_theme.dart';
import '../utils/format_rupiah.dart';
import '../widgets/app_toast.dart';
import '../widgets/ui_kit.dart';
import 'pos_screen.dart';
import 'qris_payment_screen.dart';

class ProcessPaymentScreen extends StatefulWidget {
  final List<CartItem> items;
  final String orderType;
  final String idempotencyKey;
  final String? notes;
  final num discountAmount;
  final num taxPercent;
  final int? existingTransactionId;
  final String? existingInvoiceNumber;

  const ProcessPaymentScreen({
    super.key,
    required this.items,
    required this.orderType,
    required this.idempotencyKey,
    this.notes,
    this.discountAmount = 0,
    this.taxPercent = 0,
    this.existingTransactionId,
    this.existingInvoiceNumber,
  });

  @override
  State<ProcessPaymentScreen> createState() => _ProcessPaymentScreenState();
}

class _ProcessPaymentScreenState extends State<ProcessPaymentScreen> {
  String _method = 'cash'; // 'cash' | 'qris'
  bool _autoPrint = true;
  bool _submitting = false;
  bool _isOnline = true;
  Map<String, dynamic>? _paidTx;
  late TextEditingController _cashCtrl;

  num get _subtotalAmount => widget.items.fold(0, (s, i) => s + i.subtotal);
  num get _afterDiscount =>
      (_subtotalAmount - widget.discountAmount).clamp(0, double.infinity);
  num get _taxAmount =>
      widget.taxPercent > 0 ? (_afterDiscount * (widget.taxPercent / 100)).round() : 0;
  num get _totalAmount => _afterDiscount + _taxAmount;

  num get _cashReceived =>
      num.tryParse(_cashCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  num get _changeAmount {
    final diff = _cashReceived - _totalAmount;
    return diff > 0 ? diff : 0;
  }

  @override
  void initState() {
    super.initState();
    _cashCtrl = TextEditingController(
      text: formatRupiah(_totalAmount).replaceFirst('Rp ', ''),
    );
    _checkConnectivity();
  }

  Future<void> _checkConnectivity() async {
    final online = await OfflineService.hasInternet();
    if (!mounted) return;
    setState(() {
      _isOnline = online;
      if (!online && _method == 'qris') {
        _method = 'cash';
      }
    });
  }

  @override
  void dispose() {
    _cashCtrl.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _itemsPayload() => widget.items
      .map((c) => {
            'product_id': c.productId,
            'qty': c.qty,
            'price_at_transaction': c.priceAtTransaction,
          })
      .toList();

  Future<void> _confirmCash() async {
    if (_submitting) return;
    if (_cashReceived < _totalAmount) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Uang diterima kurang dari total tagihan!')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      dynamic res;
      if (widget.existingTransactionId != null) {
        await ApiService.put('/transactions/${widget.existingTransactionId}', {
          'order_type': widget.orderType,
          'notes': widget.notes,
          'discount_amount': widget.discountAmount,
          'tax_percent': widget.taxPercent,
          'items': _itemsPayload(),
        });
        res = await ApiService.post('/transactions/${widget.existingTransactionId}/pay-cash', {
          'cash_received': _cashReceived,
        });
      } else {
        res = await ApiService.post('/transactions', {
          'idempotency_key': widget.idempotencyKey,
          'order_type': widget.orderType,
          'hold': false,
          'payment_method': 'cash',
          'cash_received': _cashReceived,
          'discount_amount': widget.discountAmount,
          'tax_percent': widget.taxPercent,
          'notes': widget.notes,
          'items': _itemsPayload(),
        });
      }

      final tx = res['transaction'] as Map<String, dynamic>;
      if (_autoPrint) {
        await BluetoothPrinterService.printTransactionReceipt(tx).catchError((_) {});
      }
      if (!mounted) return;
      setState(() => _paidTx = tx);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Pembayaran berhasil! Kembalian: ${formatRupiah(tx['change_amount'] ?? _changeAmount)}',
          ),
        ),
      );
      Navigator.pop(context, 'paid');
    } catch (e) {
      final online = await OfflineService.hasInternet();
      if (!online && widget.existingTransactionId == null) {
        final payload = {
          'idempotency_key': widget.idempotencyKey,
          'order_type': widget.orderType,
          'hold': false,
          'payment_method': 'cash',
          'cash_received': _cashReceived,
          'discount_amount': widget.discountAmount,
          'tax_percent': widget.taxPercent,
          'notes': widget.notes,
          'items': _itemsPayload(),
        };
        await OfflineService.enqueueTransaction(payload);
        final localTx = {
          'invoice_number': 'OFF-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
          'order_type': widget.orderType,
          'payment_method': 'cash',
          'discount_amount': widget.discountAmount,
          'tax_percent': widget.taxPercent,
          'tax_amount': _taxAmount,
          'total_amount': _totalAmount,
          'cash_received': _cashReceived,
          'change_amount': _changeAmount,
          'items': widget.items
              .map((c) => {
                    'product_name': c.name,
                    'qty': c.qty,
                    'price_at_transaction': c.priceAtTransaction,
                    'subtotal': c.subtotal,
                  })
              .toList(),
        };
        if (_autoPrint) {
          await BluetoothPrinterService.printTransactionReceipt(localTx).catchError((_) {});
        }
        if (!mounted) return;
        AppToast.success(
          context,
          'Mode Offline: Cash disimpan & struk dicetak! Kembalian: ${formatRupiah(_changeAmount)}',
        );
        Navigator.pop(context, 'paid');
        return;
      }
      if (mounted) {
        AppToast.error(context, e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _confirmQris() async {
    if (_submitting) return;
    final online = await OfflineService.hasInternet();
    if (!online) {
      setState(() => _isOnline = false);
      if (mounted) {
        AppToast.error(context, 'QRIS memerlukan koneksi internet.');
      }
      return;
    }
    setState(() => _submitting = true);
    try {
      dynamic res;
      if (widget.existingTransactionId != null) {
        await ApiService.put('/transactions/${widget.existingTransactionId}', {
          'order_type': widget.orderType,
          'notes': widget.notes,
          'discount_amount': widget.discountAmount,
          'tax_percent': widget.taxPercent,
          'items': _itemsPayload(),
        });
        res = await ApiService.post('/transactions/${widget.existingTransactionId}/pay-qris', {});
      } else {
        res = await ApiService.post('/transactions', {
          'idempotency_key': widget.idempotencyKey,
          'order_type': widget.orderType,
          'hold': false,
          'payment_method': 'qris',
          'discount_amount': widget.discountAmount,
          'tax_percent': widget.taxPercent,
          'notes': widget.notes,
          'items': _itemsPayload(),
        });
      }

      final tx = res['transaction'] as Map<String, dynamic>;
      if (!mounted) return;
      final paid = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => QRCodePaymentScreen(transaction: tx)),
      );
      if (paid == true && mounted) {
        Navigator.pop(context, 'paid');
      }
    } catch (e) {
      final online = await OfflineService.hasInternet();
      if (!online && widget.existingTransactionId == null) {
        final payload = {
          'idempotency_key': widget.idempotencyKey,
          'order_type': widget.orderType,
          'hold': false,
          'payment_method': 'cash',
          'cash_received': _cashReceived,
          'discount_amount': widget.discountAmount,
          'tax_percent': widget.taxPercent,
          'notes': widget.notes,
          'items': _itemsPayload(),
        };
        await OfflineService.enqueueTransaction(payload);
        final localTx = {
          'invoice_number': 'OFF-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
          'order_type': widget.orderType,
          'payment_method': 'cash',
          'discount_amount': widget.discountAmount,
          'tax_percent': widget.taxPercent,
          'tax_amount': _taxAmount,
          'total_amount': _totalAmount,
          'cash_received': _cashReceived,
          'change_amount': _changeAmount,
          'items': widget.items
              .map((c) => {
                    'product_name': c.name,
                    'qty': c.qty,
                    'price_at_transaction': c.priceAtTransaction,
                    'subtotal': c.subtotal,
                  })
              .toList(),
        };
        if (_autoPrint) {
          await BluetoothPrinterService.printTransactionReceipt(localTx).catchError((_) {});
        }
        if (!mounted) return;
        AppToast.success(
          context,
          'Mode Offline: Cash disimpan & struk dicetak! Kembalian: ${formatRupiah(_changeAmount)}',
        );
        Navigator.pop(context, 'paid');
        return;
      }
      if (mounted) {
        AppToast.error(context, e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _printManual() async {
    if (_paidTx != null) {
      await BluetoothPrinterService.printTransactionReceipt(_paidTx!);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Struk dikirim ke printer')),
        );
      }
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selesaikan pembayaran terlebih dahulu untuk mencetak struk')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final invoiceLabel = widget.existingInvoiceNumber ?? '#TRX-DRAFT';

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            // Header
            Row(
              children: [
                Expanded(
                  child: Text('Process Payment', style: AppTheme.serifTitle(size: 25)),
                ),
                StatusPill.green('Siap Bayar'),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'ProcessPayment -> PaymentQuery -> DB -> PrintSystem',
              style: AppTheme.mono(size: 11.5),
            ),
            const SizedBox(height: 14),

            // Transaction Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Transaction',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      SmallPillButton(
                        label: '+ New Order',
                        onTap: () => Navigator.pop(context, 'new'),
                      ),
                      const SizedBox(width: 6),
                      SmallPillButton(
                        label: 'Print Struk',
                        icon: Icons.print_outlined,
                        bgColor: AppColors.ink,
                        borderColor: AppColors.ink,
                        textColor: Colors.white,
                        onTap: _printManual,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(invoiceLabel, style: AppTheme.mono(size: 12)),
                      const Text(
                        'Status: Pending Payment',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.amber,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Items
                  for (final item in widget.items)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'x${item.qty} @ ${formatRupiah(item.priceAtTransaction)}',
                                  style: const TextStyle(fontSize: 12, color: AppColors.muted),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            formatRupiah(item.subtotal),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        _sumRow('Subtotal', formatRupiah(_totalAmount)),
                        _sumRow('Tax', 'Rp 0'),
                        _sumRow('Discount', 'Rp 0'),
                        const Divider(height: 18, color: AppColors.border),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'TOTAL',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                            Text(
                              formatRupiah(_totalAmount),
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: AppColors.ink,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Tips: centang Auto print receipt di kanan supaya setelah bayar langsung pindah ke struk & print otomatis.',
                    style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Pembayaran Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Pembayaran',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: Checkbox(
                          value: _autoPrint,
                          activeColor: AppColors.purple,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                          onChanged: (v) => setState(() => _autoPrint = v ?? true),
                        ),
                      ),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => setState(() => _autoPrint = !_autoPrint),
                        child: const Text(
                          'Auto print receipt',
                          style: TextStyle(fontSize: 12.5, color: AppColors.ink),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Segmented Toggle: Cash | QRIS Dinamis
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _MethodSegment(
                            label: 'Cash',
                            icon: Icons.payments_outlined,
                            active: _method == 'cash',
                            onTap: () => setState(() => _method = 'cash'),
                          ),
                        ),
                        Expanded(
                          child: _MethodSegment(
                            label: _isOnline ? 'QRIS Dinamis' : 'QRIS (Offline)',
                            icon: Icons.qr_code_2_rounded,
                            active: _method == 'qris',
                            onTap: () {
                              if (!_isOnline) {
                                AppToast.error(context, 'QRIS memerlukan koneksi internet.');
                              }
                              setState(() => _method = 'qris');
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  if (_method == 'cash') ...[
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Uang Diterima',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink),
                        ),
                        Text(
                          'Auto hitung kembalian',
                          style: TextStyle(fontSize: 12, color: AppColors.muted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    RupiahInputBox(
                      controller: _cashCtrl,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        SmallPillButton(
                          label: 'Uang Pas',
                          onTap: () => setState(() {
                            _cashCtrl.text = formatRupiah(_totalAmount).replaceFirst('Rp ', '');
                          }),
                        ),
                        SmallPillButton(
                          label: 'Rp 30.000',
                          onTap: () => setState(() => _cashCtrl.text = '30.000'),
                        ),
                        SmallPillButton(
                          label: 'Rp 50.000',
                          onTap: () => setState(() => _cashCtrl.text = '50.000'),
                        ),
                        SmallPillButton(
                          label: 'Rp 100.000',
                          onTap: () => setState(() => _cashCtrl.text = '100.000'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      decoration: BoxDecoration(
                        color: AppColors.greenBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.greenBorder),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Kembalian',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.greenDark,
                            ),
                          ),
                          Text(
                            formatRupiah(_changeAmount),
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: AppColors.greenDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: _submitting ? null : _confirmCash,
                        style: FilledButton.styleFrom(backgroundColor: AppColors.greenDark),
                        icon: const Icon(Icons.check_circle_outline, size: 19),
                        label: Text(
                          _submitting ? 'Memproses...' : 'Konfirmasi Bayar Cash',
                          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ] else ...[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _isOnline ? AppColors.purpleLight : AppColors.redBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _isOnline ? AppColors.purpleBorder : AppColors.redBorder,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _isOnline ? Icons.qr_code_2_rounded : Icons.wifi_off_rounded,
                            color: _isOnline ? AppColors.purple : AppColors.redDark,
                            size: 28,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _isOnline
                                  ? 'Sistem akan membuat kode QRIS Dinamis sesuai nominal tagihan dan memantau status pembayaran otomatis.'
                                  : 'QRIS memerlukan koneksi internet.',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: _isOnline ? FontWeight.w400 : FontWeight.w700,
                                color: _isOnline ? AppColors.slate700 : AppColors.redDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton.icon(
                        onPressed: (_submitting || !_isOnline) ? null : _confirmQris,
                        style: FilledButton.styleFrom(backgroundColor: AppColors.purple),
                        icon: const Icon(Icons.qr_code_scanner_rounded, size: 19),
                        label: Text(
                          !_isOnline
                              ? 'QRIS Dinonaktifkan (Offline)'
                              : (_submitting ? 'Membuat QRIS...' : 'Buat QRIS Dinamis'),
                          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 14),

            OutlinedButton.icon(
              onPressed: () => Navigator.pop(context, 'pending'),
              icon: const Icon(Icons.assignment_outlined, size: 18),
              label: const Text('Lihat Pending Orders'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sumRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
          Text(value, style: const TextStyle(fontSize: 13, color: AppColors.ink)),
        ],
      ),
    );
  }
}

class _MethodSegment extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  const _MethodSegment({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? AppColors.ink : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 17, color: active ? Colors.white : AppColors.muted),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : AppColors.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
