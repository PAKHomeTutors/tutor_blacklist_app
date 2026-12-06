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
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () =>
                context.read<PersonProvider>().loadAllPersons(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => context.read<PersonProvider>().loadAllPersons(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
          children: [
            // ----- Greeting -----
            Text(
              'Welcome back',
              style: TextStyle(
                fontSize: 13,
                color: theme.colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Blacklist Overview',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 20),

            // ----- Stat cards grid -----
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    label: 'Total Records',
                    count: provider.totalCount,
                    icon: Icons.folder_shared_rounded,
                    gradient: [
                      AppColors.primary,
                      AppColors.primaryLight,
                    ],
                    onTap: () => _openFiltered(FilterStatus.all),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    label: 'Blacklisted',
                    count: provider.blacklistedCount,
                    icon: Icons.block_rounded,
                    gradient: [
                      AppColors.blacklisted,
                      const Color(0xFFB91C1C),
                    ],
                    onTap: () =>
                        _openFiltered(FilterStatus.blacklisted),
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
                    gradient: [
                      AppColors.greylisted,
                      const Color(0xFFD97706),
                    ],
                    onTap: () =>
                        _openFiltered(FilterStatus.greylisted),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    label: 'Greenlisted',
                    count: provider.greenlistedCount,
                    icon: Icons.verified_rounded,
                    gradient: [
                      AppColors.greenlisted,
                      const Color(0xFF059669),
                    ],
                    onTap: () =>
                        _openFiltered(FilterStatus.greenlisted),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),

            // ----- Recent additions header -----
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Recent Additions',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                if (provider.isLoading)
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else
                  Text(
                    'Last 5 records',
                    style: TextStyle(
                      fontSize: 11,
                      color:
                          theme.colorScheme.onSurface.withOpacity(0.55),
                    ),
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
// Premium gradient stat card
// -----------------------------------------------------------------------------
class _StatCard extends StatelessWidget {
  final String label;
  final int count;
  final IconData icon;
  final List<Color> gradient;
  final VoidCallback onTap;

  const _StatCard({
    required this.label,
    required this.count,
    required this.icon,
    required this.gradient,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(18),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              colors: gradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: gradient.first.withOpacity(0.25),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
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
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(icon, color: Colors.white, size: 20),
                    ),
                    const Spacer(),
                    Icon(Icons.arrow_outward_rounded,
                        size: 16,
                        color: Colors.white.withOpacity(0.7)),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  '$count',
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Recent tile
// -----------------------------------------------------------------------------
class _RecentTile extends StatelessWidget {
  final PersonModel person;
  const _RecentTile({required this.person});

  @override
  Widget build(BuildContext context) {
    final color = StatusBadge.colorFor(person.overallStatus);
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => PersonDetailScreen(personId: person.id!),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Text(
                    person.fullName.isNotEmpty
                        ? person.fullName[0].toUpperCase()
                        : '?',
                    style: TextStyle(
                      color: color,
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person.fullName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    _PrimaryPhoneLine(personId: person.id!),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusBadge(status: person.overallStatus),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right,
                  size: 18,
                  color: theme.colorScheme.onSurface.withOpacity(0.4)),
            ],
          ),
        ),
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
        return Text(
          text,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
          ),
        );
      },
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
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
        ],
      ),
    );
  }
}
