import 'dart:async';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../services/api_service.dart';
import '../services/bluetooth_printer_service.dart';
import '../utils/format_rupiah.dart';

class QRCodePaymentScreen extends StatefulWidget {
  final Map<String, dynamic> transaction;
  const QRCodePaymentScreen({super.key, required this.transaction});

  @override
  State<QRCodePaymentScreen> createState() => _QRCodePaymentScreenState();
}

class _QRCodePaymentScreenState extends State<QRCodePaymentScreen> {
  late Map<String, dynamic> _tx;
  Timer? _pollTimer;
  Timer? _countdownTimer;
  Duration _remaining = Duration.zero;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _tx = widget.transaction;
    _updateCountdown();

    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) => _refreshStatus());
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) => _updateCountdown());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _countdownTimer?.cancel();
    super.dispose();
  }

  void _updateCountdown() {
    final expStr = _tx['expired_at']?.toString();
    if (expStr == null) return;
    final exp = DateTime.tryParse(expStr);
    if (exp == null) return;
    final diff = exp.difference(DateTime.now());
    setState(() {
      _remaining = diff.isNegative ? Duration.zero : diff;
    });
  }

  Future<void> _refreshStatus() async {
    if (_checking) return;
    setState(() => _checking = true);
    try {
      final res = await ApiService.get('/transactions/${_tx['id']}/payment-status');
      final status = res['payment_status'];
      if (status == 'paid') {
        _pollTimer?.cancel();
        _countdownTimer?.cancel();
        final fullTx = res['transaction'] as Map<String, dynamic>;
        await BluetoothPrinterService.printTransactionReceipt(fullTx);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pembayaran QRIS berhasil! Struk dicetak.')),
          );
          Navigator.of(context).pop(true);
        }
      } else if (status == 'expired' || status == 'cancelled') {
        _pollTimer?.cancel();
        if (mounted) {
          setState(() => _tx = res['transaction']);
        }
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _cancelPayment() async {
    await ApiService.post('/transactions/${_tx['id']}/cancel-payment', {});
    if (mounted) Navigator.of(context).pop(false);
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final qrisString = (_tx['qris_string'] ?? '').toString();
    final amount = _tx['qris_amount'] ?? _tx['total_amount'] ?? 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran QRIS Dinamis')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Text('Invoice: ${_tx['invoice_number']}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(
              formatRupiah(amount),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _remaining.inSeconds > 0 ? const Color(0xFFECFDF5) : const Color(0xFFFFF1F2),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: _remaining.inSeconds > 0
                      ? const Color(0xFFA7F3D0)
                      : const Color(0xFFFECDD3),
                ),
              ),
              child: Text(
                'Berlaku: ${_formatDuration(_remaining)}',
                style: TextStyle(
                  color: _remaining.inSeconds > 0
                      ? const Color(0xFF047857)
                      : const Color(0xFFBE123C),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (qrisString.isNotEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: QrImageView(
                    data: qrisString,
                    version: QrVersions.auto,
                    size: 220,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            const Text('Auto-refresh status setiap 5 detik...',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 13)),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _cancelPayment,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFE11D48),
                      side: const BorderSide(color: Color(0xFFFECDD3)),
                    ),
                    child: const Text('Batalkan'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _checking ? null : _refreshStatus,
                    child: Text(_checking ? 'Mengecek...' : 'Refresh Status'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
