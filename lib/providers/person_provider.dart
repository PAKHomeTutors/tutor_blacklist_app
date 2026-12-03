import 'package:flutter/foundation.dart';

import '../models/person_model.dart';
import '../models/contact_model.dart';
import '../models/report_model.dart';
import '../models/document_model.dart';
import '../services/database_helper.dart';

/// Central state manager for Person records.
///
/// Responsibilities:
///   - Holds the in-memory list of [PersonModel] for the UI.
///   - Exposes dashboard aggregates (counts, recent additions).
///   - Wraps all DB writes through [DatabaseHelper] and refreshes state.
///   - Prevents duplicate CNICs / phone numbers via [hasDuplicate].
///   - Provides aggregate fetch + full update for the Profile Detail / Edit flow.
///   - Exposes [getAllWithContacts] for the "self-duplicate" check in Edit.
class PersonProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper();

  List<PersonModel> _persons = [];
  bool _isLoading = false;

  // ---------------------------------------------------------------------------
  // Getters
  // ---------------------------------------------------------------------------

  List<PersonModel> get persons => List.unmodifiable(_persons);
  bool get isLoading => _isLoading;

  // Dashboard aggregates -------------------------------------------------------
  int get totalCount => _persons.length;
  int get blacklistedCount =>
      _persons.where((p) => p.overallStatus == 'Blacklisted').length;
  int get greylistedCount =>
      _persons.where((p) => p.overallStatus == 'Greylisted').length;
  int get greenlistedCount =>
      _persons.where((p) => p.overallStatus == 'Greenlisted').length;

  /// Last 5 persons added (newest first, based on auto-increment id).
  List<PersonModel> get recentPersons {
    final sorted = [..._persons]
      ..sort((a, b) => (b.id ?? 0).compareTo(a.id ?? 0));
    return sorted.take(5).toList();
  }

  // ---------------------------------------------------------------------------
  // Load
  // ---------------------------------------------------------------------------

  Future<void> loadAllPersons() async {
    _isLoading = true;
    notifyListeners();

    try {
      _persons = await _dbHelper.getAllPersons();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // Duplicate check
  // ---------------------------------------------------------------------------

  /// Returns true if the primary CNIC or ANY of the given phone numbers
  /// already exist in the database.
  Future<bool> hasDuplicate({
    String? cnic,
    required List<String> phones,
  }) {
    return _dbHelper.hasDuplicate(cnic: cnic, phones: phones);
  }

  /// Returns all persons with their phone numbers pre-fetched.
  ///
  /// Used by the Edit screen to distinguish between:
  ///   - a genuine duplicate (another person owns the same CNIC/phone), and
  ///   - a "self duplicate" (the record being edited already owns them).
  Future<List<({PersonModel person, List<String> phones})>>
      getAllWithContacts() async {
    final result = <({PersonModel person, List<String> phones})>[];
    final all = await _dbHelper.getAllPersons();
    for (final p in all) {
      final contacts = await _dbHelper.getContactsForPerson(p.id!);
      result.add((
        person: p,
        phones: contacts.map((c) => c.phoneNumber).toList(),
      ));
    }
    return result;
  }

  // ---------------------------------------------------------------------------
  // Atomic add (Person + Contacts + Report + Documents)
  // ---------------------------------------------------------------------------

  /// Saves a complete record in one go.
  ///
  /// Returns the newly created person's id.
  /// Note: R2 uploads must happen BEFORE calling this — this method only
  /// persists the already-uploaded document URLs.
  Future<int> addFullRecord({
    required PersonModel person,
    required List<ContactModel> contacts,
    ReportModel? report,
    List<DocumentModel> documents = const [],
  }) async {
    final personId = await _dbHelper.insertPerson(person);

    // Insert contacts (with the freshly-assigned personId)
    for (final c in contacts) {
      await _dbHelper.insertContact(ContactModel(
        personId: personId,
        phoneNumber: c.phoneNumber,
        isPrimary: c.isPrimary,
      ));
    }

    // Insert report (if provided)
    if (report != null) {
      await _dbHelper.insertReport(ReportModel(
        personId: personId,
        reporterAcademyName: report.reporterAcademyName,
        reporterAcademyContact: report.reporterAcademyContact,
        academyOwnerName: report.academyOwnerName,
        statusGiven: report.statusGiven,
        reason: report.reason,
        incidentDate: report.incidentDate,
      ));
    }

    // Insert documents (if any)
    for (final d in documents) {
      await _dbHelper.insertDocument(DocumentModel(
        personId: personId,
        documentType: d.documentType,
        fileName: d.fileName,
        cloudflareUrl: d.cloudflareUrl,
      ));
    }

    await loadAllPersons();
    return personId;
  }

  // ---------------------------------------------------------------------------
  // Simple add / update / delete
  // ---------------------------------------------------------------------------

  Future<void> addPerson(PersonModel person) async {
    await _dbHelper.insertPerson(person);
    await loadAllPersons();
  }

  Future<void> updatePerson(PersonModel person) async {
    await _dbHelper.updatePerson(person);
    await loadAllPersons();
  }

  Future<void> deletePerson(int id) async {
    await _dbHelper.deletePerson(id);
    await loadAllPersons();
  }

  // ---------------------------------------------------------------------------
  // Search
  // ---------------------------------------------------------------------------

  /// Searches by name, primary CNIC, aliases, OR any linked phone number.
  /// Pass an empty string to reset to the full list.
  Future<void> search(String query) async {
    if (query.trim().isEmpty) {
      await loadAllPersons();
      return;
    }

    _isLoading = true;
    notifyListeners();

    try {
      _persons = await _dbHelper.searchPerson(query);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers for the UI (Dashboard / Detail screen)
  // ---------------------------------------------------------------------------

  /// Returns the person's primary phone (is_primary = 1), or the first
  /// available one, or an empty string if no contacts exist.
  Future<String> getPrimaryPhone(int personId) async {
    final contacts = await _dbHelper.getContactsForPerson(personId);
    if (contacts.isEmpty) return '';
    final primary = contacts.firstWhere(
      (c) => c.isPrimary == 1,
      orElse: () => contacts.first,
    );
    return primary.phoneNumber;
  }

  Future<PersonModel?> getPersonById(int id) =>
      _dbHelper.getPersonById(id);

  Future<List<ContactModel>> getContactsForPerson(int personId) =>
      _dbHelper.getContactsForPerson(personId);

  Future<List<ReportModel>> getReportsForPerson(int personId) =>
      _dbHelper.getReportsForPerson(personId);

  Future<List<DocumentModel>> getDocumentsForPerson(int personId) =>
      _dbHelper.getDocumentsForPerson(personId);

  // ===========================================================================
  // STEP 4 — Aggregate fetch + Full update
  // ===========================================================================

  /// Loads person + contacts + reports + documents in ONE call.
  ///
  /// Returns `null` if no person exists with the given [personId].
  /// Used by [PersonDetailScreen] to render everything in a single setState.
  Future<Map<String, dynamic>?> getPersonWithDetails(int personId) {
    return _dbHelper.getPersonWithDetailsById(personId);
  }

  /// Updates the person + fully replaces their contacts.
  ///
  /// - Old reports are PRESERVED as history.
  /// - [newReport] (if provided) is appended as a new incident entry.
  /// - [newDocuments] (if provided) are appended as new document records.
  /// - Old documents are NOT deleted (documents are historical evidence).
  ///
  /// Throws [ArgumentError] if [person] has no id.
  Future<void> updateFullRecord({
    required PersonModel person,
    required List<ContactModel> contacts,
    ReportModel? newReport,
    List<DocumentModel> newDocuments = const [],
  }) async {
    if (person.id == null) {
      throw ArgumentError('Person must have an id to update');
    }

    // 1) Update person row
    await _dbHelper.updatePerson(person);

    // 2) Replace contacts atomically (delete all + re-insert)
    await _dbHelper.replaceContactsForPerson(person.id!, contacts);

    // 3) Append new report (history preserved)
    if (newReport != null) {
      await _dbHelper.insertReport(ReportModel(
        personId: person.id!,
        reporterAcademyName: newReport.reporterAcademyName,
        reporterAcademyContact: newReport.reporterAcademyContact,
        academyOwnerName: newReport.academyOwnerName,
        statusGiven: newReport.statusGiven,
        reason: newReport.reason,
        incidentDate: newReport.incidentDate,
      ));
    }

    // 4) Append new documents
    for (final d in newDocuments) {
      await _dbHelper.insertDocument(DocumentModel(
        personId: person.id!,
        documentType: d.documentType,
        fileName: d.fileName,
        cloudflareUrl: d.cloudflareUrl,
      ));
    }

    // 5) Refresh in-memory list so dashboard/search reflect changes
    await loadAllPersons();
  }
}
