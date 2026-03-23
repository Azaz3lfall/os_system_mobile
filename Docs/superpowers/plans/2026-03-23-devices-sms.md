# Devices Screen + SMS Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Adicionar tela de gestão de devices com cadastro de novo device e envio de SMS de configuração (template simples ou batch) a partir de `WorkOrderListScreen` e `WorkOrderExecutionScreen`.

**Architecture:** `DevicesScreen` é uma tela completa com `FutureProvider.autoDispose` para a lista de devices. Cadastro e envio de SMS são feitos via modal bottom sheets (`DeviceRegisterSheet`, `SmsSendSheet`). Todos os novos métodos da API usam a instância `_dio` (porta 3666) no repositório existente.

**Tech Stack:** Flutter, Riverpod 2.5.1, Dio 5.9.0, package `os_system_mobile`

**Spec:** `docs/superpowers/specs/2026-03-23-devices-sms-design.md`

---

## File Map

| Ação | Arquivo |
|------|---------|
| Criar | `lib/features/work_orders/domain/sms_template.dart` |
| Modificar | `lib/features/work_orders/data/work_order_repository.dart` |
| Criar | `lib/features/work_orders/presentation/devices_screen.dart` |
| Criar | `lib/features/work_orders/presentation/widgets/device_register_sheet.dart` |
| Criar | `lib/features/work_orders/presentation/widgets/sms_send_sheet.dart` |
| Modificar | `lib/features/work_orders/presentation/work_order_list_screen.dart` |
| Modificar | `lib/features/work_orders/presentation/work_order_execution_screen.dart` |

---

## Task 1: Modelos de domínio (`sms_template.dart`)

**Files:**
- Create: `lib/features/work_orders/domain/sms_template.dart`

- [ ] **Step 1: Criar o arquivo com os modelos `SmsTemplate` e `BatchTemplate`**

```dart
// lib/features/work_orders/domain/sms_template.dart

class SmsTemplate {
  final int id;
  final String titulo;
  final String mensagem;

  SmsTemplate.fromJson(Map<String, dynamic> json)
      : id = (json['id'] as num).toInt(),
        titulo = json['titulo'],
        mensagem = json['mensagem'];
}

class BatchTemplate {
  final int id;
  final String nome;
  final List<int> templateIds;
  final int delayEntreSmS;

  BatchTemplate.fromJson(Map<String, dynamic> json)
      : id = (json['id'] as num).toInt(),
        nome = json['nome'],
        templateIds = List<int>.from(json['template_ids'] ?? []),
        delayEntreSmS = json['delay_entre_sms'] ?? 0;
}
```

- [ ] **Step 2: Verificar que o arquivo compila**

```bash
cd /Users/azazelfallen/Documents/dev/os_system_mobile
flutter analyze lib/features/work_orders/domain/sms_template.dart
```

Esperado: sem erros.

- [ ] **Step 3: Commit**

```bash
git add lib/features/work_orders/domain/sms_template.dart
git commit -m "feat: add SmsTemplate and BatchTemplate domain models"
```

---

## Task 2: Métodos de API no `WorkOrderRepository`

**Files:**
- Modify: `lib/features/work_orders/data/work_order_repository.dart`

Adicionar os 5 novos métodos logo após o método `linkDevice` (linha ~271).

- [ ] **Step 1: Adicionar import do novo modelo no topo do arquivo**

Localizar a linha de imports e adicionar:
```dart
import 'package:os_system_mobile/features/work_orders/domain/sms_template.dart';
```

- [ ] **Step 2: Adicionar `getSmsTemplates()`**

Após o método `linkDevice`, adicionar:

```dart
Future<List<SmsTemplate>> getSmsTemplates() async {
  try {
    final response = await _dio.get('/gestao/telecom/templates');
    final data = response.data;
    if (data is List) {
      return data.map((e) => SmsTemplate.fromJson(e)).toList();
    }
    return [];
  } on DioException catch (dioE) {
    if (dioE.response != null) {
      throw Exception(
        dioE.response?.data['message'] ??
            dioE.response?.data['error'] ??
            'Erro no servidor.',
      );
    }
    throw Exception('Erro de Conexão. Verifique sua rede.');
  } catch (e) {
    throw Exception('Erro Inesperado: $e');
  }
}
```

