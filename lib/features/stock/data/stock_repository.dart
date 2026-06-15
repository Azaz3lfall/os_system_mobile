import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:os_system_mobile/core/api/dio_client.dart';
import 'package:os_system_mobile/features/stock/domain/stock_entry.dart';

class TransferResult {
  final int moved;
  final List<dynamic> skipped;
  TransferResult(this.moved, this.skipped);
}

class StockRepository {
  final Dio _dio;
  StockRepository(this._dio);

  /// Estoque sob custódia do usuário logado (auto-escopado no backend ao seu sub-árvore).
  Future<List<StockEntry>> getMyStock() async {
    final response = await _dio.get('/os-api/stock');
    if (response.statusCode == 200 && response.data is List) {
      return (response.data as List)
          .map((e) => StockEntry.fromJson(Map<String, dynamic>.from(e)))
          .where((e) => e.bucket == 'agent') // só o que está em custódia de alguém
          .toList();
    }
    return [];
  }

  /// Agentes ativos (possíveis destinos de transferência). O backend valida o escopo.
  Future<List<StockAgent>> getAgents() async {
    final response = await _dio.get(
      '/os-api/agents',
      queryParameters: {'active': 'true'},
    );
    if (response.statusCode == 200 && response.data is List) {
      return (response.data as List)
          .map((e) => StockAgent.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return [];
  }

  /// Transfere custódia. [toAgentId] nulo => devolve ao estoque geral.
  Future<TransferResult> transfer(List<int> deviceIds, int? toAgentId) async {
    final isReturn = toAgentId == null;
    final response = await _dio.post(
      isReturn ? '/os-api/stock/return' : '/os-api/stock/transfer',
      data: isReturn
          ? {'device_ids': deviceIds}
          : {'device_ids': deviceIds, 'to_agent_id': toAgentId},
    );
    if (response.statusCode == 200) {
      final data = Map<String, dynamic>.from(response.data);
      return TransferResult(
        (data['moved'] ?? 0) as int,
        (data['skipped'] as List?) ?? const [],
      );
    }
    if (response.statusCode == 403) {
      throw Exception('Sem permissão para esta transferência.');
    }
    throw Exception('Falha na transferência (HTTP ${response.statusCode}).');
  }

  Future<List<StockMovement>> getMovements(int deviceId) async {
    final response = await _dio.get('/os-api/stock/$deviceId/movements');
    if (response.statusCode == 200 && response.data is List) {
      return (response.data as List)
          .map((e) => StockMovement.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    }
    return [];
  }
}

final stockRepositoryProvider = Provider<StockRepository>(
  (ref) => StockRepository(ref.watch(dioProvider)),
);

final myStockProvider = FutureProvider<List<StockEntry>>(
  (ref) => ref.watch(stockRepositoryProvider).getMyStock(),
);

final stockAgentsProvider = FutureProvider<List<StockAgent>>(
  (ref) => ref.watch(stockRepositoryProvider).getAgents(),
);
