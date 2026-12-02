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

class AddEntryScreen extends StatefulWidget {
  const AddEntryScreen({super.key});

  @override
  State<AddEntryScreen> createState() => _AddEntryScreenState();
}

class _AddEntryScreenState extends State<AddEntryScreen> {
  final _formKey = GlobalKey<FormState>();

  // ---------------------------------------------------------------------------
  // Basic info
  // ---------------------------------------------------------------------------
  final _fullNameCtrl = TextEditingController();
  final _fatherNameCtrl = TextEditingController();
  final _cnicCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _aliasesCtrl = TextEditingController();
  String _role = 'Tutor';

  // ---------------------------------------------------------------------------
  // Contacts (dynamic)
  // ---------------------------------------------------------------------------
  final List<TextEditingController> _phoneCtrls = [TextEditingController()];
  int _primaryPhoneIndex = 0;

  // ---------------------------------------------------------------------------
  // Report
  // ---------------------------------------------------------------------------
  final _academyNameCtrl = TextEditingController();
  final _academyOwnerCtrl = TextEditingController();
  final _academyContactCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();
  String _status = 'Blacklisted';

  // ---------------------------------------------------------------------------
  // Documents
  // ---------------------------------------------------------------------------
  final List<File> _pickedFiles = [];
  String _documentType = 'CNIC';

