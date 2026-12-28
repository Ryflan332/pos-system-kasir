import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format_rupiah.dart';
import '../../widgets/app_toast.dart';
import '../../widgets/ui_kit.dart';

class AdminProductsScreen extends StatefulWidget {
  const AdminProductsScreen({super.key});

  @override
  State<AdminProductsScreen> createState() => _AdminProductsScreenState();
}

class _AdminProductsScreenState extends State<AdminProductsScreen> {
  List<dynamic> _products = [];
  List<dynamic> _categories = [];
  final _searchCtrl = TextEditingController();
  bool _loading = true;
  bool _showForm = true;
  int? _editingId;

  // Form fields
  int? _categoryId;
  String _trackStock = 'inherit';
  final _skuCtrl = TextEditingController();
  final _barcodeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _costCtrl = TextEditingController(text: '0');
  final _priceCtrl = TextEditingController(text: '0');
  final _stockCtrl = TextEditingController(text: '0');
  final _minStockCtrl = TextEditingController(text: '5');
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _skuCtrl.dispose();
    _barcodeCtrl.dispose();
    _nameCtrl.dispose();
    _costCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    _minStockCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final q = _searchCtrl.text.trim();
      final pPath = q.isEmpty
          ? '/products?includeInactive=true'
          : '/products?includeInactive=true&q=${Uri.encodeComponent(q)}';
      final results = await Future.wait([
        ApiService.get(pPath),
        ApiService.get('/categories').catchError((_) => {'categories': []}),
      ]);
      if (!mounted) return;
      setState(() {
        _products = (results[0]['products'] as List?) ?? [];
        _categories = (results[1]['categories'] as List?) ?? [];
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _resetForm() {
    setState(() {
      _editingId = null;
      _categoryId = null;
      _trackStock = 'inherit';
      _skuCtrl.clear();
      _barcodeCtrl.clear();
      _nameCtrl.clear();
      _costCtrl.text = '0';
      _priceCtrl.text = '0';
      _stockCtrl.text = '0';
      _minStockCtrl.text = '5';
    });
  }

  void _startEdit(Map<String, dynamic> p) {
    setState(() {
      _showForm = true;
      _editingId = p['id'] as int;
      _categoryId = p['category_id'] as int?;
      _trackStock = (p['track_stock'] ?? 'inherit').toString();
      _skuCtrl.text = (p['sku'] ?? '').toString();
      _barcodeCtrl.text = (p['barcode'] ?? '').toString();
      _nameCtrl.text = (p['name'] ?? '').toString();
      _costCtrl.text = num.tryParse(p['production_cost']?.toString() ?? '0')?.toStringAsFixed(0) ?? '0';
      _priceCtrl.text = num.tryParse(p['selling_price']?.toString() ?? '0')?.toStringAsFixed(0) ?? '0';
      _stockCtrl.text = (p['stock'] ?? 0).toString();
      _minStockCtrl.text = (p['min_stock'] ?? 5).toString();
    });
  }

  Future<void> _saveProduct() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama produk wajib diisi')),
      );
      return;
    }