- [ ] **Step 3: Adicionar `getBatchTemplates()`**

```dart
Future<List<BatchTemplate>> getBatchTemplates() async {
  try {
    final response = await _dio.get('/gestao/telecom/batch-templates');
    final data = response.data;
    if (data is List) {
      return data.map((e) => BatchTemplate.fromJson(e)).toList();
    }
    return [];
  } on DioException catch (dioE) {
    if (dioE.response != null) {
      throw Exception(
        dioE.response?.data['message'] ??
            dioE.response?.data['error'] ??
            'Erro no servidor.',
      );
    }
    throw Exception('Erro de Conexão. Verifique sua rede.');
  } catch (e) {
    throw Exception('Erro Inesperado: $e');
  }
}
```

- [ ] **Step 4: Adicionar `sendSms()`**

```dart
Future<void> sendSms(int deviceId, int templateId) async {
  try {
    final response = await _dio.post(
      '/gestao/telecom/sms/send',
      data: {'deviceId': deviceId, 'templateId': templateId},
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Falha ao enviar SMS: HTTP ${response.statusCode}');
    }
  } on DioException catch (dioE) {
    if (dioE.response?.statusCode == 503) {
      throw Exception('Módulo Telecom indisponível');
    }
    if (dioE.response != null) {
      throw Exception(
        dioE.response?.data['message'] ??
            dioE.response?.data['error'] ??
            'Erro no servidor.',
      );
    }
    throw Exception('Erro de Conexão. Verifique sua rede.');
    // Note: sem outer catch(e) para evitar double-wrap das exceções acima
  }
}
```

- [ ] **Step 5: Adicionar `sendBatchSms()`**

```dart
Future<void> sendBatchSms(int deviceId, int batchTemplateId) async {
  try {
    final response = await _dio.post(
      '/gestao/telecom/sms/send-batch',
      data: {'deviceId': deviceId, 'batchTemplateId': batchTemplateId},
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Falha ao enviar SMS em lote: HTTP ${response.statusCode}');
    }
  } on DioException catch (dioE) {
    if (dioE.response?.statusCode == 503) {
      throw Exception('Módulo Telecom indisponível');
    }
    if (dioE.response != null) {
      throw Exception(
        dioE.response?.data['message'] ??
            dioE.response?.data['error'] ??
            'Erro no servidor.',
      );
    }
    throw Exception('Erro de Conexão. Verifique sua rede.');
    // Note: sem outer catch(e) para evitar double-wrap das exceções acima
  }
}
```

- [ ] **Step 6: Adicionar `registerDevice()`**

```dart
Future<void> registerDevice(String imei, String name) async {
  try {
    // Omite 'userId' intencionalmente — device vai para estoque (sem vínculo com cliente).
    // Devices sem atributo PLACA no Traccar não aparecem no mapa (regra do Traccar Wrapper).
    final response = await _dio.post(
      '/traccar-api/link-device',
      data: {'uniqueId': imei, 'name': name},
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Falha ao registrar device: HTTP ${response.statusCode}');
    }
  } on DioException catch (dioE) {
    if (dioE.response != null) {
      throw Exception(
        dioE.response?.data['message'] ??
            dioE.response?.data['error'] ??
            'Erro no servidor.',
      );
    }
    throw Exception('Erro de Conexão. Verifique sua rede.');
  } catch (e) {
    throw Exception('Erro Inesperado: $e');
  }
}
```

- [ ] **Step 7: Verificar que compila**

```bash
flutter analyze lib/features/work_orders/data/work_order_repository.dart
```

Esperado: sem erros.

- [ ] **Step 8: Commit**

```bash
git add lib/features/work_orders/data/work_order_repository.dart
git commit -m "feat: add SMS and device registration methods to WorkOrderRepository"
```

---

## Task 3: `DeviceRegisterSheet`

**Files:**
- Create: `lib/features/work_orders/presentation/widgets/device_register_sheet.dart`

- [ ] **Step 1: Criar o arquivo**

```dart
// lib/features/work_orders/presentation/widgets/device_register_sheet.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:os_system_mobile/features/work_orders/data/work_order_repository.dart';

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
  bool _isLoading = false;

  @override
  void dispose() {
    _imeiController.dispose();
    _nameController.dispose();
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
```

