import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  List<dynamic> _users = [];
  bool _loading = true;
  bool _showForm = false;
  int? _editingId;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  String _role = 'kasir';
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.get('/users');
      if (!mounted) return;
      setState(() {
        _users = (res['users'] as List?) ?? [];
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _resetForm() {
    setState(() {
      _editingId = null;
      _nameCtrl.clear();
      _emailCtrl.clear();
      _passCtrl.clear();
      _role = 'kasir';
    });
  }

  void _startEdit(Map<String, dynamic> u) {
    setState(() {
      _showForm = true;
      _editingId = u['id'] as int;
      _nameCtrl.text = (u['name'] ?? '').toString();
      _emailCtrl.text = (u['email'] ?? '').toString();
      _passCtrl.clear();
      _role = (u['role'] ?? 'kasir').toString();
    });
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty || _emailCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama dan email wajib diisi')),
      );
      return;
    }
    if (_editingId == null && _passCtrl.text.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Password minimal 6 karakter')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      if (_editingId != null) {
        final payload = <String, dynamic>{
          'name': _nameCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'role': _role,
          if (_passCtrl.text.trim().isNotEmpty) 'password': _passCtrl.text.trim(),
        };
        await ApiService.put('/users/$_editingId', payload);
      } else {
        await ApiService.post('/users', {
          'name': _nameCtrl.text.trim(),
          'email': _emailCtrl.text.trim(),
          'password': _passCtrl.text,
          'role': _role,
        });
      }
      _resetForm();
      setState(() => _showForm = false);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data user berhasil disimpan')),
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

  Future<void> _toggleActive(int id) async {
    await ApiService.patch('/users/$id/toggle');
    _load();
  }

  Future<void> _deleteUser(int id) async {
    try {
      await ApiService.delete('/users/$id');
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
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Manage Users', style: AppTheme.serifTitle(size: 22)),
                    const SizedBox(height: 2),
                    const Text('CRUD User & Role (Admin • Kasir • Petugas)',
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
                icon: Icon(_showForm ? Icons.close : Icons.add, size: 18),
                label: Text(_showForm ? 'Tutup' : 'Tambah'),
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
                Text(_editingId != null ? 'Edit User' : 'Tambah User Baru',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const Divider(height: 20, color: AppColors.borderLight),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Lengkap'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _emailCtrl,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: _editingId != null ? 'Password Baru (opsional)' : 'Password (min 6)',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: _role,
                  items: const [
                    DropdownMenuItem(value: 'admin', child: Text('Admin')),
                    DropdownMenuItem(value: 'kasir', child: Text('Kasir')),
                    DropdownMenuItem(value: 'petugas', child: Text('Petugas')),
                  ],
                  onChanged: (v) => setState(() => _role = v ?? 'kasir'),
                  decoration: const InputDecoration(labelText: 'Role'),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _submitting ? null : _save,
                  child: Text(_submitting ? 'Menyimpan...' : (_editingId != null ? 'Update' : 'Simpan')),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (_loading)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else
          ..._users.map((u) {
            final isActive = u['is_active'] != false;
            final role = (u['role'] ?? 'kasir').toString();
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: AppColors.ink,
                          foregroundColor: Colors.white,
                          child: Text((u['name'] ?? 'U').toString()[0].toUpperCase()),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(u['name'] ?? '-',
                                  style: const TextStyle(
                                      fontSize: 15, fontWeight: FontWeight.w700)),
                              Text(u['email'] ?? '-',
                                  style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                            ],
                          ),
                        ),
                        StatusPill.neutral(role.toUpperCase()),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        isActive
                            ? StatusPill.green('Active', showDot: false)
                            : StatusPill.red('Nonaktif', showDot: false),
                        const Spacer(),
                        OutlinedButton(
                          onPressed: () => _startEdit(u as Map<String, dynamic>),
                          child: const Text('Edit'),
                        ),
                        const SizedBox(width: 6),
                        OutlinedButton(
                          onPressed: () => _toggleActive(u['id'] as int),
                          child: Text(isActive ? 'Nonaktifkan' : 'Aktifkan'),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          onPressed: () => _deleteUser(u['id'] as int),
                          icon: const Icon(Icons.delete_outline, color: AppColors.red),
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
