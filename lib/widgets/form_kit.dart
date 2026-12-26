import '../utils/money.dart';
import 'masked_balance.dart';
import '../utils/modal_motion.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/account.dart';
import '../screens/accounts_screen.dart';
import '../screens/categories_screen.dart';
import '../services/account_service.dart';
import '../theme/app_theme.dart';
import '../utils/account_colors.dart';
import '../utils/category_colors.dart';
import '../utils/category_icons.dart';
import '../utils/category_visibility.dart';
import 'app_text_field.dart';

/// Piezas compartidas del formulario "nuevo estilo" introducido en
/// add_transaction_screen.dart (campo con halo de foco, selector de
/// categoría en grilla, selector de bolsillo, botón píldora flotante), para
/// que el resto de formularios de la app (recurrentes, presupuestos, metas,
/// bolsillos...) usen exactamente los mismos componentes en vez de reinventar
/// cada campo con su propio `TextField`/`DropdownButtonFormField`.

/// Etiqueta pequeña sobre un campo (Be Vietnam Pro, w600, onSurfaceVariant).
class FormFieldLabel extends StatelessWidget {
  const FormFieldLabel(this.text, {super.key, this.dense = false});

  final String text;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: dense ? 6 : 8, left: 2),
      child: Text(
        text,
        style: GoogleFonts.beVietnamPro(
          color: AppTheme.onSurfaceVariant,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Botón tipo píldora con sombra propia, para que "flote" sobre el
/// contenido en vez de aparecer dentro de una barra sólida — usado en el
/// footer de los diálogos de escritorio.
class FloatingPillButton extends StatelessWidget {
  const FloatingPillButton({
    super.key,
    required this.color,
    required this.onTap,
    required this.child,
    this.width,
  });

  final Color color;
  final VoidCallback? onTap;
  final Widget child;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final isDisabled = onTap == null;
    return Container(
      width: width,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(100),
        boxShadow: isDisabled
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
                BoxShadow(
                  color: Colors.black.withOpacity(0.08),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(100),
        child: InkWell(
          borderRadius: BorderRadius.circular(100),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 24),
            child: Center(widthFactor: 1, child: child),
          ),
        ),
      ),
    );
  }
}

/// Botón primario a todo el ancho para el footer fijo de móvil (fuera del
/// scroll), con spinner mientras `isLoading`.
class FullWidthPrimaryButton extends StatelessWidget {
  const FullWidthPrimaryButton({
    super.key,
    required this.label,
    required this.onTap,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: isLoading ? null : onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.successFixed,
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
          padding: const EdgeInsets.symmetric(vertical: 18),
          elevation: 0,
        ),
        child: AnimatedSwitcher(
            duration: Duration(
                milliseconds:
                    MediaQuery.disableAnimationsOf(context) ? 0 : 160),
            child: isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        semanticsLabel: "Guardando", strokeWidth: 2.4),
                  )
                : Text(
                    label,
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 16, fontWeight: FontWeight.w600),
                  )),
      ),
    );
  }
}

/// Texto de acción discreto en rojo (usado para "Eliminar X" bajo el botón
/// primario, tanto en el footer de móvil como en el de escritorio).
class DangerTextAction extends StatelessWidget {
  const DangerTextAction({
    super.key,
    required this.label,
    required this.onTap,
    this.dense = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      icon: Icon(Icons.delete_outline_rounded,
          color: AppTheme.errorRed, size: dense ? 17 : 16),
      label: Text(
        label,
        style: GoogleFonts.beVietnamPro(
          color: AppTheme.errorRed,
          fontWeight: dense ? FontWeight.w700 : FontWeight.w600,
          fontSize: dense ? 13 : 12.5,
        ),
      ),
    );
  }
}

