import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:os_system_mobile/features/work_orders/data/work_order_repository.dart';
import 'package:os_system_mobile/features/work_orders/domain/work_order.dart';
import 'package:os_system_mobile/features/work_orders/presentation/widgets/client_create_sheet.dart';
import 'package:os_system_mobile/features/work_orders/presentation/widgets/vehicle_register_sheet.dart';
import 'package:os_system_mobile/features/auth/data/auth_repository.dart';

class WorkOrderCreateScreen extends ConsumerStatefulWidget {
  const WorkOrderCreateScreen({super.key});

  @override
  ConsumerState<WorkOrderCreateScreen> createState() =>
      _WorkOrderCreateScreenState();
}

class _WorkOrderCreateScreenState extends ConsumerState<WorkOrderCreateScreen> {
  final _formKey = GlobalKey<FormState>();

  final _descriptionController = TextEditingController();
  final _vehiclePlateController = TextEditingController();
  final _vehicleModelController = TextEditingController();

  String _selectedType = 'Instalação';

  // Toggles Mode
  List<bool> _clientMode = [true, false]; // [Existente, Novo]
  List<bool> _vehicleMode = [true, false]; // [Existente, Novo]

  // Data
  List<Map<String, dynamic>> _clients = [];
  List<Map<String, dynamic>> _technicians = [];
  List<Map<String, dynamic>> _vehicles = [];

  Map<String, dynamic>? _selectedCustomer;
  Map<String, dynamic>? _selectedTechnician;
  Map<String, dynamic>? _selectedVehicle;

  bool _isLoadingData = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    try {
      final repo = ref.read(workOrderRepositoryProvider);
      final authRepo = ref.read(authRepositoryProvider);
      final currentUserIdStr = await authRepo.getUserId();
      final currentLogin = await authRepo.getUserLogin();
      final currentUserId = currentUserIdStr != null
          ? int.tryParse(currentUserIdStr)
          : null;

      final clientsFuture = repo.getOsClients();
      final usersFuture = repo.getTraccarCustomers();

      final results = await Future.wait([clientsFuture, usersFuture]);

      if (mounted) {
        setState(() {
          _clients = results[0];
          // As assumido, técnicos são admins ou is_technician = true. Filtraremos por is_technician / admin
          _technicians = results[1].where((u) {
            bool isTech = u['is_technician'] == true;
            bool attrsTech =
                u['attributes']?['is_technician'] == true ||
                u['attributes']?['is_technician'] == 'true';
            bool isAdmin = u['administrator'] == true;
            return isTech || attrsTech || isAdmin;
          }).toList();

          if (currentUserId != null || currentLogin != null) {
            try {
              _selectedTechnician = _technicians.firstWhere(
                (t) =>
                    (currentLogin != null &&
                        (t['email'] == currentLogin ||
                            t['login'] == currentLogin)) ||
                    t['id'] == currentUserId,
              );
            } catch (_) {}
          }

          // Veículos serão carregados on-demand quando selecionar o cliente
          _isLoadingData = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoadingData = false);
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _vehiclePlateController.dispose();
    _vehicleModelController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCustomer == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Selecione um cliente.')));
      return;
    }

    if (_selectedTechnician == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Selecione um técnico.')));
      return;
    }

    if (_vehiclePlateController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('É necessário vincular um veículo válido.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final newOs = WorkOrder()
      ..customerName = _selectedCustomer!['name'] ?? _selectedCustomer!['email']
      ..customerId = _selectedCustomer!['id']?.toString() ?? ''
      ..technicianId = _selectedTechnician!['id'] is int
          ? _selectedTechnician!['id']
          : int.tryParse(_selectedTechnician!['id']?.toString() ?? '')
      ..vehiclePlate = _vehiclePlateController.text.trim()
      ..vehicleModel = _vehicleModelController.text.trim()
      ..type = _selectedType
          .toUpperCase()
          .replaceAll('Á', 'A')
          .replaceAll('Ç', 'C')
          .replaceAll(
            'Õ',
            'O',
          ) // Padrão backend: INSTALACAO, MANUTENCAO, REMOCAO
      ..description = _descriptionController.text.trim()
      ..address = _selectedCustomer!['address'] ?? 'Não informado'
      ..status = 'PENDING'
      ..createdAt = DateTime.now();

    final remoteId = await ref
        .read(workOrderRepositoryProvider)
        .createWorkOrder(newOs);

    if (mounted) {
      setState(() => _isSubmitting = false);
      if (remoteId != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ordem de Serviço criada com sucesso!')),
        );
        Navigator.of(context).pop();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Erro ao enviar Ordem de Serviço.')),
        );
      }
    }
  }

  void _openClientModal() async {
    final result = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const ClientCreateSheet(),
    );
    if (result != null) {
      setState(() {
        _clients.add(result);
        _selectedCustomer = result;
        _clientMode = [true, false]; // Volta para Existente
      });
    }
  }