  // ---------------------------------------------------------------------------
  // Loading
  // ---------------------------------------------------------------------------
  bool _isSaving = false;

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
  // Documents
  // ---------------------------------------------------------------------------
  Future<void> _pickFiles() async {
  try {
    // Naye version mein pickFiles direct List return karta hai
    final List<PlatformFile> result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
      allowMultiple: true, // Error ki wajah yeh parameter tha, ab yeh theek hai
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
  // Save
  // ---------------------------------------------------------------------------
  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final phones = _phoneCtrls
        .map((c) => c.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (phones.isEmpty) {
      _snack('At least one phone number is required', isError: true);
      return;
    }

    setState(() => _isSaving = true);
    final provider = context.read<PersonProvider>();

    try {
      // 1) Duplicate check (primary CNIC + ALL phones)
      final dup = await provider.hasDuplicate(
        cnic: _cnicCtrl.text.trim(),
        phones: phones,
      );
      if (dup) {
        _snack(
          'A record with this CNIC or one of these phone numbers already exists.',
          isError: true,
        );
        return;
      }

      // 2) Upload documents to R2
      final r2 = R2Service();
      final uploaded = <DocumentModel>[];
      for (final file in _pickedFiles) {
        final key = _buildR2Key(file);
        final url = await r2.uploadFile(file, key);
        uploaded.add(DocumentModel(
          personId: 0, // filled in by provider
          documentType: _documentType,
          fileName: key,
          cloudflareUrl: url,
        ));
      }

      // 3) Build models
      final person = PersonModel(
        fullName: _fullNameCtrl.text.trim(),
        fatherName: _fatherNameCtrl.text.trim().isEmpty
            ? null
            : _fatherNameCtrl.text.trim(),
        cnic: _cnicCtrl.text.trim(),
        address: _addressCtrl.text.trim().isEmpty
            ? null
            : _addressCtrl.text.trim(),
        role: _role,
        overallStatus: _status,
        aliases: _aliasesCtrl.text.trim().isEmpty
            ? null
            : _aliasesCtrl.text.trim(),
      );

      final contacts = <ContactModel>[];
      for (int i = 0; i < phones.length; i++) {
        contacts.add(ContactModel(
          personId: 0,
          phoneNumber: phones[i],
          isPrimary: i == _primaryPhoneIndex ? 1 : 0,
        ));
      }

      ReportModel? report;
      if (_academyNameCtrl.text.trim().isNotEmpty &&
          _reasonCtrl.text.trim().isNotEmpty) {
        report = ReportModel(
          personId: 0,
          reporterAcademyName: _academyNameCtrl.text.trim(),
          reporterAcademyContact: _academyContactCtrl.text.trim().isEmpty
              ? null
              : _academyContactCtrl.text.trim(),
          academyOwnerName: _academyOwnerCtrl.text.trim().isEmpty
              ? null
              : _academyOwnerCtrl.text.trim(),
          statusGiven: _status,
          reason: _reasonCtrl.text.trim(),
        );
      }

      // 4) Persist atomically
      await provider.addFullRecord(
        person: person,
        contacts: contacts,
        report: report,
        documents: uploaded,
      );

      _snack('Record saved successfully ✔');
      _resetForm();
    } catch (e) {
      _snack('Save failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  String _buildR2Key(File file) {
    final ext = file.path.split('.').last;
    final safeType = _documentType.toLowerCase().replaceAll(' ', '_');
    final ts = DateTime.now().millisecondsSinceEpoch;
    final cnic = _cnicCtrl.text.trim().isEmpty
        ? 'unknown'
        : _cnicCtrl.text.trim();
    return 'documents/$safeType/${cnic}_$ts.$ext';
  }

  void _resetForm() {
    _fullNameCtrl.clear();
    _fatherNameCtrl.clear();
    _cnicCtrl.clear();
    _addressCtrl.clear();
    _aliasesCtrl.clear();
    for (final c in _phoneCtrls) {
      c.dispose();
    }
    _phoneCtrls
      ..clear()
      ..add(TextEditingController());
    _primaryPhoneIndex = 0;
    _academyNameCtrl.clear();
    _academyOwnerCtrl.clear();
    _academyContactCtrl.clear();
    _reasonCtrl.clear();
    setState(() {
      _pickedFiles.clear();
      _role = 'Tutor';
      _status = 'Blacklisted';
      _documentType = 'CNIC';
    });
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
      appBar: AppBar(title: const Text('Add New Record')),
      body: AbsorbPointer(
        absorbing: _isSaving,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
            children: [
              _sectionHeader(theme, 'Basic Information',
                  Icons.person_outline),
              const SizedBox(height: 10),
              _textField(
                controller: _fullNameCtrl,
                label: 'Full Name *',
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              _textField(
                  controller: _fatherNameCtrl, label: "Father's Name"),
              const SizedBox(height: 10),
              _textField(
                controller: _cnicCtrl,
                label: 'Primary CNIC *',
                keyboardType: TextInputType.number,
                hint: 'xxxxx-xxxxxxx-x',
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 10),
              _textField(
                controller: _aliasesCtrl,
                label: 'Alternative CNICs / Aliases (optional)',
                hint: 'Separate with semicolon: 42101-...; Ali Khan',
                maxLines: 2,
              ),
              const SizedBox(height: 10),
              _textField(
                  controller: _addressCtrl, label: 'Address', maxLines: 2),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _role,
                decoration: const InputDecoration(labelText: 'Role *'),
                items: const [
                  DropdownMenuItem(value: 'Tutor', child: Text('Tutor')),
                  DropdownMenuItem(value: 'Client', child: Text('Client')),
                ],
                onChanged: (v) => setState(() => _role = v!),
              ),

              const SizedBox(height: 24),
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
              _sectionHeader(theme, 'Report Information',
                  Icons.description_outlined),
              const SizedBox(height: 10),
              _textField(
                  controller: _academyNameCtrl,
                  label: 'Reporter Academy Name'),
              const SizedBox(height: 10),
              _textField(
                  controller: _academyOwnerCtrl,
                  label: 'Academy Owner Name'),
              const SizedBox(height: 10),
              _textField(
                controller: _academyContactCtrl,
                label: 'Academy Contact',
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _status,
                decoration: const InputDecoration(labelText: 'Status *'),
                items: const [
                  DropdownMenuItem(
                      value: 'Blacklisted', child: Text('Blacklisted')),
                  DropdownMenuItem(
                      value: 'Greylisted', child: Text('Greylisted')),
                  DropdownMenuItem(
                      value: 'Greenlisted', child: Text('Greenlisted')),
                ],
                onChanged: (v) => setState(() => _status = v!),
              ),
              const SizedBox(height: 10),
              _textField(
                controller: _reasonCtrl,
                label: 'Reason',
                maxLines: 4,
              ),

              const SizedBox(height: 24),
              _sectionHeader(theme, 'Documents', Icons.attach_file),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _documentType,
                      decoration:
                          const InputDecoration(labelText: 'Document Type'),
                      items: const [
                        DropdownMenuItem(value: 'CNIC', child: Text('CNIC')),
                        DropdownMenuItem(value: 'CV', child: Text('CV')),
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
                    label: const Text('Upload Documents'),
                  ),
                ],
              ),
              if (_pickedFiles.isNotEmpty) ...[
                const SizedBox(height: 10),
                ..._pickedFiles.asMap().entries.map((e) => Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color:
                            theme.colorScheme.primary.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.insert_drive_file,
                              size: 18, color: AppColors.primaryBlue),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              e.value.path.split('/').last,
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () => setState(
                                () => _pickedFiles.removeAt(e.key)),
                          ),
                        ],
                      ),
                    )),
              ],

              const SizedBox(height: 24),
              SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _save,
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
                  label: Text(_isSaving ? 'Saving…' : 'Save Record'),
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
                  labelText: 'Phone ${i + 1} *',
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
                icon: const Icon(Icons.delete_outline,
                    color: Colors.red),
              ),
          ],
        ),
      );
    });
  }

  Widget _sectionHeader(
      ThemeData theme, String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Text(title,
            style: theme.textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700)),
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
      decoration: InputDecoration(labelText: label, hintText: hint),
    );
  }
}
