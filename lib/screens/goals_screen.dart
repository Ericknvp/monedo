import '../utils/modal_motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../services/goal_service.dart';

import '../services/transaction_service.dart';
import '../services/image_upload_service.dart';
import '../models/goal.dart';

import '../models/transaction.dart';
import '../theme/app_theme.dart';
import '../utils/currency_formatter.dart';
import '../utils/amount_input_formatter.dart';
import '../utils/onboarding_tour.dart';
import '../widgets/app_text_field.dart';
import '../widgets/app_toast.dart';
import '../widgets/undo_toast.dart';
import '../widgets/branded_loading_screen.dart';
import '../widgets/blurred_image_frame.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/form_kit.dart';
import '../widgets/pressable_scale.dart';
import '../utils/money.dart';
import '../widgets/transaction_detail_sheet.dart';

enum _GoalFilter { active, completed }

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  _GoalFilter _filter = _GoalFilter.active;

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final goalService = GoalService();
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    return StreamBuilder<List<GoalModel>>(
      stream: goalService.getGoals(userId),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: BrandedInlineLoader());
        }

        final goals = snap.data ?? [];

        return Scaffold(
          backgroundColor: AppTheme.background,
          body: goals.isEmpty
              ? _buildEmptyState(context, userId, goalService)
              : _buildGoalsList(context, goals, userId, goalService, isDesktop),
          floatingActionButton: goals.isNotEmpty
              ? FloatingActionButton.extended(
                  backgroundColor: AppTheme.successFixed,
                  foregroundColor: Colors.white,
                  onPressed: () => _showGoalSheet(context, userId, goalService),
                  icon: const Icon(Icons.add_rounded),
                  label: Text(
                    'Crear meta',
                    style:
                        GoogleFonts.beVietnamPro(fontWeight: FontWeight.w600),
                  ),
                )
              : null,
        );
      },
    );
  }

  Widget _buildEmptyState(
      BuildContext context, String userId, GoalService goalService) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: AppTheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Icon(Icons.savings_outlined,
                size: 40, color: AppTheme.outlineVariant),
          ),
          const SizedBox(height: 20),
          Text(
            'Sin metas aún',
            style: GoogleFonts.plusJakartaSans(
              color: AppTheme.primary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Crea tu primera meta de ahorro',
            style: GoogleFonts.beVietnamPro(
                color: AppTheme.onSurfaceVariant, fontSize: 14),
          ),
          const SizedBox(height: 28),
          ElevatedButton.icon(
            key: OnboardingTargets.createGoal,
            onPressed: () => _showGoalSheet(context, userId, goalService),
            icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
            label: const Text('Crear meta'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.successFixed,
              foregroundColor: Colors.white,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoalsList(
    BuildContext context,
    List<GoalModel> goals,
    String userId,
    GoalService goalService,
    bool isDesktop,
  ) {
    final activeGoals = goals.where((g) => !g.isCompleted).toList();
    final completedGoals = goals.where((g) => g.isCompleted).toList();
    // Las pestañas siempre se muestran (aunque todavía no haya ninguna meta
    // completada) para que el filtro sea un lugar predecible, no algo que
    // aparece y desaparece según el estado de las metas.
    final filter = _filter;
    final visibleGoals =
        filter == _GoalFilter.active ? activeGoals : completedGoals;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isDesktop ? 40 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isDesktop) ...[
            Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Metas de ahorro',
                      style: GoogleFonts.plusJakartaSans(
                        color: AppTheme.primary,
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.56,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pequeños pasos llevan a grandes destinos.',
                      style: GoogleFonts.beVietnamPro(
                          color: AppTheme.onSurfaceVariant, fontSize: 14),
                    ),
                  ],
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: () => _showGoalSheet(context, userId, goalService),
                  icon: const Icon(Icons.add_circle_outline_rounded, size: 18),
                  label: const Text('Crear meta'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.successFixed,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 14),
                    elevation: 0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
          ],
          _buildFilterTabs(activeGoals.length, completedGoals.length),
          const SizedBox(height: 20),
          if (visibleGoals.isEmpty)
            _buildFilterEmptyState(context, userId, goalService, filter)
          else if (isDesktop)
            _buildDesktopGrid(context, visibleGoals, userId, goalService,
                showAddTile: filter == _GoalFilter.active)
          else
            _buildMobileList(context, visibleGoals, userId, goalService),
        ],
      ),
    );
  }

  Widget _buildFilterTabs(int activeCount, int completedCount) {
    Widget tab(String label, _GoalFilter value, int count) {
      final selected = _filter == value;
      return Expanded(
        child: PressableScale(
          onTap: () => setState(() => _filter = value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected
                  ? AppTheme.successFixed
                  : AppTheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Text(
              '$label ($count)',
              style: GoogleFonts.beVietnamPro(
                color: selected ? Colors.white : AppTheme.onSurfaceVariant,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        tab('En progreso', _GoalFilter.active, activeCount),
        const SizedBox(width: 10),
        tab('Completadas', _GoalFilter.completed, completedCount),
      ],
    );
  }

  Widget _buildFilterEmptyState(BuildContext context, String userId,
      GoalService goalService, _GoalFilter filter) {
    final isCompletedTab = filter == _GoalFilter.completed;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            Icon(
              isCompletedTab
                  ? Icons.emoji_events_outlined
                  : Icons.check_circle_outline_rounded,
              size: 36,
              color: AppTheme.outlineVariant,
            ),
            const SizedBox(height: 14),
            Text(
              isCompletedTab
                  ? 'Aún no completas ninguna meta'
                  : '¡Completaste todas tus metas activas!',
              style: GoogleFonts.plusJakartaSans(
                color: AppTheme.primary,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              isCompletedTab
                  ? 'Cuando termines de ahorrar una meta, aparecerá aquí.'
                  : 'Crea una nueva meta para seguir ahorrando.',
              textAlign: TextAlign.center,
              style: GoogleFonts.beVietnamPro(
                  color: AppTheme.onSurfaceVariant, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopGrid(
    BuildContext context,
    List<GoalModel> goals,
    String userId,
    GoalService goalService, {
    bool showAddTile = true,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1200 ? 3 : 2;
        return Wrap(
          spacing: 24,
          runSpacing: 24,
          children: [
            ...goals.asMap().entries.map((e) => SizedBox(
                  key: ValueKey(e.value.id),
                  width: (constraints.maxWidth - (columns - 1) * 24) / columns,
                  child: FadeSlideIn(
                    delay: Duration(milliseconds: e.key * 40),
                    child: _GoalCard(
                      goal: e.value,
                      goalService: goalService,
                      userId: userId,
                      onEdit: () => _showGoalSheet(context, userId, goalService,
                          existing: e.value),
                    ),
                  ),
                )),
            if (showAddTile)
              SizedBox(
                width: (constraints.maxWidth - (columns - 1) * 24) / columns,
                height: 200,
                child: PressableScale(
                  onTap: () => _showGoalSheet(context, userId, goalService),
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                          color: AppTheme.outlineVariant,
                          width: 2,
                          style: BorderStyle.solid),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Icon(Icons.add_circle_outline_rounded,
                              size: 28, color: AppTheme.outlineVariant),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Agregar meta',
                          style: GoogleFonts.plusJakartaSans(
                            color: AppTheme.onSurfaceVariant,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildMobileList(
    BuildContext context,
    List<GoalModel> goals,
    String userId,
    GoalService goalService,
  ) {
    return Column(
      children: goals
          .asMap()
          .entries
          .map((e) => Padding(
                key: ValueKey(e.value.id),
                padding: const EdgeInsets.only(bottom: 16),
                child: FadeSlideIn(
                  delay: Duration(milliseconds: e.key * 40),
                  child: _GoalCard(
                    goal: e.value,
                    goalService: goalService,
                    userId: userId,
                    onEdit: () => _showGoalSheet(context, userId, goalService,
                        existing: e.value),
                  ),
                ),
              ))
          .toList(),
    );
  }

  static void _showGoalSheet(
    BuildContext context,
    String userId,
    GoalService goalService, {
    GoalModel? existing,
  }) {
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    if (isDesktop) {
      showDialog(
        context: context,
        animationStyle: modalMotion(context),
        builder: (_) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640, maxHeight: 760),
              child: Material(
                color: AppTheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(28),
                clipBehavior: Clip.antiAlias,
                elevation: 24,
                shadowColor: Colors.black.withOpacity(0.4),
                child: _GoalSheet(
                  userId: userId,
                  goalService: goalService,
                  existing: existing,
                  isDialog: true,
                ),
              ),
            ),
          ),
        ),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      sheetAnimationStyle: modalMotion(context, sheet: true),
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _GoalSheet(
        userId: userId,
        goalService: goalService,
        existing: existing,
      ),
    );
  }
}

// ── Goal Card ─────────────────────────────────────────────────
class _GoalCard extends StatefulWidget {
  final GoalModel goal;
  final GoalService goalService;
  final String userId;
  final VoidCallback onEdit;

  const _GoalCard({
    required this.goal,
    required this.goalService,
    required this.userId,
    required this.onEdit,
  });

  @override
  State<_GoalCard> createState() => _GoalCardState();
}

class _GoalCardState extends State<_GoalCard> {
  bool _hovered = false;
  final _txService = TransactionService();

  // Hoja de detalle completa de la meta: imagen grande, datos, acciones
  // (editar/eliminar/agregar ahorro) e historial de aportes, todo junto.
  void _showDetail(BuildContext context) {
    final original = widget.goal;
    final service = widget.goalService;
    final uid = widget.userId;
    showModalBottomSheet(
      context: context,
      sheetAnimationStyle: modalMotion(context, sheet: true),
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: AppTheme.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StreamBuilder<List<GoalModel>>(
          stream: service.getGoals(uid),
          builder: (sheetCtx, snapshot) {
            final g = snapshot.hasData
                ? snapshot.data!
                    .where((goal) => goal.id == original.id)
                    .firstOrNull
                : original;
            if (g == null || snapshot.hasError)
              return const SafeArea(
                  child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Meta no disponible.')));
            final percent = g.progressPercent;
            final isComplete = g.isCompleted;
            final accentColor =
                isComplete ? AppTheme.secondary : AppTheme.primary;
            final hasImage = g.imageUrl != null && g.imageUrl!.isNotEmpty;
            return FractionallySizedBox(
              heightFactor: 0.92,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: AppTheme.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 220,
                      width: double.infinity,
                      child: hasImage
                          ? BlurredImageFrame(url: g.imageUrl)
                          : _banner(accentColor),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  g.title,
                                  style: GoogleFonts.plusJakartaSans(
                                    color: AppTheme.primary,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (isComplete)
                                Container(
                                  margin: const EdgeInsets.only(left: 10),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: AppTheme.secondaryContainer
                                        .withOpacity(0.5),
                                    borderRadius: BorderRadius.circular(100),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.check_circle_rounded,
                                          color: AppTheme.onSecondaryContainer,
                                          size: 13),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Completada',
                                        style: GoogleFonts.beVietnamPro(
                                          color: AppTheme.onSecondaryContainer,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          if (g.note != null && g.note!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              g.note!,
                              style: GoogleFonts.beVietnamPro(
                                color: AppTheme.onSurfaceVariant,
                                fontSize: 13,
                                fontStyle: FontStyle.italic,
                                height: 1.4,
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Ahorrado',
                                      style: GoogleFonts.beVietnamPro(
                                          color: AppTheme.onSurfaceVariant,
                                          fontSize: 11)),
                                  Text(
                                    CurrencyFormatter.format(g.savedAmount),
                                    style: GoogleFonts.plusJakartaSans(
                                      color: accentColor,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('Meta',
                                      style: GoogleFonts.beVietnamPro(
                                          color: AppTheme.onSurfaceVariant,
                                          fontSize: 11)),
                                  Text(
                                    CurrencyFormatter.format(g.targetAmount),
                                    style: GoogleFonts.plusJakartaSans(
                                      color: AppTheme.primary,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(100),
                            child: LinearProgressIndicator(
                              value: percent,
                              backgroundColor: accentColor.withOpacity(0.1),
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(accentColor),
                              minHeight: 8,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${(percent * 100).toStringAsFixed(1)}% completado',
                                style: GoogleFonts.beVietnamPro(
                                  color: accentColor,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                'Falta: ${CurrencyFormatter.format(g.remaining)}',
                                style: GoogleFonts.beVietnamPro(
                                    color: AppTheme.onSurfaceVariant,
                                    fontSize: 11),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    Navigator.pop(sheetCtx);
                                    _GoalsScreenState._showGoalSheet(
                                        context, uid, service,
                                        existing: g);
                                  },
                                  icon:
                                      const Icon(Icons.edit_outlined, size: 17),
                                  label: const Text('Editar'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppTheme.primary,
                                    side: BorderSide(
                                        color: AppTheme.outlineVariant),
                                    shape: const StadiumBorder(),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 14),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () {
                                    Navigator.pop(sheetCtx);
                                    _confirmDelete(context, g, service);
                                  },
                                  icon: Icon(Icons.delete_outline_rounded,
                                      color: AppTheme.errorRed, size: 17),
                                  label: Text('Archivar',
                                      style:
                                          TextStyle(color: AppTheme.errorRed)),
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(
                                        color:
                                            AppTheme.errorRed.withOpacity(0.4)),
                                    shape: const StadiumBorder(),
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 14),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (!isComplete) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton(
                                onPressed: () =>
                                    _showAddSavings(sheetCtx, g, service),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.secondaryFixed,
                                  foregroundColor: AppTheme.onSecondaryFixed,
                                  shape: const StadiumBorder(),
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  elevation: 0,
                                ),
                                child: Text(
                                  'Agregar ahorro',
                                  style: GoogleFonts.beVietnamPro(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14),
                                ),
                              ),
                            ),
                          ],
                          if (g.savedAmount > 0)
                            Wrap(spacing: 8, children: [
                              TextButton.icon(
                                  icon: const Icon(
                                      Icons.account_balance_wallet_outlined),
                                  label: const Text('Retirar'),
                                  onPressed: () => _showAddSavings(
                                      sheetCtx, g, service,
                                      operation: 'withdrawal')),
                              TextButton.icon(
                                  icon: const Icon(Icons.shopping_bag_outlined),
                                  label: const Text('Comprar con ahorros'),
                                  onPressed: () => _showAddSavings(
                                      sheetCtx, g, service,
                                      operation: 'purchase'))
                            ]),
                          const SizedBox(height: 28),
                          Divider(color: AppTheme.surfaceVariant),
                          const SizedBox(height: 20),
                          Text(
                            'Historial de la meta',
                            style: GoogleFonts.plusJakartaSans(
                              color: AppTheme.primary,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 14),
                          StreamBuilder<List<TransactionModel>>(
                            stream: _txService.getGoalContributions(uid, g.id),
                            builder: (context, snap) {
                              final contributions = snap.data ?? [];
                              if (snap.connectionState ==
                                  ConnectionState.waiting) {
                                return const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 24),
                                  child: Center(
                                      child: BrandedInlineLoader(size: 32)),
                                );
                              }
                              if (snap.hasError)
                                return const Text(
                                    'No se pudo cargar el historial.');
                              final inferred = cents(g.savedAmount) -
                                  contributions.fold<int>(
                                      0,
                                      (sum, t) =>
                                          sum +
                                          (t.kind == MovementKind.saving
                                                  ? 1
                                                  : -1) *
                                              cents(t.amount));
                              final initial = g.initialSaved ??
                                  (inferred > 0 ? units(inferred) : 0.0);
                              return Column(
                                children: [
                                  if (initial > 0)
                                    ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        title: Text(g.initialSaved == null
                                            ? 'Saldo previo estimado'
                                            : 'Ahorro inicial'),
                                        trailing: Text(
                                            CurrencyFormatter.format(initial))),
                                  if (contributions.isEmpty && initial == 0)
                                    const Text('Todavía no hay movimientos.'),
                                  for (var i = 0;
                                      i < contributions.length;
                                      i++) ...[
                                    if (i > 0)
                                      Divider(
                                          height: 1,
                                          color: AppTheme.surfaceVariant),
                                    MouseRegion(
                                      cursor: SystemMouseCursors.click,
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: () {
                                          final item = contributions[i];
                                          showTransactionDetail(sheetCtx,
                                              transaction: item, onEdit: () {},
                                              onDelete: () async {
                                            final confirmed = await showDialog<
                                                    bool>(
                                                context: sheetCtx,
                                                animationStyle: modalMotion(sheetCtx),
                                                builder: (dialog) =>
                                                    AlertDialog(
                                                        title: const Text(
                                                            '¿Deshacer este movimiento?'),
                                                        content: Text(
                                                            'Se revertirá el importe de ${CurrencyFormatter.format(item.amount)}.'),
                                                        actions: [
                                                          TextButton(
                                                              onPressed: () =>
                                                                  Navigator.pop(
                                                                      dialog,
                                                                      false),
                                                              child: const Text(
                                                                  'Cancelar')),
                                                          FilledButton(
                                                              onPressed: () =>
                                                                  Navigator.pop(
                                                                      dialog,
                                                                      true),
                                                              child: const Text(
                                                                  'Deshacer'))
                                                        ]));
                                            if (confirmed != true) return false;
                                            try {
                                              await _txService
                                                  .deleteTransaction(item);
                                              return true;
                                            } catch (error) {
                                              if (sheetCtx.mounted)
                                                showAppToast(sheetCtx,
                                                    message: error
                                                            is LedgerError
                                                        ? error.message
                                                        : 'No se pudo deshacer.');
                                              return false;
                                            }
                                          });
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 10),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 34,
                                                height: 34,
                                                decoration: BoxDecoration(
                                                  color: AppTheme.secondary
                                                      .withOpacity(0.1),
                                                  shape: BoxShape.circle,
                                                ),
                                                child: Icon(
                                                    Icons.savings_rounded,
                                                    color: AppTheme.secondary,
                                                    size: 16),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Text(
                                                  '${contributions[i].kindLabel} · ${contributions[i].date.day}/${contributions[i].date.month}/${contributions[i].date.year}',
                                                  style:
                                                      GoogleFonts.beVietnamPro(
                                                    color: AppTheme
                                                        .onSurfaceVariant,
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                              ),
                                              Text(
                                                CurrencyFormatter.format(
                                                    contributions[i].amount),
                                                style:
                                                    GoogleFonts.plusJakartaSans(
                                                  color: AppTheme.primary,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Icon(Icons.chevron_right_rounded,
                                                  color:
                                                      AppTheme.onSurfaceVariant,
                                                  size: 16),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.goal;
    final percent = g.progressPercent;
    final isComplete = g.isCompleted;
    final accentColor = isComplete ? AppTheme.secondary : AppTheme.primary;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: AppTheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppTheme.primary.withOpacity(_hovered ? 0.08 : 0.04),
              blurRadius: _hovered ? 40 : 20,
              offset: Offset(0, _hovered ? 16 : 8),
            ),
          ],
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _showDetail(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Banner
              SizedBox(
                height: 140,
                width: double.infinity,
                child: ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(20)),
                  child: g.imageUrl != null && g.imageUrl!.isNotEmpty
                      ? BlurredImageFrame(url: g.imageUrl)
                      : _banner(accentColor),
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            g.title,
                            style: GoogleFonts.plusJakartaSans(
                              color: AppTheme.primary,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (isComplete)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color:
                                  AppTheme.secondaryContainer.withOpacity(0.5),
                              borderRadius: BorderRadius.circular(100),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle_rounded,
                                    color: AppTheme.onSecondaryContainer,
                                    size: 13),
                                const SizedBox(width: 4),
                                Text(
                                  'Completada',
                                  style: GoogleFonts.beVietnamPro(
                                    color: AppTheme.onSecondaryContainer,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Creada el ${g.createdAt.day}/${g.createdAt.month}/${g.createdAt.year}',
                      style: GoogleFonts.beVietnamPro(
                          color: AppTheme.onSurfaceVariant, fontSize: 11),
                    ),
                    if (g.note != null && g.note!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        g.note!,
                        style: GoogleFonts.beVietnamPro(
                            color: AppTheme.onSurfaceVariant,
                            fontSize: 12,
                            fontStyle: FontStyle.italic),
                      ),
                    ],
                    const SizedBox(height: 16),

                    // Amounts
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Ahorrado',
                                style: GoogleFonts.beVietnamPro(
                                    color: AppTheme.onSurfaceVariant,
                                    fontSize: 11)),
                            Text(
                              CurrencyFormatter.format(g.savedAmount),
                              style: GoogleFonts.plusJakartaSans(
                                color: accentColor,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('Meta',
                                style: GoogleFonts.beVietnamPro(
                                    color: AppTheme.onSurfaceVariant,
                                    fontSize: 11)),
                            Text(
                              CurrencyFormatter.format(g.targetAmount),
                              style: GoogleFonts.plusJakartaSans(
                                color: AppTheme.primary,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Progress bar
                    ClipRRect(
                      borderRadius: BorderRadius.circular(100),
                      child: LinearProgressIndicator(
                        value: percent,
                        backgroundColor: accentColor.withOpacity(0.1),
                        valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                        minHeight: 8,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${(percent * 100).toStringAsFixed(1)}% completado',
                          style: GoogleFonts.beVietnamPro(
                            color: accentColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          'Falta: ${CurrencyFormatter.format(g.remaining)}',
                          style: GoogleFonts.beVietnamPro(
                              color: AppTheme.onSurfaceVariant, fontSize: 11),
                        ),
                      ],
                    ),

                    // Actions: agregar ahorro (si falta) + ver detalle
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        if (!isComplete) ...[
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => _showAddSavings(
                                  context, widget.goal, widget.goalService),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.secondaryFixed,
                                foregroundColor: AppTheme.onSecondaryFixed,
                                shape: const StadiumBorder(),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                elevation: 0,
                              ),
                              child: Text(
                                'Agregar ahorro',
                                style: GoogleFonts.beVietnamPro(
                                    fontWeight: FontWeight.w700, fontSize: 14),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _showDetail(context),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.primary,
                              side: BorderSide(color: AppTheme.outlineVariant),
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: Text(
                              'Ver',
                              style: GoogleFonts.beVietnamPro(
                                  fontWeight: FontWeight.w700, fontSize: 14),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _banner(Color color) {
    return Container(
      height: 100,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppTheme.primaryContainer, color],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: Icon(Icons.savings_rounded, color: Colors.white54, size: 36),
      ),
    );
  }

  Future<void> _showAddSavings(
      BuildContext context, GoalModel goal, GoalService service,
      {String operation = 'saving'}) async {
    final saving = operation == 'saving', purchase = operation == 'purchase';
    final title = saving
        ? 'Agregar ahorro'
        : purchase
            ? 'Comprar con ahorros'
            : 'Retirar al bolsillo';
    final ctrl = TextEditingController();
    String? accountId, error;
    bool busy = false;
    await showDialog<void>(
        context: context,
        animationStyle: modalMotion(context),
        barrierDismissible: false,
        builder: (dialog) => StatefulBuilder(
            builder: (ctx, refresh) => PopScope(
                canPop: !busy,
                child: AlertDialog(
                    scrollable: true,
                    title: Text(title),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(
                          '${goal.title} · ${saving ? "Falta" : "Disponible"} ${CurrencyFormatter.format(saving ? goal.remaining : goal.savedAmount)}'),
                      const SizedBox(height: 16),
                      AppTextField(
                          controller: ctrl,
                          label: 'Monto',
                          icon: Icons.payments_outlined,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          inputFormatters: [AmountInputFormatter()],
                          autofocus: true),
                      const SizedBox(height: 12),
                      if (!purchase)
                        AccountPickerField(
                            selectedAccountId: accountId,
                            label: saving ? 'Desde' : 'Hacia',
                            onChanged: (id) {
                              if (ctx.mounted) refresh(() => accountId = id);
                            })
                      else
                        const Text(
                            'La compra se registrará como gasto y se descontará solo de esta meta.'),
                      if (error != null)
                        Text(error!, style: TextStyle(color: AppTheme.errorRed))
                    ]),
                    actions: [
                      TextButton(
                          onPressed: busy ? null : () => Navigator.pop(dialog),
                          child: const Text('Cancelar')),
                      FilledButton(
                          onPressed: busy
                              ? null
                              : () async {
                                  if (busy) return;
                                  final value =
                                      CurrencyFormatter.parse(ctrl.text);
                                  if (value == null || value <= 0) {
                                    refresh(() => error =
                                        'Ingresa un monto mayor que cero.');
                                    return;
                                  }
                                  if (!purchase && accountId == null) {
                                    refresh(() =>
                                        error = 'Selecciona un bolsillo.');
                                    return;
                                  }
                                  refresh(() {
                                    busy = true;
                                    error = null;
                                  });
                                  try {
                                    await service.addSavingsToGoal(
                                        goal: goal,
                                        amount: value,
                                        accountId: accountId,
                                        operation: operation);
                                    if (dialog.mounted) Navigator.pop(dialog);
                                    if (context.mounted)
                                      showAppToast(context,
                                          message: 'Movimiento registrado');
                                  } catch (e) {
                                    if (ctx.mounted)
                                      refresh(() {
                                        busy = false;
                                        error = e is LedgerError
                                            ? e.message
                                            : 'No se pudo guardar. Revisa el bolsillo.';
                                      });
                                  }
                                },
                          child: Text(busy ? 'Guardando…' : 'Confirmar'))
                    ]))));
  }

  void _confirmDelete(
      BuildContext context, GoalModel goal, GoalService service) async {
    if (goal.savedAmount != 0) {
      showAppToast(context,
          message: 'Retira o utiliza los ahorros antes de archivar.');
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      animationStyle: modalMotion(context),
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('¿Archivar meta?',
            style: GoogleFonts.plusJakartaSans(
                color: AppTheme.primary, fontWeight: FontWeight.w600)),
        content: Text(
          'Se archivará "${goal.title}". Se conservará su historial.',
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
            child: Text('Archivar',
                style: TextStyle(
                    color: AppTheme.errorRed, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (confirm == true && context.mounted) {
      showUndoToast(
        context,
        message: 'Archivando "${goal.title}"',
        onConfirmed: () => service.deleteGoal(goal.id),
      );
    }
  }
}

// ── Goal Sheet ────────────────────────────────────────────────
class _GoalSheet extends StatefulWidget {
  final String userId;
  final GoalService goalService;
  final GoalModel? existing;
  final bool isDialog;

  const _GoalSheet({
    required this.userId,
    required this.goalService,
    this.existing,
    this.isDialog = false,
  });

  @override
  State<_GoalSheet> createState() => _GoalSheetState();
}

class _GoalSheetState extends State<_GoalSheet> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _targetCtrl;
  late final TextEditingController _noteCtrl;
  late final TextEditingController _initialSavedCtrl;
  bool _isLoading = false;
  // Solo aplica al crear una meta nueva: si ya tenía ahorros previos (fuera
  // de la app) para esto, ese monto inicial se guarda tal cual en la meta
  // SIN descontarlo de ningún bolsillo ni registrar un movimiento, porque no
  // es dinero que esté saliendo ahora del balance.
  bool _hasExistingSavings = false;

  // Imagen: _existingImageUrl es la que ya tenía la meta (al editar);
  // _pickedImage/_pickedBytes son la foto nueva elegida en esta sesión, que
  // se sube a Cloudinary recién al guardar. _pickedBytes se guarda aparte
  // para previsualizar con Image.memory sin depender de dart:io (necesario
  // para que funcione también en web).
  String? _existingImageUrl;
  XFile? _pickedImage;
  Uint8List? _pickedBytes;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final g = widget.existing;
    _titleCtrl = TextEditingController(text: g?.title ?? '');
    _targetCtrl = TextEditingController(
        text: g != null ? CurrencyFormatter.formatNumber(g.targetAmount) : '');
    _existingImageUrl = g?.imageUrl;
    _noteCtrl = TextEditingController(text: g?.note ?? '');
    _initialSavedCtrl = TextEditingController();
  }

  Future<void> _pickImage() async {
    final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      _pickedImage = picked;
      _pickedBytes = bytes;
    });
  }

  void _removeImage() {
    setState(() {
      _pickedImage = null;
      _pickedBytes = null;
      _existingImageUrl = null;
    });
  }

  final _nameFocus = FocusNode(),
      _targetFocus = FocusNode(),
      _initialFocus = FocusNode();
  String? _nameError, _targetError, _initialError;
  Future<void> _save() async {
    if (_isLoading) return;
    final target = CurrencyFormatter.parse(_targetCtrl.text.trim());
    final initial = CurrencyFormatter.parse(_initialSavedCtrl.text);
    setState(() {
      _nameError = _titleCtrl.text.trim().isEmpty
          ? 'Escribe el nombre de la meta'
          : null;
      _targetError = target == null || target <= 0
          ? 'Escribe un objetivo mayor que cero'
          : target < (widget.existing?.savedAmount ?? 0)
              ? 'El objetivo debe cubrir lo que ya ahorraste'
              : null;
      _initialError = !_isEditing &&
              _hasExistingSavings &&
              (initial == null ||
                  initial <= 0 ||
                  (target != null && initial > target))
          ? 'El ahorro debe ser mayor que cero y no superar el objetivo'
          : null;
    });
    if (_nameError != null) {
      _nameFocus.requestFocus();
      return;
    }
    if (_targetError != null || target == null) {
      _targetFocus.requestFocus();
      return;
    }
    if (_initialError != null) {
      _initialFocus.requestFocus();
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _isLoading = true);
    try {
      // Si se eligió una foto nueva, se sube recién ahora (no en cuanto se
      // elige) para no gastar cupo de Cloudinary si al final no se guarda.
      String? imageUrl = _existingImageUrl;
      if (_pickedImage != null) {
        imageUrl = await ImageUploadService().uploadImage(_pickedImage!);
        if (!mounted) return;
        if (imageUrl == null) {
          setState(() => _isLoading = false);
          if (mounted) {
            showAppToast(
              context,
              message: 'No se pudo subir la foto, intenta de nuevo',
              icon: Icons.error_outline_rounded,
              accentColor: AppTheme.errorRed,
            );
          }
          return;
        }
      }

      if (_isEditing) {
        await widget.goalService.updateGoal(widget.existing!.copyWith(
          title: _titleCtrl.text.trim(),
          targetAmount: target,
          imageUrl: imageUrl,
          removeImage: imageUrl == null,
          clearNote: _noteCtrl.text.trim().isEmpty,
          note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
        ));
      } else {
        final initialSaved = _hasExistingSavings
            ? (CurrencyFormatter.parse(_initialSavedCtrl.text.trim()) ?? 0)
            : 0.0;
        await widget.goalService.addGoal(GoalModel(
          id: '',
          userId: widget.userId,
          title: _titleCtrl.text.trim(),
          targetAmount: target,
          savedAmount: initialSaved,
          imageUrl: imageUrl,
          note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
          createdAt: DateTime.now(),
        ));
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted)
        showAppToast(context,
            message:
                e is LedgerError ? e.message : "No se pudo guardar la meta.");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameFocus.dispose();
    _targetFocus.dispose();
    _initialFocus.dispose();
    _titleCtrl.dispose();
    _targetCtrl.dispose();
    _noteCtrl.dispose();
    _initialSavedCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.isDialog
        ? _buildDialogBody(context)
        : _buildSheetBody(context);
  }

  /// Campos compartidos entre la hoja de móvil y el diálogo de escritorio —
  /// solo cambia el "chrome" alrededor (handle+título vs. header con ícono
  /// y botón de cierre, footer fijo vs. píldora flotante).
  List<Widget> _buildFields() {
    return [
      AppTextField(
        controller: _titleCtrl,
        focusNode: _nameFocus,
        errorText: _nameError,
        onChanged: (_) {
          if (_nameError != null) setState(() => _nameError = null);
        },
        textInputAction: TextInputAction.next,
        label: 'Nombre de la meta',
        icon: Icons.flag_outlined,
        textCapitalization: TextCapitalization.sentences,
      ),
      const SizedBox(height: 20),
      AppTextField(
        controller: _targetCtrl,
        focusNode: _targetFocus,
        errorText: _targetError,
        onChanged: (_) {
          if (_targetError != null) setState(() => _targetError = null);
        },
        textInputAction: TextInputAction.next,
        label: 'Monto objetivo',
        icon: Icons.savings_outlined,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [AmountInputFormatter()],
      ),
      if (!_isEditing) ...[
        const SizedBox(height: 20),
        Text(
          '¿Ya tienes ahorros fuera de tus bolsillos? Si están en un bolsillo, aporta desde él después de crear la meta.',
          style: GoogleFonts.beVietnamPro(
            color: AppTheme.onSurfaceVariant,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _savingsChoiceChip(
                label: 'Meta nueva',
                selected: !_hasExistingSavings,
                onTap: () => setState(() => _hasExistingSavings = false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _savingsChoiceChip(
                label: 'Ya tengo ahorros',
                selected: _hasExistingSavings,
                onTap: () => setState(() => _hasExistingSavings = true),
              ),
            ),
          ],
        ),
        if (_hasExistingSavings) ...[
          const SizedBox(height: 16),
          AppTextField(
            controller: _initialSavedCtrl,
            focusNode: _initialFocus,
            errorText: _initialError,
            onChanged: (_) {
              if (_initialError != null) setState(() => _initialError = null);
            },
            textInputAction: TextInputAction.next,
            label: 'Cuánto ya tienes ahorrado',
            icon: Icons.account_balance_wallet_outlined,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [AmountInputFormatter()],
          ),
          const SizedBox(height: 8),
          Text(
            'Este monto se suma a la meta directamente, sin descontarse de ningún bolsillo.',
            style: GoogleFonts.beVietnamPro(
              color: AppTheme.onSurfaceVariant,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ],
      const SizedBox(height: 20),
      _buildImagePicker(),
      const SizedBox(height: 20),
      AppTextField(
        controller: _noteCtrl,
        label: 'Nota (opcional)',
        icon: Icons.note_outlined,
        maxLines: 2,
      ),
    ];
  }

  Widget _buildSheetBody(BuildContext context) {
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
              _isEditing ? 'Editar meta' : 'Nueva meta de ahorro',
              style: GoogleFonts.plusJakartaSans(
                color: AppTheme.primary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 24),
            ..._buildFields(),
            const SizedBox(height: 28),
            FullWidthPrimaryButton(
              label: _isEditing ? 'Guardar cambios' : 'Crear meta',
              isLoading: _isLoading,
              onTap: _save,
            ),
          ],
        ),
      ),
    );
  }

  /// Ventana modal centrada (escritorio) — mismo patrón que
  /// [AddTransactionScreen._buildDialog]: header con ícono + título +
  /// subtítulo + botón de cierre, cuerpo scrolleable, footer con un solo
  /// botón flotante fuera del scroll.
  Widget _buildDialogBody(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(36, 26, 36, 16),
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
                            ? Icons.edit_note_rounded
                            : Icons.savings_rounded,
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
                            _isEditing ? 'Editar meta' : 'Nueva meta de ahorro',
                            style: GoogleFonts.plusJakartaSans(
                              color: AppTheme.primary,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Completa los datos de tu meta',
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
                const SizedBox(height: 14),
                ..._buildFields(),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(36, 0, 36, 22),
          child: Row(
            children: [
              const Spacer(),
              FloatingPillButton(
                color: AppTheme.secondary,
                width: 220,
                onTap: _isLoading ? null : _save,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2.4),
                      )
                    : Text(
                        _isEditing ? 'Guardar cambios' : 'Crear meta',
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
    );
  }

  Widget _buildImagePicker() {
    final hasImage = _pickedBytes != null ||
        (_existingImageUrl != null && _existingImageUrl!.isNotEmpty);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Foto de la meta (opcional)',
          style: GoogleFonts.beVietnamPro(
              color: AppTheme.onSurfaceVariant, fontSize: 13),
        ),
        const SizedBox(height: 8),
        MouseRegion(
          cursor: SystemMouseCursors.click,
          child: PressableScale(
            onTap: _pickImage,
            behavior: HitTestBehavior.opaque,
            child: Container(
              height: 140,
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppTheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppTheme.outlineVariant),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_pickedBytes != null)
                    BlurredImageFrame(bytes: _pickedBytes)
                  else if (_existingImageUrl != null &&
                      _existingImageUrl!.isNotEmpty)
                    BlurredImageFrame(url: _existingImageUrl)
                  else
                    _imagePickerEmptyState(),
                  if (hasImage) ...[
                    Positioned(
                      top: 8,
                      right: 8,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: GestureDetector(
                          onTap: _removeImage,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.55),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close_rounded,
                                color: Colors.white, size: 16),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.55),
                          borderRadius: BorderRadius.circular(100),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.edit_rounded,
                                color: Colors.white, size: 13),
                            const SizedBox(width: 4),
                            Text('Cambiar',
                                style: GoogleFonts.beVietnamPro(
                                    color: Colors.white, fontSize: 11)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _imagePickerEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.add_photo_alternate_outlined,
              color: AppTheme.onSurfaceVariant, size: 28),
          const SizedBox(height: 6),
          Text(
            'Agregar foto',
            style: GoogleFonts.beVietnamPro(
                color: AppTheme.onSurfaceVariant, fontSize: 12.5),
          ),
        ],
      ),
    );
  }

  Widget _savingsChoiceChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return PressableScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color:
              selected ? AppTheme.successFixed : AppTheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(100),
          border: Border.all(
            color: selected ? AppTheme.successFixed : AppTheme.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: GoogleFonts.beVietnamPro(
            color: selected ? Colors.white : AppTheme.onSurfaceVariant,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
