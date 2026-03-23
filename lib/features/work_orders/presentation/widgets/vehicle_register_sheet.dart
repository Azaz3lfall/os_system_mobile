import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:os_system_mobile/features/work_orders/data/work_order_repository.dart';

class VehicleRegisterSheet extends ConsumerStatefulWidget {
  final String? initialClientId;
  const VehicleRegisterSheet({super.key, this.initialClientId});

  @override
  ConsumerState<VehicleRegisterSheet> createState() =>
      _VehicleRegisterSheetState();
}

class _VehicleRegisterSheetState extends ConsumerState<VehicleRegisterSheet> {
  final _formKey = GlobalKey<FormState>();

  final _plateController = TextEditingController();
  final _makeController = TextEditingController();
  final _modelController = TextEditingController();
  final _colorController = TextEditingController();
  final _yearController = TextEditingController();
  final _nicknameController = TextEditingController();
  final _detailsController = TextEditingController();

  String _vehicleType = 'default';
  String? _clientId;
  File? _photoFile;

  List<Map<String, dynamic>> _clients = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _clientId = widget.initialClientId;
    if (_clientId == null) {
      _loadClients();
    }
  }

  Future<void> _loadClients() async {
    final clients = await ref.read(workOrderRepositoryProvider).getOsClients();
    if (mounted) setState(() => _clients = clients);
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() => _photoFile = File(picked.path));
    }
  }

  String _getVehicleTypeName(String key) {
    switch (key) {
      case 'car':
        return 'Carro';
      case 'truck':
        return 'Caminhão';
      case 'motorcycle':
        return 'Moto';
      case 'default':
        return 'Padrão';
      default:
        return key;
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_clientId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Selecione um cliente.')));
      return;
    }

    setState(() => _isLoading = true);

    try {
      final repo = ref.read(workOrderRepositoryProvider);
      String? photoPath;

      if (_photoFile != null) {
        photoPath = await repo.uploadVehiclePhoto(_photoFile!);
      }

      final payload = {
        'plate': _plateController.text.trim(),
        'client_id': _clientId,
        'make': _makeController.text.trim(),
        'model': _modelController.text.trim(),
        'color': _colorController.text.trim(),
        'year': int.tryParse(_yearController.text.trim()),
        'vehicle_type': _vehicleType,
        'nickname': _nicknameController.text.trim(),
        'installation_details': _detailsController.text.trim(),
        'foto_veiculo': photoPath,
      };

      final vehicleData = await repo.createVehicle(payload);

      if (mounted) {
        if (vehicleData != null) {
          Navigator.of(context).pop(vehicleData);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Erro ao cadastrar veículo! Tente novamente.'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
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
                  Icon(Icons.directions_car, color: Colors.blue),
                  SizedBox(width: 8),
                  Text(
                    'Novo Veículo',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _plateController,
                decoration: const InputDecoration(
                  labelText: 'Placa *',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v!.trim().isEmpty ? 'Obrigatório' : null,
                textCapitalization: TextCapitalization.characters,
              ),
              const SizedBox(height: 16),
              if (widget.initialClientId == null) ...[
                DropdownButtonFormField<String>(
                  initialValue: _clientId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Cliente *',
                    border: OutlineInputBorder(),
                  ),
                  items: _clients
                      .map(
                        (c) => DropdownMenuItem<String>(
                          value: c['id'].toString(),
                          child: Text(
                            c['name'] ?? 'ID: ${c['id']}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _clientId = v),
                ),
                const SizedBox(height: 16),
              ] else ...[
                const Text(
                  'Cliente vinculado selecionado anteriormente',
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 16),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _makeController,
                      decoration: const InputDecoration(
                        labelText: 'Marca',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _modelController,
                      decoration: const InputDecoration(
                        labelText: 'Modelo',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _colorController,
                      decoration: const InputDecoration(
                        labelText: 'Cor',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _yearController,
                      decoration: const InputDecoration(
                        labelText: 'Ano',
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _vehicleType,
                decoration: const InputDecoration(
                  labelText: 'Tipo de veículo',
                  border: OutlineInputBorder(),
                ),
                items: ['default', 'car', 'truck', 'motorcycle']
                    .map(
                      (t) => DropdownMenuItem(
                        value: t,
                        child: Text(_getVehicleTypeName(t)),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _vehicleType = v!),
              ),
              const SizedBox(height: 16),
              const Text(
                'Foto do veículo (opcional)',
                style: TextStyle(
                  color: Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (_photoFile != null) ...[
                    Image.file(
                      _photoFile!,
                      height: 60,
                      width: 60,
                      fit: BoxFit.cover,
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => setState(() => _photoFile = null),
                    ),
                  ],
                  OutlinedButton.icon(
                    onPressed: _pickImage,
                    icon: const Icon(Icons.image),
                    label: Text(
                      _photoFile == null ? 'Adicionar foto' : 'Alterar foto',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nicknameController,
                decoration: const InputDecoration(
                  labelText: 'Apelido do veículo',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _detailsController,
                decoration: const InputDecoration(
                  labelText: 'Detalhes da instalação',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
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
