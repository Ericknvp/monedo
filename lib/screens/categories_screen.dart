import '../widgets/organizer_filters.dart';
import '../widgets/app_toast.dart';
import '../utils/modal_motion.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/category.dart';
import '../services/category_service.dart';
import '../services/category_color_service.dart';
import '../services/category_visibility_service.dart';
import '../theme/app_theme.dart';
import '../utils/category_icons.dart';
import '../utils/category_colors.dart';
import '../utils/category_visibility.dart';
import '../widgets/undo_toast.dart';
import '../widgets/icon_picker.dart';
import '../widgets/category_color_picker.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/app_text_field.dart';
import '../widgets/form_kit.dart';

/// Abre la hoja para crear (o editar, si se pasa [existing]) una categoría
/// propia. Devuelve el nombre de la categoría creada/editada (para poder
/// seleccionarla al instante donde se llamó), o null si se canceló. Ventana
/// modal centrada en escritorio, hoja inferior en móvil — mismo patrón
/// responsivo que add_transaction_screen.dart.
Future<String?> showAddCategorySheet(
  BuildContext context, {
  required String userId,
  required Set<String> existingNames,
  CategoryModel? existing,
}) {
  final isDesktop = MediaQuery.of(context).size.width >= 900;

  if (isDesktop) {
    return showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withOpacity(0.55),
      transitionDuration: dialogDuration(context),
      pageBuilder: (_, __, ___) => _AddCategorySheet(
        userId: userId,
        existingNames: existingNames,
        categoryService: CategoryService(),
        existing: existing,
        isDialog: true,
      ),
      transitionBuilder: revealDialog,
    );
  }

  return showModalBottomSheet<String>(
    context: context,
    sheetAnimationStyle: modalMotion(context, sheet: true),
    useSafeArea: true,
    backgroundColor: AppTheme.surfaceContainerLowest,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _AddCategorySheet(
      userId: userId,
      existingNames: existingNames,
      categoryService: CategoryService(),
      existing: existing,
    ),
  );
}

/// Abre "Mis categorías": como una ventana modal centrada (con fondo
/// oscurecido) en escritorio, o a pantalla completa en móvil.
Future<void> openCategoriesScreen(BuildContext context) {
  final isDesktop = MediaQuery.of(context).size.width >= 900;

  if (isDesktop) {
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withOpacity(0.55),
      transitionDuration: dialogDuration(context),
      pageBuilder: (_, __, ___) => const CategoriesScreen(isDialog: true),
      transitionBuilder: revealDialog,
    );
  }

  return Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const CategoriesScreen()),
  );
}

class CategoriesScreen extends StatefulWidget {
  final bool isDialog;
  // Incrustada como sección propia del menú lateral de escritorio: sin
  // AppBar ni botón de volver (el encabezado ya lo pone el panel principal).
  final bool embedded;

  const CategoriesScreen({
    super.key,
    this.isDialog = false,
    this.embedded = false,
  });

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  final _categoryService = CategoryService();
  final _visibilityService = CategoryVisibilityService();

  late final _records = _categoryService.getCategories(_userId);
  String get _userId => FirebaseAuth.instance.currentUser?.uid ?? '';

