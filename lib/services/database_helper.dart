import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

import '../models/person_model.dart';
import '../models/contact_model.dart';
import '../models/report_model.dart';
import '../models/document_model.dart';

/// Singleton SQLite helper for the Tutor & Client Blacklist app.
///
/// Schema (version 2):
///   - persons   (with `aliases` column added in v2)
///   - contacts  (FK -> persons.id, ON DELETE CASCADE)
///   - reports   (FK -> persons.id, ON DELETE CASCADE)
///   - documents (FK -> persons.id, ON DELETE CASCADE)
class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'tutor_blacklist.db');

    return await openDatabase(
      path,
      version: 2,
      onConfigure: (db) async {
        // Required for FK constraints to be enforced in SQLite.
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  // ---------------------------------------------------------------------------
  // Schema creation
  // ---------------------------------------------------------------------------
  Future<void> _onCreate(Database db, int version) async {
    // 1. Persons
    await db.execute('''
      CREATE TABLE persons (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        full_name TEXT NOT NULL,
        father_name TEXT,
        cnic TEXT,
        address TEXT,
        role TEXT NOT NULL,
        overall_status TEXT NOT NULL,
        aliases TEXT
      )
    ''');

    // 2. Contacts
    await db.execute('''
      CREATE TABLE contacts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        person_id INTEGER NOT NULL,
        phone_number TEXT NOT NULL,
        is_primary INTEGER DEFAULT 0,
        FOREIGN KEY (person_id) REFERENCES persons (id) ON DELETE CASCADE
      )
    ''');

    // 3. Reports
    await db.execute('''
      CREATE TABLE reports (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        person_id INTEGER NOT NULL,
        reporter_academy_name TEXT NOT NULL,
        reporter_academy_contact TEXT,
        academy_owner_name TEXT,
        status_given TEXT NOT NULL,
        reason TEXT NOT NULL,
        incident_date TEXT,
        FOREIGN KEY (person_id) REFERENCES persons (id) ON DELETE CASCADE
      )
    ''');

    // 4. Documents
    await db.execute('''
      CREATE TABLE documents (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        person_id INTEGER NOT NULL,
        document_type TEXT NOT NULL,
        file_name TEXT NOT NULL,
        cloudflare_url TEXT NOT NULL,
        FOREIGN KEY (person_id) REFERENCES persons (id) ON DELETE CASCADE
      )
    ''');
  }

  // ---------------------------------------------------------------------------
  // Migration
  // ---------------------------------------------------------------------------
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Add the `aliases` column for alternative CNICs / names.
      await db.execute('ALTER TABLE persons ADD COLUMN aliases TEXT');
    }
  }

  // ===========================================================================
  // PERSON CRUD
  // ===========================================================================

  Future<int> insertPerson(PersonModel person) async {
    final db = await database;
    return await db.insert('persons', person.toMap());
  }

  Future<int> updatePerson(PersonModel person) async {
    final db = await database;
    return await db.update(
      'persons',
      person.toMap(),
      where: 'id = ?',
      whereArgs: [person.id],
    );
  }

  Future<List<PersonModel>> getAllPersons() async {
    final db = await database;
    final maps = await db.query('persons', orderBy: 'full_name ASC');
    return maps.map((m) => PersonModel.fromMap(m)).toList();
  }

  Future<PersonModel?> getPersonById(int id) async {
    final db = await database;
    final maps = await db.query('persons', where: 'id = ?', whereArgs: [id]);
    if (maps.isEmpty) return null;
    return PersonModel.fromMap(maps.first);
  }

  Future<int> deletePerson(int id) async {
    final db = await database;
    // FK ON DELETE CASCADE automatically removes contacts, reports, documents.
    return await db.delete('persons', where: 'id = ?', whereArgs: [id]);
  }

  // ===========================================================================
  // SEARCH
  // ===========================================================================

  /// Searches persons by name, primary CNIC, aliases, OR any linked phone number.
  /// Uses LEFT JOIN so persons with no contacts are still matched by name/CNIC.
  Future<List<PersonModel>> searchPerson(String query) async {
    final q = '%${query.trim()}%';
    final db = await database;
    final maps = await db.rawQuery('''
      SELECT DISTINCT p.* FROM persons p
      LEFT JOIN contacts c ON c.person_id = p.id
      WHERE p.full_name   LIKE ?
         OR p.cnic         LIKE ?
         OR p.aliases      LIKE ?
         OR c.phone_number LIKE ?
      ORDER BY p.full_name ASC
    ''', [q, q, q, q]);
    return maps.map((m) => PersonModel.fromMap(m)).toList();
  }

  // ===========================================================================
  // DUPLICATE CHECK
  // ===========================================================================

  /// Returns true if the given primary CNIC or ANY of the given phone numbers
  /// already exist in the database.
  ///
  /// Aliases are intentionally NOT checked — scammers often reuse the same
  /// alias, and we want the reviewer to see the warning on the new record
  /// rather than block the save.
  Future<bool> hasDuplicate({
    String? cnic,
    required List<String> phones,
  }) async {
    final db = await database;

    // Check primary CNIC
    if (cnic != null && cnic.trim().isNotEmpty) {
      final rows = await db.query(
        'persons',
        columns: ['id'],
        where: 'cnic = ?',
        whereArgs: [cnic.trim()],
        limit: 1,
      );
      if (rows.isNotEmpty) return true;
    }

    // Check each phone
    for (final phone in phones) {
      if (phone.trim().isEmpty) continue;
      final rows = await db.query(
        'contacts',
        columns: ['id'],
        where: 'phone_number = ?',
        whereArgs: [phone.trim()],
        limit: 1,
      );
      if (rows.isNotEmpty) return true;
    }

    return false;
  }

  // ===========================================================================
  // AGGREGATED FETCH (for Person Detail screen) — Step 4
  // ===========================================================================

  /// Loads person + contacts + reports + documents in ONE call.
  /// Returns a map you can use directly in the detail screen.
  ///
  /// Returns `null` if no person exists with the given [personId].
  Future<Map<String, dynamic>?> getPersonWithDetailsById(int personId) async {
    final person = await getPersonById(personId);
    if (person == null) return null;

    return {
      'person': person,
      'contacts': await getContactsForPerson(personId),
      'reports': await getReportsForPerson(personId),
      'documents': await getDocumentsForPerson(personId),
    };
  }

  // ===========================================================================
  // CONTACT CRUD
  // ===========================================================================

  Future<int> insertContact(ContactModel contact) async {
    final db = await database;
    return await db.insert('contacts', contact.toMap());
  }

  Future<List<ContactModel>> getContactsForPerson(int personId) async {
    final db = await database;
    final maps = await db.query(
      'contacts',
      where: 'person_id = ?',
      whereArgs: [personId],
      orderBy: 'is_primary DESC, id ASC',
    );
    return maps.map((m) => ContactModel.fromMap(m)).toList();
  }

  Future<int> deleteContact(int id) async {
    final db = await database;
    return await db.delete('contacts', where: 'id = ?', whereArgs: [id]);
  }

  /// Deletes ALL contacts for a person.
  /// Used by the Edit flow before re-inserting the updated list.
  Future<void> deleteContactsForPerson(int personId) async {
    final db = await database;
    await db.delete('contacts', where: 'person_id = ?', whereArgs: [personId]);
  }

  /// Replaces ALL contacts for a person in a single transaction.
  /// Existing contacts are deleted, then the new list is inserted.
  Future<void> replaceContactsForPerson(
    int personId,
    List<ContactModel> contacts,
  ) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'contacts',
        where: 'person_id = ?',
        whereArgs: [personId],
      );
      for (final c in contacts) {
        await txn.insert(
          'contacts',
          ContactModel(
            personId: personId,
            phoneNumber: c.phoneNumber,
            isPrimary: c.isPrimary,
          ).toMap(),
        );
      }
    });
  }

  // ===========================================================================
  // REPORT CRUD
  // ===========================================================================

  Future<int> insertReport(ReportModel report) async {
    final db = await database;
    return await db.insert('reports', report.toMap());
  }

  Future<List<ReportModel>> getReportsForPerson(int personId) async {
    final db = await database;
    final maps = await db.query(
      'reports',
      where: 'person_id = ?',
      whereArgs: [personId],
      orderBy: 'id DESC',
    );
    return maps.map((m) => ReportModel.fromMap(m)).toList();
  }

  Future<int> deleteReport(int id) async {
    final db = await database;
    return await db.delete('reports', where: 'id = ?', whereArgs: [id]);
  }

  // ===========================================================================
  // DOCUMENT CRUD
  // ===========================================================================

  Future<int> insertDocument(DocumentModel document) async {
    final db = await database;
    return await db.insert('documents', document.toMap());
  }

  Future<List<DocumentModel>> getDocumentsForPerson(int personId) async {
    final db = await database;
    final maps = await db.query(
      'documents',
      where: 'person_id = ?',
      whereArgs: [personId],
      orderBy: 'id DESC',
    );
    return maps.map((m) => DocumentModel.fromMap(m)).toList();
  }

  Future<int> deleteDocument(int id) async {
    final db = await database;
    return await db.delete('documents', where: 'id = ?', whereArgs: [id]);
  }

  // ===========================================================================
  // UTILITIES
  // ===========================================================================

  /// Wipes the database — useful for a "Reset App" button in Settings.
  Future<void> clearAllData() async {
    final db = await database;
    await db.delete('documents');
    await db.delete('reports');
    await db.delete('contacts');
    await db.delete('persons');
  }

  /// Closes the DB (optional; call from app lifecycle if needed).
  Future<void> close() async {
    if (_database != null) {
      await _database!.close();
      _database = null;
    }
  }
}
