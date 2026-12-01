int get totalCount => _persons.length;
int get blacklistedCount =>
    _persons.where((p) => p.overallStatus == 'Blacklisted').length;
int get greylistedCount =>
    _persons.where((p) => p.overallStatus == 'Greylisted').length;
int get greenlistedCount =>
    _persons.where((p) => p.overallStatus == 'Greenlisted').length;

List<PersonModel> get recentPersons {
  final sorted = [..._persons]
    ..sort((a, b) => (b.id ?? 0).compareTo(a.id ?? 0));
  return sorted.take(5).toList();
}

Future<bool> hasDuplicate({
  String? cnic,
  required List<String> phones,
}) =>
    _dbHelper.hasDuplicate(cnic: cnic, phones: phones);

Future<int> addFullRecord({
  required PersonModel person,
  required List<ContactModel> contacts,
  ReportModel? report,
  List<DocumentModel> documents = const [],
}) async {
  final personId = await _dbHelper.insertPerson(person);

  for (final c in contacts) {
    await _dbHelper.insertContact(ContactModel(
      personId: personId,
      phoneNumber: c.phoneNumber,
      isPrimary: c.isPrimary,
    ));
  }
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

/// Convenience getter for primary phone of a person (used by dashboard).
Future<String> getPrimaryPhone(int personId) async {
  final contacts = await _dbHelper.getContactsForPerson(personId);
  if (contacts.isEmpty) return '';
  final primary = contacts.firstWhere(
    (c) => c.isPrimary == 1,
    orElse: () => contacts.first,
  );
  return primary.phoneNumber;
}