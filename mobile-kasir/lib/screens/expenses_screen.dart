import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/app_theme.dart';
import '../utils/format_rupiah.dart';
import '../widgets/ui_kit.dart';

class ExpensesScreen extends StatefulWidget {
  final VoidCallback? onBack;
  const ExpensesScreen({super.key, this.onBack});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  List<dynamic> _expenses = [];
  final _amountCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _search = '';
  DateTime _selectedDate = DateTime.now();
  bool _loading = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.get('/expenses?scope=active_shift');
      if (!mounted) return;
      setState(() {
        _expenses = res['expenses'] as List<dynamic>;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addExpense() async {
    final title = _titleCtrl.text.trim();
    final amount = num.tryParse(_amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    if (title.isEmpty || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Isi judul dan nominal pengeluaran dengan benar')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await ApiService.post('/expenses', {
        'title': title,
        'amount': amount,
        'notes': _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      });
      _titleCtrl.clear();
      _amountCtrl.clear();
      _notesCtrl.clear();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pengeluaran berhasil disimpan')),
        );
      }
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

  Future<void> _deleteExpense(int id) async {
    try {
      await ApiService.delete('/expenses/$id');
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pengeluaran dihapus')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _expenses.where((e) {
      if (_search.isEmpty) return true;
      final q = _search.toLowerCase();
      return (e['title'] ?? '').toString().toLowerCase().contains(q) ||
          (e['user_name'] ?? '').toString().toLowerCase().contains(q);
    }).toList();

    final totalExpense = filtered.fold<num>(
      0,
      (sum, e) => sum + (num.tryParse(e['amount']?.toString() ?? '0') ?? 0),
    );
    final avgExpense = filtered.isNotEmpty ? (totalExpense / filtered.length) : 0;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          Row(
            children: [
              Expanded(child: Text('Expenses', style: AppTheme.serifTitle(size: 26))),
              if (widget.onBack != null)
                SmallPillButton(
                  label: 'Kembali',
                  icon: Icons.arrow_back,
                  onTap: widget.onBack,
                ),
            ],
          ),
          const SizedBox(height: 2),
          const Text(
            'Kasir dapat mencatat pengeluaran shift.',
            style: TextStyle(fontSize: 13, color: AppColors.muted),
          ),
          const SizedBox(height: 14),

          // KPI Cards
          AppCard(
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(color: AppColors.red, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text('Total Pengeluaran',
                      style: TextStyle(fontSize: 13, color: AppColors.muted)),
                ),
                Text(
                  formatRupiah(totalExpense),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          AppCard(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Tanggal', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    const SizedBox(height: 3),
                    Text(
                      formatDateId(_selectedDate),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                  ],
                ),
                const Text('Filter berdasarkan tanggal',
                    style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          AppCard(
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Jumlah Expense',
                        style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    RichText(
                      text: TextSpan(
                        text: '${filtered.length} ',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink),
                        children: const [
                          TextSpan(
                            text: 'item',
                            style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: filtered.isNotEmpty ? (filtered.length / 10).clamp(0.2, 1.0) : 0.0,
                    minHeight: 5,
                    backgroundColor: AppColors.borderLight,
                    valueColor: const AlwaysStoppedAnimation<Color>(AppColors.ink),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          AppCard(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Rata-rata / Expense',
                        style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    const SizedBox(height: 3),
                    Text(
                      formatRupiah(avgExpense),
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                  ],
                ),
                const Text('Total ÷ jumlah item',
                    style: TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Tambah Expense Form
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tambah Expense',
                  style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: AppColors.ink),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Isi data pengeluaran, lalu simpan.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            '${_selectedDate.month}/${_selectedDate.day}/${_selectedDate.year}',
                            style: const TextStyle(fontSize: 13.5, color: AppColors.ink),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _pickDate,
                      child: const Text('Filter'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text('Nominal',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
                const SizedBox(height: 6),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    prefixText: 'Rp  ',
                    prefixStyle: TextStyle(fontWeight: FontWeight.w700, color: AppColors.muted),
                    hintText: 'contoh: 12.000',
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Judul',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
                const SizedBox(height: 6),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(hintText: 'contoh: Beli plastik'),
                ),
                const SizedBox(height: 14),
                const Text('Catatan (opsional)',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
                const SizedBox(height: 6),
                TextField(
                  controller: _notesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(hintText: 'Detail tambahan...'),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton.icon(
                    onPressed: _submitting ? null : _addExpense,
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: Text(_submitting ? 'Menyimpan...' : 'Simpan Expense'),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Tips: tekan Enter di field judul untuk fokus ke catatan.',
                  style: TextStyle(fontSize: 11.5, color: AppColors.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Daftar Expense
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Daftar Expense',
                      style:
                          TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: AppColors.ink),
                    ),
                    StatusPill.red(formatRupiah(totalExpense), showDot: false),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) => setState(() => _search = v),
                  decoration: InputDecoration(
                    hintText: 'Cari judul / kasir...',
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
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (filtered.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Center(
                      child: Text('Belum ada pengeluaran tercatat.',
                          style: TextStyle(color: AppColors.muted)),
                    ),
                  )
                else
                  for (int i = 0; i < filtered.length; i++) ...[
                    _ExpenseItemRow(
                      expense: filtered[i] as Map<String, dynamic>,
                      onDelete: () => _deleteExpense(filtered[i]['id'] as int),
                    ),
                    if (i < filtered.length - 1)
                      const Divider(height: 20, color: AppColors.borderLight),
                  ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpenseItemRow extends StatelessWidget {
  final Map<String, dynamic> expense;
  final VoidCallback onDelete;
  const _ExpenseItemRow({required this.expense, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final created = DateTime.tryParse(expense['created_at']?.toString() ?? '')?.toLocal();
    final dateStr = created != null
        ? '${created.year}-${created.month.toString().padLeft(2, '0')}-${created.day.toString().padLeft(2, '0')} ${created.hour.toString().padLeft(2, '0')}:${created.minute.toString().padLeft(2, '0')}'
        : '-';
    final notes = (expense['notes'] ?? '').toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    (expense['title'] ?? '-').toString(),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$dateStr • ${expense['user_name'] ?? 'kasir'}',
                    style: AppTheme.mono(size: 11.5),
                  ),
                ],
              ),
            ),
            Text(
              formatRupiah(expense['amount']),
              style: const TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: AppColors.redDark,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                notes,
                style: const TextStyle(fontSize: 12.5, color: AppColors.muted),
              ),
            ),
            InkWell(
              onTap: onDelete,
              child: const Text(
                'Hapus',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.redDark,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
