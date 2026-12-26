import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/bluetooth_printer_service.dart';
import '../theme/app_theme.dart';
import '../utils/format_rupiah.dart';
import '../widgets/ui_kit.dart';
import 'refund_screen.dart';

class ReportScreen extends StatefulWidget {
  const ReportScreen({super.key});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  List<dynamic> _shifts = [];
  int? _selectedShiftId;
  Map<String, dynamic>? _sales;
  List<dynamic> _topProducts = [];
  List<dynamic> _transactions = [];
  final Map<int, Map<String, dynamic>> _txDetailCache = {};
  final Set<int> _expandedIds = {};
  String _search = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final shiftsRes = await ApiService.get('/shifts').catchError((_) => {'shifts': []});
      final shifts = (shiftsRes['shifts'] as List?) ?? [];

      int? targetShiftId = _selectedShiftId;
      if (targetShiftId == null && shifts.isNotEmpty) {
        final openShift = shifts.cast<Map<String, dynamic>>().firstWhere(
              (s) => s['status'] == 'open',
              orElse: () => shifts.first as Map<String, dynamic>,
            );
        targetShiftId = openShift['id'] as int?;
      }

      final salesUrl = targetShiftId != null
          ? '/reports/sales?shift_id=$targetShiftId'
          : '/reports/sales?scope=active_shift';
      final txUrl = targetShiftId != null
          ? '/transactions?shift_id=$targetShiftId'
          : '/transactions?shift_id=0';

