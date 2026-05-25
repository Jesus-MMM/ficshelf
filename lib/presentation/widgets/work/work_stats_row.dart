import 'package:flutter/material.dart';
import '../../../core/utils/text_utils.dart';
import '../../../core/theme/colors.dart';

class WorkStatsRow extends StatelessWidget {
  final dynamic work;

  const WorkStatsRow({super.key, required this.work});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _StatItem(
            icon: Icons.description,
            label: 'Chapters',
            value: '${work.nchapters ?? 1}${work.expectedChapters != null ? '/${work.expectedChapters}' : ''}',
          ),
          _StatItem(
            icon: Icons.book,
            label: 'Words',
            value: TextUtils.formatWordCount(work.words ?? 0),
          ),
          _StatItem(
            icon: Icons.favorite,
            label: 'Kudos',
            value: TextUtils.formatNumber(work.kudos ?? 0),
          ),
          _StatItem(
            icon: Icons.visibility,
            label: 'Hits',
            value: TextUtils.formatNumber(work.hits ?? 0),
          ),
          _StatItem(
            icon: Icons.comment,
            label: 'Comments',
            value: TextUtils.formatNumber(work.comments ?? 0),
          ),
          _StatItem(
            icon: Icons.bookmark,
            label: 'Bookmarks',
            value: TextUtils.formatNumber(work.bookmarks ?? 0),
          ),
        ],
      ),
    );
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatItem({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: AppColors.primary),
        const SizedBox(height: 4),
        Text(value, style: Theme.of(context).textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w600,
          fontSize: 14,
        )),
        Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 10)),
      ],
    );
  }
}
