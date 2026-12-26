import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

class AdminCategoriesScreen extends StatefulWidget {
  final VoidCallback onBack;
  const AdminCategoriesScreen({super.key, required this.onBack});

  @override
  State<AdminCategoriesScreen> createState() => _AdminCategoriesScreenState();
}

class _AdminCategoriesScreenState extends State<AdminCategoriesScreen> {
  List<dynamic> _categories = [];
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _successMsg;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final q = _searchCtrl.text.trim();
      final path = q.isEmpty ? '/categories' : '/categories?q=${Uri.encodeComponent(q)}';
      final res = await ApiService.get(path);
      if (!mounted) return;
      setState(() {
        _categories = (res['categories'] as List?) ?? [];
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openForm([Map<String, dynamic>? category]) async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => CategoryFormScreen(
          category: category,
          allCategories: _categories,
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() => _successMsg = result);
      _load();
    }
  }

  Future<void> _deleteCategory(int id) async {
    try {
      await ApiService.delete('/categories/$id');
      setState(() => _successMsg = 'Kategori berhasil dihapus.');
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Manage Categories', style: AppTheme.serifTitle(size: 22)),
              const SizedBox(height: 2),
              const Text('CRUD ( Create Update Delete )',
                  style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: widget.onBack,
                      icon: const Icon(Icons.arrow_back, size: 16),
                      label: const Text('Kembali'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _openForm(),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Tambah'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_successMsg != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.greenBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.greenBorder),
            ),
            child: Row(
              children: [
                const Icon(Icons.check_circle_outline, color: AppColors.green, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_successMsg!,
                      style: const TextStyle(fontSize: 12.5, color: AppColors.greenDark)),
                ),
                InkWell(
                  onTap: () => setState(() => _successMsg = null),
                  child: const Icon(Icons.close, size: 18, color: AppColors.green),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Search Card
        AppCard(
          child: Column(
            children: [
              TextField(
                controller: _searchCtrl,
                decoration: const InputDecoration(
                  hintText: 'Cari kategori (name/slug)...',
                  prefixIcon: Icon(Icons.search, size: 20),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(onPressed: _load, child: const Text('Cari')),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        _searchCtrl.clear();
                        _load();
                      },
                      child: const Text('Reset'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_loading)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_categories.isEmpty)
          const AppCard(
            child: Center(
              child: Text('Belum ada kategori. Klik + Tambah untuk membuat.',
                  style: TextStyle(color: AppColors.muted)),
            ),
          )
        else
          ..._categories.map((c) {
            final trackStock = c['default_track_stock'] == true;
            final isActive = c['is_active'] == true;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c['name'] ?? '-',
                                  style: const TextStyle(
                                      fontSize: 16, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 2),
                              Text('/${c['slug'] ?? ''}', style: AppTheme.mono(size: 12)),
                            ],
                          ),
                        ),
                        StatusPill.neutral('Order: ${c['sort_order'] ?? 0}'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        trackStock
                            ? StatusPill.green('Default Stock: ON', showDot: false)
                            : StatusPill.amber('Default Stock: OFF'),
                        isActive
                            ? StatusPill.green('Active: Yes', showDot: false)
                            : StatusPill.neutral('Active: No'),
                      ],
                    ),
                    const Divider(height: 20, color: AppColors.borderLight),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _openForm(c as Map<String, dynamic>),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Edit'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () => _deleteCategory(c['id'] as int),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.red,
                            side: const BorderSide(color: AppColors.redBorder),
                          ),
                          icon: const Icon(Icons.delete_outline, size: 16),
                          label: const Text('Hapus'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),

        if (_categories.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Menampilkan 1-${_categories.length} dari ${_categories.length} kategori',
              style: const TextStyle(fontSize: 12, color: AppColors.muted),
            ),
          ),
      ],
    );
  }
}

class CategoryFormScreen extends StatefulWidget {
  final Map<String, dynamic>? category;
  final List<dynamic> allCategories;
  const CategoryFormScreen({super.key, this.category, required this.allCategories});

