import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:os_system_mobile/features/work_orders/domain/device.dart';
import 'package:os_system_mobile/features/work_orders/data/work_order_repository.dart';
import 'package:os_system_mobile/features/work_orders/domain/work_order.dart';
import 'package:path_provider/path_provider.dart';
import 'package:signature/signature.dart';
import 'package:os_system_mobile/features/work_orders/presentation/devices_screen.dart';

class WorkOrderExecutionScreen extends ConsumerStatefulWidget {
  final WorkOrder workOrder;

  const WorkOrderExecutionScreen({super.key, required this.workOrder});

  @override
  ConsumerState<WorkOrderExecutionScreen> createState() =>
      _WorkOrderExecutionScreenState();
}

class _WorkOrderExecutionScreenState
    extends ConsumerState<WorkOrderExecutionScreen> {
  late WorkOrder _os;
  final List<File> _photos = [];
  Timer? _debounceTimer;
  final SignatureController _signatureController = SignatureController(
    penStrokeWidth: 3,
    penColor: Colors.black,
    exportBackgroundColor: Colors.white,
  );
  late TextEditingController _detailsController;
  List<Device> _availableDevices = [];
  List<Device> _linkedDevices = [];
  bool _isLoadingDevices = true;
  String? _deviceLoadError;
  bool _isUploadingPhoto = false;

  @override
  void initState() {
    super.initState();
    _os = widget.workOrder;
    _detailsController = TextEditingController(text: _os.installationDetails);

    if (_os.equipmentItems == null || _os.equipmentItems!.isEmpty) {
      if ((_os.deviceImei != null && _os.deviceImei!.isNotEmpty) ||
          (_os.equipmentModel != null && _os.equipmentModel!.isNotEmpty)) {
        _os.equipmentItems = [
          EquipmentItem()
            ..equipmentType = _os.equipmentType?.join(',')
            ..deviceImei = _os.deviceImei
            ..equipmentModel = _os.equipmentModel
            ..equipmentSerial = _os.equipmentSerial
            ..chipNumber = _os.chipNumber
            ..lockType = _os.lockType?.join(','),
        ];
      } else {
        _os.equipmentItems = List<EquipmentItem>.empty(growable: true);
      }
    }

    // Default flag for Removal (RETIRADA)
    if (_normalizedType == 'RETIRADA' && _os.devicesToRemove == null) {
      _os.deleteVehicleIfEmpty = true;
    }

    _os.checklist ??= [
      ChecklistItem()
        ..title = 'Ar-condicionado'
        ..isDone = false,
      ChecklistItem()
        ..title = 'Buzina'
        ..isDone = false,
      ChecklistItem()
        ..title = 'Câmera de ré'
        ..isDone = false,
      ChecklistItem()
        ..title = 'Espelhos elétricos'
        ..isDone = false,
      ChecklistItem()
        ..title = 'Iluminação externa'
        ..isDone = false,
      ChecklistItem()
        ..title = 'Iluminação Interna'
        ..isDone = false,
      ChecklistItem()
        ..title = 'Pisca alerta'
        ..isDone = false,
      ChecklistItem()
        ..title = 'Sistema Multimídia e Rádio'
        ..isDone = false,
      ChecklistItem()
        ..title = 'Travas elétricas'
        ..isDone = false,
      ChecklistItem()
        ..title = 'Vidros elétricos'
        ..isDone = false,
      ChecklistItem()
        ..title = 'GPS Sincronizado'
        ..isDone = false,
      ChecklistItem()
        ..title = 'Bloqueio testado'
        ..isDone = false,
      ChecklistItem()
        ..title = 'Antena fixada'
        ..isDone = false,
    ];

    _fetchDevices();
  }

  Future<void> _fetchDevices() async {
    try {
      final availableFuture = ref
          .read(workOrderRepositoryProvider)
          .getAvailableDevices();

      Future<List<Device>> linkedFuture = Future.value([]);
      if (_os.vehiclePlate != null &&
          _os.vehiclePlate!.isNotEmpty &&
          _os.customerId.isNotEmpty) {
        linkedFuture = ref
            .read(workOrderRepositoryProvider)
            .getLinkedDevices(_os.vehiclePlate!, _os.customerId);
      }

      final results = await Future.wait([availableFuture, linkedFuture]);

      if (mounted) {
        setState(() {
          _availableDevices = results[0];
          _linkedDevices = results[1];
          _isLoadingDevices = false;

          // Garante que a lista seja crescível (evita erro de fixed-length list vindo do Isar/Sync)
          _os.devicesToRemove = List<int>.from(
            _os.devicesToRemove ?? [],
            growable: true,
          );

          // Auto-seleciona todos os dispositivos se for uma OS de Retirada e nenhum estiver selecionado ainda
          if (_normalizedType == 'RETIRADA' &&
              _os.devicesToRemove!.isEmpty &&
              _linkedDevices.isNotEmpty) {
            _os.devicesToRemove!.addAll(
              _linkedDevices.map((d) => d.id!).where((id) => id != null),
            );
            _syncDetailsDebounced();
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingDevices = false;
          _deviceLoadError =
              'Erro ao carregar dispositivos. Verifique a conexão e tente novamente.';
        });
      }
    }
  }

  @override
  void dispose() {
    _detailsController.dispose();
    _signatureController.dispose();
    _debounceTimer?.cancel();
    super.dispose();
  }

  String get _normalizedType {
    final raw = _os.type?.trim();
    if (raw == null || raw.isEmpty)
      return 'INSTALACAO'; // Fallback: permite adicionar devices quando tipo ausente
    final t = raw.toUpperCase();
    if (t == 'INSTALAÇÃO' || t == 'INSTALACAO') return 'INSTALACAO';
    if (t == 'MANUTENÇÃO' || t == 'MANUTENCAO') return 'MANUTENCAO';
    if (t == 'REMOÇÃO' || t == 'RETIRADA' || t == 'REMOCAO') return 'RETIRADA';
    return t;
  }

  Future<String?> _scanQRCodeRaw() async {
    return await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (context) => const QRScannerScreen()),
    );
  }

  Future<void> _scanQRCodeForLegacy() async {
    final result = await _scanQRCodeRaw();
    if (result != null) {
      final success = await ref
          .read(workOrderRepositoryProvider)
          .linkDevice(_os.customerId, result);
      if (success) {
        setState(() => _os.deviceImei = result);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('IMEI vinculado com sucesso: $result')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Erro ao vincular dispositivo.')),
        );
      }
    }
  }

  Future<void> _scanQRCodeForItem(EquipmentItem item) async {
    final result = await _scanQRCodeRaw();
    if (result != null) {
      final success = await ref
          .read(workOrderRepositoryProvider)
          .linkDevice(_os.customerId, result);
      if (success) {
        setState(() => item.deviceImei = result);
        _syncDetailsDebounced();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('IMEI vinculado com sucesso: $result')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Erro ao vincular dispositivo.')),
        );
      }
    }
  }

  Future<void> _takeVehiclePhoto() async {
    final picker = ImagePicker();
    final image = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 70,
    );
    if (image != null) {
      if (mounted) {
        setState(() {
          _os.localVehiclePhotoPath = image.path;
        });
        await _syncDetails(); // Salva localmente
      }

      final remotePath = await ref
          .read(workOrderRepositoryProvider)
          .uploadVehiclePhoto(File(image.path));
      if (remotePath != null && mounted) {
        setState(() {
          _os.vehiclePhotoPath = remotePath;
        });
        await _syncDetails(); // Salva com o path remoto
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Foto do veículo enviada!')),
        );
      }
    }
  }

  Future<void> _takePhoto() async {
    if (_isUploadingPhoto) return;
    final picker = ImagePicker();
    final photo = await picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 70,
    );
    if (photo != null) {
      setState(() {
        _photos.add(File(photo.path));
        _os.photoPaths = [...?_os.photoPaths, photo.path];
        _isUploadingPhoto = true;
      });
      await _syncDetails(); // persiste localmente antes de tentar upload

      final success = await ref.read(workOrderRepositoryProvider).uploadPhotos(
        _os.remoteId,
        [File(photo.path)],
      );
      if (mounted) {
        setState(() => _isUploadingPhoto = false);
        if (!success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Erro ao enviar foto. Sera reenviada ao finalizar.',
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _saveSignature() async {
    if (_signatureController.isNotEmpty) {
      final Uint8List? data = await _signatureController.toPngBytes();
      if (data != null) {
        final tempDir = await getTemporaryDirectory();
        final file = File('${tempDir.path}/signature_${_os.remoteId}.png');
        await file.writeAsBytes(data);

        final success = await ref
            .read(workOrderRepositoryProvider)
            .uploadSignature(_os.remoteId, file);
        if (success) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Assinatura enviada!')));
        }
      }
    }
  }

  Future<void> _finalize() async {
    try {
      // Força a sincronização imediata dos dados antes de finalizar o status
      await _syncDetails();

      final success = await ref
          .read(workOrderRepositoryProvider)
          .finalizeWorkOrder(_os.remoteId);
      if (success) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('OS Finalizada com sucesso!')),
          );
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    }
  }

  void _syncDetailsDebounced() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(seconds: 1, milliseconds: 500), () {
      _syncDetails();
    });
  }

  Future<void> _syncDetails() async {
    await ref
        .read(workOrderRepositoryProvider)
        .saveChecklistLocal(
          _os.remoteId,
          _os.checklist ?? [],
          installationDetails: _os.installationDetails,
          osDetails: _os,
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Executar OS: ${_os.remoteId}'),
        actions: [
          IconButton(
            icon: const Icon(Icons.router),
            tooltip: 'Devices',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const DevicesScreen()),
            ),
          ),
        ],
      ),
      body: _isLoadingDevices
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_deviceLoadError != null)
                  MaterialBanner(
                    content: Text(_deviceLoadError!),
                    actions: [
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _isLoadingDevices = true;
                            _deviceLoadError = null;
                          });
                          _fetchDevices();
                        },
                        child: const Text('Tentar novamente'),
                      ),
                    ],
                    backgroundColor: Colors.orange.shade100,
                    leading: const Icon(
                      Icons.warning_amber,
                      color: Colors.orange,
                    ),
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Cliente: ${_os.customerName}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Veículo: ${_os.vehicleModel} (${_os.vehiclePlate})',
                        ),
                        const Divider(),
                        // Seção de equipamentos sempre visível para permitir adicionar dispositivos em qualquer tipo de OS
                        ...[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  _normalizedType == 'MANUTENCAO'
                                      ? 'Novos dispositivos'
                                      : 'Informações do Equipamento',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  setState(() {
                                    if (_os.equipmentItems == null) {
                                      _os.equipmentItems =
                                          List<EquipmentItem>.empty(
                                            growable: true,
                                          );
                                    } else if (_os.equipmentItems
                                            is! List<EquipmentItem> ||
                                        _os.equipmentItems!.length ==
                                            _os.equipmentItems!.length) {
                                      // Ensure list is growable
                                      _os.equipmentItems =
                                          List<EquipmentItem>.from(
                                            _os.equipmentItems!,
                                            growable: true,
                                          );
                                    }
                                    _os.equipmentItems!.add(EquipmentItem());
                                  });
                                  _syncDetailsDebounced();
                                },
                                icon: const Icon(Icons.add),
                                label: const Text('Adicionar'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_os.equipmentItems == null ||
                              _os.equipmentItems!.isEmpty)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 16.0),
                              child: Text(
                                'Nenhum dispositivo cadastrado. Clique em "Adicionar" para incluir equipamentos.',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ),
                          if (_os.equipmentItems != null)
                            ..._os.equipmentItems!.asMap().entries.map((entry) {
                              final idx = entry.key;
                              final item = entry.value;
                              return _EquipmentItemWidget(
                                item: item,
                                index: idx,
                                availableDevices: _availableDevices,
                                onChanged: _syncDetailsDebounced,
                                onRemove: () {
                                  setState(() {
                                    if (_os.equipmentItems != null) {
                                      _os.equipmentItems =
                                          List<EquipmentItem>.from(
                                            _os.equipmentItems!,
                                            growable: true,
                                          );
                                      _os.equipmentItems!.removeAt(idx);
                                    }
                                  });
                                  _syncDetailsDebounced();
                                },
                                onScanQR: () => _scanQRCodeForItem(item),
                              );
                            }),
                        ],
                        if (_normalizedType == 'RETIRADA' ||
                            _normalizedType == 'MANUTENCAO') ...[
                          const Divider(),
                          const Text(
                            'Remoção de Equipamentos',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (_linkedDevices.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 16.0),
                              child: Text(
                                'Nenhum dispositivo vinculado encontrado para este veículo.',
                                style: TextStyle(
                                  color: Colors.grey,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            )
                          else
                            ..._linkedDevices.map((device) {
                              final isMarkedForRemoval =
                                  _os.devicesToRemove?.contains(device.id) ??
                                  false;
                              return CheckboxListTile(
                                title: Text(device.name ?? 'Sem nome'),
                                subtitle: Text(
                                  'IMEI: ${device.uniqueId}${device.phone != null ? ' - Tel: ${device.phone}' : ''}',
                                ),
                                value: isMarkedForRemoval,
                                onChanged: (val) {
                                  if (device.id == null) return;
                                  setState(() {
                                    // Garante que a lista seja crescível antes de tentar adicionar/remover
                                    _os.devicesToRemove = List<int>.from(
                                      _os.devicesToRemove ?? [],
                                      growable: true,
                                    );
                                    if (val == true) {
                                      if (!isMarkedForRemoval)
                                        _os.devicesToRemove!.add(device.id!);
                                    } else {
                                      _os.devicesToRemove!.remove(device.id!);
                                    }
                                  });
                                  _syncDetailsDebounced();
                                },
                                secondary: const Icon(
                                  Icons.router,
                                  color: Colors.blueGrey,
                                ),
                                activeColor: Colors.red,
                              );
                            }),
                          if (_normalizedType == 'RETIRADA')
                            CheckboxListTile(
                              title: const Text(
                                'Excluir veículo do sistema se ficar vazio',
                              ),
                              value: _os.deleteVehicleIfEmpty,
                              onChanged: (val) {
                                setState(
                                  () => _os.deleteVehicleIfEmpty = val ?? false,
                                );
                                _syncDetailsDebounced();
                              },
                            ),
                        ],
                        const Divider(),
                        const Text(
                          'Checklist de Testes',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        _ChecklistWidget(
                          workOrder: _os,
                          onChanged: (items) {
                            _os.checklist = items;
                            _syncDetailsDebounced();
                          },
                        ),
                        const Divider(),
                        const Text(
                          'Detalhes da Instalação / Obs',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          decoration: const InputDecoration(
                            hintText:
                                'Descreva os detalhes da instalação ou observações',
                            border: OutlineInputBorder(),
                          ),
                          maxLines: 3,
                          controller: _detailsController,
                          onChanged: (val) {
                            _os.installationDetails = val;
                            _syncDetailsDebounced();
                          },
                        ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Foto do Veículo',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add_a_photo),
                              onPressed: _takeVehiclePhoto,
                            ),
                          ],
                        ),
                        if (_os.localVehiclePhotoPath != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                File(_os.localVehiclePhotoPath!),
                                height: 180,
                                width: double.infinity,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        const Divider(),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Fotos Comprobatórias',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            _isUploadingPhoto
                                ? const Padding(
                                    padding: EdgeInsets.all(8.0),
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                : IconButton(
                                    icon: const Icon(Icons.add_a_photo),
                                    onPressed: _takePhoto,
                                  ),
                          ],
                        ),
                        if (_photos.isNotEmpty)
                          SizedBox(
                            height: 100,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: _photos.length,
                              itemBuilder: (context, index) => Padding(
                                padding: const EdgeInsets.all(4.0),
                                child: Image.file(
                                  _photos[index],
                                  width: 80,
                                  height: 80,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                        const Divider(),
                        const Text(
                          'Assinatura do Cliente',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey),
                          ),
                          child: Signature(
                            controller: _signatureController,
                            height: 150,
                            backgroundColor: Colors.white,
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => _signatureController.clear(),
                              child: const Text('Limpar'),
                            ),
                            TextButton(
                              onPressed: _saveSignature,
                              child: const Text('Salvar Assinatura'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _finalize,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('FINALIZAR OS'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _ChecklistWidget extends StatefulWidget {
  final WorkOrder workOrder;
  final Function(List<ChecklistItem>) onChanged;

  const _ChecklistWidget({required this.workOrder, required this.onChanged});

  @override
  State<_ChecklistWidget> createState() => _ChecklistWidgetState();
}

class _ChecklistWidgetState extends State<_ChecklistWidget> {
  @override
  Widget build(BuildContext context) {
    final items = widget.workOrder.checklist ?? [];
    return Column(
      children: items.map((item) {
        return Column(
          children: [
            CheckboxListTile(
              title: Text(
                item.title,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              value: item.isDone,
              onChanged: (val) {
                setState(() => item.isDone = val ?? false);
                widget.onChanged(items);
              },
              controlAffinity: ListTileControlAffinity.leading,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: TextFormField(
                initialValue: item.comment,
                decoration: const InputDecoration(
                  hintText: 'Observações do teste...',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                onChanged: (val) {
                  item.comment = val;
                  widget.onChanged(items);
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
        );
      }).toList(),
    );
  }
}

class QRScannerScreen extends StatelessWidget {
  const QRScannerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Escanear QR Code')),
      body: MobileScanner(
        onDetect: (capture) {
          final List<Barcode> barcodes = capture.barcodes;
          if (barcodes.isNotEmpty) {
            final code = barcodes.first.rawValue;
            if (code != null) Navigator.of(context).pop(code);
          }
        },
      ),
    );
  }
}

class _EquipmentItemWidget extends StatefulWidget {
  final EquipmentItem item;
  final int index;
  final VoidCallback onChanged;
  final VoidCallback onRemove;
  final VoidCallback onScanQR;
  final List<Device> availableDevices;

  const _EquipmentItemWidget({
    required this.item,
    required this.index,
    required this.onChanged,
    required this.onRemove,
    required this.onScanQR,
    required this.availableDevices,
  });

  @override
  State<_EquipmentItemWidget> createState() => _EquipmentItemWidgetState();
}

class _EquipmentItemWidgetState extends State<_EquipmentItemWidget> {
  late TextEditingController _imeiController;
  late TextEditingController _modelController;
  late TextEditingController _serialController;
  late TextEditingController _chipController;

  @override
  void initState() {
    super.initState();
    _imeiController = TextEditingController(text: widget.item.deviceImei);
    _modelController = TextEditingController(text: widget.item.equipmentModel);
    _serialController = TextEditingController(
      text: widget.item.equipmentSerial,
    );
    _chipController = TextEditingController(text: widget.item.chipNumber);
  }

  @override
  void didUpdateWidget(covariant _EquipmentItemWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.item.deviceImei != _imeiController.text) {
      _imeiController.text = widget.item.deviceImei ?? '';
    }
  }

  @override
  void dispose() {
    _imeiController.dispose();
    _modelController.dispose();
    _serialController.dispose();
    _chipController.dispose();
    super.dispose();
  }

  void _onDeviceSelected(Device device) {
    setState(() {
      widget.item.deviceImei = device.uniqueId;
      widget.item.deviceId =
          device.id; // Captura o ID do Traccar para o vínculo automático
      widget.item.equipmentModel = device.model ?? device.name ?? '';
      widget.item.equipmentSerial = device.uniqueId ?? '';
      widget.item.chipNumber =
          device.phone ?? device.attributes?['phone']?.toString() ?? '';

      _imeiController.text = widget.item.deviceImei ?? '';
      _modelController.text = widget.item.equipmentModel ?? '';
      _serialController.text = widget.item.equipmentSerial ?? '';
      _chipController.text = widget.item.chipNumber ?? '';
    });
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.withOpacity(0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Dispositivo #${widget.index + 1}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete, color: Colors.red),
                  onPressed: widget.onRemove,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'Tipo de Equipamento',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: ['GSM', 'Satélite', 'Híbrido', 'Câmera Veicular', 'TAG']
                  .map((type) {
                    final currentTypes =
                        widget.item.equipmentType
                            ?.split(',')
                            .where((e) => e.isNotEmpty)
                            .toList() ??
                        [];
                    final isSelected = currentTypes.contains(type);
                    return FilterChip(
                      label: Text(type),
                      selected: isSelected,
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            currentTypes.add(type);
                          } else {
                            currentTypes.remove(type);
                          }
                          widget.item.equipmentType = currentTypes.join(',');
                        });
                        widget.onChanged();
                      },
                    );
                  })
                  .toList(),
            ),
            const SizedBox(height: 8),
            Autocomplete<Device>(
              initialValue: TextEditingValue(
                text: widget.item.deviceImei ?? '',
              ),
              optionsBuilder: (TextEditingValue textEditingValue) {
                if (textEditingValue.text.isEmpty) {
                  return const Iterable<Device>.empty();
                }
                final query = textEditingValue.text.toLowerCase();
                return widget.availableDevices.where((device) {
                  final uniqueId = device.uniqueId?.toLowerCase() ?? '';
                  final name = device.name?.toLowerCase() ?? '';
                  return uniqueId.contains(query) || name.contains(query);
                });
              },
              displayStringForOption: (Device option) =>
                  option.uniqueId ?? option.name ?? '',
              onSelected: _onDeviceSelected,
              fieldViewBuilder:
                  (
                    BuildContext context,
                    TextEditingController fieldTextEditingController,
                    FocusNode fieldFocusNode,
                    VoidCallback onFieldSubmitted,
                  ) {
                    // Sincroniza o controle interno do Autocomplete com o nosso pra casos onde o valor é limpo ou preenchido manualmente
                    if (fieldTextEditingController.text !=
                        _imeiController.text) {
                      fieldTextEditingController.text = _imeiController.text;
                    }

                    return TextField(
                      controller: fieldTextEditingController,
                      focusNode: fieldFocusNode,
                      decoration: InputDecoration(
                        labelText: 'IMEI do Dispositivo',
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.qr_code_scanner),
                          onPressed: widget.onScanQR,
                        ),
                      ),
                      onChanged: (val) {
                        widget.item.deviceImei = val;
                        _imeiController.text = val;
                        widget.onChanged();
                      },
                    );
                  },
              optionsViewBuilder: (context, onSelected, options) {
                return Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    elevation: 4.0,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxHeight: 200,
                        maxWidth: 300,
                      ),
                      child: ListView.builder(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        itemCount: options.length,
                        itemBuilder: (BuildContext context, int index) {
                          final option = options.elementAt(index);
                          return ListTile(
                            title: Text(
                              option.uniqueId ?? option.name ?? 'Sem IMEI',
                            ),
                            subtitle: Text(option.model ?? option.name ?? ''),
                            onTap: () {
                              onSelected(option);
                            },
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _modelController,
              decoration: const InputDecoration(
                labelText: 'Modelo do Rastreador',
              ),
              onChanged: (val) {
                widget.item.equipmentModel = val;
                widget.onChanged();
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _serialController,
              decoration: const InputDecoration(labelText: 'Nº Serial'),
              onChanged: (val) {
                widget.item.equipmentSerial = val;
                widget.onChanged();
              },
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _chipController,
              decoration: const InputDecoration(labelText: 'Número do Chip'),
              onChanged: (val) {
                widget.item.chipNumber = val;
                widget.onChanged();
              },
            ),
            const SizedBox(height: 12),
            const Text(
              'Tipo de Bloqueio',
              style: TextStyle(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              children: ['Sem bloqueio', 'Jammer', 'Ao retirar', 'SMS'].map((
                type,
              ) {
                final currentLocks =
                    widget.item.lockType
                        ?.split(',')
                        .where((e) => e.isNotEmpty)
                        .toList() ??
                    [];
                final isSelected = currentLocks.contains(type);
                return FilterChip(
                  label: Text(type),
                  selected: isSelected,
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        currentLocks.add(type);
                      } else {
                        currentLocks.remove(type);
                      }
                      widget.item.lockType = currentLocks.join(',');
                    });
                    widget.onChanged();
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