- [ ] **Step 2: Verificar que compila**

```bash
flutter analyze lib/features/work_orders/presentation/widgets/device_register_sheet.dart
```

Esperado: sem erros.

- [ ] **Step 3: Commit**

```bash
git add lib/features/work_orders/presentation/widgets/device_register_sheet.dart
git commit -m "feat: add DeviceRegisterSheet widget"
```

---

## Task 4: `SmsSendSheet`

**Files:**
- Create: `lib/features/work_orders/presentation/widgets/sms_send_sheet.dart`

- [ ] **Step 1: Criar o arquivo**

```dart
// lib/features/work_orders/presentation/widgets/sms_send_sheet.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:os_system_mobile/features/work_orders/data/work_order_repository.dart';
import 'package:os_system_mobile/features/work_orders/domain/device.dart';
import 'package:os_system_mobile/features/work_orders/domain/sms_template.dart';

class SmsSendSheet extends ConsumerStatefulWidget {
  final Device device;

  const SmsSendSheet({super.key, required this.device});

  @override
  ConsumerState<SmsSendSheet> createState() => _SmsSendSheetState();
}

class _SmsSendSheetState extends ConsumerState<SmsSendSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List<SmsTemplate> _templates = [];
  List<BatchTemplate> _batchTemplates = [];
  bool _isLoadingTemplates = true;
  String? _loadError;
  bool _isSending = false;
  int? _expandedTemplateId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadTemplates();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadTemplates() async {
    setState(() {
      _isLoadingTemplates = true;
      _loadError = null;
    });
    try {
      final repo = ref.read(workOrderRepositoryProvider);
      final results = await Future.wait([
        repo.getSmsTemplates(),
        repo.getBatchTemplates(),
      ]);
      if (mounted) {
        setState(() {
          _templates = results[0] as List<SmsTemplate>;
          _batchTemplates = results[1] as List<BatchTemplate>;
          _isLoadingTemplates = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loadError = e.toString().replaceAll('Exception: ', '');
          _isLoadingTemplates = false;
        });
      }
    }
  }

  Future<void> _sendSms(int templateId) async {
    final deviceId = widget.device.id;
    if (deviceId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Device sem ID, não é possível enviar SMS')),
      );
      return;
    }
    setState(() => _isSending = true);
    try {
      await ref.read(workOrderRepositoryProvider).sendSms(deviceId, templateId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('SMS enviado com sucesso!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Future<void> _sendBatchSms(int batchTemplateId) async {
    final deviceId = widget.device.id;
    if (deviceId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Device sem ID, não é possível enviar SMS')),
      );
      return;
    }
    setState(() => _isSending = true);
    try {
      await ref
          .read(workOrderRepositoryProvider)
          .sendBatchSms(deviceId, batchTemplateId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sequência de SMS enviada com sucesso!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: ${e.toString().replaceAll('Exception: ', '')}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  Widget _buildLoadingOrError() {
    if (_isLoadingTemplates) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Erro ao carregar: $_loadError'),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _loadTemplates,
              child: const Text('Tentar novamente'),
            ),
          ],
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildTemplateTab(ScrollController scrollController) {
    if (_isLoadingTemplates || _loadError != null) return _buildLoadingOrError();
    if (_templates.isEmpty) {
      return const Center(child: Text('Nenhum template disponível'));
    }
    return ListView.builder(
      controller: scrollController,
      itemCount: _templates.length,
      itemBuilder: (context, index) {
        final t = _templates[index];
        final isExpanded = _expandedTemplateId == t.id;
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                title: Text(t.titulo),
                trailing: Icon(
                  isExpanded ? Icons.expand_less : Icons.expand_more,
                ),
                onTap: () => setState(() {
                  _expandedTemplateId = isExpanded ? null : t.id;
                }),
              ),
              if (isExpanded) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    t.mensagem,
                    style: const TextStyle(color: Colors.black87),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: ElevatedButton(
                    onPressed: _isSending ? null : () => _sendSms(t.id),
                    child: _isSending
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Enviar'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildBatchTab(ScrollController scrollController) {
    if (_isLoadingTemplates || _loadError != null) return _buildLoadingOrError();
    if (_batchTemplates.isEmpty) {
      return const Center(child: Text('Nenhuma sequência disponível'));
    }
    return ListView.builder(
      controller: scrollController,
      itemCount: _batchTemplates.length,
      itemBuilder: (context, index) {
        final b = _batchTemplates[index];
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ListTile(
            title: Text(b.nome),
            subtitle: Text('${b.templateIds.length} SMS(s) · ${b.delayEntreSmS}s de intervalo'),
            trailing: ElevatedButton(
              onPressed: _isSending ? null : () => _sendBatchSms(b.id),
              child: _isSending
                  ? const SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Enviar'),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.6,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 8),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey[400],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  const Icon(Icons.router, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.device.name ?? 'Device',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'IMEI: ${widget.device.uniqueId ?? '-'}',
                          style: const TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'Template'),
                Tab(text: 'Batch'),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // scrollController é passado para os ListViews para conectar ao DraggableScrollableSheet
                  _buildTemplateTab(scrollController),
                  _buildBatchTab(scrollController),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
```

