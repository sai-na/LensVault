import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/data/database/app_database.dart';
import 'package:lens_vault/data/repositories/scan_repository.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/services/key_management_service.dart';

final keyManagementServiceProvider = Provider<KeyManagementService>(
  (ref) => KeyManagementService(),
);

final appDatabaseProvider = FutureProvider<AppDatabase>((ref) async {
  final keyService = ref.read(keyManagementServiceProvider);
  final key = await keyService.getDatabaseKey();
  final db = await AppDatabase.create(key);
  ref.onDispose(() => db.close());
  return db;
});

final scanRepositoryProvider = FutureProvider<ScanRepository>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  return ScanRepository(db);
});

final allScansProvider = StreamProvider<List<ScanResult>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  final repo = ScanRepository(db);
  yield* repo.watchAllScans();
});
