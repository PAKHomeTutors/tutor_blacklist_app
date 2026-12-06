import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../providers/person_provider.dart';
import '../../services/database_helper.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isClearing = false;

  static const String _appVersion = '1.0.0';
  static const String _developer = 'Ibranasoft';
  static const String _appDescription =
      'A private directory to track tutors and clients. Record '
      'reputations, phone numbers, CNICs, academy reports, and supporting '
      'documents — all stored securely on your device.';

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.warning_amber_rounded,
            color: AppColors.blacklisted, size: 40),
        title: const Text('Clear All Data?'),
        content: const Text(
          'This will permanently delete ALL local records — persons, '
          'phone numbers, reports, and document references.\n\n'
          'This action cannot be undone.',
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
            child: const Text('Delete Everything'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isClearing = true);
    try {
      await DatabaseHelper().clearAllData();
      if (!mounted) return;
      await context.read<PersonProvider>().loadAllPersons();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('All local data cleared'),
          backgroundColor: AppColors.greenlisted,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to clear data: $e'),
          backgroundColor: AppColors.blacklisted,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isClearing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
        children: [
          // ============== DATA MANAGEMENT ==============
          _SectionHeader(title: 'Data Management', theme: theme),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.blacklisted.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.delete_forever_rounded,
                            color: AppColors.blacklisted, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Text('Clear All Data',
                          style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Permanently deletes all local records. Make sure you '
                    'have backed up anything important before continuing.',
                    style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurface
                            .withOpacity(0.6)),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.blacklisted,
                      ),
                      onPressed: _isClearing ? null : _confirmClearAll,
                      icon: _isClearing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.delete_outline_rounded),
                      label: Text(
                          _isClearing ? 'Clearing…' : 'Clear All Data'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // ============== HOW TO USE ==============
          _SectionHeader(title: 'How to Use', theme: theme),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _HowToItem(
                    number: 1,
                    icon: Icons.add_circle_rounded,
                    title: 'Add a Record',
                    description:
                        'Tap the "+" tab, fill in the person\'s name and at '
                        'least one phone number. Other fields are optional. '
                        'Tap "Save Record" when done.',
                  ),
                  const Divider(height: 24),
                  _HowToItem(
                    number: 2,
                    icon: Icons.search_rounded,
                    title: 'Search Records',
                    description:
                        'Use the Search tab to look up a person by name, '
                        'CNIC, or any linked phone number. Results update '
                        'as you type.',
                  ),
                  const Divider(height: 24),
                  _HowToItem(
                    number: 3,
                    icon: Icons.edit_rounded,
                    title: 'Edit / Update',
                    description:
                        'Tap any record to open its detail view. Use the '
                        'pencil icon to edit fields, add new phone numbers, '
                        'or log a new incident report.',
                  ),
                  const Divider(height: 24),
                  _HowToItem(
                    number: 4,
                    icon: Icons.filter_alt_rounded,
                    title: 'Filter by Status',
                    description:
                        'Tap any of the four stat cards on the Dashboard '
                        'to see only Blacklisted, Greylisted, Greenlisted, '
                        'or all records.',
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 24),

          // ============== ABOUT ==============
          _SectionHeader(title: 'About', theme: theme),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.primary,
                              AppColors.primaryLight,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(Icons.shield_rounded,
                            color: Colors.white, size: 26),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Tutor & Client Blacklist',
                                style: theme.textTheme.titleSmall
                                    ?.copyWith(
                                        fontWeight: FontWeight.w800)),
                            const SizedBox(height: 2),
                            Text('App Version: $_appVersion',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurface
                                        .withOpacity(0.6))),
                            Text('Developed by: $_developer',
                                style: TextStyle(
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurface
                                        .withOpacity(0.6))),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(_appDescription,
                      style:
                          const TextStyle(fontSize: 13, height: 1.5)),
                ],
              ),
            ),
          ),

          const SizedBox(height: 32),
          Center(
            child: Column(
              children: [
                Text(
                  '© 2025 $_developer',
                  style: TextStyle(
                      fontSize: 11,
                      color:
                          theme.colorScheme.onSurface.withOpacity(0.4)),
                ),
                const SizedBox(height: 4),
                Text(
                  'Made with ❤️ for the tutoring community',
                  style: TextStyle(
                      fontSize: 11,
                      color:
                          theme.colorScheme.onSurface.withOpacity(0.4)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final ThemeData theme;
  const _SectionHeader({required this.title, required this.theme});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        title.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: 1.3,
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}

class _HowToItem extends StatelessWidget {
  final int number;
  final IconData icon;
  final String title;
  final String description;

  const _HowToItem({
    required this.number,
    required this.icon,
    required this.title,
    required this.description,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: theme.colorScheme.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(description,
                  style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color:
                          theme.colorScheme.onSurface.withOpacity(0.7))),
            ],
          ),
        ),
      ],
    );
  }
}
