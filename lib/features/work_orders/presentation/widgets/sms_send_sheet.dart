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

  Future<void> _sendSms(String mensagem) async {
    final deviceId = widget.device.id;
    final numero = widget.device.phone;
    if (deviceId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Device sem ID, não é possível enviar SMS')),
      );
      return;
    }
    if (numero == null || numero.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Device sem número de telefone cadastrado')),
      );
      return;
    }
    setState(() => _isSending = true);
    try {
      await ref.read(workOrderRepositoryProvider).sendSms(deviceId, numero, mensagem);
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
                    onPressed: _isSending ? null : () => _sendSms(t.mensagem),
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
