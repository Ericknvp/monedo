import '../widgets/masked_balance.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/transaction_service.dart';
import '../services/account_service.dart';
import '../models/transaction.dart';
import '../models/account.dart';
import '../theme/app_theme.dart';
import '../utils/account_colors.dart';
import '../utils/category_colors.dart';
import '../utils/category_icons.dart';
import '../utils/category_visibility.dart';
import '../utils/currency_formatter.dart';
import '../utils/onboarding_tour.dart';
import '../widgets/transaction_tile.dart';
import '../widgets/branded_loading_screen.dart';
import '../widgets/app_date_picker.dart';
import '../widgets/pressable_scale.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/undo_toast.dart';
import 'add_transaction_screen.dart';
import 'export_screen.dart';
import 'recurring_transactions_screen.dart';

enum _DateFilterMode { all, month, range }

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final _txService = TransactionService();
  final _searchCtrl = TextEditingController();
  String _filter = 'Todos';
  String _searchQuery = '';
  int _currentPage = 0;
  static const _pageSize = 10;

  bool _expanded = false;
  bool _oldest = false;
  static const _filters = [
    'Todos',
    'Ingresos',
    'Gastos',
    'Transferencias',
    'Metas',
    'Recurrentes',
    'Ajustes'
  ];
  void _reset() {
    setState(() {
      _filter = 'Todos';
      _searchCtrl.clear();
      _searchQuery = '';
      _dateMode = _DateFilterMode.all;
      _selectedCategories = {};
      _selectedAccountIds = {};
      _currentPage = 0;
    });
  }

  _DateFilterMode _dateMode = _DateFilterMode.all;
  int _filterMonth = DateTime.now().month;
  int _filterYear = DateTime.now().year;
  DateTime? _rangeStart;
  DateTime? _rangeEnd;

  Set<String> _selectedCategories = {};
  Set<String> _selectedAccountIds = {};

  // Se crea una sola vez: TransactionService.getTransactions() abre un
  // listener nuevo de Firestore cada vez que se llama, así que si se
  // recreara en cada build() (p.ej. al escribir en el buscador, que hace
  // setState en cada letra), el StreamBuilder vería un stream distinto,
  // volvería a "cargando" y perdería el foco del campo de texto.
  late Stream<List<TransactionModel>> _txStream;
  late final Stream<List<AccountModel>> _accountsStream;

  @override
  void initState() {
    super.initState();
    final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
    _txStream = _txService.getTransactions(userId);
    _accountsStream =
        AccountService().getAccounts(userId, includeArchived: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _filter != 'Todos' ||
      _searchQuery.isNotEmpty ||
      _dateFilterActive ||
      _selectedCategories.isNotEmpty ||
      _selectedAccountIds.isNotEmpty;

  static const _months = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];

  bool get _dateFilterActive => _dateMode != _DateFilterMode.all;

  String get _dateFilterLabel {
    switch (_dateMode) {
      case _DateFilterMode.all:
        return 'Fecha';
      case _DateFilterMode.month:
        return '${_months[_filterMonth - 1]} $_filterYear';
      case _DateFilterMode.range:
        if (_rangeStart == null || _rangeEnd == null) return 'Fecha';
        return '${_shortDate(_rangeStart!)} - ${_shortDate(_rangeEnd!)}';
    }
  }

  String _shortDate(DateTime d) => '${d.day}/${d.month}/${d.year}';

  bool _matchesDateFilter(TransactionModel t) {
    switch (_dateMode) {
      case _DateFilterMode.all:
        return true;
      case _DateFilterMode.month:
        return t.date.year == _filterYear && t.date.month == _filterMonth;
      case _DateFilterMode.range:
        if (_rangeStart == null || _rangeEnd == null) return true;
        final start =
            DateTime(_rangeStart!.year, _rangeStart!.month, _rangeStart!.day);
        final end =
            DateTime(_rangeEnd!.year, _rangeEnd!.month, _rangeEnd!.day + 1);
        return !t.date.isBefore(start) && t.date.isBefore(end);
    }
  }

  bool _matchesSearch(TransactionModel t) {
    if (_searchQuery.isEmpty) return true;
    final q = _searchQuery.toLowerCase();
    return t.category.toLowerCase().contains(q) ||
        t.kindLabel.toLowerCase().contains(q) ||
        t.title.toLowerCase().contains(q) ||
        (t.note?.toLowerCase().contains(q) ?? false);
  }

  bool _matchesCategoryFilter(TransactionModel t) {
    if (_selectedCategories.isEmpty) return true;
    return _selectedCategories.contains(t.category);
  }

  bool _matchesAccountFilter(TransactionModel t) {
    if (_selectedAccountIds.isEmpty) return true;
    return _selectedAccountIds.contains(t.accountId) ||
        (t.isTransfer && _selectedAccountIds.contains(t.transferAccountId));
  }

  /// Devuelve si realmente se eliminó (no si solo se abrió y canceló la
  /// confirmación) — la vista de detalle del movimiento usa esto para saber
  /// si debe cerrarse ella misma o quedarse abierta.
  Future<bool> _delete(TransactionModel t) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('¿Eliminar movimiento?',
            style: GoogleFonts.plusJakartaSans(
                color: AppTheme.primary, fontWeight: FontWeight.w600)),
        content: Text(
          'Se eliminará "${t.title}" (${CurrencyFormatter.format(t.amount)}).',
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
            child: Text('Eliminar',
                style: TextStyle(
                    color: AppTheme.errorRed, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (confirm != true) return false;
    if (mounted) {
      showUndoToast(
        context,
        message: 'Eliminando "${t.title}"',
        onConfirmed: () => _txService.deleteTransaction(t),
        duration: const Duration(seconds: 3),
      );
    } else {
      await _txService.deleteTransaction(t);
    }
    return true;
  }

  void _setFilter(String f) {
    setState(() {
      _filter = f;
      _currentPage = 0;
    });
  }

  Future<void> _showDateFilterSheet() async {
    var mode = _dateMode;
    var month = _filterMonth;
    var year = _filterYear;
    var rangeStart = _rangeStart;
    var rangeEnd = _rangeEnd;
    final years = List.generate(6, (i) => DateTime.now().year - i);

    await showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceContainerLowest,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 28,
          ),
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
                'Filtrar por fecha',
                style: GoogleFonts.plusJakartaSans(
                  color: AppTheme.primary,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _sheetChoiceChip(
                      'Todo el tiempo',
                      mode == _DateFilterMode.all,
                      () => setSheetState(() => mode = _DateFilterMode.all)),
                  _sheetChoiceChip(
                      'Mes específico',
                      mode == _DateFilterMode.month,
                      () => setSheetState(() => mode = _DateFilterMode.month)),
                  _sheetChoiceChip(
                      'Rango de fechas',
                      mode == _DateFilterMode.range,
                      () => setSheetState(() => mode = _DateFilterMode.range)),
                ],
              ),
              if (mode == _DateFilterMode.month) ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: _sheetDropdown<int>(
                        value: month,
                        items: List.generate(12, (i) => i + 1),
                        labelBuilder: (m) => _months[m - 1],
                        onChanged: (v) => setSheetState(() => month = v!),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: _sheetDropdown<int>(
                        value: year,
                        items: years,
                        labelBuilder: (y) => '$y',
                        onChanged: (v) => setSheetState(() => year = v!),
                      ),
                    ),
                  ],
                ),
              ],
              if (mode == _DateFilterMode.range) ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: _sheetDateButton(
                        label: 'Desde',
                        date: rangeStart,
                        onTap: () async {
                          final picked = await showAppDatePicker(
                            ctx,
                            initialDate: rangeStart ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) {
                            setSheetState(() => rangeStart = picked);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _sheetDateButton(
                        label: 'Hasta',
                        date: rangeEnd,
                        onTap: () async {
                          final picked = await showAppDatePicker(
                            ctx,
                            initialDate: rangeEnd ?? DateTime.now(),
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null) {
                            setSheetState(() => rangeEnd = picked);
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _dateMode = mode;
                      _filterMonth = month;
                      _filterYear = year;
                      _rangeStart = rangeStart;
                      _rangeEnd = rangeEnd;
                      _currentPage = 0;
                    });
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.successFixed,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    elevation: 0,
                  ),
                  child: const Text('Aplicar filtro'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Hoja de selección múltiple de categorías: solo ofrece las categorías
  /// que realmente tienen movimientos (no todo el catálogo de la app), para
  /// no mostrar opciones que de todos modos no filtrarían nada.
  Future<void> _showCategoryFilterSheet(
      List<String> availableCategories) async {
    var selected = {..._selectedCategories};

    await showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceContainerLowest,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 28,
          ),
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filtrar por categoría',
                      style: GoogleFonts.plusJakartaSans(
                        color: AppTheme.primary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (selected.isNotEmpty)
                    TextButton(
                      onPressed: () => setSheetState(() => selected.clear()),
                      child: Text('Limpiar',
                          style: GoogleFonts.beVietnamPro(
                              color: AppTheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: availableCategories.map((c) {
                  final isSelected = selected.contains(c);
                  return _sheetChoiceChip(
                    c,
                    isSelected,
                    () => setSheetState(() {
                      if (isSelected) {
                        selected.remove(c);
                      } else {
                        selected.add(c);
                      }
                    }),
                    leadingColor: CategoryColors.forCategory(c),
                    leadingIcon: CategoryIconRegistry.iconFor(c),
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _selectedCategories = selected;
                      _currentPage = 0;
                    });
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.successFixed,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    elevation: 0,
                  ),
                  child: const Text('Aplicar filtro'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Hoja de selección múltiple de bolsillos — mismo patrón que la de
  /// categorías, pero solo tiene sentido mostrarla cuando hay más de un
  /// bolsillo (con uno solo, filtrar por bolsillo no distingue nada).
  Future<void> _showAccountFilterSheet(List<AccountModel> accounts) async {
    var selected = {..._selectedAccountIds};

    await showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.surfaceContainerLowest,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 28,
          ),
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Filtrar por bolsillo',
                      style: GoogleFonts.plusJakartaSans(
                        color: AppTheme.primary,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (selected.isNotEmpty)
                    TextButton(
                      onPressed: () => setSheetState(() => selected.clear()),
                      child: Text('Limpiar',
                          style: GoogleFonts.beVietnamPro(
                              color: AppTheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600)),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: accounts.map((a) {
                  final isSelected = selected.contains(a.id);
                  return _sheetChoiceChip(
                    a.name,
                    isSelected,
                    () => setSheetState(() {
                      if (isSelected) {
                        selected.remove(a.id);
                      } else {
                        selected.add(a.id);
                      }
                    }),
                    leadingColor: AccountColors.forAccount(a),
                    leadingIcon: Icons.account_balance_wallet_rounded,
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    setState(() {
                      _selectedAccountIds = selected;
                      _currentPage = 0;
                    });
                    Navigator.pop(ctx);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.successFixed,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    elevation: 0,
                  ),
                  child: const Text('Aplicar filtro'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheetChoiceChip(String label, bool selected, VoidCallback onTap,
      {Color? leadingColor, IconData? leadingIcon}) {
    return PressableScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color:
              selected ? AppTheme.successFixed : AppTheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: selected ? AppTheme.successFixed : AppTheme.outlineVariant,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leadingIcon != null) ...[
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.25)
                      : (leadingColor ?? AppTheme.outline)
                          .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(leadingIcon,
                    size: 12, color: selected ? Colors.white : leadingColor),
              ),
              const SizedBox(width: 7),
            ],
            Text(
              label,
              style: GoogleFonts.beVietnamPro(
                color: selected ? Colors.white : AppTheme.onSurfaceVariant,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (selected) ...[
              const SizedBox(width: 6),
              const Icon(Icons.check_rounded, size: 14, color: Colors.white),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sheetDropdown<T>({
    required T value,
    required List<T> items,
    required String Function(T) labelBuilder,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.outlineVariant),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          dropdownColor: AppTheme.surfaceContainerLowest,
          style: GoogleFonts.beVietnamPro(
              color: AppTheme.primary,
              fontSize: 14,
              fontWeight: FontWeight.w600),
          items: items
              .map((e) =>
                  DropdownMenuItem(value: e, child: Text(labelBuilder(e))))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _sheetDateButton({
    required String label,
    required DateTime? date,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppTheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: GoogleFonts.beVietnamPro(
                color: AppTheme.onSurfaceVariant,
                fontSize: 11.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              date != null ? _shortDate(date) : 'Elegir',
              style: GoogleFonts.beVietnamPro(
                color: AppTheme.primary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// En escritorio los chips se envuelven en varias líneas (hay ancho de
  /// sobra); en móvil eso se come mucho alto antes de llegar a la lista de
  /// movimientos, así que ahí van en una sola fila desplazable horizontal.
  /// Acumulado de ingresos/gastos de lo que queda visible tras los filtros
  /// activos. Solo muestra el total que tiene sentido según el filtro de
  /// tipo elegido — ver "Gastos: $0" cuando ya filtraste por Ingresos sería
  /// ruido, no información.
  Widget _buildSummaryBar(List<TransactionModel> filtered) {
    final showIncome = _filter != 'Gastos';
    final showExpenses = _filter != 'Ingresos';
    final income = showIncome ? _txService.calculateIncome(filtered) : 0.0;
    final expenses =
        showExpenses ? _txService.calculateExpenses(filtered) : 0.0;

    return Row(
      children: [
        if (showIncome)
          Expanded(
            child: _summaryStat(
              label: 'Ingresos',
              amount: income,
              color: AppTheme.secondary,
              icon: Icons.arrow_downward_rounded,
            ),
          ),
        if (showIncome && showExpenses) const SizedBox(width: 10),
        if (showExpenses)
          Expanded(
            child: _summaryStat(
              label: 'Gastos',
              amount: expenses,
              color: AppTheme.errorRed,
              icon: Icons.arrow_upward_rounded,
            ),
          ),
      ],
    );
  }

  Widget _summaryStat({
    required String label,
    required double amount,
    required Color color,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 13, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: GoogleFonts.beVietnamPro(
                    color: AppTheme.onSurfaceVariant,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: MaskedAmount(
                    amount,
                    style: GoogleFonts.plusJakartaSans(
                      color: color,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Píldora de filtro genérica (Categoría, Bolsillo): mismo look que la de
  /// Fecha (icono + etiqueta, fondo oscuro cuando está activa, "x" para
  /// limpiar), para que todos los filtros se sientan como el mismo control.
  Widget _filterPill({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
    required VoidCallback onClear,
  }) {
    return PressableScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: active ? AppTheme.navyFixed : AppTheme.surfaceContainer,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 15,
                color: active ? Colors.white : AppTheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Text(
              label,
              style: GoogleFonts.beVietnamPro(
                color: active ? Colors.white : AppTheme.onSurfaceVariant,
                fontSize: 13,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            if (active) ...[
              const SizedBox(width: 6),
              PressableScale(
                onTap: onClear,
                child: const Icon(Icons.close_rounded,
                    size: 15, color: Colors.white),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Barra de búsqueda por título o nota — píldora persistente arriba de
  /// los chips de filtro, siempre visible (no una hoja aparte) porque es la
  /// acción que más se usa y más rápido debe sentirse.
  Widget _buildSearchBar() {
    return Container(
      key: OnboardingTargets.searchBar,
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded,
              size: 19, color: AppTheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              style: GoogleFonts.beVietnamPro(
                  color: AppTheme.primary, fontSize: 14),
              decoration: InputDecoration(
                isDense: true,
                isCollapsed: true,
                border: InputBorder.none,
                hintText: 'Buscar concepto, categoría o nota',
                hintStyle: GoogleFonts.beVietnamPro(
                    color: AppTheme.outline, fontSize: 14),
              ),
              onChanged: (v) => setState(() {
                _top();
                _searchQuery = v.trim();
                _currentPage = 0;
              }),
            ),
          ),
          if (_searchCtrl.text.isNotEmpty)
            GestureDetector(
              onTap: () => setState(() {
                _searchCtrl.clear();
                _searchQuery = '';
                _currentPage = 0;
              }),
              child: Icon(Icons.close_rounded,
                  size: 18, color: AppTheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return StreamBuilder<List<TransactionModel>>(
        stream: _txStream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: BrandedInlineLoader());
          }

          if (snapshot.hasError)
            return Center(
                child: OutlinedButton.icon(
                    onPressed: () => setState(() => _txStream =
                        _txService.getTransactions(
                            FirebaseAuth.instance.currentUser!.uid)),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar cargar movimientos')));
          final rawAll = snapshot.data ?? [];
          // Catálogo de categorías para la hoja de filtro: las habilitadas
          // (predeterminadas visibles + propias), no las que de hecho
          // aparecen en los movimientos — si no, una categoría deshabilitada
          // sigue apareciendo por movimientos viejos y una recién creada sin
          // usar todavía no aparece. "Transferencia" es de sistema (nunca se
          // deshabilita) y sí puede tener movimientos que filtrar.
          final disabledDefaults = CategoryVisibilityRegistry.disabled.value;
          final customNames = CategoryIconRegistry.customIcons.value.keys
              .where((n) => !kDefaultCategoryIcons.containsKey(n));
          final visibleDefaults = kDefaultCategoryIcons.keys.where(
              (n) => n != 'Transferencia' && !disabledDefaults.contains(n));
          final availableCategories = <String>{
            ...visibleDefaults,
            ...customNames,
            'Transferencia',
            ...rawAll.map((t) => t.category),
          }.toList()
            ..sort();

          var all = rawAll;
          if (_filter == 'Ingresos') {
            all = all.where((t) => t.countsAsIncome).toList();
          } else if (_filter == 'Gastos') {
            all = all.where((t) => t.countsAsExpense).toList();
          }
          if (_filter == 'Transferencias')
            all = all.where((t) => t.isTransfer).toList();
          if (_filter == 'Metas')
            all = all.where((t) => t.goalId != null).toList();
          if (_filter == 'Recurrentes')
            all = all.where((t) => t.recurringId != null).toList();
          if (_filter == 'Ajustes')
            all = all.where((t) => t.kind == MovementKind.adjustment).toList();
          if (_oldest) all = all.reversed.toList();
          if (_dateFilterActive) {
            all = all.where(_matchesDateFilter).toList();
          }
          if (_searchQuery.isNotEmpty) {
            all = all.where(_matchesSearch).toList();
          }
          if (_selectedCategories.isNotEmpty) {
            all = all.where(_matchesCategoryFilter).toList();
          }
          if (_selectedAccountIds.isNotEmpty) {
            all = all.where(_matchesAccountFilter).toList();
          }

          final totalPages = (all.length / _pageSize).ceil().clamp(1, 9999);
          final safePage = _currentPage.clamp(0, totalPages - 1);
          final pageItems =
              all.skip(safePage * _pageSize).take(_pageSize).toList();

          final reduced = MediaQuery.disableAnimationsOf(context);
          final side = isDesktop ? 26.0 : 14.0;
          final filters = [
            if (_filter != 'Todos') _filter,
            if (_dateFilterActive) _dateFilterLabel,
            if (_selectedCategories.isNotEmpty) 'Categoría',
            if (_selectedAccountIds.isNotEmpty) 'Bolsillo'
          ];
          final showFilters = _expanded;
          final rows = <Widget>[
            AnimatedSize(
                duration: Duration(milliseconds: reduced ? 0 : 190),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: !showFilters
                    ? const SizedBox(width: double.infinity)
                    : Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: AppTheme.surfaceContainerLowest,
                            borderRadius: BorderRadius.circular(18)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(spacing: 6, runSpacing: 4, children: [
                                for (final type in _filters)
                                  ChoiceChip(
                                      label: Text(type),
                                      showCheckmark: false,
                                      selectedColor:
                                          AppTheme.secondaryContainer,
                                      selected: _filter == type,
                                      onSelected: (_) => _setFilter(type))
                              ]),
                              const Divider(height: 22),
                              Wrap(spacing: 6, runSpacing: 8, children: [
                                _filterPill(
                                    icon: Icons.calendar_month_outlined,
                                    label: _dateFilterLabel,
                                    active: _dateFilterActive,
                                    onTap: _showDateFilterSheet,
                                    onClear: () => setState(() {
                                          _dateMode = _DateFilterMode.all;
                                          _currentPage = 0;
                                        })),
                                if (availableCategories.isNotEmpty)
                                  _filterPill(
                                    icon: Icons.category_outlined,
                                    label: _selectedCategories.isEmpty
                                        ? 'Categoría'
                                        : _selectedCategories.length == 1
                                            ? _selectedCategories.first
                                            : 'Categoría (${_selectedCategories.length})',
                                    active: _selectedCategories.isNotEmpty,
                                    onTap: () => _showCategoryFilterSheet(
                                        availableCategories),
                                    onClear: () => setState(() {
                                      _selectedCategories = {};
                                      _currentPage = 0;
                                    }),
                                  ),
                                StreamBuilder<List<AccountModel>>(
                                  stream: _accountsStream,
                                  builder: (context, accSnap) {
                                    final accounts = accSnap.data ?? [];
                                    if (accounts.length < 2) {
                                      return const SizedBox.shrink();
                                    }
                                    String accountLabel;
                                    if (_selectedAccountIds.isEmpty) {
                                      accountLabel = 'Bolsillo';
                                    } else if (_selectedAccountIds.length ==
                                        1) {
                                      final match = accounts.where((a) =>
                                          a.id == _selectedAccountIds.first);
                                      accountLabel = match.isEmpty
                                          ? 'Bolsillo'
                                          : match.first.name;
                                    } else {
                                      accountLabel =
                                          'Bolsillo (${_selectedAccountIds.length})';
                                    }
                                    return _filterPill(
                                      icon:
                                          Icons.account_balance_wallet_outlined,
                                      label: accountLabel,
                                      active: _selectedAccountIds.isNotEmpty,
                                      onTap: () =>
                                          _showAccountFilterSheet(accounts),
                                      onClear: () => setState(() {
                                        _selectedAccountIds = {};
                                        _currentPage = 0;
                                      }),
                                    );
                                  },
                                ),
                              ]),
                            ]))),
            Row(children: [
              Expanded(
                  child: Text(
                      all.length == 1
                          ? '1 movimiento'
                          : '${all.length} movimientos',
                      style: GoogleFonts.plusJakartaSans(
                          color: AppTheme.primary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700))),
              if (_hasActiveFilters)
                TextButton(onPressed: _reset, child: const Text('Limpiar')),
              IconButton(
                  tooltip: _oldest
                      ? 'Ver recientes primero'
                      : 'Ver antiguos primero',
                  onPressed: () => setState(() {
                        _oldest = !_oldest;
                        _currentPage = 0;
                      }),
                  icon: AnimatedRotation(
                      turns: _oldest ? 0.5 : 0,
                      duration: Duration(milliseconds: reduced ? 0 : 190),
                      child: const Icon(Icons.sort_rounded)))
            ]),
            if (all.isNotEmpty &&
                !['Transferencias', 'Ajustes', 'Metas'].contains(_filter))
              _buildSummaryBar(all),
            if (all.isEmpty)
              Padding(
                  padding: const EdgeInsets.symmetric(vertical: 40),
                  child: Column(children: [
                    Icon(
                        _hasActiveFilters
                            ? Icons.search_off_rounded
                            : Icons.receipt_long_outlined,
                        color: AppTheme.secondary,
                        size: 44),
                    const SizedBox(height: 14),
                    Text(
                        _hasActiveFilters
                            ? 'No hay coincidencias'
                            : 'Aún no hay movimientos',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 12),
                    if (_hasActiveFilters)
                      OutlinedButton(
                          onPressed: _reset,
                          child: const Text('Quitar filtros y búsqueda'))
                    else
                      FilledButton.icon(
                          onPressed: () => openAddTransaction(context),
                          icon: const Icon(Icons.add),
                          label: const Text('Agregar movimiento'))
                  ])),
            for (var i = 0; i < pageItems.length; i++) ...[
              if (i == 0 ||
                  !DateUtils.isSameDay(
                      pageItems[i].date, pageItems[i - 1].date))
                Padding(
                    padding: const EdgeInsets.fromLTRB(3, 18, 0, 9),
                    child: Text(
                        MaterialLocalizations.of(context)
                                .formatMediumDate(pageItems[i].date) +
                            ' · ' +
                            pageItems[i].date.year.toString(),
                        style: GoogleFonts.beVietnamPro(
                            fontSize: 13,
                            color: AppTheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600))),
              _row(pageItems[i], i, reduced)
            ],
            if (totalPages > 1)
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                IconButton(
                    tooltip: 'Primera página',
                    onPressed: safePage == 0 ? null : () => _page(0),
                    icon: const Icon(Icons.first_page_rounded)),
                IconButton(
                    tooltip: 'Anterior',
                    onPressed: safePage == 0 ? null : () => _page(safePage - 1),
                    icon: const Icon(Icons.chevron_left_rounded)),
                Flexible(
                    child: FittedBox(
                        child: Text('${safePage + 1} de $totalPages'))),
                IconButton(
                    tooltip: 'Siguiente',
                    onPressed: safePage + 1 >= totalPages
                        ? null
                        : () => _page(safePage + 1),
                    icon: const Icon(Icons.chevron_right_rounded)),
                IconButton(
                    tooltip: 'Última página',
                    onPressed: safePage + 1 >= totalPages
                        ? null
                        : () => _page(totalPages - 1),
                    icon: const Icon(Icons.last_page_rounded))
              ])
          ];
          return Column(children: [
            Padding(
                padding: EdgeInsets.fromLTRB(side, 12, side, 8),
                child: Row(children: [
                  Expanded(child: _buildSearchBar()),
                  const SizedBox(width: 6),
                  IconButton.filledTonal(
                      key: OnboardingTargets.filters,
                      tooltip: 'Filtros',
                      isSelected: showFilters,
                      onPressed: () {
                        FocusScope.of(context).unfocus();
                        _top();
                        setState(() => _expanded = !_expanded);
                      },
                      icon: Badge.count(
                          count: filters.length,
                          isLabelVisible: filters.isNotEmpty,
                          child: Icon(
                              showFilters ? Icons.close : Icons.tune_rounded))),
                ])),
            Expanded(
                child: ListView(
                    controller: _scroll,
                    padding: EdgeInsets.fromLTRB(side, 0, side, 24),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                  Wrap(alignment: WrapAlignment.spaceBetween, children: [
                    TextButton.icon(
                        onPressed: () =>
                            openRecurringTransactionsScreen(context),
                        icon: const Icon(Icons.repeat_rounded, size: 18),
                        label: const Text('Recurrentes')),
                    TextButton.icon(
                        key: OnboardingTargets.exportButton,
                        onPressed: () => openExportScreen(context,
                            selection: _hasActiveFilters
                                ? List.unmodifiable(all)
                                : null),
                        icon: const Icon(Icons.ios_share_rounded, size: 18),
                        label: const Text('Exportar'))
                  ]),
                  if (filters.isNotEmpty && !showFilters)
                    Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                            onPressed: () => setState(() => _expanded = true),
                            child: Text(filters.join(' · ')))),
                  ...rows
                ]))
          ]);
        });
  }

  final _scroll = ScrollController();
  void _top() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _page(int page) {
    _top();
    setState(() => _currentPage = page);
  }

  Widget _row(TransactionModel t, int i, bool reduced) {
    final tile = TransactionTile(
        transaction: t,
        onEdit: () => openAddTransaction(context, transaction: t),
        onDelete: () => _delete(t));
    if (reduced || _searchQuery.isNotEmpty || i >= 4) return tile;
    return FadeSlideIn(
        key: ValueKey(t.id),
        delay: Duration(milliseconds: i * 32),
        child: tile);
  }
}