/// Confirmación estándar antes de una acción destructiva (eliminar regla,
/// meta, presupuesto...) — mismo `AlertDialog` en toda la app.
Future<bool> confirmDestructiveAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Eliminar',
}) async {
  final confirm = await showDialog<bool>(
    context: context,
    animationStyle: modalMotion(context),
    builder: (ctx) => AlertDialog(
      backgroundColor: AppTheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(title,
          style: GoogleFonts.plusJakartaSans(
              color: AppTheme.primary, fontWeight: FontWeight.w700)),
      content: Text(
        message,
        style: GoogleFonts.beVietnamPro(color: AppTheme.onSurfaceVariant),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: Text('Cancelar',
              style: TextStyle(color: AppTheme.onSurfaceVariant)),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmLabel,
              style: TextStyle(
                  color: AppTheme.errorRed, fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
  return confirm == true;
}

/// Chip compacto usado dentro del selector de bolsillo (ícono coloreado +
/// nombre), tanto colapsado como dentro de la lista desplegable.
Widget _accountChip(AccountModel account, {bool balance = false}) {
  final color = AccountColors.forAccount(account);
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 20,
        height: 20,
        decoration:
            BoxDecoration(color: color, borderRadius: BorderRadius.circular(7)),
        child: const Icon(Icons.account_balance_wallet_rounded,
            size: 11, color: Colors.white),
      ),
      const SizedBox(width: 8),
      Flexible(
        child: Text(
          account.name,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.beVietnamPro(
              color: AppTheme.primary,
              fontSize: 14.5,
              fontWeight: FontWeight.w500),
        ),
      ),
      if (balance) ...[
        const SizedBox(width: 8),
        Flexible(
            child: FittedBox(
                fit: BoxFit.scaleDown,
                child: MaskedAmount(account.balance,
                    style: TextStyle(
                        color: AppTheme.onSurfaceVariant, fontSize: 13))))
      ],
    ],
  );
}

/// Selector de bolsillo: `AppFieldShell` + `DropdownButton` nativo, con un
/// link "Agregar bolsillo" debajo — mismo componente que usa el formulario de
/// movimientos, para que cualquier form que necesite elegir bolsillo se vea
/// igual.
class AccountPickerField extends StatelessWidget {
  const AccountPickerField({
    super.key,
    required this.selectedAccountId,
    required this.onChanged,
    this.label = 'Bolsillo',
    this.dense = false,
    this.showAddAccount = true,
    this.source,
    this.balanceDelta,
    this.accountAction,
    this.owner,
  });

  final String? selectedAccountId;
  final ValueChanged<String?> onChanged;
  final String label;
  final bool dense;
  final bool showAddAccount;
  final String? owner;
  final Stream<List<AccountModel>>? source;
  final double? balanceDelta;
  final Widget? accountAction;

  @override
  Widget build(BuildContext context) {
    final userId = owner ?? FirebaseAuth.instance.currentUser?.uid ?? '';
    return StreamBuilder<List<AccountModel>>(
      stream: source ?? AccountService().getAccounts(userId),
      builder: (context, snap) {
        final accounts = snap.data ?? [];
        final selected =
            accounts.where((a) => a.id == selectedAccountId).firstOrNull;
        final hasSelection = selected != null;
        final balance = selected == null
            ? null
            : moneyTotal([selected.balance, balanceDelta ?? 0]);

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (hasSelection && accountAction != null)
              SizedBox(
                  width: double.infinity,
                  child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        FormFieldLabel(label, dense: dense),
                        accountAction!
                      ]))
            else
              FormFieldLabel(label, dense: dense),
            if (snap.hasError)
              Text('No pudimos cargar los bolsillos.',
                  style: TextStyle(color: AppTheme.errorRed))
            else if (!snap.hasData)
              const LinearProgressIndicator(minHeight: 2)
            else if (!hasSelection && selectedAccountId != null)
              Text('Elige otro bolsillo. El anterior ya no está disponible.',
                  style: TextStyle(color: AppTheme.errorRed))
            else if (accounts.isEmpty)
              const Text('Crea un bolsillo para continuar.'),
            AppFieldShell(
              icon: Icons.account_balance_wallet_outlined,
              dense: dense,
              trailing: Icon(Icons.expand_more_rounded,
                  color: AppTheme.onSurfaceVariant, size: 18),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: hasSelection ? selectedAccountId : null,
                  isExpanded: true,
                  isDense: true,
                  icon: const SizedBox.shrink(),
                  dropdownColor: AppTheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(14),
                  hint: Text('Selecciona un bolsillo',
                      style: GoogleFonts.beVietnamPro(
                          color: AppTheme.outline, fontSize: 14)),
                  selectedItemBuilder: (context) => accounts
                      .map((a) => Align(
                          alignment: Alignment.centerLeft,
                          child: _accountChip(a)))
                      .toList(),
                  items: accounts
                      .map((a) => DropdownMenuItem(
                            value: a.id,
                            child: _accountChip(a, balance: true),
                          ))
                      .toList(),
                  onChanged: onChanged,
                ),
              ),
            ),
            if (balance != null && balanceDelta != null)
              Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: balance < 0 && balanceDelta! < 0
                      ? Text('Saldo insuficiente para este aporte.',
                          style: TextStyle(color: AppTheme.errorRed))
                      : Wrap(children: [
                          const Text('Saldo del bolsillo después · '),
                          MaskedAmount(balance)
                        ])),
            if (showAddAccount) ...[
              const SizedBox(height: 6),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () async {
                  final created =
                      await showAddAccountSheet(context, userId: userId);
                  if (context.mounted && created != null) onChanged(created);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_circle_outline_rounded,
                          size: 15, color: AppTheme.secondary),
                      const SizedBox(width: 6),
                      Flexible(
                          child: Text(
                        'Agregar bolsillo',
                        style: GoogleFonts.beVietnamPro(
                          color: AppTheme.secondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      )),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

/// Estilo efectivo del nombre de una categoría dentro de una tarjeta.
///
/// El `Text` de verdad no usa solo `GoogleFonts`: hereda del `DefaultTextStyle`
/// ambiente (el tema de la app deja un `letterSpacing` de 0.25), así que
/// medir con la fuente "pura" da un texto más corto que el real —0.25 px por
/// carácter— y el chip se desborda hacia la derecha. Aquí se fusiona el
/// estilo ambiente igual que hace el `Text`, y se usa **el mismo estilo** para
/// medir y para pintar, así que la medida nunca difiere del dibujo.
TextStyle _categoryLabelStyle(
  BuildContext context, {
  required bool compact,
  required bool isSelected,
}) {
  return DefaultTextStyle.of(context).style.merge(
        GoogleFonts.beVietnamPro(
          fontSize: compact ? 12 : 11,
          fontWeight: isSelected
              ? FontWeight.w700
              : (compact ? FontWeight.w600 : FontWeight.w500),
          color: compact
              ? (isSelected ? Colors.white : AppTheme.onSurfaceVariant)
              : (isSelected ? AppTheme.primary : AppTheme.onSurfaceVariant),
        ),
      );
}

/// Tamaño de una tarjeta/chip de categoría fuera del árbol de widgets, para
/// poder posicionarla nosotros mismos (ver [_AnimatedCategoryWrap]) en vez
/// de dejar que un `Wrap` la mida. Debe reflejar exactamente las medidas de
/// `tile`/`compactTile` en [CategoryPickerField._CategoryPickerFieldState].
Size _categoryTileSize(
  BuildContext context,
  String label, {
  required bool compact,
  required bool isSelected,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: label,
      style: _categoryLabelStyle(
        context,
        compact: compact,
        isSelected: isSelected,
      ),
    ),
    maxLines: 1,
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  // +2 de holgura: la medida de TextPainter no siempre coincide al pixel
  // con la línea real que pinta el widget Text (hinting/redondeo de fuente),
  // y aquí el alto es una restricción dura (AnimatedPositioned la fija).
  const heightSlack = 2.0;
  if (compact) {
    const iconWidth = 22.0;
    const iconTextGap = 7.0;
    // El chip lleva borde de 1 px: `Container` suma el borde al padding, así
    // que sin contarlo el `Row` de dentro se desborda 2 px hacia la derecha.
    const horizontalPadding = 6.0 + 11.0 + 1.0 + 1.0;
    const verticalPadding = 6.0 + 6.0 + 1.0 + 1.0;
    return Size(
      horizontalPadding + iconWidth + iconTextGap + painter.width,
      verticalPadding +
          heightSlack +
          (painter.height > iconWidth ? painter.height : iconWidth),
    );
  }
  const tileWidth = 68.0;
  const iconBoxHeight = 52.0;
  const iconTextGap = 6.0;
  return Size(
      tileWidth, iconBoxHeight + iconTextGap + heightSlack + painter.height);
}

/// Una tarjeta de categoría ya construida, con el tamaño que ocupará y una
/// key estable (el nombre de la categoría) para que [_AnimatedCategoryWrap]
/// pueda animar su posición al reordenar en vez de saltar de golpe.
class _CategoryWrapItem {
  const _CategoryWrapItem({
    required this.key,
    required this.size,
    required this.child,
  });

  final Key key;
  final Size size;
  final Widget child;
}

/// Reimplementa el flujo de un `Wrap` a mano (misma lógica: rellena cada
/// fila de izquierda a derecha y salta a la siguiente cuando no cabe) pero
/// posicionando cada tarjeta con [AnimatedPositioned], para que al cambiar
/// el orden (la categoría elegida siempre pasa a ser la primera) la tarjeta
/// se deslice hasta su nuevo lugar en vez de reaparecer de golpe ahí. Cada
/// tarjeta conserva su [Key] entre reconstrucciones (ver [_CategoryWrapItem])
/// para que Flutter anime el mismo elemento en vez de recrearlo.
class _AnimatedCategoryWrap extends StatelessWidget {
  const _AnimatedCategoryWrap({
    required this.spacing,
    required this.runSpacing,
    required this.items,
  });

  final double spacing;
  final double runSpacing;
  final List<_CategoryWrapItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        double x = 0, y = 0, rowHeight = 0;
        final positioned = <Widget>[];
        for (final item in items) {
          final size = item.size;
          if (x > 0 && x + size.width > maxWidth) {
            x = 0;
            y += rowHeight + runSpacing;
            rowHeight = 0;
          }
          positioned.add(
            AnimatedPositioned(
              key: item.key,
              duration: Duration(
                  milliseconds:
                      MediaQuery.disableAnimationsOf(context) ? 0 : 210),
              curve: Curves.easeOutCubic,
              left: x,
              top: y,
              width: size.width,
              height: size.height,
              child: item.child,
            ),
          );
          x += size.width + spacing;
          if (size.height > rowHeight) rowHeight = size.height;
        }
        final totalHeight = items.isEmpty ? 0.0 : y + rowHeight;
        return SizedBox(
          width: maxWidth,
          height: totalHeight,
          child: Stack(clipBehavior: Clip.none, children: positioned),
        );
      },
    );
  }
}

