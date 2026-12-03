import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/contact_model.dart';
import '../../models/document_model.dart';
import '../../models/person_model.dart';
import '../../models/report_model.dart';
import '../../providers/person_provider.dart';
import '../../services/r2_service.dart';

/// Edit an existing Person record.
///
/// Requirements met:
///   - No field is strictly compulsory except Full Name (soft validation).
///   - Every field can be edited (name, father, CNIC, address, aliases,
///     role, status, phones, academy details, reason).
///   - Old reports and old documents are preserved as history; only NEW
///     entries are appended.
///   - Contacts are fully replaced (add/remove/edit supported).
///
/// Returns `true` to the caller via `Navigator.pop(true)` after a successful
/// update, so the detail screen knows to refresh.
class EditEntryScreen extends StatefulWidget {
  final PersonModel person;
  const EditEntryScreen({super.key, required this.person});

  @override
  State<EditEntryScreen> createState() => _EditEntryScreenState();
}

class _EditEntryScreenState extends State<EditEntryScreen> {
  final _formKey = GlobalKey<FormState>();

  // ---------------------------------------------------------------------------
  // Basic info
  // ---------------------------------------------------------------------------
  late final TextEditingController _fullNameCtrl;
  late final TextEditingController _fatherNameCtrl;
  late final TextEditingController _cnicCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _aliasesCtrl;
  late String _role;

  // ---------------------------------------------------------------------------
  // Contacts (existing + editable)
  // ---------------------------------------------------------------------------
  final List<TextEditingController> _phoneCtrls = [];
  int _primaryPhoneIndex = 0;

  // ---------------------------------------------------------------------------
  // NEW report (optional — appended to history)
  // ---------------------------------------------------------------------------
  final _academyNameCtrl = TextEditingController();
  final _academyOwnerCtrl = TextEditingController();
  final _academyContactCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  late String _status;

  // ---------------------------------------------------------------------------
  // Documents
  // ---------------------------------------------------------------------------
  final List<File> _pickedFiles = [];
  String _documentType = 'CNIC';

  // ---------------------------------------------------------------------------
  // Loading
  // ---------------------------------------------------------------------------
  bool _isSaving = false;
  bool _isLoadingContacts = true;

  @override
  void initState() {
    super.initState();
    final p = widget.person;
    _fullNameCtrl = TextEditingController(text: p.fullName);
    _fatherNameCtrl = TextEditingController(text: p.fatherName ?? '');
    _cnicCtrl = TextEditingController(text: p.cnic ?? '');
    _addressCtrl = TextEditingController(text: p.address ?? '');
    _aliasesCtrl = TextEditingController(text: p.aliases ?? '');
    _role = p.role;
    _status = p.overallStatus;

    _loadContacts();
  }

  Future<void> _loadContacts() async {
    final contacts = await context
        .read<PersonProvider>()
        .getContactsForPerson(widget.person.id!);
    if (!mounted) return;

    if (contacts.isEmpty) {
      _phoneCtrls.add(TextEditingController());
      _primaryPhoneIndex = 0;
    } else {
      for (int i = 0; i < contacts.length; i++) {
        _phoneCtrls.add(TextEditingController(text: contacts[i].phoneNumber));
        if (contacts[i].isPrimary == 1) _primaryPhoneIndex = i;
      }
    }
    setState(() => _isLoadingContacts = false);
  }

  @override
  void dispose() {
    _fullNameCtrl.dispose();
    _fatherNameCtrl.dispose();
    _cnicCtrl.dispose();
    _addressCtrl.dispose();
    _aliasesCtrl.dispose();
    for (final c in _phoneCtrls) {
      c.dispose();
    }
    _academyNameCtrl.dispose();
    _academyOwnerCtrl.dispose();
    _academyContactCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Contacts helpers
  // ---------------------------------------------------------------------------
  void _addPhoneField() {
    setState(() => _phoneCtrls.add(TextEditingController()));
  }

  void _removePhoneField(int i) {
    if (_phoneCtrls.length == 1) return;
    setState(() {
      _phoneCtrls.removeAt(i).dispose();
      if (_primaryPhoneIndex >= _phoneCtrls.length) _primaryPhoneIndex = 0;
    });
  }

  // ---------------------------------------------------------------------------
  // Files
  // ---------------------------------------------------------------------------
  Future<void> _pickFiles() async {
  try {
    // FilePicker.platform hata kar direct pickFiles use kiya hai
    final List<PlatformFile> result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
      // allowMultiple: true, <-- Is line ko hata diya hai kyunke error de rahi thi
    );

    if (result.isEmpty) return;

    final files = result
        .where((file) => file.path != null)
        .map((file) => File(file.path!))
        .toList();

    if (files.isNotEmpty) {
      setState(() => _pickedFiles.addAll(files));
    }
  } catch (e) {
    print("File picker error: $e");
  }
}