  void _openVehicleModal() async {
    final result = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => VehicleRegisterSheet(
        initialClientId: _selectedCustomer?['id']?.toString(),
      ),
    );
    if (result != null) {
      setState(() {
        _vehicles.add(result);
        _selectedVehicle = result;
        _vehiclePlateController.text = result['plate'] ?? '';
        _vehicleModelController.text = result['model'] ?? result['make'] ?? '';
        _vehicleMode = [true, false];
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingData) {
      return Scaffold(
        appBar: AppBar(title: const Text('Nova Ordem de Serviço')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final List<Map<String, dynamic>> vehiclesForClient =
        _selectedCustomer != null
        ? _vehicles.where((v) {
            final matches =
                v['client_id']?.toString() ==
                _selectedCustomer!['id']?.toString();
            return matches;
          }).toList()
        : <Map<String, dynamic>>[];

    if (_selectedCustomer != null) {
      print('DEBUG: Qtd Veículos Totais: ${_vehicles.length}');
      print('DEBUG: Procurando Client ID: ${_selectedCustomer!['id']}');
      print(
        'DEBUG: Qtd Veículos Encontrados para o CLiente: ${vehiclesForClient.length}',
      );
      if (vehiclesForClient.isEmpty && _vehicles.isNotEmpty) {
        print('DEBUG: Exemplo V: ${_vehicles.first['client_id']}');
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Nova Ordem de Serviço')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // CLIENTE
              const Text(
                'Cliente',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 8),
              ToggleButtons(
                isSelected: _clientMode,
                onPressed: (index) {
                  setState(() {
                    for (int i = 0; i < _clientMode.length; i++) {
                      _clientMode[i] = i == index;
                    }
                  });
                },
                borderRadius: BorderRadius.circular(8),
                constraints: BoxConstraints(
                  minWidth: (MediaQuery.of(context).size.width - 36) / 2,
                  minHeight: 40,
                ),
                children: const [
                  Text('Cliente Existente'),
                  Text('Cliente Novo'),
                ],
              ),
              const SizedBox(height: 12),
              if (_clientMode[0]) ...[
                Autocomplete<Map<String, dynamic>>(
                  optionsBuilder: (textEditingValue) {
                    if (textEditingValue.text.isEmpty) return _clients;
                    final query = textEditingValue.text.toLowerCase();
                    return _clients.where(
                      (c) =>
                          (c['name']?.toLowerCase().contains(query) ?? false) ||
                          (c['email']?.toLowerCase().contains(query) ?? false),
                    );
                  },
                  displayStringForOption: (option) =>
                      '${option['name'] ?? ''} ${option['email'] != null ? '(${option['email']})' : ''}'
                          .trim(),
                  onSelected: (option) {
                    setState(() {
                      _selectedCustomer = option;
                      _selectedVehicle = null;
                      _vehiclePlateController.clear();
                      _vehicleModelController.clear();
                    });
                    final repo = ref.read(workOrderRepositoryProvider);
                    if (option['id'] != null) {
                      repo.getVehiclesByClient(option['id'].toString()).then((
                        v,
                      ) {
                        if (mounted) {
                          setState(() {
                            _vehicles = v;
                          });
                        }
                      });
                    }
                  },
                  fieldViewBuilder:
                      (context, controller, focusNode, onFieldSubmitted) {
                        // Pre-fill
                        if (_selectedCustomer != null &&
                            controller.text.isEmpty) {
                          controller.text =
                              '${_selectedCustomer!['name'] ?? ''}';
                        }
                        return TextFormField(
                          controller: controller,
                          focusNode: focusNode,
                          decoration: const InputDecoration(
                            labelText: 'Selecione um cliente',
                            border: OutlineInputBorder(),
                          ),
                        );
                      },
                ),
              ] else ...[
                OutlinedButton.icon(
                  onPressed: _openClientModal,
                  icon: const Icon(Icons.person_add),
                  label: const Text(
                    'Cadastrar novo cliente',
                    style: TextStyle(fontSize: 16),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // TÉCNICO
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _selectedTechnician?['id']?.toString(),
                decoration: const InputDecoration(
                  labelText: 'Técnico',
                  border: OutlineInputBorder(),
                ),
                items: _technicians.isEmpty
                    ? []
                    : _technicians.map((t) {
                        return DropdownMenuItem<String>(
                          value: t['id']?.toString(),
                          child: Text(
                            '${t['name'] ?? ''} ${t['email'] != null ? '(${t['email']})' : ''}'
                                .trim(),
                          ),
                        );
                      }).toList(),
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      try {
                        _selectedTechnician = _technicians.firstWhere(
                          (t) => t['id']?.toString() == val,
                        );
                      } catch (_) {}
                    });
                  }
                },
              ),

              const SizedBox(height: 24),

              // TIPO DE SERVIÇO
              DropdownButtonFormField<String>(
                initialValue: _selectedType,
                decoration: const InputDecoration(
                  labelText: 'Tipo de Serviço',
                  border: OutlineInputBorder(),
                ),
                items: ['Instalação', 'Manutenção', 'Remoção']
                    .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                    .toList(),
                onChanged: (val) => setState(() => _selectedType = val!),
              ),

              const SizedBox(height: 24),

              // VEÍCULO
              const Text(
                'Veículo',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 8),
              if (_selectedCustomer == null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, color: Colors.blue),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Selecione o cliente antes de escolher o veículo.',
                          style: TextStyle(color: Colors.blue[800]),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
                ToggleButtons(
                  isSelected: _vehicleMode,
                  onPressed: (index) {
                    setState(() {
                      for (int i = 0; i < _vehicleMode.length; i++) {
                        _vehicleMode[i] = i == index;
                      }
                    });
                  },
                  borderRadius: BorderRadius.circular(8),
                  constraints: BoxConstraints(
                    minWidth: (MediaQuery.of(context).size.width - 36) / 2,
                    minHeight: 40,
                  ),
                  children: const [
                    Text('Veículo Existente'),
                    Text('Veículo Novo'),
                  ],
                ),
                const SizedBox(height: 12),

                if (_vehicleMode[0]) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _selectedVehicle?['id']?.toString(),
                    decoration: const InputDecoration(
                      labelText: 'Selecione um Veículo',
                      border: OutlineInputBorder(),
                    ),
                    items: _vehicles.isEmpty
                        ? [
                            const DropdownMenuItem<String>(
                              value: null,
                              child: Text(
                                'Nenhum veículo encontrado para este cliente.',
                              ),
                            ),
                          ]
                        : _vehicles.map((v) {
                            return DropdownMenuItem<String>(
                              value: v['id']?.toString(),
                              child: Text(
                                '${v['plate'] ?? ''} - ${v['model'] ?? v['make'] ?? 'N/A'}',
                              ),
                            );
                          }).toList(),
                    onChanged: vehiclesForClient.isEmpty
                        ? null
                        : (String? vehicleId) {
                            if (vehicleId != null) {
                              setState(() {
                                final option = vehiclesForClient.firstWhere(
                                  (v) => v['id']?.toString() == vehicleId,
                                );
                                _selectedVehicle = option;
                                _vehiclePlateController.text =
                                    option['plate'] ?? '';
                                _vehicleModelController.text =
                                    option['model'] ?? option['make'] ?? '';
                              });
                            }
                          },
                    validator: (v) => _vehicleMode[0] && v == null
                        ? 'Selecione um veículo'
                        : null,
                    hint: Text(
                      vehiclesForClient.isEmpty
                          ? 'Nenhum veículo encontrado para o cliente'
                          : 'Selecione um veículo',
                    ),
                    icon: const Icon(Icons.arrow_drop_down),
                    isExpanded: true,
                  ),
                ] else ...[
                  OutlinedButton.icon(
                    onPressed: _openVehicleModal,
                    icon: const Icon(Icons.directions_car),
                    label: const Text(
                      'Cadastrar novo veículo',
                      style: TextStyle(fontSize: 16),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.all(16),
                    ),
                  ),
                ],

                if (_selectedVehicle != null ||
                    (_vehicleMode[1] &&
                        _vehiclePlateController.text.isNotEmpty)) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _vehiclePlateController,
                          decoration: const InputDecoration(
                            labelText: 'Placa',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          readOnly: _selectedVehicle != null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _vehicleModelController,
                          decoration: const InputDecoration(
                            labelText: 'Modelo',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          readOnly: _selectedVehicle != null,
                        ),
                      ),
                    ],
                  ),
                ],
              ],

              const SizedBox(height: 24),
              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Descrição do Problema / Serviço',
                  border: OutlineInputBorder(),
                ),
                maxLines: 4,
                validator: (v) => v!.trim().isEmpty ? 'Obrigatório' : null,
              ),

              const SizedBox(height: 32),
              SizedBox(
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[800],
                    foregroundColor: Colors.white,
                  ),
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(color: Colors.white),
                        )
                      : const Icon(Icons.send),
                  label: Text(
                    _isSubmitting ? 'Enviando...' : 'CRIAR ORDEM DE SERVIÇO',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