/// Selector de categoría en grilla (tarjetas 52px con ícono + nombre en
/// móvil, chips compactos en fila en escritorio), con "mostrar más" cuando
/// hay muchas categorías — mismo componente que usa el formulario de
/// movimientos. Siempre incluye las categorías predeterminadas visibles
/// más las personalizadas del usuario, y la seleccionada va primero.
class CategoryPickerField extends StatefulWidget {
  const CategoryPickerField({
    super.key,
    required this.selectedCategory,
    required this.onChanged,
    this.compact = false,
    this.showQuickLinks = true,
    this.frequent = const [],
  });

  final String selectedCategory;
  final ValueChanged<String> onChanged;
  final bool compact;

  /// Muestra "Agregar categoría" / "Mis categorías" bajo la grilla.
  final bool showQuickLinks;
  final List<String> frequent;

  @override
  State<CategoryPickerField> createState() => _CategoryPickerFieldState();
}

class _CategoryPickerFieldState extends State<CategoryPickerField> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final compact = widget.compact;
    return ValueListenableBuilder<Map<String, IconData>>(
      valueListenable: CategoryIconRegistry.customIcons,
      builder: (context, customIcons, _) {
        return ValueListenableBuilder<Set<String>>(
          valueListenable: CategoryVisibilityRegistry.disabled,
          builder: (context, disabledDefaults, __) {
            final customNames = customIcons.keys
                .where((n) => !kDefaultCategoryIcons.containsKey(n))
                .toList()
              ..sort();
            // "Transferencia" es una categoría de sistema (la asigna la app
            // al mover dinero entre bolsillos propios), nunca elegible a mano.
            final visibleDefaults = kDefaultCategoryIcons.keys.where(
                (n) => n != 'Transferencia' && !disabledDefaults.contains(n));
            final allNames = <String>{
              ...visibleDefaults,
              ...customNames,
              widget.selectedCategory,
            }.toList();
            final orderedNames = {
              widget.selectedCategory,
              ...widget.frequent.where(allNames.contains),
              ...allNames
            }.toList();
            final collapsedCount = compact ? 8 : 5;
            final hasMore = orderedNames.length > collapsedCount;
            final visibleNames = _showAll
                ? orderedNames
                : orderedNames.take(collapsedCount).toList();

            Widget compactTile({
              required Widget icon,
              required String label,
              required bool isSelected,
              required Color color,
              required VoidCallback onTap,
            }) {
              return HoverBuilder(
                builder: (context, hovered) => InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: onTap,
                  child: AnimatedContainer(
                    duration: Duration(
                        milliseconds:
                            MediaQuery.disableAnimationsOf(context) ? 0 : 140),
                    padding: const EdgeInsets.fromLTRB(6, 6, 11, 6),
                    decoration: BoxDecoration(
                      // El color de la categoría (no un navy fijo): en modo
                      // oscuro `navyFixed` casi se confundía con el fondo de
                      // los chips sin seleccionar (ambos casi negros).
                      color:
                          isSelected ? color : AppTheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: isSelected
                            ? color
                            : (hovered
                                ? AppTheme.outline
                                : AppTheme.surfaceContainerHigh),
                      ),
                      boxShadow: hovered && !isSelected
                          ? [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    transform: hovered && !isSelected
                        ? Matrix4.translationValues(0, -1, 0)
                        : Matrix4.identity(),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: icon,
                        ),
                        const SizedBox(width: 7),
                        // `Flexible` + ellipsis: si la medida quedara un pelo
                        // corta, el nombre se recorta en vez de desbordar el
                        // chip (y marcarlo con las rayas de Flutter).
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _categoryLabelStyle(
                              context,
                              compact: true,
                              isSelected: isSelected,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            Widget tile({
              required Widget icon,
              required String label,
              required bool isSelected,
              required Color color,
              required VoidCallback onTap,
            }) {
              if (compact) {
                return compactTile(
                  icon: icon,
                  label: label,
                  isSelected: isSelected,
                  color: color,
                  onTap: onTap,
                );
              }
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: onTap,
                child: SizedBox(
                  width: 68,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: Duration(
                            milliseconds:
                                MediaQuery.disableAnimationsOf(context)
                                    ? 0
                                    : 160),
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: isSelected ? color : color.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16),
                          border: isSelected
                              ? null
                              : Border.all(color: color.withOpacity(0.25)),
                        ),
                        child: icon,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _categoryLabelStyle(
                          context,
                          compact: false,
                          isSelected: isSelected,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                compact
                    ? FormFieldLabel('Categoría', dense: true)
                    : Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Categoría',
                          style: GoogleFonts.beVietnamPro(
                              color: AppTheme.onSurfaceVariant, fontSize: 13),
                        ),
                      ),
                AnimatedSize(
                  duration: Duration(
                      milliseconds:
                          MediaQuery.disableAnimationsOf(context) ? 0 : 210),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topLeft,
                  child: _AnimatedCategoryWrap(
                    spacing: compact ? 8 : 12,
                    runSpacing: compact ? 8 : 14,
                    items: [
                      for (final name in visibleNames)
                        _CategoryWrapItem(
                          key: ValueKey(name),
                          size: _categoryTileSize(
                            context,
                            name,
                            compact: compact,
                            isSelected: widget.selectedCategory == name,
                          ),
                          child: tile(
                            // En compacto el fondo del ícono siempre es un
                            // color sólido, así que el ícono va blanco encima
                            // sin importar la selección; en la tarjeta grande
                            // el fondo es translúcido cuando no está elegida.
                            icon: Icon(
                              CategoryIconRegistry.iconFor(name),
                              color:
                                  (widget.selectedCategory == name || compact)
                                      ? Colors.white
                                      : CategoryColors.forCategory(name),
                              size: compact ? 13 : 22,
                            ),
                            label: name,
                            isSelected: widget.selectedCategory == name,
                            color: CategoryColors.forCategory(name),
                            onTap: () => widget.onChanged(name),
                          ),
                        ),
                      if (hasMore)
                        _CategoryWrapItem(
                          key: const ValueKey('__toggle_ver_todas__'),
                          size: _categoryTileSize(
                            context,
                            _showAll ? 'Ver menos' : 'Ver todas',
                            compact: compact,
                            isSelected: false,
                          ),
                          child: tile(
                            icon: AnimatedRotation(
                              duration: Duration(
                                  milliseconds:
                                      MediaQuery.disableAnimationsOf(context)
                                          ? 0
                                          : 210),
                              curve: Curves.easeOutCubic,
                              turns: _showAll ? 0.5 : 0,
                              child: Icon(Icons.expand_more_rounded,
                                  color: compact
                                      ? Colors.white
                                      : AppTheme.onSurfaceVariant,
                                  size: compact ? 13 : 22),
                            ),
                            label: _showAll ? 'Ver menos' : 'Ver todas',
                            isSelected: false,
                            color: AppTheme.outline,
                            onTap: () => setState(() => _showAll = !_showAll),
                          ),
                        ),
                    ],
                  ),
                ),
                if (widget.showQuickLinks) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 18,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Builder(builder: (context) {
                        return InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () async {
                            final userId =
                                FirebaseAuth.instance.currentUser?.uid ?? '';
                            final created = await showAddCategorySheet(
                              context,
                              userId: userId,
                              existingNames: {...orderedNames, ...customNames},
                            );
                            if (created != null) widget.onChanged(created);
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.add_circle_outline_rounded,
                                    size: 15, color: AppTheme.secondary),
                                const SizedBox(width: 6),
                                Text(
                                  'Agregar categoría',
                                  style: GoogleFonts.beVietnamPro(
                                    color: AppTheme.secondary,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                      Builder(builder: (context) {
                        return InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => openCategoriesScreen(context),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.tune_rounded,
                                    size: 15, color: AppTheme.onSurfaceVariant),
                                const SizedBox(width: 6),
                                Text(
                                  'Mis categorías',
                                  style: GoogleFonts.beVietnamPro(
                                    color: AppTheme.onSurfaceVariant,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}
