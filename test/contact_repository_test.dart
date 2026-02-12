import 'package:flutter_test/flutter_test.dart';
import 'package:lens_vault/data/database/app_database.dart' hide Contact;
import 'package:lens_vault/data/repositories/contact_repository.dart';
import 'package:lens_vault/data/repositories/scan_repository.dart';
import 'package:lens_vault/domain/entities/contact.dart';
import 'package:lens_vault/domain/entities/scan_result.dart';

void main() {
  late AppDatabase db;
  late ContactRepository contactRepo;
  late ScanRepository scanRepo;

  setUp(() {
    db = AppDatabase.forTesting();
    scanRepo = ScanRepository(db);
    contactRepo = ContactRepository(db);
  });

  tearDown(() => db.close());

  Future<int> createScan() async {
    return scanRepo.saveScan(
      ScanResult(
        id: '0',
        imagePath: '/tmp/card.jpg',
        extractedText: 'John Smith\njohn@example.com',
        textBlocks: const [],
        createdAt: DateTime(2026, 1, 1),
        scanType: ScanType.card,
      ),
    );
  }

  group('ContactRepository', () {
    test('saveContact inserts and returns id', () async {
      final scanId = await createScan();
      final id = await contactRepo.saveContact(
        const Contact(
          name: 'John Smith',
          email: 'john@example.com',
          phone: '555-123-4567',
          company: 'Acme Corp',
        ),
        scanId: scanId,
      );
      expect(id, greaterThan(0));
    });

    test('getContactById returns correct contact', () async {
      final scanId = await createScan();
      final id = await contactRepo.saveContact(
        const Contact(
          name: 'Jane Doe',
          email: 'jane@test.com',
          jobTitle: 'CEO',
          company: 'StartupCo',
          website: 'www.startupco.com',
        ),
        scanId: scanId,
      );

      final contact = await contactRepo.getContactById(id);
      expect(contact, isNotNull);
      expect(contact!.name, 'Jane Doe');
      expect(contact.email, 'jane@test.com');
      expect(contact.jobTitle, 'CEO');
      expect(contact.company, 'StartupCo');
      expect(contact.website, 'www.startupco.com');
    });

    test('getContactByScanId returns correct contact', () async {
      final scanId = await createScan();
      await contactRepo.saveContact(
        const Contact(name: 'Test User', phone: '555-0000'),
        scanId: scanId,
      );

      final contact = await contactRepo.getContactByScanId(scanId);
      expect(contact, isNotNull);
      expect(contact!.name, 'Test User');
      expect(contact.scanId, scanId);
    });

    test('getAllContacts returns all contacts ordered by name', () async {
      final s1 = await createScan();
      final s2 = await createScan();

      await contactRepo.saveContact(
        const Contact(name: 'Zack'),
        scanId: s1,
      );
      await contactRepo.saveContact(
        const Contact(name: 'Alice'),
        scanId: s2,
      );

      final all = await contactRepo.getAllContacts();
      expect(all, hasLength(2));
      expect(all[0].name, 'Alice');
      expect(all[1].name, 'Zack');
    });

    test('deleteContact removes the contact', () async {
      final scanId = await createScan();
      final id = await contactRepo.saveContact(
        const Contact(name: 'Delete Me'),
        scanId: scanId,
      );

      await contactRepo.deleteContact(id);
      final result = await contactRepo.getContactById(id);
      expect(result, isNull);
    });

    test('updateContact modifies fields', () async {
      final scanId = await createScan();
      final id = await contactRepo.saveContact(
        const Contact(name: 'Old Name', email: 'old@test.com'),
        scanId: scanId,
      );

      final saved = await contactRepo.getContactById(id);
      final updated = saved!.copyWith(
        name: 'New Name',
        email: 'new@test.com',
        phone: '555-9999',
      );
      await contactRepo.updateContact(updated);

      final result = await contactRepo.getContactById(id);
      expect(result!.name, 'New Name');
      expect(result.email, 'new@test.com');
      expect(result.phone, '555-9999');
    });
  });
}
