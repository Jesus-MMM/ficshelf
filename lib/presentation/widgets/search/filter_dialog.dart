import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class FilterDialog extends ConsumerStatefulWidget {
  const FilterDialog({super.key});

  @override
  ConsumerState<FilterDialog> createState() => _FilterDialogState();
}

class _FilterDialogState extends ConsumerState<FilterDialog> {
  int? _rating;
  String _completionStatus = 'all';
  String _sortBy = 'kudos';
  String _sortOrder = 'desc';
  final _minWordsCtrl = TextEditingController();
  final _maxWordsCtrl = TextEditingController();

  @override
  void dispose() {
    _minWordsCtrl.dispose();
    _maxWordsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Search Filters', style: Theme.of(context).textTheme.titleLarge),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Rating', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  _FilterChip('Any', _rating == null, () => setState(() => _rating = null)),
                  _FilterChip('General', _rating == 1, () => setState(() => _rating = 1)),
                  _FilterChip('Teen', _rating == 2, () => setState(() => _rating = 2)),
                  _FilterChip('Mature', _rating == 3, () => setState(() => _rating = 3)),
                  _FilterChip('Explicit', _rating == 4, () => setState(() => _rating = 4)),
                ],
              ),
              const SizedBox(height: 16),
              Text('Completion Status', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  _FilterChip('All', _completionStatus == 'all', () => setState(() => _completionStatus = 'all')),
                  _FilterChip('Complete', _completionStatus == 'complete', () => setState(() => _completionStatus = 'complete')),
                  _FilterChip('In Progress', _completionStatus == 'incomplete', () => setState(() => _completionStatus = 'incomplete')),
                ],
              ),
              const SizedBox(height: 16),
              Text('Word Count', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _minWordsCtrl,
                      decoration: InputDecoration(
                        labelText: 'Min',
                        filled: true,
                        fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text('to', style: Theme.of(context).textTheme.bodyMedium),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _maxWordsCtrl,
                      decoration: InputDecoration(
                        labelText: 'Max',
                        filled: true,
                        fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Sort By', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _sortBy,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                items: const [
                  DropdownMenuItem(value: 'kudos', child: Text('Kudos')),
                  DropdownMenuItem(value: 'hits', child: Text('Hits')),
                  DropdownMenuItem(value: 'comments', child: Text('Comments')),
                  DropdownMenuItem(value: 'bookmarks', child: Text('Bookmarks')),
                  DropdownMenuItem(value: 'word_count', child: Text('Word Count')),
                  DropdownMenuItem(value: 'date_updated', child: Text('Date Updated')),
                  DropdownMenuItem(value: 'date_posted', child: Text('Date Posted')),
                  DropdownMenuItem(value: 'author', child: Text('Author')),
                  DropdownMenuItem(value: 'title', child: Text('Title')),
                ],
                onChanged: (v) => setState(() => _sortBy = v ?? 'kudos'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _sortOrder,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
                items: const [
                  DropdownMenuItem(value: 'desc', child: Text('Descending')),
                  DropdownMenuItem(value: 'asc', child: Text('Ascending')),
                ],
                onChanged: (v) => setState(() => _sortOrder = v ?? 'desc'),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    Navigator.pop(context);
                  },
                  child: const Text('Apply Filters'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip(this.label, this.selected, this.onTap);

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    );
  }
}