  Future<void> _confirmDelete(CategoryModel category) async {
    bool moveHistory = false;
    final uid = _userId;
    final confirm = await showDialog<bool>(
      context: context,
      animationStyle: modalMotion(context),
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('¿Eliminar categoría?',
            style: GoogleFonts.plusJakartaSans(
                color: AppTheme.primary, fontWeight: FontWeight.w700)),
        scrollable: true,
        content: StatefulBuilder(
            builder: (_, refresh) =>
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(
                      'Las recurrencias y el presupuesto de “${category.name}” pasarán a Otros.'),
                  CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Mover también el historial a Otros'),
                      value: moveHistory,
                      onChanged: (v) =>
                          refresh(() => moveHistory = v ?? false)),
                ])),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar',
                style: TextStyle(color: AppTheme.onSurfaceVariant)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.dangerFixed,
              shape: const StadiumBorder(),
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      showUndoToast(
        context,
        message: 'Eliminando "${category.name}"',
        onConfirmed: () => _categoryService.deleteCategory(
          id: category.id,
          name: category.name,
          moveHistory: moveHistory,
          userId: uid,
        ),
      );
    }
  }

  void _openAddCategory(List<CategoryModel> existing) {
    showAddCategorySheet(
      context,
      userId: _userId,
      existingNames: {
        ...kDefaultCategoryIcons.keys,
        ...existing.map((c) => c.name),
      },
    );
  }

  void _openEditCategory(CategoryModel category, List<CategoryModel> existing) {
    showAddCategorySheet(
      context,
      userId: _userId,
      existingNames: {
        ...kDefaultCategoryIcons.keys,
        ...existing.map((c) => c.name),
      },
      existing: category,
    );
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.watch(context);
    if (widget.isDialog) return _buildDialog();
    if (widget.embedded) return _buildBody();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceContainerLowest,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: AppTheme.primary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Mis categorías',
          style: GoogleFonts.plusJakartaSans(
            color: AppTheme.primary,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  /// Ventana modal centrada (escritorio).
  Widget _buildDialog() {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640, maxHeight: 720),
          child: Material(
            color: AppTheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(28),
            clipBehavior: Clip.antiAlias,
            elevation: 24,
            shadowColor: Colors.black.withOpacity(0.4),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 24, 20, 4),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppTheme.secondary.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(Icons.category_outlined,
                            color: AppTheme.secondary, size: 20),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          'Mis categorías',
                          style: GoogleFonts.plusJakartaSans(
                            color: AppTheme.primary,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded,
                            color: AppTheme.onSurfaceVariant),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                ),
                Expanded(child: _buildBody(isDialog: true)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody({bool isDialog = false}) {
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return StreamBuilder<List<CategoryModel>>(
      stream: _records,
      builder: (context, snap) {
        if (snap.hasError)
          return const NoMatches('No se pudieron cargar las categorías.');
        if (!snap.hasData)
          return const Center(child: CircularProgressIndicator());
        final custom = snap.data!;
        final content = SingleChildScrollView(
            padding: EdgeInsets.all(isDialog ? 24 : 18),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                      onPressed: () => _openAddCategory(custom),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Nueva categoría')),
                  const SizedBox(height: 14),
                  Text(
                      'Toca el icono para cambiar su color. Ocultar una categoría conserva su historial.',
                      style: TextStyle(
                          color: AppTheme.onSurfaceVariant, height: 1.45)),
                  const SizedBox(height: 18),
                  ValueListenableBuilder<Set<String>>(
                      valueListenable: CategoryVisibilityRegistry.disabled,
                      builder: (context, hidden, _) => OrganizerFilters(
                          hint: 'Buscar categoría',
                          options: const ['Visibles', 'Propias', 'Ocultas'],
                          results: (index, q) {
                            final mine = custom.where((c) =>
                                index != 2 && searchKey(c.name).contains(q));
                            final defaults = kDefaultCategoryIcons.entries
                                .where((e) =>
                                    index != 1 &&
                                    hidden.contains(e.key) == (index == 2) &&
                                    searchKey(e.key).contains(q));
                            if (mine.isEmpty && defaults.isEmpty)
                              return NoMatches(q.isNotEmpty
                                  ? 'No hay coincidencias.'
                                  : index == 2
                                      ? 'No hay categorías ocultas.'
                                      : 'Crea tu primera categoría con el botón superior.');
                            Widget heading(String name, int count) => Padding(
                                padding:
                                    const EdgeInsets.only(top: 6, bottom: 12),
                                child: Text('$name  ·  $count',
                                    style: GoogleFonts.plusJakartaSans(
                                        color: AppTheme.primary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16)));
                            return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (mine.isNotEmpty)
                                    heading('Mis categorías', mine.length),
                                  for (final c in mine)
                                    FadeSlideIn(
                                        key: ValueKey(c.id),
                                        child: _CategoryTile(
                                            icon: c.icon,
                                            name: c.name,
                                            userId: _userId,
                                            onEdit: () =>
                                                _openEditCategory(c, custom),
                                            onDelete: () => _confirmDelete(c))),
                                  if (defaults.isNotEmpty)
                                    heading(
                                        index == 2
                                            ? 'Ocultas'
                                            : 'Predeterminadas',
                                        defaults.length),
                                  for (final e in defaults)
                                    FadeSlideIn(
                                        key: ValueKey('default-' + e.key),
                                        child: _CategoryTile(
                                            icon: e.value,
                                            name: e.key,
                                            userId: _userId,
                                            isDefault: true,
                                            disabled: hidden.contains(e.key),
                                            onToggle: (v) async {
                                              try {
                                                await _visibilityService
                                                    .setDisabled(
                                                        userId: _userId,
                                                        category: e.key,
                                                        disabled: v);
                                              } catch (_) {
                                                if (context.mounted)
                                                  showAppToast(context,
                                                      message:
                                                          'No se pudo actualizar la visibilidad.');
                                              }
                                            })),
                                ]);
                          })),
                ]));
        if (isDialog) return content;
        return Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: isDesktop ? 640 : 700),
            child: content,
          ),
        );
      },
    );
  }
}

