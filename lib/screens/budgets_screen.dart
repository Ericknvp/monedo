import '../utils/modal_motion.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/category.dart';
import '../models/budget.dart';
import '../services/category_service.dart';
import '../services/budget_service.dart';
import '../theme/app_theme.dart';
import '../utils/category_icons.dart';
import '../widgets/budget_panel.dart';
import '../services/transaction_service.dart';
import '../models/transaction.dart';
import '../utils/category_visibility.dart';

import '../widgets/budget_editor.dart';

/// Abre "Presupuestos": como una ventana modal centrada (con fondo
/// oscurecido) en escritorio, o a pantalla completa en móvil.
Future<void> openBudgetsScreen(BuildContext context) {
  final isDesktop = MediaQuery.of(context).size.width >= 900;

  if (isDesktop) {
    return showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar',
      barrierColor: Colors.black.withOpacity(0.55),
      transitionDuration: dialogDuration(context),
      pageBuilder: (_, __, ___) => const BudgetsScreen(isDialog: true),
      transitionBuilder: revealDialog,
    );
  }

  return Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const BudgetsScreen()),
  );
}

class BudgetsScreen extends StatefulWidget {
  final bool isDialog;
  // Incrustada como sección propia del menú lateral de escritorio: sin
  // AppBar ni botón de volver (el encabezado ya lo pone el panel principal).
  final bool embedded;

  const BudgetsScreen({
    super.key,
    this.isDialog = false,
    this.embedded = false,
  });

  @override
  State<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends State<BudgetsScreen> {
  final _categoryService = CategoryService();
  final _budgetService = BudgetService();

  final _tx = TransactionService();
  late final _transactions = _tx.getTransactions(_userId);
  late final _limits = _budgetService.getBudgets(_userId);
  late final _records = _categoryService.getCategories(_userId);
  String get _userId => FirebaseAuth.instance.currentUser?.uid ?? '';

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
          'Presupuestos',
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
                        child: Icon(Icons.pie_chart_outline_rounded,
                            color: AppTheme.secondary, size: 20),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          'Presupuestos',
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
      builder: (context, customSnap) {
        final custom = customSnap.data ?? [];
        return ValueListenableBuilder<Set<String>>(
          valueListenable: CategoryVisibilityRegistry.disabled,
          builder: (context, disabledDefaults, __) {
            final categories = <String>[
              ...kDefaultCategoryIcons.keys.where(
                  (n) => n != 'Transferencia' && !disabledDefaults.contains(n)),
              ...custom.map((c) => c.name),
            ];

            return StreamBuilder<List<BudgetModel>>(
              stream: _limits,
              builder: (context, budgetSnap) {
                final budgets = <String, BudgetModel>{
                  for (final b in (budgetSnap.data ?? const <BudgetModel>[]))
                    b.category: b,
                };

                final content = StreamBuilder<List<TransactionModel>>(
                    stream: _transactions,
                    builder: (context, tx) {
                      if (customSnap.hasError ||
                          budgetSnap.hasError ||
                          tx.hasError)
                        return const Center(
                            child: Text(
                                'No se pudieron cargar los presupuestos.'));
                      if (!customSnap.hasData ||
                          !budgetSnap.hasData ||
                          !tx.hasData)
                        return const Center(child: CircularProgressIndicator());
                      final now = DateTime.now();
                      final spent = _tx.getExpensesByCategory(tx.data!
                          .where((t) =>
                              t.date.year == now.year &&
                              t.date.month == now.month)
                          .toList());
                      return SingleChildScrollView(
                          padding: EdgeInsets.all(isDialog ? 24 : 18),
                          child: BudgetPanel(
                              categories: categories,
                              budgets: budgets,
                              spent: spent,
                              edit: (n) => showBudgetEditor(context,
                                  userId: _userId,
                                  category: n,
                                  current: budgets[n])));
                    });
                if (isDialog) return content;
                return Center(
                  child: ConstrainedBox(
                    constraints:
                        BoxConstraints(maxWidth: isDesktop ? 640 : 700),
                    child: content,
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
