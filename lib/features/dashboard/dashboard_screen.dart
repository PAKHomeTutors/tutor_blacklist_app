import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/person_model.dart';
import '../../providers/person_provider.dart';
import '../../widgets/status_badge.dart';
import '../filtered_list/filtered_list_screen.dart';
import '../person_detail/person_detail_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<PersonProvider>().loadAllPersons();
    });
  }

  void _openFiltered(FilterStatus filter) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FilteredListScreen(filter: filter),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PersonProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<PersonProvider>().loadAllPersons(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => context.read<PersonProvider>().loadAllPersons(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    label: 'Total Records',
                    count: provider.totalCount,
                    icon: Icons.folder_shared,
                    color: AppColors.primaryBlue,
                    onTap: () => _openFiltered(FilterStatus.all),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    label: 'Blacklisted',
                    count: provider.blacklistedCount,
                    icon: Icons.block,
                    color: AppColors.blacklisted,
                    onTap: () => _openFiltered(FilterStatus.blacklisted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    label: 'Greylisted',
                    count: provider.greylistedCount,
                    icon: Icons.warning_amber_rounded,
                    color: AppColors.greylisted,
                    onTap: () => _openFiltered(FilterStatus.greylisted),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    label: 'Greenlisted',
                    count: provider.greenlistedCount,
                    icon: Icons.verified,
                    color: AppColors.greenlisted,
                    onTap: () => _openFiltered(FilterStatus.greenlisted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Recent Additions',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700)),
                if (provider.isLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (provider.recentPersons.isEmpty)
              const _EmptyState(
                icon: Icons.person_search_outlined,
                message:
                    'No records yet.\nAdd your first entry from the + tab.',
              )
            else
              ...provider.recentPersons.map(
                (p) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _RecentTile(person: p),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Recent tile — tappable → PersonDetailScreen
// -----------------------------------------------------------------------------
class _RecentTile extends StatelessWidget {
  final PersonModel person;
  const _RecentTile({required this.person});

  @override
  Widget build(BuildContext context) {
    final color = StatusBadge.colorFor(person.overallStatus);
    return Card(
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: color.withOpacity(0.15),
          child: Icon(Icons.person, color: color),
        ),
        title: Text(person.fullName,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: _PrimaryPhoneLine(personId: person.id!),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            StatusBadge(status: person.overallStatus),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, size: 18, color: Colors.grey),
          ],
        ),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => PersonDetailScreen(personId: person.id!),
            ),
          );
        },
      ),
    );
  }
}

class _PrimaryPhoneLine extends StatelessWidget {
  final int personId;
  const _PrimaryPhoneLine({required this.personId});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: context.read<PersonProvider>().getPrimaryPhone(personId),
      builder: (context, snap) {
        final text = (snap.hasData && snap.data!.isNotEmpty)
            ? snap.data!
            : 'No phone on file';
        return Text(text, style: const TextStyle(fontSize: 12));
      },
    );
  }
}

// -----------------------------------------------------------------------------
// Stat card — now tappable
// -----------------------------------------------------------------------------
class _StatCard extends StatelessWidget {
  final String label;
  final int count;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _StatCard({
    required this.label,
    required this.count,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withOpacity(0.08),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withOpacity(0.25)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, color: color, size: 22),
                  const Spacer(),
                  Icon(Icons.chevron_right,
                      size: 18, color: color.withOpacity(0.6)),
                ],
              ),
              const SizedBox(height: 12),
              Text('$count',
                  style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: color)),
              const SizedBox(height: 4),
              Text(label,
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: color.withOpacity(0.9))),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  const _EmptyState({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
      alignment: Alignment.center,
      child: Column(
        children: [
          Icon(icon, size: 48, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(message,
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
        ],
      ),
    );
  }
}