- [ ] **Step 2: Verificar que compila**

```bash
flutter analyze lib/features/work_orders/presentation/widgets/sms_send_sheet.dart
```

Esperado: sem erros.

- [ ] **Step 3: Commit**

```bash
git add lib/features/work_orders/presentation/widgets/sms_send_sheet.dart
git commit -m "feat: add SmsSendSheet widget with template and batch tabs"
```

---

## Task 5: `DevicesScreen` com `availableDevicesProvider`

**Files:**
- Create: `lib/features/work_orders/presentation/devices_screen.dart`

- [ ] **Step 1: Criar o arquivo com provider e tela**

```dart
// lib/features/work_orders/presentation/devices_screen.dart

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:os_system_mobile/features/work_orders/data/work_order_repository.dart';
import 'package:os_system_mobile/features/work_orders/domain/device.dart';
import 'package:os_system_mobile/features/work_orders/presentation/widgets/device_register_sheet.dart';
import 'package:os_system_mobile/features/work_orders/presentation/widgets/sms_send_sheet.dart';

final availableDevicesProvider = FutureProvider.autoDispose<List<Device>>((ref) async {
  final repo = ref.watch(workOrderRepositoryProvider);
  return repo.getAvailableDevices();
});

class DevicesScreen extends ConsumerStatefulWidget {
  const DevicesScreen({super.key});

  @override
  ConsumerState<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends ConsumerState<DevicesScreen> {
  String _search = '';

  void _openRegisterSheet() async {
    final registered = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const DeviceRegisterSheet(),
    );
    if (registered == true) {
      ref.invalidate(availableDevicesProvider);
    }
  }

  void _openSmsSheet(Device device) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => SmsSendSheet(device: device),
    );
  }

  @override
  Widget build(BuildContext context) {
    final devicesAsync = ref.watch(availableDevicesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Devices'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Buscar por nome ou IMEI...',
                prefixIcon: Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(),
                filled: true,
              ),
              onChanged: (v) => setState(() => _search = v.toLowerCase()),
            ),
          ),
        ),
      ),
      body: devicesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Erro ao carregar devices: $e'),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: () => ref.invalidate(availableDevicesProvider),
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
        data: (devices) {
          final filtered = _search.isEmpty
              ? devices
              : devices.where((d) {
                  return (d.name?.toLowerCase().contains(_search) ?? false) ||
                      (d.uniqueId?.toLowerCase().contains(_search) ?? false);
                }).toList();

          if (filtered.isEmpty) {
            return const Center(child: Text('Nenhum device encontrado'));
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(availableDevicesProvider),
            child: ListView.builder(
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final device = filtered[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  child: ListTile(
                    leading: Icon(
                      Icons.router,
                      color: device.status == 'online'
                          ? Colors.green
                          : Colors.grey,
                    ),
                    title: Text(device.name ?? 'Sem nome'),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('IMEI: ${device.uniqueId ?? '-'}'),
                        if (device.phone != null && device.phone!.isNotEmpty)
                          Text('Chip: ${device.phone}'),
                      ],
                    ),
                    isThreeLine:
                        device.phone != null && device.phone!.isNotEmpty,
                    trailing: const Icon(Icons.sms_outlined),
                    onTap: () => _openSmsSheet(device),
                  ),
                );
              },
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openRegisterSheet,
        tooltip: 'Cadastrar Device',
        child: const Icon(Icons.add),
      ),
    );
  }
}
```

