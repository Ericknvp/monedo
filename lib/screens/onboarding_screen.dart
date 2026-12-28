import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/goal_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/account.dart';
import '../models/category.dart';
import '../services/account_service.dart';
import '../services/auth_service.dart';
import '../services/category_service.dart';
import '../services/category_visibility_service.dart';
import '../services/enabled_categories_service.dart';
import '../widgets/setup/stage.dart';
import '../widgets/setup/layout.dart';
import '../widgets/setup/navigation.dart';
import '../widgets/setup/currencies.dart';
import '../widgets/setup/pockets.dart';
import '../widgets/setup/category_grid.dart';
import '../widgets/setup/goal_editor.dart';
import '../widgets/setup/goal_draft.dart';
import '../widgets/setup/summary.dart';
import '../widgets/setup/preview.dart';
import '../utils/category_icons.dart';
import '../utils/currency_formatter.dart';

import 'accounts_screen.dart';
import 'categories_screen.dart';

class OnboardingScreen extends StatefulWidget {
  final FutureOr<void> Function() onFinish;
  final String? displayName;
  final bool newAccount;
  final bool showWelcome;
  final bool showCurrency;
  final bool showAccounts;
  final bool showCategories;

  const OnboardingScreen({
    super.key,
    required this.onFinish,
    this.displayName,
    this.newAccount = false,
    this.showWelcome = true,
    this.showCurrency = false,
    this.showAccounts = false,
    this.showCategories = false,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final _accountService = AccountService();
  late final _categoryService = CategoryService();
  late final _categoryVisibilityService = CategoryVisibilityService();
  StreamSubscription<List<AccountModel>>? _accountsSub;
  StreamSubscription<List<CategoryModel>>? _customCategoriesSub;
  StreamSubscription<Set<String>>? _disabledCategoriesSub;

  late final _steps = [
    if (widget.showWelcome || widget.newAccount) SetupStage.welcome,
    if (widget.showCurrency) SetupStage.currency,
    if (widget.showAccounts) SetupStage.accounts,
    if (widget.showCategories) SetupStage.categories,
    if (widget.newAccount) SetupStage.goal,
    if (widget.newAccount ||
        widget.showCurrency ||
        widget.showAccounts ||
        widget.showCategories)
      SetupStage.summary,
  ];

  int _page = 0;
  Currency? _selectedCurrency;
  List<AccountModel> _accounts = [];
  bool _accountsLoaded = false;

  List<CategoryModel> _customCategories = [];
  Set<String> _disabledCategories = {};
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.showAccounts) {
      final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
      _accountsSub = _accountService.getAccounts(userId).listen((accounts) {
        if (!mounted) return;
        setState(() {
          _accounts = accounts;
          _accountsLoaded = true;
        });
      });
    }
    if (widget.showCategories) {
      final userId = FirebaseAuth.instance.currentUser?.uid ?? '';
      _customCategoriesSub =
          _categoryService.getCategories(userId).listen((categories) {
        if (mounted) setState(() => _customCategories = categories);
      });
      _disabledCategoriesSub =
          _categoryVisibilityService.getDisabled(userId).listen((disabled) {
        if (mounted) setState(() => _disabledCategories = disabled);
      });
    }
  }

  @override
  void dispose() {
    _accountsSub?.cancel();
    _customCategoriesSub?.cancel();
    _disabledCategoriesSub?.cancel();

    super.dispose();
  }

