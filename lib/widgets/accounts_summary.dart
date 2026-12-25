import '../widgets/interactive_surface.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/account.dart';
import '../screens/accounts_screen.dart';
import '../theme/app_theme.dart';
import '../utils/account_colors.dart';
import 'masked_balance.dart';

/// Tarjeta que muestra en qué bolsillos está el dinero del usuario, con
/// acceso directo a agregarlos o administrarlos (Mis bolsillos).
class AccountsSummaryCard extends StatefulWidget {
  final List<AccountModel> accounts;
  final VoidCallback onAdd;

  const AccountsSummaryCard(
      {super.key, required this.accounts, required this.onAdd});

  @override
  State<AccountsSummaryCard> createState() => _AccountsSummaryCardState();
}

class _AccountsSummaryCardState extends State<AccountsSummaryCard> {
  final _scroll = ScrollController();
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _move(int direction) {
    if (!_scroll.hasClients) return;
    final pos = _scroll.position;
    final steps =
        (pos.viewportDimension / 174).floor().clamp(1, widget.accounts.length);
    final target = (pos.pixels + direction * 174 * steps)
        .clamp(0.0, pos.maxScrollExtent)
        .toDouble();
    if (MediaQuery.disableAnimationsOf(context)) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(target,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accounts = widget.accounts;
    final onAdd = widget.onAdd;
    return SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
                child: Text('Mis bolsillos',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary))),
            if (accounts.isNotEmpty)
              TextButton(
                  onPressed: () => openAccountsScreen(context),
                  style:
                      TextButton.styleFrom(foregroundColor: AppTheme.secondary),
                  child: const Text('Administrar'))
          ]),
          if (accounts.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: LayoutBuilder(builder: (context, box) {
                  final overflow = accounts.length * 174 - 10 - box.maxWidth;
                  return Row(children: [
                    Expanded(
                        child: Text('Toca un bolsillo para ajustar su saldo.',
                            style: GoogleFonts.beVietnamPro(
                                fontSize: 13,
                                color: AppTheme.onSurfaceVariant))),
                    if (overflow > 0)
                      ListenableBuilder(
                          listenable: _scroll,
                          builder: (_, __) {
                            final offset =
                                _scroll.hasClients ? _scroll.offset : 0;
                            return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                      tooltip: 'Bolsillo anterior',
                                      onPressed:
                                          offset > 0.5 ? () => _move(-1) : null,
                                      icon: const Icon(
                                          Icons.chevron_left_rounded)),
                                  IconButton(
                                      tooltip: 'Bolsillo siguiente',
                                      onPressed: offset < overflow - .5
                                          ? () => _move(1)
                                          : null,
                                      icon: const Icon(
                                          Icons.chevron_right_rounded))
                                ]);
                          })
                  ]);
                })),
          if (accounts.isEmpty)
            InteractiveSurface(
              borderRadius: BorderRadius.circular(14),
              onTap: onAdd,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 18),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                      color: AppTheme.outlineVariant, style: BorderStyle.solid),
                ),
                child: Column(
                  children: [
                    Icon(Icons.add_circle_outline_rounded,
                        color: AppTheme.onSurfaceVariant, size: 22),
                    const SizedBox(height: 6),
                    Text(
                      'Agrega tu primer bolsillo',
                      style: GoogleFonts.beVietnamPro(
                        color: AppTheme.onSurfaceVariant,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            SizedBox(
              height: 54 + MediaQuery.textScalerOf(context).scale(40),
              child: ListView.separated(
                controller: _scroll,
                scrollDirection: Axis.horizontal,
                itemCount: accounts.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, i) {
                  final a = accounts[i];
                  return Material(
                    key: ValueKey(a.id),
                    color: AppTheme.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InteractiveSurface(
                      onTap: () => showEditAccountDialog(context, a),
                      child: Container(
                        width: 164,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Row(children: [
                              Icon(Icons.account_balance_wallet_outlined,
                                  color: AccountColors.forAccount(a), size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Text(a.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.beVietnamPro(
                                          color: AppTheme.onSurfaceVariant,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500))),
                              const SizedBox(width: 4),
                              Icon(Icons.edit_outlined,
                                  size: 15, color: AppTheme.onSurfaceVariant)
                            ]),
                            const SizedBox(height: 10),
                            FittedBox(
                                fit: BoxFit.scaleDown,
                                child: MaskedAmount(
                                  a.balance,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.beVietnamPro(
                                    color: AppTheme.primary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 17,
                                  ),
                                )),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          if (accounts.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(spacing: 8, children: [
                  TextButton.icon(
                      style: TextButton.styleFrom(
                          foregroundColor: AppTheme.secondary),
                      onPressed: onAdd,
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Nuevo bolsillo')),
                  if (accounts.length >= 2)
                    TextButton.icon(
                        style: TextButton.styleFrom(
                            foregroundColor: AppTheme.secondary),
                        onPressed: () =>
                            showTransferSheet(context, accounts: accounts),
                        icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                        label: const Text('Transferir')),
                ])),
        ],
      ),
    );
  }
}
