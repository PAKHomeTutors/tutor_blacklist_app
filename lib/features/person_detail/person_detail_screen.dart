import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/contact_model.dart';
import '../../models/document_model.dart';
import '../../models/person_model.dart';
import '../../models/report_model.dart';
import '../../providers/person_provider.dart';
import '../../widgets/status_badge.dart';
import '../add_entry/edit_entry_screen.dart';

class PersonDetailScreen extends StatefulWidget {
  final int personId;
  const PersonDetailScreen({super.key, required this.personId});

  @override
  State<PersonDetailScreen> createState() => _PersonDetailScreenState();
}

class _PersonDetailScreenState extends State<PersonDetailScreen> {
  Map<String, dynamic>? _details;
  bool _isLoading = true;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final data =
        await context.read<PersonProvider>().getPersonWithDetails(widget.personId);
    if (!mounted) return;
    setState(() {
      _details = data;
      _isLoading = false;
    });
  }

  Future<void> _confirmDelete(PersonModel person) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Record?'),
        content: Text(
          'This will permanently delete "${person.fullName}" and all linked '
          'contacts, reports, and document references. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.blacklisted,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isDeleting = true);
    try {
      await context.read<PersonProvider>().deletePerson(widget.personId);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Record deleted'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isDeleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Delete failed: $e'),
          backgroundColor: AppColors.blacklisted,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _openEdit(PersonModel person) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditEntryScreen(person: person),
      ),
    );
    if (updated == true) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_details == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detail')),
        body: const Center(child: Text('Record not found')),
      );
    }

    final person = _details!['person'] as PersonModel;
    final contacts = _details!['contacts'] as List<ContactModel>;
    final reports = _details!['reports'] as List<ReportModel>;
    final documents = _details!['documents'] as List<DocumentModel>;
    final theme = Theme.of(context);
    final statusColor = StatusBadge.colorFor(person.overallStatus);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile Detail'),
        actions: [
          IconButton(
            tooltip: 'Edit',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _openEdit(person),
          ),
          IconButton(
            tooltip: 'Delete',
            icon: _isDeleting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.delete_outline),
            onPressed: _isDeleting ? null : () => _confirmDelete(person),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            // ----- Header card -----
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    theme.colorScheme.primary,
                    theme.colorScheme.primary.withOpacity(0.7),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    backgroundColor: Colors.white24,
                    child: Text(
                      person.fullName.isNotEmpty
                          ? person.fullName[0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          person.fullName.isEmpty
                              ? 'Unnamed Record'
                              : person.fullName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white24,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                person.role,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: statusColor,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                person.overallStatus,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // ----- Basic Info -----
            _Section(
              title: 'Basic Information',
              icon: Icons.person_outline,
              child: Column(
                children: [
                  _InfoRow(label: 'Full Name', value: person.fullName),
                  _InfoRow(label: 'Father Name', value: person.fatherName),
                  _InfoRow(label: 'Primary CNIC', value: person.cnic),
                  _InfoRow(label: 'Address', value: person.address),
                  if (person.aliasList.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Alternative CNICs / Aliases',
                              style: theme.textTheme.bodySmall
                                  ?.copyWith(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: person.aliasList
                                .map((a) => Chip(
                                      label: Text(a,
                                          style:
                                              const TextStyle(fontSize: 11)),
                                      visualDensity: VisualDensity.compact,
                                      backgroundColor:
                                          Colors.purple.withOpacity(0.08),
                                      side: BorderSide(
                                          color:
                                              Colors.purple.withOpacity(0.3)),
                                    ))
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ----- Contacts -----
            _Section(
              title: 'Phone Numbers (${contacts.length})',
              icon: Icons.phone_outlined,
              child: contacts.isEmpty
                  ? const _EmptyHint('No phone numbers on file')
                  : Column(
                      children: contacts
                          .map((c) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                leading: Icon(
                                  c.isPrimary == 1
                                      ? Icons.star
                                      : Icons.phone,
                                  color: c.isPrimary == 1
                                      ? Colors.amber
                                      : theme.colorScheme.primary,
                                  size: 20,
                                ),
                                title: Text(c.phoneNumber),
                                trailing: c.isPrimary == 1
                                    ? const Text('Primary',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.amber,
                                            fontWeight: FontWeight.w600))
                                    : null,
                              ))
                          .toList(),
                    ),
            ),

            const SizedBox(height: 12),

            // ----- Reports History -----
            _Section(
              title: 'Report History (${reports.length})',
              icon: Icons.history,
              child: reports.isEmpty
                  ? const _EmptyHint('No reports yet')
                  : Column(
                      children: reports
                          .map((r) => Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.primary
                                      .withOpacity(0.04),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: theme.colorScheme.primary
                                          .withOpacity(0.12)),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            r.reporterAcademyName,
                                            style: const TextStyle(
                                                fontWeight:
                                                    FontWeight.w600),
                                          ),
                                        ),
                                        StatusBadge(
                                            status: r.statusGiven,
                                            fontSize: 10),
                                      ],
                                    ),
                                    if (r.academyOwnerName != null &&
                                        r.academyOwnerName!.isNotEmpty)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(top: 4),
                                        child: Text(
                                          'Owner: ${r.academyOwnerName}',
                                          style: const TextStyle(
                                              fontSize: 12),
                                        ),
                                      ),
                                    if (r.reporterAcademyContact != null &&
                                        r.reporterAcademyContact!.isNotEmpty)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(top: 2),
                                        child: Text(
                                          'Contact: ${r.reporterAcademyContact}',
                                          style: const TextStyle(
                                              fontSize: 12),
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    Text(r.reason,
                                        style: const TextStyle(
                                            fontSize: 13)),
                                  ],
                                ),
                              ))
                          .toList(),
                    ),
            ),

            const SizedBox(height: 12),

            // ----- Documents -----
            _Section(
              title: 'Documents (${documents.length})',
              icon: Icons.attach_file,
              child: documents.isEmpty
                  ? const _EmptyHint('No documents uploaded')
                  : Column(
                      children: documents
                          .map((d) => ListTile(
                                contentPadding: EdgeInsets.zero,
                                dense: true,
                                leading: const Icon(
                                    Icons.insert_drive_file,
                                    color: AppColors.primaryBlue),
                                title: Text(d.documentType,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                                subtitle: Text(d.fileName,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 11)),
                                trailing: const Icon(Icons.open_in_new,
                                    size: 16),
                                onTap: () {
                                  // TODO: open document via presigned URL
                                  ScaffoldMessenger.of(context)
                                      .showSnackBar(
                                    SnackBar(
                                      content: Text(
                                          'Open: ${d.cloudflareUrl}'),
                                      behavior:
                                          SnackBarBehavior.floating,
                                    ),
                                  );
                                },
                              ))
                          .toList(),
                    ),
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Small reusable widgets
// -----------------------------------------------------------------------------

class _Section extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  const _Section({
    required this.title,
    required this.icon,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(title,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String? value;
  const _InfoRow({required this.label, this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(label,
                style: const TextStyle(
                    fontSize: 12, color: Colors.grey)),
          ),
          Expanded(
            child: Text(
              (value == null || value!.trim().isEmpty) ? '—' : value!,
              style: const TextStyle(fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  final String text;
  const _EmptyHint(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(text,
          style: const TextStyle(fontSize: 12, color: Colors.grey)),
    );
  }
}