- [ ] **Step 2: Verificar que compila**

```bash
flutter analyze lib/features/work_orders/presentation/devices_screen.dart
```

Esperado: sem erros.

- [ ] **Step 3: Commit**

```bash
git add lib/features/work_orders/presentation/devices_screen.dart
git commit -m "feat: add DevicesScreen with search, refresh, and FAB"
```

---

## Task 6: Botão de acesso na `WorkOrderListScreen`

**Files:**
- Modify: `lib/features/work_orders/presentation/work_order_list_screen.dart`

- [ ] **Step 1: Adicionar import no topo do arquivo**

Localizar os imports existentes e adicionar:
```dart
import 'package:os_system_mobile/features/work_orders/presentation/devices_screen.dart';
```

- [ ] **Step 2: Adicionar botão na AppBar**

Localizar o bloco `actions: [` da AppBar. Adicionar o `IconButton` dos devices **antes** do botão de refresh existente:

```dart
IconButton(
  icon: const Icon(Icons.router),
  tooltip: 'Devices',
  onPressed: () => Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => const DevicesScreen()),
  ),
),
```

- [ ] **Step 3: Verificar que compila**

```bash
flutter analyze lib/features/work_orders/presentation/work_order_list_screen.dart
```

Esperado: sem erros.

- [ ] **Step 4: Commit**

```bash
git add lib/features/work_orders/presentation/work_order_list_screen.dart
git commit -m "feat: add devices button to WorkOrderListScreen AppBar"
```

---

## Task 7: Botão de acesso na `WorkOrderExecutionScreen`

**Files:**
- Modify: `lib/features/work_orders/presentation/work_order_execution_screen.dart`

- [ ] **Step 1: Adicionar import no topo do arquivo**

Localizar os imports existentes e adicionar:
```dart
import 'package:os_system_mobile/features/work_orders/presentation/devices_screen.dart';
```

- [ ] **Step 2: Substituir a AppBar dentro de `build()`**

A AppBar atual (linha ~358) não tem `actions`. Fazer a substituição exata:

```dart
// Substituir:
appBar: AppBar(title: Text('Executar OS: ${_os.remoteId}')),

// Por:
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
```

- [ ] **Step 3: Verificar que compila**

```bash
flutter analyze lib/features/work_orders/presentation/work_order_execution_screen.dart
```

Esperado: sem erros.

- [ ] **Step 4: Verificar o projeto completo**

```bash
flutter analyze
```

Esperado: sem erros (warnings de info são aceitáveis).

- [ ] **Step 5: Commit**

```bash
git add lib/features/work_orders/presentation/work_order_execution_screen.dart
git commit -m "feat: add devices button to WorkOrderExecutionScreen AppBar"
```

---

## Checklist de verificação manual

Após rodar o app (`flutter run`):

- [ ] Botão `Icons.router` aparece na AppBar da tela de listagem de OS
- [ ] Botão `Icons.router` aparece na AppBar da tela de execução de OS
- [ ] Ambos navegam para `DevicesScreen`
- [ ] Lista de devices carrega (ou exibe "Nenhum device encontrado" se vazia)
- [ ] Campo de busca filtra por nome e IMEI
- [ ] Pull-to-refresh recarrega a lista
- [ ] FAB `+` abre `DeviceRegisterSheet` com campos IMEI e Nome
- [ ] IMEI inválido (≠ 15 dígitos) exibe erro de validação
- [ ] Cadastro bem-sucedido fecha o sheet e recarrega a lista
- [ ] Toque num device abre `SmsSendSheet` com nome e IMEI no header
- [ ] Aba Template carrega templates disponíveis
- [ ] Toque no template expande preview + botão Enviar
- [ ] Aba Batch carrega batch templates com nome e contagem de SMSs
- [ ] Botão Enviar (template ou batch) dispara SnackBar de sucesso ou erro