  final draft = SetupGoalDraft();
  late (String, String, String) previousGoal;
  bool skipped = false, goalCreated = false, editing = false, reverse = false;
  String get uid => FirebaseAuth.instance.currentUser?.uid ?? '';
  SetupStage get stage => _steps[_page];
  final pending = <String, bool>{};
  Set<String> get enabled => {
        for (final name in kDefaultCategoryIcons.keys)
          if (!(pending[name] ?? _disabledCategories.contains(name))) name,
        for (final c in _customCategories) c.name,
      };
  bool get ready => switch (stage) {
        SetupStage.currency => _selectedCurrency != null,
        SetupStage.accounts => _accounts.isNotEmpty,
        SetupStage.goal => draft.valid,
        _ => pending.isEmpty,
      };
  void go(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      reverse = index < _page;
      _page = index;
    });
  }

  void back() {
    if (editing) {
      if (stage == SetupStage.goal) {
        draft.title = previousGoal.$1;
        draft.target = previousGoal.$2;
        draft.saved = previousGoal.$3;
      }
      if (stage == SetupStage.currency) {
        _selectedCurrency = CurrencyFormatter.current;
      }
      editing = false;
      go(_steps.length - 1);
    } else if (_page > 0) {
      go(_page - 1);
    }
  }

  void report(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> toggle(String name) async {
    if (pending.containsKey(name)) return;
    final disable = enabled.contains(name);
    setState(() => pending[name] = disable);
    try {
      await _categoryVisibilityService.setDisabled(
          userId: uid, category: name, disabled: disable);
      if (mounted) {
        _disabledCategories = {..._disabledCategories};
        if (disable) {
          _disabledCategories.add(name);
        } else {
          _disabledCategories.remove(name);
        }
      }
    } catch (_) {
      report('No pudimos guardar la categoría. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => pending.remove(name));
    }
  }

  Future<void> next({bool skip = false}) async {
    if (_saving || (!ready && !skip)) return;
    setState(() => _saving = true);
    try {
      if (stage == SetupStage.currency) {
        final c = _selectedCurrency!;
        await AuthService().updateCurrency(c.code);
        if (!mounted) return;
        if (CurrencyFormatter.current != c) {
          draft.changeCurrency(c);
          CurrencyFormatter.setCurrency(c.code);
        }
      }
      if (stage == SetupStage.goal) skipped = skip;
      if (_page == _steps.length - 1) {
        if (widget.showWelcome) {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setBool('has_seen_onboarding', true);
        }
        if (!mounted) return;
        if (_steps.contains(SetupStage.goal) && !skipped && !goalCreated) {
          await GoalService().addGoal(draft.create(uid));
          goalCreated = true;
        }
        if (mounted && widget.showCategories) {
          await EnabledCategoriesService().publish(uid);
        }
        if (mounted) await widget.onFinish();
      } else {
        final destination = editing ? _steps.length - 1 : _page + 1;
        editing = false;
        go(destination);
      }
    } catch (_) {
      report(
          'No pudimos guardar los cambios. Revisa tu conexión y vuelve a intentarlo.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget content() {
    switch (stage) {
      case SetupStage.welcome:
        if (!widget.newAccount) {
          return const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.sync_rounded),
            title: Text('En tu celular y en la web'),
            subtitle: Text(
                'Usa la misma cuenta para consultar tus movimientos desde cualquier dispositivo.'),
          );
        }
        return Column(children: [
          for (final item in const [
            (Icons.wallet_outlined, 'Organiza tus bolsillos'),
            (Icons.category_outlined, 'Personaliza tus categorías'),
            (Icons.flag_outlined, 'Define tu primera meta')
          ])
            ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(item.$1),
                title: Text(item.$2))
        ]);
      case SetupStage.currency:
        return SetupCurrencies(
            value: _selectedCurrency,
            choose: (c) => setState(() => _selectedCurrency = c));
      case SetupStage.accounts:
        return !_accountsLoaded
            ? const Center(child: CircularProgressIndicator())
            : SetupPockets(
                accounts: _accounts,
                add: (preset) =>
                    showAddAccountSheet(context, userId: uid, preset: preset));
      case SetupStage.categories:
        return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${enabled.length} activas',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              SetupCategoryGrid(
                  items: {
                    ...kDefaultCategoryIcons,
                    for (final c in _customCategories) c.name: c.icon
                  },
                  enabled: enabled,
                  toggle: (n) => kDefaultCategoryIcons.containsKey(n) &&
                          !pending.containsKey(n)
                      ? () => toggle(n)
                      : null),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                  onPressed: () => showAddCategorySheet(context,
                          userId: uid,
                          existingNames: {
                            ...kDefaultCategoryIcons.keys,
                            ..._customCategories.map((c) => c.name)
                          }),
                  icon: const Icon(Icons.add),
                  label: const Text('Crear categoría'))
            ]);
      case SetupStage.goal:
        return SetupGoalEditor(draft: draft, changed: () => setState(() {}));
      case SetupStage.summary:
        return SetupSummary(
            rows: {
              if (widget.showCurrency)
                SetupStage.currency:
                    '${_selectedCurrency!.name} · ${_selectedCurrency!.code}',
              if (widget.showAccounts)
                SetupStage.accounts: _accounts.map((a) => a.name).join(', '),
              if (widget.showCategories)
                SetupStage.categories: '${enabled.length} activas',
              if (_steps.contains(SetupStage.goal))
                SetupStage.goal: skipped
                    ? 'Para después'
                    : '${draft.title.trim()} · ${CurrencyFormatter.format(draft.amount!)}'
            },
            edit: (s) {
              previousGoal = (draft.title, draft.target, draft.saved);
              editing = true;
              go(_steps.indexOf(s));
            });
    }
  }

  Widget preview(bool wide) {
    final c = _selectedCurrency ?? CurrencyFormatter.current;
    final (caption, value) = switch (stage) {
      SetupStage.welcome => ('Tu dinero', 'A tu manera'),
      SetupStage.currency => (
          'Ejemplo en ${c.code}',
          '${c.symbol}${CurrencyFormatter.formatNumber(12500, currency: c)}'
        ),
      SetupStage.accounts => (
          'Saldo total',
          CurrencyFormatter.format(
              _accounts.fold<double>(0, (v, a) => v + a.balance))
        ),
      SetupStage.categories => (
          'Categorías activas',
          '${enabled.length} de ${kDefaultCategoryIcons.length + _customCategories.length}'
        ),
      SetupStage.goal => (
          'Objetivo',
          CurrencyFormatter.format(draft.amount ?? 0)
        ),
      SetupStage.summary => ('Configuración', 'Todo listo')
    };
    return SetupPreview(
        stage: stage,
        symbol: c.symbol,
        caption: caption,
        value: value,
        wide: wide);
  }

  @override
  Widget build(BuildContext context) {
    final last = _page == _steps.length - 1;
    final name = widget.displayName?.trim().split(' ').first;
    return PopScope(
        canPop: _page == 0 && !editing && !_saving,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && !_saving) back();
        },
        child: SetupLayout(
            steps: _steps,
            index: _page,
            reverse: reverse,
            title:
                stage == SetupStage.welcome && name != null && name.isNotEmpty
                    ? '¡Hola, $name!'
                    : null,
            preview: preview,
            content: AbsorbPointer(absorbing: _saving, child: content()),
            actions: SetupNavigation(
                saving: _saving,
                back: _page > 0 || editing ? back : null,
                next: ready ? () => next() : null,
                skip: stage == SetupStage.goal ? () => next(skip: true) : null,
                label: editing
                    ? 'Volver al resumen'
                    : stage == SetupStage.welcome
                        ? 'Empezar'
                        : last
                            ? 'Finalizar'
                            : stage == SetupStage.goal
                                ? 'Revisar meta'
                                : 'Continuar')));
  }
}