    final cost = num.tryParse(_costCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    final price = num.tryParse(_priceCtrl.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    final stockVal = int.tryParse(_stockCtrl.text.trim());
    final minStock = int.tryParse(_minStockCtrl.text.trim()) ?? 5;

    final effectiveTrackStock = _trackStock == 'on' ||
        (_trackStock == 'inherit' &&
            _categories.any((c) => c['id'] == _categoryId && c['default_track_stock'] == true));

    final payload = {
      'name': name,
      'category_id': _categoryId,
      'track_stock': _trackStock,
      'sku': _skuCtrl.text.trim().isEmpty ? null : _skuCtrl.text.trim(),
      'barcode': _barcodeCtrl.text.trim().isEmpty ? null : _barcodeCtrl.text.trim(),
      'production_cost': cost,
      'selling_price': price,
      'stock': (_trackStock == 'off' || (!effectiveTrackStock && _categoryId != null))
          ? null
          : (stockVal ?? 0),
      'min_stock': minStock,
    };

    setState(() => _submitting = true);
    try {
      if (_editingId != null) {
        await ApiService.put('/products/$_editingId', payload);
      } else {
        await ApiService.post('/products', payload);
      }
      _resetForm();
      await _load();
      if (mounted) {
        AppToast.success(context, 'Produk berhasil disimpan');
      }
    } catch (e) {
      if (mounted) {
        AppToast.error(context, e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _deleteProduct(int id) async {
    final prev = List<dynamic>.from(_products);
    setState(() {
      _products.removeWhere((p) => p['id'] == id);
    });
    try {
      await ApiService.delete('/products/$id');
      if (mounted) {
        AppToast.info(context, 'Produk berhasil dihapus');
      }
      _load();
    } catch (e) {
      if (mounted) {
        setState(() => _products = prev);
        AppToast.error(context, e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Future<void> _toggleProduct(int id, bool currentlyActive) async {
    setState(() {
      for (final p in _products) {
        if (p['id'] == id) p['is_active'] = !currentlyActive;
      }
    });
    try {
      await ApiService.patch('/products/$id/toggle');
      if (mounted) {
        AppToast.info(
          context,
          currentlyActive ? 'Produk dinonaktifkan' : 'Produk diaktifkan',
        );
      }
      _load();
    } catch (e) {
      if (mounted) {
        AppToast.error(context, e.toString().replaceFirst('Exception: ', ''));
        _load();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        // Header Card (Manage Products.png)
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Manage Products', style: AppTheme.serifTitle(size: 22)),
                        const SizedBox(height: 2),
                        const Text('CRUD - (Create - Delete - Update)',
                            style: TextStyle(fontSize: 12, color: AppColors.muted)),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: () {
                      setState(() {
                        if (_editingId != null) {
                          _resetForm();
                          _showForm = true;
                        } else {
                          _showForm = !_showForm;
                        }
                      });
                    },
                    icon: Icon(_showForm ? Icons.expand_less : Icons.add, size: 18),
                    label: Text(_showForm ? 'Tutup' : 'Tambah'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _searchCtrl,
                onChanged: (_) => _load(),
                decoration: const InputDecoration(
                  hintText: 'Cari SKU / nama...',
                  prefixIcon: Icon(Icons.search, size: 20),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (_showForm) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_editingId != null ? 'Edit Produk' : 'Tambah Produk',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    StatusPill.neutral('Form'),
                  ],
                ),
                const Divider(height: 22, color: AppColors.borderLight),
                const Text('Kategori',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                DropdownButtonFormField<int?>(
                  initialValue: _categoryId,
                  items: [
                    const DropdownMenuItem<int?>(value: null, child: Text('-Kategori Default-')),
                    ..._categories.map((c) => DropdownMenuItem<int?>(
                          value: c['id'] as int,
                          child: Text(c['name'] ?? '-'),
                        )),
                  ],
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
                const SizedBox(height: 12),
                const Text('Track Stock',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: _trackStock,
                  items: const [
                    DropdownMenuItem(value: 'inherit', child: Text('Ikuti default kategori')),
                    DropdownMenuItem(value: 'on', child: Text('ON (Lacak Stok)')),
                    DropdownMenuItem(value: 'off', child: Text('OFF (Tanpa Stok)')),
                  ],
                  onChanged: (v) => setState(() => _trackStock = v ?? 'inherit'),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Pilih ON untuk melacak jumlah stok otomatis saat transaksi.',
                  style: TextStyle(fontSize: 11, color: AppColors.muted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('SKU',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _skuCtrl,
                            decoration: const InputDecoration(hintText: 'KOP-009'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Barcode',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _barcodeCtrl,
                            decoration: const InputDecoration(hintText: '89912345...'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text('Name',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(hintText: 'Contoh: Es Kopi Susu Aren'),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Biaya Produksi',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _costCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [IdrInputFormatter()],
                            onTap: () {
                              if (_costCtrl.text == '0') _costCtrl.clear();
                            },
                            decoration: const InputDecoration(prefixText: 'Rp ', hintText: '0'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Harga Jual',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _priceCtrl,
                            keyboardType: TextInputType.number,
                            inputFormatters: [IdrInputFormatter()],
                            onTap: () {
                              if (_priceCtrl.text == '0') _priceCtrl.clear();
                            },
                            decoration: const InputDecoration(prefixText: 'Rp ', hintText: '0'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Stock',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _stockCtrl,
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
                          const Text('Minimum Stock',
                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _minStockCtrl,
                            keyboardType: TextInputType.number,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (_editingId != null) ...[
                      OutlinedButton(
                        onPressed: _resetForm,
                        child: const Text('Batal'),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: FilledButton(
                        onPressed: _submitting ? null : _saveProduct,
                        child: Text(_submitting
                            ? 'Menyimpan...'
                            : (_editingId != null ? 'Update' : 'Simpan')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Daftar Produk',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                Text('Menampilkan ${_products.length} produk',
                    style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_products.isEmpty)
          const AppCard(
            child: Center(
              child: Text('Belum ada produk terdaftar.',
                  style: TextStyle(color: AppColors.muted)),
            ),
          )
        else
          ..._products.map((p) {
            final sku = (p['sku'] ?? 'PRD-${p['id']}').toString();
            final catName = (p['category_name'] ?? 'Default').toString();
            final stock = p['stock'];
            final minStock = (p['min_stock'] as int?) ?? 5;
            final isActive = p['is_active'] != false;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  StatusPill.neutral(sku),
                                  const SizedBox(width: 8),
                                  Text(catName,
                                      style: const TextStyle(
                                          fontSize: 12, color: AppColors.muted)),
                                  if (!isActive) ...[
                                    const SizedBox(width: 6),
                                    StatusPill.red('Nonaktif', showDot: false),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(p['name'] ?? '-',
                                  style: const TextStyle(
                                      fontSize: 16, fontWeight: FontWeight.w700)),
                              if (p['barcode'] != null && p['barcode'].toString().isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text('Barcode: ${p['barcode']}',
                                      style: AppTheme.mono(size: 11.5)),
                                ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              formatRupiah(p['selling_price']),
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w800),
                            ),
                            const SizedBox(height: 6),
                            stock == null
                                ? StatusPill.neutral('No Stock')
                                : (stock <= minStock
                                    ? StatusPill.amber('Stok: $stock')
                                    : StatusPill.green('Stok: $stock', showDot: false)),
                          ],
                        ),
                      ],
                    ),
                    const Divider(height: 20, color: AppColors.borderLight),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _toggleProduct(p['id'] as int, isActive),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: isActive ? AppColors.amber : AppColors.green,
                            side: BorderSide(
                              color: isActive ? AppColors.amberBorder : AppColors.greenBorder,
                            ),
                          ),
                          icon: const Icon(Icons.power_settings_new, size: 16),
                          label: Text(isActive ? 'Nonaktifkan' : 'Aktifkan'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _startEdit(p as Map<String, dynamic>),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Edit'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _deleteProduct(p['id'] as int),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.red,
                            side: const BorderSide(color: AppColors.redBorder),
                          ),
                          icon: const Icon(Icons.delete_outline, size: 16),
                          label: const Text('Delete'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