/// Fila de categoría con el mismo lenguaje de hover/tap que
/// [TransactionTile]: reposo en `surfaceContainerLow`, borde + sombra sutil
/// al pasar el mouse, y (para categorías propias) toda la fila abre editar.
class _CategoryTile extends StatefulWidget {
  final IconData icon;
  final String name;
  final String userId;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool isDefault;
  final bool disabled;
  final ValueChanged<bool>? onToggle;

  const _CategoryTile({
    required this.icon,
    required this.name,
    required this.userId,
    this.onEdit,
    this.onDelete,
    this.isDefault = false,
    this.disabled = false,
    this.onToggle,
  });

  @override
  State<_CategoryTile> createState() => _CategoryTileState();
}

class _CategoryTileState extends State<_CategoryTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    AppTheme.watch(context);
    return Opacity(
      opacity: widget.disabled ? 0.85 : 1,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: _hovered
                ? AppTheme.surfaceContainerLowest
                : AppTheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color:
                  _hovered ? AppTheme.outlineVariant : AppTheme.surfaceVariant,
            ),
            boxShadow: _hovered
                ? [
                    BoxShadow(
                      color: AppTheme.primary.withOpacity(0.08),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    )
                  ]
                : [],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: widget.isDefault
                  ? () => widget.onToggle?.call(!widget.disabled)
                  : widget.onEdit,
              borderRadius: BorderRadius.circular(16),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    ValueListenableBuilder<Map<String, Color>>(
                      valueListenable: CategoryColorRegistry.customColors,
                      builder: (context, _, __) {
                        final color = CategoryColors.forCategory(widget.name);
                        return Tooltip(
                          message: 'Cambiar color',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => showCategoryColorPicker(
                              context,
                              userId: widget.userId,
                              category: widget.name,
                            ),
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(widget.icon, color: color, size: 20),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        widget.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.beVietnamPro(
                          color: AppTheme.primary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (widget.isDefault)
                      Switch(
                        value: !widget.disabled,
                        activeThumbColor: AppTheme.secondary,
                        onChanged: widget.onToggle == null
                            ? null
                            : (v) => widget.onToggle!(!v),
                      )
                    else ...[
                      if (widget.onEdit != null)
                        IconButton(
                          tooltip: "Editar categoría",
                          icon: Icon(Icons.edit_outlined,
                              color: AppTheme.onSurfaceVariant, size: 20),
                          onPressed: widget.onEdit,
                        ),
                      if (widget.onDelete != null)
                        IconButton(
                          tooltip: "Eliminar categoría",
                          icon: Icon(Icons.delete_outline_rounded,
                              color: AppTheme.errorRed, size: 20),
                          onPressed: widget.onDelete,
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AddCategorySheet extends StatefulWidget {
  final String userId;
  final Set<String> existingNames;
  final CategoryService categoryService;
  final CategoryModel? existing;
  final bool isDialog;

  const _AddCategorySheet({
    required this.userId,
    required this.existingNames,
    required this.categoryService,
    this.existing,
    this.isDialog = false,
  });

  @override
  State<_AddCategorySheet> createState() => _AddCategorySheetState();
}

class _AddCategorySheetState extends State<_AddCategorySheet> {
  final _colorService = CategoryColorService();
  final _nameCtrl = TextEditingController();
  IconData? _selectedIcon;
  Color? _selectedColor;
  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _nameCtrl.text = e.name;
      _selectedIcon = e.icon;
      _selectedColor = CategoryColorRegistry.customColors.value[e.name];
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickIcon() async {
    final icon = await showIconPicker(context, selected: _selectedIcon);
    if (icon != null) setState(() => _selectedIcon = icon);
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Ponle un nombre a la categoría');
      return;
    }
    final renamed = !_isEditing ||
        name.toLowerCase() != widget.existing!.name.toLowerCase();
    if (renamed &&
        widget.existingNames
            .any((e) => e.toLowerCase() == name.toLowerCase())) {
      setState(() => _error = 'Ya existe una categoría con ese nombre');
      return;
    }
    if (_selectedIcon == null) {
      setState(() => _error = 'Elige un ícono para la categoría');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_isEditing) {
        await widget.categoryService.updateCategory(
          id: widget.existing!.id,
          userId: widget.userId,
          oldName: widget.existing!.name,
          newName: name,
          iconCodePoint: _selectedIcon!.codePoint,
        );
      } else {
        await widget.categoryService.addCategory(
          userId: widget.userId,
          name: name,
          iconCodePoint: _selectedIcon!.codePoint,
        );
      }
      if (_selectedColor != null) {
        try {
          await _colorService.setColor(
            userId: widget.userId,
            category: name,
            color: _selectedColor!,
          );
        } catch (_) {
          if (mounted)
            showAppToast(context,
                message:
                    'Categoría guardada. Toca su icono para volver a elegir el color.');
        }
      }
      if (mounted) Navigator.pop(context, name);
    } catch (_) {
      if (mounted)
        setState(() {
          _saving = false;
          _error = "Revisa la categoría. No se pudo completar el guardado.";
        });
    }
  }

  Widget _buildFields({bool dense = false}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Builder(builder: (context) {
          final previewColor = _selectedColor ??
              (_nameCtrl.text.trim().isEmpty
                  ? AppTheme.secondary
                  : CategoryColors.forCategory(_nameCtrl.text.trim()));
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _pickIcon,
                child: Container(
                  width: dense ? 56 : 64,
                  height: dense ? 56 : 64,
                  decoration: BoxDecoration(
                    color: previewColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.outlineVariant),
                  ),
                  child: _selectedIcon == null
                      ? Icon(Icons.add_photo_alternate_outlined,
                          color: AppTheme.onSurfaceVariant)
                      : Icon(_selectedIcon, color: previewColor, size: 28),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: AppTextField(
                  controller: _nameCtrl,
                  label: 'Nombre de la categoría',
                  icon: Icons.label_outline_rounded,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => setState(() {}),
                  dense: dense,
                ),
              ),
            ],
          );
        }),
        const SizedBox(height: 20),
        FormFieldLabel('Color', dense: dense),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: CategoryColors.swatches.map((color) {
            final isSelected = _selectedColor?.value == color.value;
            return InkWell(
              borderRadius: BorderRadius.circular(100),
              onTap: () => setState(() => _selectedColor = color),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected ? AppTheme.primary : Colors.transparent,
                    width: 2.5,
                  ),
                ),
                child: isSelected
                    ? const Icon(Icons.check_rounded,
                        color: Colors.white, size: 16)
                    : null,
              ),
            );
          }).toList(),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!,
              style: GoogleFonts.beVietnamPro(
                  color: AppTheme.errorRed, fontSize: 13)),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    AppTheme.watch(context);
    return widget.isDialog ? _buildDialog() : _buildBottomSheet();
  }

  Widget _buildBottomSheet() {
    return Padding(
      padding: EdgeInsets.only(
        left: 28,
        right: 28,
        top: 28,
        bottom: MediaQuery.of(context).viewInsets.bottom + 28,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              _isEditing ? 'Editar categoría' : 'Nueva categoría',
              style: GoogleFonts.plusJakartaSans(
                color: AppTheme.primary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 24),
            _buildFields(),
            const SizedBox(height: 28),
            FullWidthPrimaryButton(
              label: _isEditing ? 'Guardar cambios' : 'Crear categoría',
              isLoading: _saving,
              onTap: _save,
            ),
          ],
        ),
      ),
    );
  }

  /// Ventana modal centrada (escritorio) — mismo patrón que
  /// add_transaction_screen.dart's `_buildDialog`.
  Widget _buildDialog() {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 680),
          child: Material(
            color: AppTheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(28),
            clipBehavior: Clip.antiAlias,
            elevation: 24,
            shadowColor: Colors.black.withOpacity(0.4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(32, 26, 32, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppTheme.secondary.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                _isEditing
                                    ? Icons.edit_rounded
                                    : Icons.category_outlined,
                                color: AppTheme.secondary,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _isEditing
                                        ? 'Editar categoría'
                                        : 'Nueva categoría',
                                    style: GoogleFonts.plusJakartaSans(
                                      color: AppTheme.primary,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Elige un nombre, ícono y color',
                                    style: GoogleFonts.beVietnamPro(
                                        color: AppTheme.onSurfaceVariant,
                                        fontSize: 12.5),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: Icon(Icons.close_rounded,
                                  color: AppTheme.onSurfaceVariant),
                              onPressed: () => Navigator.pop(context),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),
                        _buildFields(dense: true),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(32, 0, 32, 22),
                  child: Row(
                    children: [
                      const Spacer(),
                      FloatingPillButton(
                        color: AppTheme.secondary,
                        width: 200,
                        onTap: _saving ? null : _save,
                        child: _saving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2.4),
                              )
                            : Text(
                                _isEditing
                                    ? 'Guardar cambios'
                                    : 'Crear categoría',
                                style: GoogleFonts.plusJakartaSans(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                      ),
                    ],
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