  // ---------------------------------------------------------------------------
  // Save (UPDATE)
  // ---------------------------------------------------------------------------
  Future<void> _update() async {
    FocusScope.of(context).unfocus();

    // Only Full Name validated (soft requirement)
    if (_fullNameCtrl.text.trim().isEmpty) {
      _snack('Full Name cannot be empty', isError: true);
      return;
    }

    setState(() => _isSaving = true);
    final provider = context.read<PersonProvider>();

    try {
      // 1) Upload new documents to R2 (if any)
      final r2 = R2Service();
      final newDocs = <DocumentModel>[];
      for (final file in _pickedFiles) {
        final key = _buildR2Key(file);
        final url = await r2.uploadFile(file, key);
        newDocs.add(DocumentModel(
          personId: widget.person.id!,
          documentType: _documentType,
          fileName: key,
          cloudflareUrl: url,
        ));
      }

      // 2) Build updated person
      final updatedPerson = PersonModel(
        id: widget.person.id,
        fullName: _fullNameCtrl.text.trim(),
        fatherName: _emptyToNull(_fatherNameCtrl.text),
        cnic: _emptyToNull(_cnicCtrl.text),
        address: _emptyToNull(_addressCtrl.text),
        role: _role,
        overallStatus: _status,
        aliases: _emptyToNull(_aliasesCtrl.text),
      );

      // 3) Build contacts (only non-empty ones)
      final phones = _phoneCtrls
          .map((c) => c.text.trim())
          .where((s) => s.isNotEmpty)
          .toList();

      final contacts = <ContactModel>[];
      for (int i = 0; i < phones.length; i++) {
        contacts.add(ContactModel(
          personId: widget.person.id!,
          phoneNumber: phones[i],
          isPrimary: i == _primaryPhoneIndex ? 1 : 0,
        ));
      }
      // Guarantee at least one primary
      if (contacts.isNotEmpty && !contacts.any((c) => c.isPrimary == 1)) {
        contacts[0] = ContactModel(
          personId: widget.person.id!,
          phoneNumber: contacts[0].phoneNumber,
          isPrimary: 1,
        );
      }

      // 4) NEW report (optional — only if academy name AND reason entered)
      ReportModel? newReport;
      if (_academyNameCtrl.text.trim().isNotEmpty &&
          _reasonCtrl.text.trim().isNotEmpty) {
        newReport = ReportModel(
          personId: widget.person.id!,
          reporterAcademyName: _academyNameCtrl.text.trim(),
          reporterAcademyContact: _emptyToNull(_academyContactCtrl.text),
          academyOwnerName: _emptyToNull(_academyOwnerCtrl.text),
          statusGiven: _status,
          reason: _reasonCtrl.text.trim(),
        );
      }

      // 5) Persist
      await provider.updateFullRecord(
        person: updatedPerson,
        contacts: contacts,
        newReport: newReport,
        newDocuments: newDocs,
      );

      if (!mounted) return;
      _snack('Record updated ✔');
      Navigator.of(context).pop(true); // signal refresh to detail screen
    } catch (e) {
      _snack('Update failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String? _emptyToNull(String s) {
    final t = s.trim();
    return t.isEmpty ? null : t;
  }

  String _buildR2Key(File file) {
    final ext = file.path.split('.').last;
    final safeType = _documentType.toLowerCase().replaceAll(' ', '_');
    final ts = DateTime.now().millisecondsSinceEpoch;
    final cnic =
        _cnicCtrl.text.trim().isEmpty ? 'unknown' : _cnicCtrl.text.trim();
    return 'documents/$safeType/${cnic}_$ts.$ext';
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor:
            isError ? AppColors.blacklisted : AppColors.greenlisted,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Edit Record')),
      body: _isLoadingContacts
          ? const Center(child: CircularProgressIndicator())
          : AbsorbPointer(
              absorbing: _isSaving,
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                  children: [
                    // ===== Basic Info =====
                    _sectionHeader(
                        theme, 'Basic Information', Icons.person_outline),
                    const SizedBox(height: 10),
                    _textField(
                      controller: _fullNameCtrl,
                      label: 'Full Name',
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Please enter a name'
                          : null,
                    ),
                    const SizedBox(height: 10),
                    _textField(
                      controller: _fatherNameCtrl,
                      label: "Father's Name (optional)",
                    ),
                    const SizedBox(height: 10),
                    _textField(
                      controller: _cnicCtrl,
                      label: 'Primary CNIC (optional)',
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 10),
                    _textField(
                      controller: _aliasesCtrl,
                      label: 'Alternative CNICs / Aliases (optional)',
                      hint: 'Separate with semicolon',
                      maxLines: 2,
                    ),
                    const SizedBox(height: 10),
                    _textField(
                      controller: _addressCtrl,
                      label: 'Address (optional)',
                      maxLines: 2,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: _role,
                      decoration: const InputDecoration(labelText: 'Role'),
                      items: const [
                        DropdownMenuItem(
                            value: 'Tutor', child: Text('Tutor')),
                        DropdownMenuItem(
                            value: 'Client', child: Text('Client')),
                      ],
                      onChanged: (v) => setState(() => _role = v!),
                    ),

                    const SizedBox(height: 24),

                    // ===== Contacts =====
                    _sectionHeader(
                        theme, 'Contact Numbers', Icons.phone_outlined),
                    const SizedBox(height: 10),
                    ..._buildContactFields(),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _addPhoneField,
                        icon: const Icon(Icons.add),
                        label: const Text('+ Add Phone Number'),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ===== Add New Report (Optional) =====
                    _sectionHeader(
                      theme,
                      'Add New Report (optional)',
                      Icons.add_comment_outlined,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Old reports are kept as history. Fill this only if '
                      'you want to log a new incident.',
                      style: TextStyle(
                          fontSize: 11, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 10),
                    _textField(
                      controller: _academyNameCtrl,
                      label: 'Reporter Academy Name (optional)',
                    ),
                    const SizedBox(height: 10),
                    _textField(
                      controller: _academyOwnerCtrl,
                      label: 'Academy Owner Name (optional)',
                    ),
                    const SizedBox(height: 10),
                    _textField(
                      controller: _academyContactCtrl,
                      label: 'Academy Contact (optional)',
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      value: _status,
                      decoration: const InputDecoration(
                          labelText: 'Overall Status'),
                      items: const [
                        DropdownMenuItem(
                            value: 'Blacklisted',
                            child: Text('Blacklisted')),
                        DropdownMenuItem(
                            value: 'Greylisted',
                            child: Text('Greylisted')),
                        DropdownMenuItem(
                            value: 'Greenlisted',
                            child: Text('Greenlisted')),
                        DropdownMenuItem(
                            value: 'Unverified',
                            child: Text('Unverified')),
                      ],
                      onChanged: (v) => setState(() => _status = v!),
                    ),
                    const SizedBox(height: 10),
                    _textField(
                      controller: _reasonCtrl,
                      label: 'Reason (optional)',
                      maxLines: 4,
                    ),

                    const SizedBox(height: 24),

                    // ===== Documents =====
                    _sectionHeader(
                        theme, 'Add New Documents', Icons.attach_file),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _documentType,
                            decoration: const InputDecoration(
                                labelText: 'Document Type'),
                            items: const [
                              DropdownMenuItem(
                                  value: 'CNIC', child: Text('CNIC')),
                              DropdownMenuItem(
                                  value: 'CV', child: Text('CV')),
                              DropdownMenuItem(
                                  value: 'Degree', child: Text('Degree')),
                            ],
                            onChanged: (v) =>
                                setState(() => _documentType = v!),
                          ),
                        ),
                        const SizedBox(width: 10),
                        ElevatedButton.icon(
                          onPressed: _pickFiles,
                          icon: const Icon(Icons.upload_file),
                          label: const Text('Pick'),
                        ),
                      ],
                    ),
                    if (_pickedFiles.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      ..._pickedFiles.asMap().entries.map(
                            (e) => Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary
                                    .withOpacity(0.06),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.insert_drive_file,
                                      size: 18,
                                      color: AppColors.primaryBlue),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      e.value.path.split('/').last,
                                      style:
                                          const TextStyle(fontSize: 12),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  IconButton(
                                    icon:
                                        const Icon(Icons.close, size: 18),
                                    onPressed: () => setState(
                                        () => _pickedFiles.removeAt(e.key)),
                                  ),
                                ],
                              ),
                            ),
                          ),
                    ],

                    const SizedBox(height: 24),
                    SizedBox(
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : _update,
                        icon: _isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.save),
                        label: Text(
                            _isSaving ? 'Updating…' : 'Update Record'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  // ---------------------------------------------------------------------------
  // Contact field builders
  // ---------------------------------------------------------------------------
  List<Widget> _buildContactFields() {
    return List.generate(_phoneCtrls.length, (i) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _phoneCtrls[i],
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: 'Phone ${i + 1}',
                  prefixIcon: const Icon(Icons.phone),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: 'Mark as primary',
              child: IconButton(
                onPressed: () => setState(() => _primaryPhoneIndex = i),
                icon: Icon(
                  _primaryPhoneIndex == i
                      ? Icons.star
                      : Icons.star_border,
                  color: _primaryPhoneIndex == i
                      ? Colors.amber
                      : Colors.grey,
                ),
              ),
            ),
            if (_phoneCtrls.length > 1)
              IconButton(
                onPressed: () => _removePhoneField(i),
                icon: const Icon(Icons.delete_outline, color: Colors.red),
              ),
          ],
        ),
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Reusable helpers
  // ---------------------------------------------------------------------------
  Widget _sectionHeader(ThemeData theme, String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: theme.textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
      ),
    );
  }
}
