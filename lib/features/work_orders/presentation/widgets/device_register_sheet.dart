import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:os_system_mobile/features/work_orders/data/work_order_repository.dart';

const _deviceModels = [
  'AtlasTrax',
  'J16',
  'EC33',
  'k-tag',
  'JC181',
  'JC400',
  'JC450',
];

class DeviceRegisterSheet extends ConsumerStatefulWidget {
  const DeviceRegisterSheet({super.key});

  @override
  ConsumerState<DeviceRegisterSheet> createState() =>
      _DeviceRegisterSheetState();
}

class _DeviceRegisterSheetState extends ConsumerState<DeviceRegisterSheet> {
  final _formKey = GlobalKey<FormState>();
  final _imeiController = TextEditingController();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  String? _selectedModel;
  bool _isLoading = false;

  @override
  void dispose() {
    _imeiController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final repo = ref.read(workOrderRepositoryProvider);
      await repo.registerDevice(
        _imeiController.text.trim(),
        _nameController.text.trim(),
        model: _selectedModel,
        phone: _phoneController.text.trim().replaceAll(RegExp(r'\D'), ''),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Cadastrar Device',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _imeiController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'IMEI',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'IMEI obrigatório';
                final digits = v.trim().replaceAll(RegExp(r'\D'), '');
                if (digits.length != 15) return 'IMEI deve ter 15 dígitos';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Nome',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nome obrigatório' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _selectedModel,
              decoration: const InputDecoration(
                labelText: 'Modelo',
                border: OutlineInputBorder(),
              ),
              items: _deviceModels
                  .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                  .toList(),
              onChanged: (v) => setState(() => _selectedModel = v),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Telefone (número da linha)',
                hintText: '5511999999999',
                border: OutlineInputBorder(),
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null; // opcional
                final digits = v.trim().replaceAll(RegExp(r'\D'), '');
                if (digits.length < 10) return 'Mínimo 10 dígitos';
                return null;
              },
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _isLoading ? null : _save,
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Cadastrar'),
            ),
          ],
        ),
      ),
    );
  }
}
