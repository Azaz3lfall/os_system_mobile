import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:os_system_mobile/features/stock/data/stock_repository.dart';
import 'package:os_system_mobile/features/stock/domain/stock_entry.dart';

class MyStockScreen extends ConsumerWidget {
  const MyStockScreen({super.key});

  Future<void> _runTransfer(
    BuildContext context,
    WidgetRef ref,
    List<int> deviceIds,
    int? toAgentId,
  ) async {
    try {
      final result = await ref
          .read(stockRepositoryProvider)
          .transfer(deviceIds, toAgentId);
      ref.invalidate(myStockProvider);
      if (context.mounted) {
        final msg = result.skipped.isNotEmpty
            ? '${result.moved} movido(s), ${result.skipped.length} ignorado(s)'
            : '${result.moved} dispositivo(s) movido(s)';
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _openTransferDialog(
    BuildContext context,
    WidgetRef ref,
    StockEntry entry,
  ) async {
    final agentsAsync = ref.read(stockAgentsProvider.future);
    final agents = await agentsAsync;
    if (!context.mounted) return;

    int? selected; // null => estoque geral
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Transferir custódia'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(entry.name ?? entry.uniqueId ?? 'Device ${entry.deviceId}'),
              const SizedBox(height: 16),
              DropdownButtonFormField<int?>(
                initialValue: selected,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Destino'),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Estoque geral'),
                  ),
                  ...agents.map(
                    (a) => DropdownMenuItem<int?>(
                      value: a.id,
                      child: Text(
                        '${a.role == 'REPRESENTATIVE' ? 'Repr.' : 'Téc.'} ${a.name}',
                      ),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => selected = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmar'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && context.mounted) {
      await _runTransfer(context, ref, [entry.deviceId], selected);
    }
  }

  Future<void> _openMovements(
    BuildContext context,
    WidgetRef ref,
    StockEntry entry,
  ) async {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => FutureBuilder<List<StockMovement>>(
        future: ref.read(stockRepositoryProvider).getMovements(entry.deviceId),
        builder: (ctx, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const SizedBox(
              height: 200,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final moves = snap.data ?? [];
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Histórico — ${entry.name ?? entry.deviceId}',
                      style: Theme.of(ctx).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  if (moves.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Text('Nenhuma movimentação registrada.'),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: moves.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final m = moves[i];
                          return ListTile(
                            dense: true,
                            title: Text(m.typeLabel),
                            subtitle: Text(
                              '${m.fromAgentName ?? 'Estoque geral'} → ${m.toAgentName ?? 'Estoque geral'}'
                              '${m.workOrderId != null ? ' · OS #${m.workOrderId}' : ''}',
                            ),
                            trailing: m.createdAt != null
                                ? Text(m.createdAt!.split('T').first)
                                : null,
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stockAsync = ref.watch(myStockProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Meu Estoque')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(myStockProvider),
        child: stockAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(
            children: [
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Erro ao carregar estoque: $e'),
              ),
            ],
          ),
          data: (items) {
            if (items.isEmpty) {
              return ListView(
                children: const [
                  Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(
                      child: Text('Nenhum dispositivo sob sua custódia.'),
                    ),
                  ),
                ],
              );
            }
            return ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final e = items[i];
                return ListTile(
                  leading: const Icon(Icons.router),
                  title: Text(e.name ?? e.uniqueId ?? 'Device ${e.deviceId}'),
                  subtitle: Text(
                    [
                      if (e.uniqueId != null) e.uniqueId,
                      if (e.model != null) e.model,
                      e.custodyLabel,
                    ].whereType<String>().join(' · '),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'transfer') {
                        _openTransferDialog(context, ref, e);
                      } else if (v == 'return') {
                        _runTransfer(context, ref, [e.deviceId], null);
                      } else if (v == 'history') {
                        _openMovements(context, ref, e);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'transfer', child: Text('Transferir')),
                      PopupMenuItem(
                          value: 'return', child: Text('Devolver ao geral')),
                      PopupMenuItem(value: 'history', child: Text('Histórico')),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
