import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/utils/cnic_input_formatter.dart';
import '../../models/contact_model.dart';
import '../../models/document_model.dart';
import '../../models/person_model.dart';
import '../../models/report_model.dart';
import '../../providers/person_provider.dart';
import '../../services/r2_service.dart';

class EditEntryScreen extends StatefulWidget {
  final PersonModel person;
  const EditEntryScreen({super.key, required this.person});

  @override
  State<EditEntryScreen> createState() => _EditEntryScreenState();
}

class _EditEntryScreenState extends State<EditEntryScreen> {
  final _formKey = GlobalKey<FormState>();

  // Basic info
  late final TextEditingController _fullNameCtrl;
  late final TextEditingController _fatherNameCtrl;
  late final TextEditingController _cnicCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _aliasesCtrl;
  late String _role;

  // Contacts
  final List<TextEditingController> _phoneCtrls = [];
  int _primaryPhoneIndex = 0;

  // NEW report (optional)
  final _academyNameCtrl = TextEditingController();
  final _academyOwnerCtrl = TextEditingController();
  final _academyContactCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  late String _status;

  // Documents
  File? _pickedFile;
  String _documentType = 'CNIC';

  // Loading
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
  // File picker
  // ---------------------------------------------------------------------------
  Future<void> _pickFile() async {
  try {
    final List<PlatformFile> result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
    );

    if (result.isEmpty) return;

    // result khud ek list hai, isliye .files nahi likhna
    final file = result.first; 
    if (file.path != null) {
      setState(() => _pickedFile = File(file.path!));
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

    // Only Full Name + at least one phone required
    if (_fullNameCtrl.text.trim().isEmpty) {
      _snack('Full Name cannot be empty', isError: true);
      return;
    }
    final nonEmptyPhones = _phoneCtrls
        .map((c) => c.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (nonEmptyPhones.isEmpty) {
      _snack('At least one phone number is required', isError: true);
      return;
    }

    setState(() => _isSaving = true);
    final provider = context.read<PersonProvider>();

    try {
      // 1) Duplicate check (exclude self)
      final cnic = _cnicCtrl.text.trim();
      final dup = await provider.hasDuplicate(
        cnic: cnic.isEmpty ? null : cnic,
        phones: nonEmptyPhones,
      );
      if (dup) {
        final selfDup = await _isDuplicateOnlySelf(nonEmptyPhones, cnic);
        if (!selfDup) {
          _snack(
            'A record with this CNIC or one of these phone numbers already exists.',
            isError: true,
          );
          return;
        }
      }

      // 2) Upload new document to R2 (single)
      final newDocs = <DocumentModel>[];
      if (_pickedFile != null) {
        final r2 = R2Service();
        final key = _buildR2Key(_pickedFile!);
        try {
          final url = await r2.uploadFile(_pickedFile!, key);
          newDocs.add(DocumentModel(
            personId: widget.person.id!,
            documentType: _documentType,
            fileName: key,
            cloudflareUrl: url,
          ));
        } on R2UploadException catch (e) {
          _snack(e.userMessage, isError: true);
          return;
        }
      }

      // 3) Updated person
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

      // 4) Contacts
      final contacts = <ContactModel>[];
      for (int i = 0; i < nonEmptyPhones.length; i++) {
        contacts.add(ContactModel(
          personId: widget.person.id!,
          phoneNumber: nonEmptyPhones[i],
          isPrimary: i == _primaryPhoneIndex ? 1 : 0,
        ));
      }
      if (contacts.isNotEmpty && !contacts.any((c) => c.isPrimary == 1)) {
        contacts[0] = ContactModel(
          personId: widget.person.id!,
          phoneNumber: contacts[0].phoneNumber,
          isPrimary: 1,
        );
      }

      // 5) NEW report (optional)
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

      // 6) Persist
      await provider.updateFullRecord(
        person: updatedPerson,
        contacts: contacts,
        newReport: newReport,
        newDocuments: newDocs,
      );

      if (!mounted) return;
      _snack('Record updated ✔');
      Navigator.of(context).pop(true);
    } catch (e) {
      _snack('Update failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  /// Returns true if the only matching record for these phones/CNIC is the
  /// person being edited (self-duplicate — allowed on edit).
  Future<bool> _isDuplicateOnlySelf(
    List<String> phones,
    String? cnic,
  ) async {
    final all = await context.read<PersonProvider>().getAllWithContacts();
    for (final entry in all) {
      final p = entry.person;
      if (p.id == widget.person.id) continue; // skip self
      if (cnic != null &&
          cnic.isNotEmpty &&
          p.cnic != null &&
          p.cnic == cnic) {
        return false;
      }
      for (final phone in phones) {
        if (entry.phones.contains(phone)) return false;
      }
    }
    return true;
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
                    // ===================== SECTION 1: BASIC =====================
                    _FormSection(
                      title: 'Basic Info',
                      subtitle: 'Name and identity details',
                      icon: Icons.person_rounded,
                      accentColor: AppColors.primary,
                      children: [
                        _textField(
                          controller: _fullNameCtrl,
                          label: 'Full Name *',
                          validator: (v) =>
                              (v == null || v.trim().isEmpty)
                                  ? 'Please enter a name'
                                  : null,
                        ),
                        const SizedBox(height: 12),
                        _textField(
                          controller: _fatherNameCtrl,
                          label: "Father's Name",
                        ),
                        const SizedBox(height: 12),
                        _textField(
                          controller: _cnicCtrl,
                          label: 'CNIC',
                          hint: '34211-5128819-0',
                          keyboardType: TextInputType.number,
                          inputFormatters: [CnicInputFormatter()],
                        ),
                        const SizedBox(height: 12),
                        _textField(
                          controller: _aliasesCtrl,
                          label: 'Alternative CNICs / Aliases',
                          hint: 'Separate with semicolon',
                          maxLines: 2,
                        ),
                        const SizedBox(height: 12),
                        _textField(
                          controller: _addressCtrl,
                          label: 'Address',
                          maxLines: 2,
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // ===================== SECTION 2: CONTACT =====================
                    _FormSection(
                      title: 'Contact Info',
                      subtitle: 'At least one phone number required',
                      icon: Icons.phone_rounded,
                      accentColor: const Color(0xFF0EA5E9),
                      children: [
                        ..._buildContactFields(),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: _addPhoneField,
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Add Phone Number'),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // ===================== SECTION 3: CLASSIFICATION & REPORT ====
                    _FormSection(
                      title: 'Classification & Report',
                      subtitle: 'Role, status and academy details',
                      icon: Icons.description_rounded,
                      accentColor: AppColors.greylisted,
                      children: [
                        DropdownButtonFormField<String>(
                          value: _role,
                          decoration:
                              const InputDecoration(labelText: 'Role'),
                          items: const [
                            DropdownMenuItem(
                                value: 'Tutor', child: Text('Tutor')),
                            DropdownMenuItem(
                                value: 'Client', child: Text('Client')),
                          ],
                          onChanged: (v) => setState(() => _role = v!),
                        ),
                        const SizedBox(height: 12),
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
                          onChanged: (v) =>
                              setState(() => _status = v!),
                        ),
                        const SizedBox(height: 12),
                        _textField(
                          controller: _academyNameCtrl,
                          label: 'Reporter Academy Name (new report)',
                        ),
                        const SizedBox(height: 12),
                        _textField(
                          controller: _academyOwnerCtrl,
                          label: 'Academy Owner Name (new report)',
                        ),
                        const SizedBox(height: 12),
                        _textField(
                          controller: _academyContactCtrl,
                          label: 'Academy Contact (new report)',
                          keyboardType: TextInputType.phone,
                        ),
                        const SizedBox(height: 12),
                        _textField(
                          controller: _reasonCtrl,
                          label: 'Reason (new report)',
                          maxLines: 4,
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // ===================== SECTION 4: DOCUMENTS =================
                    _FormSection(
                      title: 'Add New Documents',
                      subtitle: 'Optional supporting files',
                      icon: Icons.attach_file_rounded,
                      accentColor: AppColors.accent,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: _documentType,
                                decoration: const InputDecoration(
                                    labelText: 'Document Type'),
                                items: const [
                                  DropdownMenuItem(
                                      value: 'CNIC',
                                      child: Text('CNIC')),
                                  DropdownMenuItem(
                                      value: 'CV', child: Text('CV')),
                                  DropdownMenuItem(
                                      value: 'Degree',
                                      child: Text('Degree')),
                                ],
                                onChanged: (v) =>
                                    setState(() => _documentType = v!),
                              ),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton.icon(
                              onPressed: _pickFile,
                              icon: const Icon(
                                  Icons.upload_file_rounded),
                              label: const Text('Pick'),
                            ),
                          ],
                        ),
                        if (_pickedFile != null) ...[
                          const SizedBox(height: 10),
                          Container(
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
                                    color: AppColors.primary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    _pickedFile!.path.split('/').last,
                                    style: const TextStyle(fontSize: 12),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () => setState(
                                      () => _pickedFile = null),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: 24),

                    SizedBox(
                      height: 54,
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
                            : const Icon(Icons.save_rounded),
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
                  labelText: i == 0 ? 'Phone 1 *' : 'Phone ${i + 1}',
                  prefixIcon: const Icon(Icons.phone),
                ),
                validator: (v) {
                  if (i == 0 && (v == null || v.trim().isEmpty)) {
                    return 'At least one phone required';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: 'Mark as primary',
              child: IconButton(
                onPressed: () =>
                    setState(() => _primaryPhoneIndex = i),
                icon: Icon(
                  _primaryPhoneIndex == i
                      ? Icons.star_rounded
                      : Icons.star_border_rounded,
                  color: _primaryPhoneIndex == i
                      ? Colors.amber
                      : Colors.grey,
                ),
              ),
            ),
            if (_phoneCtrls.length > 1)
              IconButton(
                onPressed: () => _removePhoneField(i),
                icon: const Icon(Icons.delete_outline_rounded,
                    color: Colors.red),
              ),
          ],
        ),
      );
    });
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    String? hint,
    int maxLines = 1,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      validator: validator,
      decoration: InputDecoration(labelText: label, hintText: hint),
    );
  }
}

// =============================================================================
// Reusable premium section wrapper
// =============================================================================
class _FormSection extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final List<Widget> children;

  const _FormSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Colored header strip
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: accentColor.withOpacity(isDark ? 0.15 : 0.08),
              borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18)),
              border: Border(
                bottom: BorderSide(
                  color: accentColor.withOpacity(0.2),
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: accentColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 16, color: accentColor),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                          letterSpacing: -0.2,
                        ),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 11,
                          color: accentColor.withOpacity(0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}
