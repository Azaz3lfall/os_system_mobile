import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:os_system_mobile/features/work_orders/data/work_order_repository.dart';

class ClientCreateSheet extends ConsumerStatefulWidget {
  const ClientCreateSheet({super.key});

  @override
  ConsumerState<ClientCreateSheet> createState() => _ClientCreateSheetState();
}

class _ClientCreateSheetState extends ConsumerState<ClientCreateSheet> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _taxIdController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _addressController = TextEditingController();
  final _cepController = TextEditingController();

  String _type = 'PJ';
  String _traccarMode = 'existing';

  // Traccar Create Mode
  final _traccarLoginController = TextEditingController();
  final _traccarPassController = TextEditingController();
  final _traccarPassConfirmController = TextEditingController();

  // Traccar Existing Mode
  Map<String, dynamic>? _selectedTraccarUser;
  List<Map<String, dynamic>> _traccarUsers = [];

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadTraccarUsers();
  }

  Future<void> _loadTraccarUsers() async {
    final users = await ref
        .read(workOrderRepositoryProvider)
        .getTraccarCustomers();
    if (mounted) {
      setState(() {
        _traccarUsers = users;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _taxIdController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _addressController.dispose();
    _cepController.dispose();
    _traccarLoginController.dispose();
    _traccarPassController.dispose();
    _traccarPassConfirmController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    if (_traccarMode == 'create' &&
        _traccarPassController.text != _traccarPassConfirmController.text) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Senhas não coincidem.')));
      return;
    }

    setState(() => _isLoading = true);

    try {
      int? traccarUserId = _selectedTraccarUser?['id'];

      final repo = ref.read(workOrderRepositoryProvider);

      if (_traccarMode == 'create') {
        final newUser = await repo.createTraccarCustomer(
          _nameController.text.trim(),
          _traccarLoginController.text
              .trim(), // Assuming it accepts email/login
          _traccarPassController.text,
        );
        if (newUser == null) {
          throw Exception('Não foi possível criar o usuário no Traccar.');
        }
        traccarUserId = newUser['id'];
      }

      String? emptyToNull(String v) => v.isEmpty ? null : v;

      final payload = {
        'name': _nameController.text.trim(),
        'type': _type,
        'tax_id': emptyToNull(_taxIdController.text.trim()),
        'contact_phone': emptyToNull(_phoneController.text.trim()),
        'email': emptyToNull(_emailController.text.trim()),
        'address': emptyToNull(_addressController.text.trim()),
        'cep': emptyToNull(_cepController.text.trim()),
        'traccar_user_id': traccarUserId,
        'active': true,
      };

      final clientData = await repo.createClient(payload);

      if (mounted) {
        if (clientData != null) {
          Navigator.of(context).pop(clientData);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Erro ao cadastrar cliente no OS.')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        // Exibe o erro real no console se for um erro detalhado (DioException)
        debugPrint('Erro no _save() do ClientCreateSheet: $e');
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erro: ${e.toString()}')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Row(
                children: [
                  Icon(Icons.person_add, color: Colors.blue),
                  SizedBox(width: 8),
                  Text(
                    'Novo Cliente',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nome',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v!.trim().isEmpty ? 'Obrigatório' : null,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _type,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Tipo',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'PF',
                    child: Text('Pessoa Física (PF)'),
                  ),
                  DropdownMenuItem(
                    value: 'PJ',
                    child: Text('Pessoa Jurídica (PJ)'),
                  ),
                ],
                onChanged: (v) => setState(() => _type = v!),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _taxIdController,
                decoration: InputDecoration(
                  labelText: 'CPF/CNPJ',
                  border: const OutlineInputBorder(),
                  hintText: _type == 'PF'
                      ? '000.000.000-00'
                      : '00.000.000/0000-00',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _phoneController,
                      decoration: const InputDecoration(
                        labelText: 'Telefone',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.phone,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _emailController,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.emailAddress,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Endereço',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _cepController,
                decoration: const InputDecoration(
                  labelText: 'CEP',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 24),
              const Text(
                'Usuário de Login (Traccar)',
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: RadioListTile<String>(
                      title: const Text(
                        'Vincular existente',
                        style: TextStyle(fontSize: 14),
                      ),
                      value: 'existing',
                      groupValue: _traccarMode,
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) => setState(() => _traccarMode = v!),
                    ),
                  ),
                  Expanded(
                    child: RadioListTile<String>(
                      title: const Text(
                        'Criar novo',
                        style: TextStyle(fontSize: 14),
                      ),
                      value: 'create',
                      groupValue: _traccarMode,
                      contentPadding: EdgeInsets.zero,
                      onChanged: (v) => setState(() => _traccarMode = v!),
                    ),
                  ),
                ],
              ),
              if (_traccarMode == 'existing') ...[
                DropdownButtonFormField<Map<String, dynamic>>(
                  initialValue: _selectedTraccarUser,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Selecione um usuário (Opcional)',
                    border: OutlineInputBorder(),
                  ),
                  items: _traccarUsers
                      .map(
                        (u) => DropdownMenuItem(
                          value: u,
                          child: Text(
                            u['name'] ?? u['email'] ?? 'ID: ${u['id']}',
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _selectedTraccarUser = v),
                ),
              ] else ...[
                TextFormField(
                  controller: _traccarLoginController,
                  decoration: const InputDecoration(
                    labelText: 'Login (usuário Traccar)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => v!.trim().isEmpty ? 'Obrigatório' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _traccarPassController,
                  decoration: const InputDecoration(
                    labelText: 'Senha (mínimo 6 caracteres)',
                    border: OutlineInputBorder(),
                  ),
                  obscureText: true,
                  validator: (v) => v!.length < 6 ? 'Mínimo 6' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _traccarPassConfirmController,
                  decoration: const InputDecoration(
                    labelText: 'Confirmar Senha',
                    border: OutlineInputBorder(),
                  ),
                  obscureText: true,
                ),
              ],
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isLoading
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text(
                      'Cancelar',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _isLoading ? null : _save,
                    icon: _isLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.check),
                    label: Text(_isLoading ? 'Salvando...' : 'Salvar'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
