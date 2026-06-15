import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:os_system_mobile/features/work_orders/data/work_order_repository.dart';
import 'package:os_system_mobile/features/work_orders/presentation/work_order_create_screen.dart';
import 'package:os_system_mobile/features/work_orders/presentation/work_order_execution_screen.dart';
import 'package:os_system_mobile/features/work_orders/presentation/devices_screen.dart';
import 'package:os_system_mobile/features/stock/presentation/my_stock_screen.dart';
import 'package:os_system_mobile/features/auth/data/auth_repository.dart';
import 'package:os_system_mobile/features/auth/presentation/login_screen.dart';

class WorkOrderListScreen extends ConsumerWidget {
  const WorkOrderListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workOrdersAsync = ref.watch(workOrdersStreamProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Minhas Tarefas'),
        actions: [
          IconButton(
            icon: const Icon(Icons.router),
            tooltip: 'Devices',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const DevicesScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.inventory_2),
            tooltip: 'Meu Estoque',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const MyStockScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () =>
                ref.read(workOrderRepositoryProvider).fetchAndSyncWorkOrders(),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Sair'),
                  content: const Text('Deseja realmente sair do aplicativo?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancelar'),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Sair'),
                    ),
                  ],
                ),
              );

              if (confirm == true) {
                await ref.read(authRepositoryProvider).logout();
                if (context.mounted) {
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const LoginScreen()),
                    (route) => false,
                  );
                }
              }
            },
          ),
        ],
      ),
      body: workOrdersAsync.when(
        data: (workOrders) => workOrders.isEmpty
            ? const Center(child: Text('Nenhuma OS pendente.'))
            : ListView.builder(
                itemCount: workOrders.length,
                itemBuilder: (context, index) {
                  final os = workOrders[index];
                  return ListTile(
                    title: Row(
                      children: [
                        Expanded(child: Text(os.customerName)),
                        if (!os.isSynced)
                          const Icon(
                            Icons.cloud_upload,
                            size: 16,
                            color: Colors.orange,
                          ),
                      ],
                    ),
                    subtitle: Text('${os.type} - ${os.vehicleModel}'),
                    trailing: Text(
                      os.status,
                      style: TextStyle(
                        color: os.status == 'CANCELLED' ? Colors.red : null,
                        fontWeight: os.status == 'CANCELLED'
                            ? FontWeight.bold
                            : null,
                      ),
                    ),
                    onTap: os.status == 'CANCELLED'
                        ? null
                        : () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) =>
                                    WorkOrderExecutionScreen(workOrder: os),
                              ),
                            );
                          },
                  );
                },
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Erro: $err')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => const WorkOrderCreateScreen(),
            ),
          );
        },
        icon: const Icon(Icons.add),
        label: const Text('Nova OS'),
      ),
    );
  }
}
