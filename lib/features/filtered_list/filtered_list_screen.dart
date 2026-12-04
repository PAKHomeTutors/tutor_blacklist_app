import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/person_model.dart';
import '../../providers/person_provider.dart';
import '../../widgets/status_badge.dart';
import '../person_detail/person_detail_screen.dart';

/// Filter type for the list.
enum FilterStatus { all, blacklisted, greylisted, greenlisted }

extension FilterStatusX on FilterStatus {
  String get title => switch (this) {
        FilterStatus.all => 'All Records',
        FilterStatus.blacklisted => 'Blacklisted',
        FilterStatus.greylisted => 'Greylisted',
        FilterStatus.greenlisted => 'Greenlisted',
      };

  Color get color => switch (this) {
        FilterStatus.all => AppColors.primaryBlue,
        FilterStatus.blacklisted => AppColors.blacklisted,
        FilterStatus.greylisted => AppColors.greylisted,
        FilterStatus.greenlisted => AppColors.greenlisted,
      };

  bool matches(PersonModel p) {
    switch (this) {
      case FilterStatus.all:
        return true;
      case FilterStatus.blacklisted:
        return p.overallStatus == 'Blacklisted';
      case FilterStatus.greylisted:
        return p.overallStatus == 'Greylisted';
      case FilterStatus.greenlisted:
        return p.overallStatus == 'Greenlisted';
    }
  }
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.inbox_outlined,
                      size: 56, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  Text(
                    'No ${filter.title.toLowerCase()} records yet.',
                    style: TextStyle(
                        color: Colors.grey.shade600, fontSize: 13),
                  ),
                ],
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final p = items[i];
                return Card(
                  child: ListTile(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            PersonDetailScreen(personId: p.id!),
                      ),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 6),
                    leading: CircleAvatar(
                      backgroundColor: StatusBadge.colorFor(p.overallStatus)
                          .withOpacity(0.15),
                      child: Icon(Icons.person,
                          color: StatusBadge.colorFor(p.overallStatus)),
                    ),
                    title: Text(p.fullName,
                        style:
                            const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary
                                  .withOpacity(0.08),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              p.role,
                              style: TextStyle(
                                  fontSize: 11,
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              p.cnic ?? '—',
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    trailing: StatusBadge(status: p.overallStatus),
                  ),
                );
              },
            ),
    );
  }
}
