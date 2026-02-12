import 'package:drift/drift.dart';
import 'package:lens_vault/data/database/app_database.dart' hide Contact;
import 'package:lens_vault/domain/entities/contact.dart';

class ContactRepository {
  final AppDatabase _db;

  ContactRepository(this._db);

  Future<int> saveContact(Contact contact, {int? scanId}) async {
    return _db.into(_db.contacts).insert(
          ContactsCompanion.insert(
            scanId: scanId ?? contact.scanId ?? 0,
            name: contact.name,
            phone: Value(contact.phone),
            email: Value(contact.email),
            company: Value(contact.company),
            jobTitle: Value(contact.jobTitle),
            website: Value(contact.website),
            address: Value(contact.address),
          ),
        );
  }

  Future<Contact?> getContactByScanId(int scanId) async {
    final row = await (_db.select(_db.contacts)
          ..where((c) => c.scanId.equals(scanId)))
        .getSingleOrNull();
    if (row == null) return null;
    return _toContact(row);
  }

  Future<Contact?> getContactById(int id) async {
    final row = await (_db.select(_db.contacts)
          ..where((c) => c.id.equals(id)))
        .getSingleOrNull();
    if (row == null) return null;
    return _toContact(row);
  }

  Future<List<Contact>> getAllContacts() async {
    final rows = await (_db.select(_db.contacts)
          ..orderBy([(c) => OrderingTerm.asc(c.name)]))
        .get();
    return rows.map(_toContact).toList();
  }

  Future<void> deleteContact(int id) async {
    await (_db.delete(_db.contacts)..where((c) => c.id.equals(id))).go();
  }

  Future<void> updateContact(Contact contact) async {
    if (contact.id == null) return;
    await (_db.update(_db.contacts)..where((c) => c.id.equals(contact.id!)))
        .write(
      ContactsCompanion(
        name: Value(contact.name),
        phone: Value(contact.phone),
        email: Value(contact.email),
        company: Value(contact.company),
        jobTitle: Value(contact.jobTitle),
        website: Value(contact.website),
        address: Value(contact.address),
      ),
    );
  }

  Contact _toContact(dynamic row) {
    return Contact(
      id: row.id as int,
      scanId: row.scanId as int,
      name: row.name as String,
      phone: row.phone as String?,
      email: row.email as String?,
      company: row.company as String?,
      jobTitle: row.jobTitle as String?,
      website: row.website as String?,
      address: row.address as String?,
    );
  }
}
