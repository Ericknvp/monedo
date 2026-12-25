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
import '../widgets/goal_tile.dart';
import '../widgets/goal_operation.dart';
import '../widgets/masked_balance.dart';
import '../widgets/app_date_picker.dart';
import '../widgets/form_kit.dart';
import '../widgets/pressable_scale.dart';
import '../utils/money.dart';
import '../widgets/transaction_detail_sheet.dart';

enum _GoalFilter { all, active, completed, archived }

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key, this.service, this.userId, this.transactions});
  final GoalService? service;
  final TransactionService? transactions;
  final String? userId;
  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  late final uid =
      widget.userId ?? FirebaseAuth.instance.currentUser?.uid ?? '';
  late final service = widget.service ?? GoalService();
  late final tx = widget.transactions ?? TransactionService();
  late Stream<List<GoalModel>> source =
      service.getGoals(uid, includeArchived: true);
  _GoalFilter filter = _GoalFilter.all;
  bool byProgress = false;
  void create() {
    setState(() => filter = _GoalFilter.all);
    _showGoalSheet(context, uid, service);
  }

  Widget createButton() => FilledButton.icon(
      key: OnboardingTargets.createGoal,
      onPressed: create,
      icon: const Icon(Icons.add_rounded, size: 19),
      label: const Text('Crear meta'),
      style: FilledButton.styleFrom(
          backgroundColor: AppTheme.successFixed,
          foregroundColor: Colors.white,
          minimumSize: const Size(0, 46)));
  @override
  Widget build(BuildContext context) => StreamBuilder<List<GoalModel>>(
      stream: source,
      builder: (context, snap) {
        if (snap.hasError)
          return Center(
              child: OutlinedButton.icon(
                  onPressed: () => setState(() =>
                      source = service.getGoals(uid, includeArchived: true)),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar cargar metas')));
        if (!snap.hasData) return const Center(child: BrandedInlineLoader());
        final goals = snap.data!;
        if (goals.isEmpty)
          return Center(
              child: SingleChildScrollView(
                  padding: const EdgeInsets.all(26),
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 370),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                                color: AppTheme.secondaryContainer,
                                shape: BoxShape.circle),
                            child: Icon(Icons.flag_rounded,
                                color: AppTheme.onSecondaryContainer,
                                size: 46)),
                        const SizedBox(height: 22),
                        Text('¿Para qué quieres ahorrar?',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.w800,
                                fontSize: 23,
                                color: AppTheme.primary)),
                        const SizedBox(height: 12),
                        Text(
                            'Elige un objetivo y aparta dinero desde tus bolsillos. Puedes retirarlo cuando lo necesites.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: AppTheme.onSurfaceVariant, height: 1.5)),
                        const SizedBox(height: 24),
                        createButton()
                      ]))));
        final current = goals.where((g) => !g.archived).toList();
        final active = current.where((g) => !g.isCompleted).toList();
        final finished = current.length - active.length;
        final archive = goals.length - current.length;
        final visible = goals
            .where((g) => switch (filter) {
                  _GoalFilter.all => !g.archived,
                  _GoalFilter.active => !g.archived && !g.isCompleted,
                  _GoalFilter.completed => !g.archived && g.isCompleted,
                  _GoalFilter.archived => g.archived
                })
            .toList();
        if (byProgress)
          visible
              .sort((a, b) => b.progressPercent.compareTo(a.progressPercent));
        final saved = moneyTotal(current.map((g) => g.savedAmount));
        final pending = moneyTotal(active.map((g) => g.remaining));
        return LayoutBuilder(builder: (context, box) {
          final wide = box.maxWidth >= 720;
          final edge = wide ? 28.0 : 14.0;
          Widget metric(String label, double value) =>
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label,
                    style: const TextStyle(
                        color: AppTheme.secondaryFixed,
                        fontSize: 13,
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 5),
                FittedBox(
                    fit: BoxFit.scaleDown,
                    child: MaskedAmount(value,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: wide ? 30 : 23,
                            fontWeight: FontWeight.w800,
                            color: Colors.white)))
              ]);
          return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(edge, wide ? 22 : 14, edge, 32),
              child: Center(
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1240),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                                padding: EdgeInsets.fromLTRB(
                                    wide ? 24 : 16, 16, wide ? 24 : 16, 12),
                                decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(22),
                                    gradient: const LinearGradient(colors: [
                                      AppTheme.navyFixed,
                                      Color(0xff104654)
                                    ], end: Alignment.bottomRight)),
                                child: Column(children: [
                                  Row(children: [
                                    Expanded(child: metric('En metas', saved)),
                                    const SizedBox(width: 14),
                                    Expanded(
                                        child: metric('Falta ahorrar', pending))
                                  ]),
                                  const Divider(
                                      height: 22, color: Colors.white24),
                                  Row(children: [
                                    Expanded(
                                        child: Text(
                                            '${active.length} en curso   ·   $finished ${finished == 1 ? 'completada' : 'completadas'}',
                                            style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 13))),
                                    const BalanceVisibilityToggle(
                                        color: AppTheme.secondaryFixed)
                                  ])
                                ])),
                            const SizedBox(height: 18),
                            Row(children: [
                              Expanded(
                                  child: Text('Mis metas',
                                      style: GoogleFonts.plusJakartaSans(
                                          color: AppTheme.primary,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 18))),
                              IconButton(
                                  tooltip: byProgress
                                      ? 'Ordenar por creación'
                                      : 'Ordenar por progreso',
                                  onPressed: () =>
                                      setState(() => byProgress = !byProgress),
                                  icon: Icon(byProgress
                                      ? Icons.trending_up_rounded
                                      : Icons.sort_rounded)),
                              const SizedBox(width: 4),
                              createButton()
                            ]),
                            const SizedBox(height: 8),
                            Wrap(spacing: 6, runSpacing: 2, children: [
                              for (final item in [
                                (_GoalFilter.all, 'Todas'),
                                (_GoalFilter.active, 'En curso'),
                                (_GoalFilter.completed, 'Completadas'),
                                if (archive > 0 ||
                                    filter == _GoalFilter.archived)
                                  (
                                    _GoalFilter.archived,
                                    'Archivadas ($archive)'
                                  )
                              ])
                                ChoiceChip(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 2),
                                    labelPadding: const EdgeInsets.symmetric(
                                        horizontal: 7),
                                    labelStyle: const TextStyle(fontSize: 12),
                                    showCheckmark: false,
                                    selectedColor: AppTheme.secondaryContainer,
                                    label: Text(item.$2),
                                    selected: filter == item.$1,
                                    onSelected: (_) =>
                                        setState(() => filter = item.$1))
                            ]),
                            const SizedBox(height: 14),
                            if (visible.isEmpty)
                              Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 30),
                                  child: Column(children: [
                                    Text(
                                        current.isEmpty
                                            ? 'Tus metas están archivadas'
                                            : 'No hay metas en este grupo.',
                                        textAlign: TextAlign.center),
                                    TextButton(
                                        onPressed: () => setState(() => filter =
                                            current.isEmpty
                                                ? _GoalFilter.archived
                                                : _GoalFilter.all),
                                        child: Text(current.isEmpty
                                            ? 'Ver archivadas'
                                            : 'Ver todas'))
                                  ])),
                            LayoutBuilder(builder: (context, area) {
                              final cols = area.maxWidth >= 1080
                                  ? 3
                                  : area.maxWidth >= 666
                                      ? 2
                                      : 1;
                              return Wrap(
                                  spacing: 16,
                                  runSpacing: 16,
                                  children: [
                                    for (final g in visible)
                                      SizedBox(
                                          key: ValueKey(g.id),
                                          width: (area.maxWidth -
                                                  (cols - 1) * 16) /
                                              cols,
                                          child: GoalTile(
                                              goal: g,
                                              detail: () => detail(g),
                                              action: () {
                                                if (g.archived) {
                                                  restore(g);
                                                } else {
                                                  operate(
                                                      context,
                                                      g,
                                                      g.isCompleted
                                                          ? 'purchase'
                                                          : 'saving');
                                                }
                                              }))
                                  ]);
                            })
                          ]))));
        });
      });
  Future<void> restore(GoalModel g) async {
    try {
      await service.restore(g);
      if (!mounted) return;
      setState(() => filter = _GoalFilter.all);
      showAppToast(context, message: 'Meta restaurada');
    } catch (_) {
      if (mounted)
        showAppToast(context, message: 'No se pudo restaurar la meta.');
    }
  }

  Future<void> operate(BuildContext host, GoalModel g, String operation) async {
    final editor =
        GoalOperation(goal: g, service: service, operation: operation);
    final done = MediaQuery.sizeOf(host).width >= 900
        ? await showDialog<bool>(
            context: host,
            animationStyle: modalMotion(host),
            barrierDismissible: false,
            builder: (_) => Dialog(
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: MediaQuery.removeViewInsets(
                        context: host, removeBottom: true, child: editor))))
        : await showModalBottomSheet<bool>(
            context: host,
            useSafeArea: true,
            isScrollControlled: true,
            enableDrag: false,
            isDismissible: false,
            sheetAnimationStyle: modalMotion(host, sheet: true),
            builder: (_) => editor);
    if (done == true && mounted) {
      setState(() => filter = _GoalFilter.all);
      showAppToast(context,
          message: operation == 'saving'
              ? 'Aporte guardado'
              : operation == 'purchase'
                  ? 'Compra registrada'
                  : 'Dinero devuelto al bolsillo');
    }
  }

  void detail(GoalModel original) {
    final live = service.getGoals(uid, includeArchived: true);
    final history = tx.getGoalContributions(uid, original.id);
    Widget body(BuildContext host) => StreamBuilder<List<GoalModel>>(
        stream: live,
        builder: (ctx, snapshot) {
          final g = snapshot.hasData
              ? snapshot.data!.where((e) => e.id == original.id).firstOrNull
              : original;
          if (g == null || snapshot.hasError)
            return const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Meta no disponible.'));
          final date = g.deadline;
          final plan = g.monthlyPlan(DateTime.now());
          return SafeArea(
              top: false,
              child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 26),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          Expanded(
                              child: Text(g.title,
                                  style: GoogleFonts.plusJakartaSans(
                                      color: AppTheme.primary,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700))),
                          if (!g.archived)
                            IconButton(
                                tooltip: 'Editar meta',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () {
                                  Navigator.pop(host);
                                  _showGoalSheet(context, uid, service,
                                      existing: g);
                                }),
                          IconButton(
                              tooltip: 'Cerrar',
                              icon: const Icon(Icons.close),
                              onPressed: () => Navigator.pop(host))
                        ]),
                        if (g.imageUrl?.isNotEmpty == true)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: SizedBox(
                                      height: 162,
                                      child:
                                          BlurredImageFrame(url: g.imageUrl)))),
                        if (g.note?.trim().isNotEmpty == true)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(g.note!,
                                  style: TextStyle(
                                      color: AppTheme.onSurfaceVariant))),
                        const SizedBox(height: 8),
                        GoalProgress(g),
                        if (date != null && !g.archived) ...[
                          const SizedBox(height: 14),
                          Text('Fecha objetivo · ' + goalDate(date)),
                          if (plan != null)
                            Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  const Text('Ahorro mensual sugerido · '),
                                  MaskedAmount(plan,
                                      style: TextStyle(
                                          color: AppTheme.secondary,
                                          fontWeight: FontWeight.w700))
                                ]),
                          if (plan != null)
                            const Text(
                                'Incluye este mes y el de la fecha objetivo. No se harán cargos automáticos.',
                                style: TextStyle(fontSize: 12))
                          else if (!g.isCompleted)
                            const Text(
                                'La fecha ya pasó. Puedes editarla y seguir aportando.')
                        ],
                        const SizedBox(height: 18),
                        if (g.archived)
                          OutlinedButton(
                              onPressed: () {
                                Navigator.pop(host);
                                restore(g);
                              },
                              child: const Text('Restaurar meta'))
                        else ...[
                          if (!g.isCompleted)
                            FilledButton.icon(
                                onPressed: () => operate(host, g, 'saving'),
                                icon: const Icon(Icons.add),
                                label: const Text('Aportar a la meta')),
                          if (g.savedAmount > 0)
                            Wrap(
                                alignment: WrapAlignment.spaceEvenly,
                                children: [
                                  TextButton.icon(
                                      icon: const Icon(Icons.south_west_rounded,
                                          size: 17),
                                      onPressed: () =>
                                          operate(host, g, 'withdrawal'),
                                      label: const Text('Retirar')),
                                  TextButton.icon(
                                      icon: const Icon(
                                          Icons.shopping_bag_outlined,
                                          size: 17),
                                      onPressed: () =>
                                          operate(host, g, 'purchase'),
                                      label: const Text('Comprar'))
                                ])
                        ],
                        const Divider(height: 30),
                        Text('Historial',
                            style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.w700, fontSize: 17)),
                        StreamBuilder<List<TransactionModel>>(
                            stream: history,
                            builder: (ctx, snap) {
                              if (snap.hasError)
                                return const Text(
                                    'No se pudo cargar el historial.');
                              if (!snap.hasData)
                                return const LinearProgressIndicator();
                              final items = snap.data!;
                              final inferred = cents(g.savedAmount) -
                                  items.fold<int>(
                                      0,
                                      (total, t) =>
                                          total +
                                          (t.kind == MovementKind.saving
                                                  ? 1
                                                  : -1) *
                                              cents(t.amount));
                              final initial = g.initialSaved ??
                                  (inferred > 0 ? units(inferred) : 0.0);
                              return Column(children: [
                                if (initial > 0)
                                  line(
                                      g.initialSaved == null
                                          ? 'Saldo previo estimado'
                                          : 'Ahorro inicial',
                                      g.createdAt,
                                      initial,
                                      null),
                                if (items.isEmpty && initial == 0)
                                  const Padding(
                                      padding:
                                          EdgeInsets.symmetric(vertical: 20),
                                      child: Text(
                                          'Aquí verás tus aportes, retiros y compras.')),
                                for (final t in items)
                                  line(
                                      t.kindLabel,
                                      t.date,
                                      t.kind == MovementKind.saving
                                          ? t.amount
                                          : -t.amount,
                                      g.archived
                                          ? null
                                          : () => movement(host, t))
                              ]);
                            }),
                        if (!g.archived)
                          TextButton.icon(
                              onPressed: () {
                                if (g.savedAmount != 0) {
                                  showAppToast(host,
                                      message:
                                          'Retira o usa el ahorro antes de archivar.');
                                  return;
                                }
                                Navigator.pop(host);
                                _confirmDelete(context, g, service);
                              },
                              icon:
                                  const Icon(Icons.archive_outlined, size: 18),
                              label: const Text('Archivar meta'))
                      ])));
        });
    if (MediaQuery.sizeOf(context).width >= 900) {
      showDialog<void>(
          context: context,
          animationStyle: modalMotion(context),
          builder: (ctx) => Dialog(
              child: ConstrainedBox(
                  constraints:
                      const BoxConstraints(maxWidth: 540, maxHeight: 730),
                  child: body(ctx))));
    } else {
      showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          useSafeArea: true,
          showDragHandle: true,
          sheetAnimationStyle: modalMotion(context, sheet: true),
          builder: body);
    }
  }

  Widget line(String label, DateTime date, double value, VoidCallback? tap) =>
      InkWell(
          onTap: tap,
          child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(label,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(goalDate(date),
                          style: TextStyle(
                              color: AppTheme.onSurfaceVariant, fontSize: 12))
                    ])),
                Flexible(
                    child: Align(
                        alignment: Alignment.centerRight,
                        child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: MaskedAmount(value,
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: value < 0
                                        ? AppTheme.primary
                                        : AppTheme.secondary))))),
                if (tap != null)
                  const Icon(Icons.chevron_right_rounded, size: 17)
              ])));
  void movement(BuildContext host, TransactionModel item) {
    showTransactionDetail(host,
        service: service, transaction: item, onEdit: () {}, onDelete: () async {
      final confirmed = await showDialog<bool>(
          context: host,
          animationStyle: modalMotion(host),
          builder: (ctx) => AlertDialog(
                  title: const Text('¿Deshacer este movimiento?'),
                  content: const Text(
                      'Se actualizarán los saldos relacionados con este movimiento.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancelar')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Deshacer'))
                  ]));
      if (confirmed != true) return false;
      try {
        await tx.deleteTransaction(item);
        return true;
      } catch (e) {
        if (host.mounted)
          showAppToast(host,
              message: e is LedgerError ? e.message : 'No se pudo deshacer.');
        return false;
      }
    });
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
                shadowColor: Colors.black.withValues(alpha: 0.4),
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
  DateTime? _deadline;
  Future<void> _chooseDate() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final end = DateTime(now.year + 50, 12, 31);
    final selected = await showAppDatePicker(context,
        initialDate: _deadline == null ||
                _deadline!.isBefore(now) ||
                _deadline!.isAfter(end)
            ? now
            : _deadline!,
        firstDate: now,
        lastDate: end);
    if (mounted && selected != null) setState(() => _deadline = selected);
  }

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
    _deadline = g?.deadline;
    _titleCtrl = TextEditingController(text: g?.title ?? '');
    _targetCtrl = TextEditingController(
        text: g != null ? CurrencyFormatter.formatNumber(g.targetAmount) : '');
    _existingImageUrl = g?.imageUrl;
    _noteCtrl = TextEditingController(text: g?.note ?? '');
    _initialSavedCtrl = TextEditingController();
  }

  Future<void> _pickImage() async {
    try {
      final picked = await ImagePicker().pickImage(
          source: ImageSource.gallery, maxWidth: 1600, imageQuality: 85);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pickedImage = picked;
        _pickedBytes = bytes;
      });
    } catch (_) {
      if (mounted)
        showAppToast(context,
            message: "No se pudo abrir la imagen. Prueba con otra foto.");
    }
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
        await widget.goalService.updateGoal(
            widget.existing!.copyWith(
              title: _titleCtrl.text.trim(),
              targetAmount: target,
              imageUrl: imageUrl,
              removeImage: imageUrl == null,
              deadline: _deadline,
              clearDeadline: _deadline == null,
              clearNote: _noteCtrl.text.trim().isEmpty,
              note:
                  _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
            ),
            original: widget.existing);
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
          deadline: _deadline,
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
    return PopScope(
        canPop: !_isLoading,
        child: AbsorbPointer(
            absorbing: _isLoading,
            child: widget.isDialog
                ? _buildDialogBody(context)
                : _buildSheetBody(context)));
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
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
            child: OutlinedButton.icon(
                onPressed: _chooseDate,
                icon: const Icon(Icons.calendar_month_outlined, size: 18),
                label: Text(_deadline == null
                    ? 'Fecha objetivo (opcional)'
                    : goalDate(_deadline!)))),
        if (_deadline != null)
          IconButton(
              tooltip: 'Quitar fecha',
              onPressed: () => setState(() => _deadline = null),
              icon: const Icon(Icons.clear_rounded))
      ]),
      if (!_isEditing) ...[
        SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ya tengo ahorros',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
            subtitle: const Text('Solo dinero que esté fuera de tus bolsillos.',
                style: TextStyle(fontSize: 12)),
            value: _hasExistingSavings,
            onChanged: (v) => setState(() {
                  _hasExistingSavings = v;
                  _initialError = null;
                })),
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
            label: 'Ahorro inicial',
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

  Widget _buildSheetBody(BuildContext context) => SafeArea(
      top: false,
      child: Padding(
          padding:
              EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Flexible(
                child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(children: [
                            Expanded(
                                child: Text(
                                    _isEditing ? 'Editar meta' : 'Nueva meta',
                                    style: GoogleFonts.plusJakartaSans(
                                        color: AppTheme.primary,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w700))),
                            IconButton(
                                tooltip: 'Cerrar',
                                onPressed: _isLoading
                                    ? null
                                    : () => Navigator.pop(context),
                                icon: const Icon(Icons.close_rounded))
                          ]),
                          const SizedBox(height: 14),
                          ..._buildFields()
                        ]))),
            Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                child: FullWidthPrimaryButton(
                    label: _isEditing ? 'Guardar cambios' : 'Crear meta',
                    isLoading: _isLoading,
                    onTap: _save))
          ])));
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
                        color: AppTheme.secondary.withValues(alpha: 0.12),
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
                            'Solo el nombre y el monto son obligatorios.',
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
              height: hasImage ? 140 : 82,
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
                              color: Colors.black.withValues(alpha: 0.55),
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
                          color: Colors.black.withValues(alpha: 0.55),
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
}
