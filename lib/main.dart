import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:os_system_mobile/core/database/isar_provider.dart';
import 'package:isar/isar.dart';
import 'package:os_system_mobile/features/auth/presentation/login_screen.dart';
import 'package:os_system_mobile/features/work_orders/presentation/work_order_list_screen.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:os_system_mobile/core/api/cookie_manager.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:path_provider/path_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final isar = await initIsar();

  final dir = await getApplicationDocumentsDirectory();
  final cookieJar = PersistCookieJar(
    ignoreExpires: true,
    storage: FileStorage('${dir.path}/.cookies/'),
  );

  const storage = FlutterSecureStorage();
  final userId = await storage.read(key: 'user_id');

  runApp(
    ProviderScope(
      overrides: [
        isarProvider.overrideWithValue(isar),
        cookieJarProvider.overrideWithValue(cookieJar),
      ],
      child: MyApp(isLoggedIn: userId != null),
    ),
  );
}

class MyApp extends StatelessWidget {
  final bool isLoggedIn;
  const MyApp({super.key, required this.isLoggedIn});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OSSys Técnico',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: isLoggedIn ? const WorkOrderListScreen() : const LoginScreen(),
    );
  }
}
