import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/person_model.dart';
import '../../providers/person_provider.dart';
import '../../widgets/status_badge.dart';
import '../person_detail/person_detail_screen.dart';

enum FilterStatus { all, blacklisted, greylisted, greenlisted }

extension FilterStatusX on FilterStatus {
  String get title => switch (this) {
        FilterStatus.all => 'All Records',
        FilterStatus.blacklisted => 'Blacklisted',
        FilterStatus.greylisted => 'Greylisted',
        FilterStatus.greenlisted => 'Greenlisted',
      };

  Color get color => switch (this) {
        FilterStatus.all => AppColors.primary,
        FilterStatus.blacklisted => AppColors.blacklisted,
        FilterStatus.greylisted => AppColors.greylisted,
        FilterStatus.greenlisted => AppColors.greenlisted,
      };

  IconData get icon => switch (this) {
        FilterStatus.all => Icons.folder_shared_rounded,
        FilterStatus.blacklisted => Icons.block_rounded,
        FilterStatus.greylisted => Icons.warning_amber_rounded,
        FilterStatus.greenlisted => Icons.verified_rounded,
      };

  bool matches(PersonModel p) => switch (this) {
        FilterStatus.all => true,
        FilterStatus.blacklisted => p.overallStatus == 'Blacklisted',
        FilterStatus.greylisted => p.overallStatus == 'Greylisted',
        FilterStatus.greenlisted => p.overallStatus == 'Greenlisted',
      };
}

class FilteredListScreen extends StatelessWidget {
  final FilterStatus filter;
  const FilteredListScreen({super.key, required this.filter});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PersonProvider>();
    final theme = Theme.of(context);
    final items = provider.persons.where(filter.matches).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(filter.title),
        backgroundColor: filter.color,
      ),
      body: items.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: filter.color.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(filter.icon,
                          size: 48, color: filter.color),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No ${filter.title.toLowerCase()} records yet.',
                      style: TextStyle(
                        color: theme.colorScheme.onSurface
                            .withOpacity(0.7),
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final p = items[i];
                final statusColor = StatusBadge.colorFor(p.overallStatus);
                return Card(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            PersonDetailScreen(personId: p.id!),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Text(
                                p.fullName.isNotEmpty
                                    ? p.fullName[0].toUpperCase()
                                    : '?',
                                style: TextStyle(
                                  color: statusColor,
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
                                  p.fullName.isEmpty
                                      ? 'Unnamed Record'
                                      : p.fullName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    _miniChip(p.role,
                                        theme.colorScheme.primary),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        p.cnic ?? '—',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: theme.colorScheme.onSurface
                                              .withOpacity(0.6),
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          StatusBadge(status: p.overallStatus),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _miniChip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
