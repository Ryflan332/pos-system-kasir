import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/format_rupiah.dart';
import '../widgets/ui_kit.dart';

class ShiftStatusScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  const ShiftStatusScreen({super.key, required this.user});

  @override
  State<ShiftStatusScreen> createState() => _ShiftStatusScreenState();
}

class _ShiftStatusScreenState extends State<ShiftStatusScreen> {
  Map<String, dynamic>? _activeShift;
  Map<String, dynamic>? _dash;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        ApiService.get('/shifts/active'),
        ApiService.get('/reports/dashboard').catchError((_) => <String, dynamic>{}),
      ]);
      if (!mounted) return;
      setState(() {
        _activeShift = results[0]['shift'];
        _dash = results[1] as Map<String, dynamic>;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shiftOpen = _activeShift != null;
    final openedAt = shiftOpen
        ? DateTime.tryParse(_activeShift!['opened_at']?.toString() ?? '')?.toLocal()
        : null;
    final modalAwal = shiftOpen
        ? (num.tryParse(_activeShift!['opening_balance']?.toString() ?? '0') ?? 0)
        : 0;
    final cashSales = num.tryParse(_dash?['totalCash']?.toString() ?? '0') ?? 0;
    final qrisSales = num.tryParse(_dash?['totalQris']?.toString() ?? '0') ?? 0;
    final expenses = num.tryParse(_dash?['expensesToday']?.toString() ?? '0') ?? 0;
    final totalNetSales = cashSales + qrisSales;
    final estimasiLaci = modalAwal + cashSales - expenses;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text('Status Shift Penjualan',
                              style: AppTheme.serifTitle(size: 24)),
                        ),
                        SmallPillButton(
                          label: 'Kembali',
                          icon: Icons.arrow_back,
                          onTap: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Open Shift - Close Shift - Status Shift',
                      style: TextStyle(fontSize: 13, color: AppColors.muted),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: shiftOpen
                          ? StatusPill.green('Shift Open')
                          : StatusPill.red('Shift Closed'),
                    ),
                    const SizedBox(height: 14),

                    // Action Buttons
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: shiftOpen
                                ? null
                                : () async {
                                    final ok = await Navigator.push<bool>(
                                      context,
                                      MaterialPageRoute(builder: (_) => const OpenShiftScreen()),
                                    );
                                    if (ok == true) _load();
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor:
                                  shiftOpen ? AppColors.greenMint : AppColors.green,
                              disabledBackgroundColor: AppColors.greenMint,
                              disabledForegroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Open Shift'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: !shiftOpen
                                ? null
                                : () async {
                                    final ok = await Navigator.push<bool>(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => CloseShiftScreen(
                                          shift: _activeShift!,
                                          cashSales: cashSales,
                                          qrisSales: qrisSales,
                                          expenses: expenses,
                                        ),
                                      ),
                                    );
                                    if (ok == true) _load();
                                  },
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.red,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                            ),
                            icon: const Icon(Icons.close, size: 18),
                            label: const Text('Close Shift'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Detail Shift Aktif Card
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: AppColors.greenBg,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(Icons.storefront_outlined,
                                    color: AppColors.green),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Detail Shift Aktif',
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.ink,
                                      ),
                                    ),
                                    Text(
                                      '${_activeShift?['user_name'] ?? widget.user['name'] ?? 'Kasir'} • Outlet Pusat',
                                      style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
                                    ),
                                  ],
                                ),
                              ),
                              if (shiftOpen) StatusPill.green('Aktif', showDot: false),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _kvRow(
                            'Status Shift',
                            shiftOpen ? 'Open' : 'Closed',
                            valueColor: shiftOpen ? AppColors.green : AppColors.redDark,
                          ),
                          const SizedBox(height: 8),
                          _kvRow(
                            'Waktu Dibuka',
                            openedAt != null
                                ? '${formatDateId(openedAt)}, ${formatTimeWib(openedAt)}'
                                : '-',
                          ),
                          const SizedBox(height: 8),
                          _kvRow(
                            'Petugas Kasir',
                            (_activeShift?['user_name'] ?? widget.user['name'] ?? '-').toString(),
                          ),
                          const Divider(height: 24, color: AppColors.borderLight),
                          const Text(
                            'Ringkasan Laci Kasir',
                            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Modal Awal',
                                          style: TextStyle(fontSize: 12, color: AppColors.muted)),
                                      const SizedBox(height: 4),
                                      Text(
                                        formatRupiah(modalAwal),
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: AppColors.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Total Net Sales',
                                          style: TextStyle(fontSize: 12, color: AppColors.muted)),
                                      const SizedBox(height: 4),
                                      Text(
                                        formatRupiah(totalNetSales),
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                            decoration: BoxDecoration(
                              color: AppColors.bg,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Estimasi Uang di Laci',
                                  style: TextStyle(fontSize: 13, color: AppColors.slate700),
                                ),
                                Text(
                                  formatRupiah(estimasiLaci),
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Catatan Card
                    const AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.info_outline, size: 20, color: AppColors.ink),
                              SizedBox(width: 8),
                              Text(
                                'Catatan',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.ink,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 10),
                          Text(
                            '• Kasir tidak bisa transaksi jika shift belum dibuka',
                            style: TextStyle(fontSize: 13, color: AppColors.muted),
                          ),
                          SizedBox(height: 4),
                          Text(
                            '• Syarat Untuk Melakukan Close Shift: Shift harus dibuka terlebih dahulu.',
                            style: TextStyle(fontSize: 13, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _kvRow(String label, String value, {Color valueColor = AppColors.ink}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}

class OpenShiftScreen extends StatefulWidget {
  const OpenShiftScreen({super.key});

  @override
  State<OpenShiftScreen> createState() => _OpenShiftScreenState();
}

class _OpenShiftScreenState extends State<OpenShiftScreen> {
  final _cashCtrl = TextEditingController(text: '0');
  final _noteCtrl = TextEditingController();
  bool _submitting = false;

  void _addNominal(int delta) {
    final current = int.tryParse(_cashCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    _cashCtrl.text = (current + delta).toString();
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final amount = num.tryParse(_cashCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      await ApiService.post('/shifts/open', {
        'opening_balance': amount,
        'notes': _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      });
      if (!mounted) return;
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
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            Row(
              children: [
                Expanded(child: Text('Open Shift', style: AppTheme.serifTitle(size: 26))),
                SmallPillButton(
                  label: 'Kembali',
                  icon: Icons.arrow_back,
                  onTap: () => Navigator.pop(context, false),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Kasir mulai shift dengan memasukkan uang modal (opening cash) dan catatan opsional. Pastikan uang modal sesuai laci sebelum membuka shift.',
              style: TextStyle(fontSize: 13, color: AppColors.muted, height: 1.4),
            ),
            const SizedBox(height: 18),
            AppCard(
              topAccentColor: AppColors.ink,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Opening Cash',
                          style: TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
                      Text('Auto format Rupiah',
                          style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  RupiahInputBox(controller: _cashCtrl),
                  const SizedBox(height: 6),
                  const Text(
                    'Contoh: 10000 -> Rp 10.000',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      SmallPillButton(label: '+50K', onTap: () => _addNominal(50000)),
                      SmallPillButton(label: '+100K', onTap: () => _addNominal(100000)),
                      SmallPillButton(label: '+400K', onTap: () => _addNominal(400000)),
                    ],
                  ),
                  const Divider(height: 28, color: AppColors.borderLight),
                  const Text(
                    'Note (optional)',
                    style: TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _noteCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(hintText: 'Catatan shift...'),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Catatan ini akan tersimpan di audit log.',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: _submitting ? null : _submit,
                          child: Text(_submitting ? 'Menyimpan...' : 'Open Shift'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 28, color: AppColors.borderLight),
                  const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.verified_user_outlined, size: 18, color: AppColors.green),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Tips: pastikan uang modal sesuai laci sebelum membuka shift.',
                          style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                        ),
                      ),
                    ],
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

class CloseShiftScreen extends StatefulWidget {
  final Map<String, dynamic> shift;
  final num cashSales;
  final num qrisSales;
  final num expenses;

  const CloseShiftScreen({
    super.key,
    required this.shift,
    required this.cashSales,
    required this.qrisSales,
    required this.expenses,
  });

  @override
  State<CloseShiftScreen> createState() => _CloseShiftScreenState();
}

class _CloseShiftScreenState extends State<CloseShiftScreen> {
  final _closingCtrl = TextEditingController(text: '0');
  final _noteCtrl = TextEditingController();
  bool _submitting = false;

  void _addNominal(int delta) {
    final current = int.tryParse(_closingCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    _closingCtrl.text = (current + delta).toString();
  }

  Future<void> _submit() async {
    setState(() => _submitting = true);
    try {
      final val = num.tryParse(_closingCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
      await ApiService.post('/shifts/close', {
        'closing_balance': val,
        'notes': _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      });
      if (!mounted) return;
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
    final modal = num.tryParse(widget.shift['opening_balance']?.toString() ?? '0') ?? 0;
    final openedAt = DateTime.tryParse(widget.shift['opened_at']?.toString() ?? '')?.toLocal();
    final totalAll = modal + widget.cashSales + widget.qrisSales;
    final totalNet = widget.cashSales + widget.qrisSales;
    final uangDiLaci = modal + widget.cashSales - widget.expenses;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            Row(
              children: [
                Expanded(child: Text('Close Shift', style: AppTheme.serifTitle(size: 26))),
                SmallPillButton(
                  label: 'Kembali',
                  icon: Icons.arrow_back,
                  onTap: () => Navigator.pop(context, false),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'CloseShiftProcess -> UpdateShift -> UpdateStatus -> AuditLog',
              style: AppTheme.mono(size: 11.5),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: StatusPill.green('Shift Aktif'),
            ),
            const SizedBox(height: 14),

            // Active Shift Card
            AppCard(
              topAccentColor: AppColors.red,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Active Shift',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Data shift yang sedang berjalan',
                    style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _miniBox('ID', '#SHF-${widget.shift['id']}'),
                      const SizedBox(width: 8),
                      _miniBox('Open Time', openedAt != null ? formatTimeWib(openedAt) : '-'),
                      const SizedBox(width: 8),
                      _miniBox('Opened By', (widget.shift['user_name'] ?? '-').toString()),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Ringkasan Shift Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Ringkasan Shift',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink)),
                      Text('*QRIS tidak masuk laci',
                          style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _sumRow('Modal (Opening Cash)', formatRupiah(modal)),
                  _sumRow('Cash Sales', formatRupiah(widget.cashSales)),
                  _sumRow('QRIS Sales', formatRupiah(widget.qrisSales)),
                  _sumRow('Pengeluaran', '-${formatRupiah(widget.expenses)}',
                      valueColor: AppColors.redDark),
                  const Divider(height: 20, color: AppColors.borderLight),
                  _sumRow('Total (Modal + Cash + QRIS)', formatRupiah(totalAll), bold: true),
                  _sumRow('Total Net (Cash Net + QRIS Net)', formatRupiah(totalNet), bold: true),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.bg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Uang di Laci',
                            style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                        const SizedBox(height: 4),
                        Text(
                          formatRupiah(uangDiLaci),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text('Modal + Net Cash - Expense',
                            style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: AppColors.greenBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.greenBorder),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Saran Closing Cash',
                                      style: TextStyle(fontSize: 11.5, color: AppColors.green),
                                    ),
                                    Text(
                                      formatRupiah(uangDiLaci),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.greenDark,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              FilledButton(
                                onPressed: () {
                                  _closingCtrl.text = uangDiLaci.round().toString();
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.greenDark,
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                                child: const Text('Gunakan', style: TextStyle(fontSize: 12.5)),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Closing Cash Input Card
            AppCard(
              topAccentColor: AppColors.ink,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Closing Cash',
                          style: TextStyle(
                              fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
                      Text('Auto format Rupiah',
                          style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  RupiahInputBox(controller: _closingCtrl),
                  const SizedBox(height: 6),
                  const Text(
                    'Masukkan jumlah uang fisik di laci saat closing.',
                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      SmallPillButton(label: '+50K', onTap: () => _addNominal(50000)),
                      SmallPillButton(label: '+100K', onTap: () => _addNominal(100000)),
                      SmallPillButton(label: '+200K', onTap: () => _addNominal(200000)),
                    ],
                  ),
                  const Divider(height: 28, color: AppColors.borderLight),
                  const Text(
                    'Note (optional)',
                    style: TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _noteCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(hintText: 'Catatan closing...'),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: _submitting ? null : _submit,
                          style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                          child: Text(_submitting ? 'Memproses...' : 'Close Shift'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniBox(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
            const SizedBox(height: 3),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sumRow(String label, String value,
      {Color valueColor = AppColors.ink, bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
