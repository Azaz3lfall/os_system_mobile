import 'package:isar/isar.dart';
import 'package:os_system_mobile/features/work_orders/domain/work_order.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final isarProvider = Provider<Isar>((ref) {
  throw UnimplementedError('Isar must be initialized in main()');
});

Future<Isar> initIsar() async {
  final dir = await getApplicationDocumentsDirectory();
  return await Isar.open(
    [WorkOrderSchema],
    directory: dir.path,
  );
}

