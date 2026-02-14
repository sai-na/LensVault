import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lens_vault/data/database/app_database.dart'
    hide Contact, Folder, Project, Receipt, ReceiptItem;
import 'package:lens_vault/data/repositories/contact_repository.dart';
import 'package:lens_vault/data/repositories/folder_repository.dart';
import 'package:lens_vault/data/repositories/project_repository.dart';
import 'package:lens_vault/data/repositories/receipt_repository.dart';
import 'package:lens_vault/data/repositories/scan_repository.dart';
import 'package:lens_vault/domain/entities/folder.dart';
import 'package:lens_vault/domain/entities/project.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';
import 'package:lens_vault/services/export_service.dart';
import 'package:lens_vault/services/image_encryption_service.dart';
import 'package:lens_vault/services/key_management_service.dart';
import 'package:lens_vault/services/ad_service.dart';
import 'package:lens_vault/services/usage_limiter.dart';
import 'package:lens_vault/services/vault_service.dart';
import 'package:lens_vault/presentation/providers/premium_provider.dart';

final keyManagementServiceProvider = Provider<KeyManagementService>(
  (ref) => KeyManagementService(),
);

final adServiceProvider = Provider<AdService>((ref) {
  final service = AdService();
  service.isPremium = ref.watch(isPremiumProvider);
  ref.onDispose(() => service.dispose());
  return service;
});

final appDatabaseProvider = FutureProvider<AppDatabase>((ref) async {
  final keyService = ref.read(keyManagementServiceProvider);
  final key = await keyService.getDatabaseKey();
  final db = await AppDatabase.create(key);
  ref.onDispose(() => db.close());
  return db;
});

final scanRepositoryProvider = FutureProvider<ScanRepository>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  final encService = ref.read(imageEncryptionServiceProvider);
  return ScanRepository(db, encryptionService: encService);
});

final projectRepositoryProvider =
    FutureProvider<ProjectRepository>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  final scanRepo = ScanRepository(db);
  return ProjectRepository(db, scanRepo);
});

final allScansProvider = StreamProvider<List<ScanResult>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  final vaultId = await ref.watch(vaultFolderIdProvider.future);
  final repo = ScanRepository(db);
  yield* repo.watchAllScans(excludeFolderId: vaultId);
});

final allProjectsProvider = StreamProvider<List<Project>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  final scanRepo = ScanRepository(db);
  final projectRepo = ProjectRepository(db, scanRepo);
  yield* projectRepo.watchAllProjects();
});

final folderProjectsProvider =
    FutureProvider.family<List<Project>, int>((ref, folderId) async {
  final db = await ref.watch(appDatabaseProvider.future);
  final encService = ref.read(imageEncryptionServiceProvider);
  final scanRepo = ScanRepository(db, encryptionService: encService);
  final projectRepo = ProjectRepository(db, scanRepo);
  return projectRepo.getProjectsByFolder(folderId);
});

final receiptRepositoryProvider =
    FutureProvider<ReceiptRepository>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  return ReceiptRepository(db);
});

final contactRepositoryProvider =
    FutureProvider<ContactRepository>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  return ContactRepository(db);
});

final folderRepositoryProvider =
    FutureProvider<FolderRepository>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  return FolderRepository(db);
});

final allFoldersProvider = StreamProvider<List<Folder>>((ref) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  final repo = FolderRepository(db);
  yield* repo.watchAllFolders();
});

final allTagsProvider = FutureProvider<Set<String>>((ref) async {
  final db = await ref.watch(appDatabaseProvider.future);
  final repo = ScanRepository(db);
  return repo.getAllTags();
});

final imageEncryptionServiceProvider = Provider<ImageEncryptionService>(
  (ref) => ImageEncryptionService(ref.read(keyManagementServiceProvider)),
);

final exportServiceProvider = Provider<ExportService>(
  (ref) => ExportService(
    encryptionService: ref.read(imageEncryptionServiceProvider),
  ),
);

final vaultServiceProvider = Provider<VaultService>(
  (ref) => VaultService(),
);

final vaultStateProvider = StateProvider<bool>((ref) => false);

final vaultFolderIdProvider = FutureProvider<int?>((ref) async {
  final repo = await ref.watch(folderRepositoryProvider.future);
  final folder = await repo.getVaultFolder();
  return folder?.id;
});

final usageLimiterProvider = Provider<UsageLimiter>(
  (ref) => UsageLimiter(),
);

final remainingScansProvider = FutureProvider<int>((ref) async {
  final isPremium = ref.watch(isPremiumProvider);
  final limiter = ref.read(usageLimiterProvider);
  return limiter.remainingScans(isPremium: isPremium);
});