  @override
  State<CategoryFormScreen> createState() => _CategoryFormScreenState();
}

class _CategoryFormScreenState extends State<CategoryFormScreen> {
  final _nameCtrl = TextEditingController();
  final _slugCtrl = TextEditingController();
  final _orderCtrl = TextEditingController(text: '0');
  int? _parentId;
  bool _defaultTrackStock = true;
  bool _isActive = true;
  bool _submitting = false;

  bool get _isEdit => widget.category != null;

  @override
  void initState() {
    super.initState();
    final c = widget.category;
    if (c != null) {
      _nameCtrl.text = (c['name'] ?? '').toString();
      _slugCtrl.text = (c['slug'] ?? '').toString();
      _orderCtrl.text = (c['sort_order'] ?? 0).toString();
      _parentId = c['parent_id'] as int?;
      _defaultTrackStock = c['default_track_stock'] ?? true;
      _isActive = c['is_active'] ?? true;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _slugCtrl.dispose();
    _orderCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama kategori wajib diisi')),
      );
      return;
    }
    setState(() => _submitting = true);
    try {
      final payload = {
        'name': _nameCtrl.text.trim(),
        'slug': _slugCtrl.text.trim().isEmpty ? null : _slugCtrl.text.trim(),
        'sort_order': int.tryParse(_orderCtrl.text.trim()) ?? 0,
        'parent_id': _parentId,
        'default_track_stock': _defaultTrackStock,
        'is_active': _isActive,
      };
      if (_isEdit) {
        await ApiService.put('/categories/${widget.category!['id']}', payload);
        if (mounted) Navigator.pop(context, 'Kategori berhasil diperbarui.');
      } else {
        await ApiService.post('/categories', payload);
        if (mounted) Navigator.pop(context, 'Kategori berhasil ditambahkan.');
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

  @override
  Widget build(BuildContext context) {
    final parents = widget.allCategories
        .where((c) => !_isEdit || c['id'] != widget.category!['id'])
        .toList();

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            AppCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_isEdit ? 'Edit Category' : 'Tambah Category',
                            style: AppTheme.serifTitle(size: 22)),
                        const SizedBox(height: 2),
                        Text(_isEdit ? 'Update data kategori' : 'Buat kategori baru',
                            style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  _isEdit
                      ? FilledButton.icon(
                          style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back, size: 16),
                          label: const Text('Kembali'),
                        )
                      : OutlinedButton.icon(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back, size: 16),
                          label: const Text('Kembali'),
                        ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Name *',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(hintText: 'Contoh: Minuman Dingin'),
                  ),
                  const SizedBox(height: 12),
                  const Text('Slug (optional)',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _slugCtrl,
                    decoration: const InputDecoration(hintText: 'kosongkan untuk auto'),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Sort Order',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            TextField(
                              controller: _orderCtrl,
                              keyboardType: TextInputType.number,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Parent (optional)',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            DropdownButtonFormField<int?>(
                              initialValue: _parentId,
                              items: [
                                const DropdownMenuItem<int?>(value: null, child: Text('- none -')),
                                ...parents.map((p) => DropdownMenuItem<int?>(
                                      value: p['id'] as int,
                                      child: Text(p['name'] ?? '-'),
                                    )),
                              ],
                              onChanged: (v) => setState(() => _parentId = v),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _defaultTrackStock = !_defaultTrackStock),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            decoration: BoxDecoration(
                              border: Border.all(color: AppColors.border),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: _defaultTrackStock,
                                  onChanged: (v) =>
                                      setState(() => _defaultTrackStock = v ?? true),
                                ),
                                const Expanded(
                                  child: Text('Default Track Stock',
                                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _isActive = !_isActive),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                            decoration: BoxDecoration(
                              border: Border.all(color: AppColors.border),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Row(
                              children: [
                                Checkbox(
                                  value: _isActive,
                                  onChanged: (v) => setState(() => _isActive = v ?? true),
                                ),
                                const Expanded(
                                  child: Text('Active',
                                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _submitting ? null : _save,
                    child: Text(_submitting ? 'Menyimpan...' : (_isEdit ? 'Update' : 'Simpan')),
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
