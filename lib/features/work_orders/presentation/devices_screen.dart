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