      final results = await Future.wait([
        ApiService.get(salesUrl),
        ApiService.get('/reports/dashboard').catchError((_) => {'topProducts': []}),
        ApiService.get(txUrl).catchError((_) => {'transactions': []}),
      ]);
      if (!mounted) return;
      setState(() {
        _shifts = shifts;
        _selectedShiftId = targetShiftId;
        _sales = results[0] as Map<String, dynamic>;
        _topProducts = (results[1]['topProducts'] as List?) ?? [];
        _transactions = (results[2]['transactions'] as List?) ?? [];
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleDetail(int id) async {
    if (_expandedIds.contains(id)) {
      setState(() => _expandedIds.remove(id));
      return;
    }
    if (!_txDetailCache.containsKey(id)) {
      try {
        final res = await ApiService.get('/transactions/$id');
        _txDetailCache[id] = res['transaction'] as Map<String, dynamic>;
      } catch (_) {}
    }
    if (mounted) setState(() => _expandedIds.add(id));
  }

  Future<void> _openRefund(int id) async {
    Map<String, dynamic>? tx = _txDetailCache[id];
    if (tx == null) {
      final res = await ApiService.get('/transactions/$id');
      tx = res['transaction'] as Map<String, dynamic>;
      _txDetailCache[id] = tx;
    }
    if (!mounted) return;
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => RefundScreen(transaction: tx!)),
    );
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _sales == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final totalTrx = num.tryParse(_sales?['totalTransactions']?.toString() ?? '0')?.toInt() ?? 0;
    final totalSales = num.tryParse(_sales?['totalSales']?.toString() ?? '0') ?? 0;
    final avgTrx = totalTrx > 0 ? (totalSales / totalTrx) : 0;

    final filteredTxs = _transactions.where((t) {
      if (_search.isEmpty) return true;
      final q = _search.toLowerCase();
      return (t['invoice_number'] ?? '').toString().toLowerCase().contains(q) ||
          (t['cashier_name'] ?? '').toString().toLowerCase().contains(q);
    }).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          // Header
          Row(
            children: [
              Expanded(child: Text('Daily Report', style: AppTheme.serifTitle(size: 25))),
              SmallPillButton(
                label: 'Print',
                icon: Icons.print_outlined,
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Gunakan menu Printer untuk cetak laporan')),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 2),
          const Text(
            'Rekap produk & detail transaksi',
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          if (_shifts.isNotEmpty) ...[
            const SizedBox(height: 10),
            DropdownButtonFormField<int>(
              initialValue: _selectedShiftId,
              decoration: const InputDecoration(
                labelText: 'Filter Per Shift',
                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              ),
              items: _shifts.map((s) {
                final id = s['id'] as int;
                final status = s['status'] == 'open' ? 'OPEN' : 'CLOSED';
                final kasir = (s['user_name'] ?? 'Kasir').toString();
                return DropdownMenuItem<int>(
                  value: id,
                  child: Text('Shift #$id • $kasir ($status)'),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() => _selectedShiftId = val);
                  _load();
                }
              },
            ),
          ],
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: StatusPill.green(formatDateId(DateTime.now())),
          ),
          const SizedBox(height: 14),

          // Summary Cards
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Jumlah Transaksi',
                        style: TextStyle(fontSize: 13, color: AppColors.muted)),
                    RichText(
                      text: TextSpan(
                        text: '$totalTrx ',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
                        children: const [
                          TextSpan(
                            text: 'trx',
                            style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: totalTrx > 0 ? (totalTrx / 50).clamp(0.15, 1.0) : 0.0,
                    minHeight: 6,
                    backgroundColor: AppColors.borderLight,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.ink),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          AppCard(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Total Sales',
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    const SizedBox(height: 4),
                    Text(
                      formatRupiah(totalSales),
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                  ],
                ),
                const Text('Omzet total hari ini',
                    style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          AppCard(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Rata-rata / Transaksi',
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    const SizedBox(height: 4),
                    Text(
                      formatRupiah(avgTrx),
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                  ],
                ),
                const Text('Sales ÷ jumlah trx',
                    style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Rekap Produk Table
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Rekap Produk',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink)),
                          SizedBox(height: 2),
                          Text('Total qty & omzet per produk',
                              style: TextStyle(fontSize: 12, color: AppColors.muted)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppColors.bg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Text(
                        'Urut omzet tertinggi',
                        style: TextStyle(fontSize: 11.5, color: AppColors.slate700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Row(
                  children: [
                    Expanded(
                        flex: 4,
                        child: Text('Produk', style: TextStyle(fontSize: 12, color: AppColors.muted))),
                    Expanded(
                        flex: 1,
                        child: Text('Qty',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: AppColors.muted))),
                    Expanded(
                        flex: 3,
                        child: Text('Omzet',
                            textAlign: TextAlign.right,
                            style: TextStyle(fontSize: 12, color: AppColors.muted))),
                  ],
                ),
                const Divider(height: 14, color: AppColors.borderLight),
                if (_topProducts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text('Belum ada penjualan produk hari ini.',
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  )
                else
                  for (final p in _topProducts)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: Text((p['name'] ?? '-').toString(),
                                style: const TextStyle(fontSize: 13, color: AppColors.ink)),
                          ),
                          Expanded(
                            flex: 1,
                            child: Text('${p['total_qty']}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 13, color: AppColors.ink)),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              formatRupiah(p['total_revenue']),
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink),
                            ),
                          ),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Detail Transaksi
          const Text(
            'Detail Transaksi',
            style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: AppColors.ink),
          ),
          const SizedBox(height: 10),
          TextField(
            onChanged: (v) => setState(() => _search = v),
            decoration: InputDecoration(
              hintText: 'Cari no transaksi / kasir...',
              prefixIcon: const Icon(Icons.search, color: AppColors.muted),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          const SizedBox(height: 12),

          for (final t in filteredTxs) ...[
            _TransactionReportCard(
              tx: t as Map<String, dynamic>,
              detail: _txDetailCache[t['id']],
              expanded: _expandedIds.contains(t['id']),
              onToggleDetail: () => _toggleDetail(t['id'] as int),
              onRefund: () => _openRefund(t['id'] as int),
              onPrint: () async {
                final detail = _txDetailCache[t['id']] ??
                    (await ApiService.get('/transactions/${t['id']}'))['transaction'];
                await BluetoothPrinterService.printTransactionReceipt(detail);
              },
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _TransactionReportCard extends StatelessWidget {
  final Map<String, dynamic> tx;
  final Map<String, dynamic>? detail;
  final bool expanded;
  final VoidCallback onToggleDetail;
  final VoidCallback onRefund;
  final VoidCallback onPrint;

  const _TransactionReportCard({
    required this.tx,
    required this.detail,
    required this.expanded,
    required this.onToggleDetail,
    required this.onRefund,
    required this.onPrint,
  });

  @override
  Widget build(BuildContext context) {
    final isPaid = tx['payment_status'] == 'paid';
    final refundedAmount = num.tryParse(tx['refunded_amount']?.toString() ?? '0') ?? 0;
    final method = (tx['payment_method'] ?? 'cash').toString().toUpperCase();
    final created = DateTime.tryParse(tx['created_at']?.toString() ?? '')?.toLocal();
    final timeStr = created != null ? formatTimeWib(created) : '-';
    final cashier = (tx['cashier_name'] ?? 'kasir').toString();
    final items = (detail?['items'] as List<dynamic>?) ?? [];

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  (tx['invoice_number'] ?? '-').toString(),
                  style: AppTheme.mono(size: 11.5, color: AppColors.ink, weight: FontWeight.w700),
                ),
              ),
              isPaid
                  ? StatusPill.green('PAID', showDot: false)
                  : StatusPill.amber((tx['payment_status'] ?? 'PENDING').toString().toUpperCase()),
              if (refundedAmount > 0) StatusPill.red('REFUND', showDot: false),
              method == 'QRIS'
                  ? StatusPill.purple('QRIS')
                  : StatusPill.green(method, showDot: false),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$timeStr • $cashier',
                      style: const TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Status: ${tx['status'] ?? '-'}',
                      style: const TextStyle(fontSize: 11.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              Text(
                formatRupiah(tx['total_amount']),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              SmallPillButton(
                label: 'Detail',
                icon: expanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                onTap: onToggleDetail,
              ),
              const Spacer(),
              IconButton(
                onPressed: onPrint,
                icon: const Icon(Icons.print_outlined, size: 19, color: AppColors.muted),
                tooltip: 'Reprint Struk',
              ),
              if (isPaid)
                SmallPillButton(
                  label: 'Refund',
                  bgColor: AppColors.red,
                  borderColor: AppColors.red,
                  textColor: Colors.white,
                  onTap: onRefund,
                ),
            ],
          ),
          if (expanded && detail != null) ...[
            const Divider(height: 20, color: AppColors.borderLight),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Rincian Pembayaran',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink)),
                  const SizedBox(height: 6),
                  _row('Total', formatRupiah(detail!['total_amount'])),
                  if (detail!['cash_received'] != null)
                    _row('Uang diterima', formatRupiah(detail!['cash_received'])),
                  if (detail!['change_amount'] != null)
                    _row('Kembalian', formatRupiah(detail!['change_amount']),
                        color: AppColors.green),
                  if (items.isNotEmpty) ...[
                    const Divider(height: 18, color: AppColors.border),
                    for (final item in items)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 4,
                              child: Text((item['product_name'] ?? '-').toString(),
                                  style: const TextStyle(fontSize: 12.5, color: AppColors.ink)),
                            ),
                            Expanded(
                              flex: 1,
                              child: Text('${item['qty']}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 12.5)),
                            ),
                            Expanded(
                              flex: 3,
                              child: Text(formatRupiah(item['subtotal']),
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                      fontSize: 12.5, fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(String k, String v, {Color color = AppColors.ink}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
          Text(v, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}
