import 'package:material_ui/material_ui.dart';
import 'package:spendtrack/models/category.dart';
import 'package:spendtrack/services/category_icons.dart';
import 'package:spendtrack/theme/app_tokens.dart';

class CategorySheetResult {
  const CategorySheetResult({
    required this.name,
    required this.iconKey,
    required this.colorValue,
    this.deleted = false,
  });

  final String name;
  final String iconKey;
  final int colorValue;
  final bool deleted;
}

class CategorySheet extends StatefulWidget {
  const CategorySheet({
    super.key,
    this.existing,
    required this.canDelete,
  });

  final SpendCategory? existing;
  final bool canDelete;

  static Future<CategorySheetResult?> show(
    BuildContext context, {
    SpendCategory? existing,
    required bool canDelete,
  }) {
    return showModalBottomSheet<CategorySheetResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => CategorySheet(
        existing: existing,
        canDelete: canDelete,
      ),
    );
  }

  @override
  State<CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<CategorySheet> {
  late final TextEditingController _nameController;
  late String _selectedIconKey;
  late int _selectedColorValue;
  String? _nameError;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _selectedIconKey = widget.existing?.iconKey ?? 'shopping_bag';
    _selectedColorValue = widget.existing?.colorValue ??
        AppPalette.categoryColorValues.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Enter a category name');
      return;
    }
    Navigator.of(context).pop(
      CategorySheetResult(
        name: name,
        iconKey: _selectedIconKey,
        colorValue: _selectedColorValue,
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        return AlertDialog(
          title: Text('Delete "${widget.existing!.name}"?'),
          content: const Text(
            'Any expenses in this category will be moved to Other so your totals stay accurate.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: theme.colorScheme.error,
                foregroundColor: theme.colorScheme.onError,
                minimumSize: const Size(0, 44),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      Navigator.of(context).pop(
        CategorySheetResult(
          name: widget.existing!.name,
          iconKey: _selectedIconKey,
          colorValue: _selectedColorValue,
          deleted: true,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.stColors;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.lg,
        AppSpacing.xl,
        AppSpacing.xl + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.border,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _isEditing ? 'Edit category' : 'Add category',
                    style: theme.textTheme.headlineSmall,
                  ),
                ),
                if (_isEditing && widget.canDelete)
                  IconButton(
                    tooltip: 'Delete category',
                    onPressed: _confirmDelete,
                    icon: Icon(
                      Icons.delete_outline,
                      color: theme.colorScheme.error,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              maxLength: 24,
              decoration: InputDecoration(
                labelText: 'Category name',
                hintText: 'For example: Groceries',
                errorText: _nameError,
                counterText: '',
              ),
              onChanged: (_) {
                if (_nameError != null) {
                  setState(() => _nameError = null);
                }
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Color', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              children: AppPalette.categoryColorValues.map((colorVal) {
                final selected = colorVal == _selectedColorValue;
                return InkWell(
                  onTap: () => setState(() => _selectedColorValue = colorVal),
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Color(colorVal),
                      shape: BoxShape.circle,
                      border: selected
                          ? Border.all(
                              color: theme.colorScheme.onSurface,
                              width: 2.5,
                            )
                          : null,
                    ),
                    child: selected
                        ? const Icon(
                            Icons.check,
                            color: Colors.white,
                            size: 20,
                          )
                        : null,
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.lg),
            Text('Icon', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: kCategoryIcons.entries.map((entry) {
                final selected = entry.key == _selectedIconKey;
                final activeColor = Color(_selectedColorValue);
                return InkWell(
                  onTap: () => setState(() => _selectedIconKey = entry.key),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: selected
                          ? activeColor.withValues(alpha: 0.16)
                          : colors.surfaceTonal,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(
                        color: selected ? activeColor : colors.border,
                        width: selected ? 1.8 : 1,
                      ),
                    ),
                    child: Icon(
                      entry.value,
                      size: 22,
                      color: selected
                          ? activeColor
                          : theme.colorScheme.onSurface,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: AppSpacing.xxl),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _submit,
                child: Text(_isEditing ? 'Save changes' : 'Add category'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
