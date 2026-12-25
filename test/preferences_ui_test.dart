import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:monedo/models/user_model.dart';
import 'package:monedo/services/auth_service.dart';
import 'package:monedo/widgets/desktop_sidebar.dart';
import 'package:monedo/widgets/preferences_section.dart';
import 'package:monedo/widgets/telegram_link_section.dart';
import 'package:monedo/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Auth extends Fake implements AuthService {
  @override
  bool get hasPasswordProvider => true;
  @override
  Future<UserModel?> getCurrentUserData() async => null;
  @override
  Future<String?> updateUsername(String newUsername) async => throw Exception();
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);
  for (final width in [320, 390, 900, 1440]) {
    testWidgets('Ajustes y menú sin barra visible a $width', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width.toDouble(), 600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final desktop = width >= 900;
      await tester.pumpWidget(MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
              body: Row(children: [
            if (desktop)
              DesktopSidebar(
                  index: 7,
                  onSelect: (_) {},
                  username: 'Usuario',
                  onLogout: () {}),
            Expanded(
                child: SingleChildScrollView(
                    padding: const EdgeInsets.all(14),
                    child: PreferencesSection(
                        auth: _Auth(),
                        showReminders: false,
                        showQuickLinks: !desktop,
                        connection: TelegramLinkCard(
                            linked: width == 390,
                            onTap: () {},
                            onUnlink: () {}))))
          ]))));
      await tester.pumpAndSettle();
      expect(find.text('Movimientos recurrentes'), findsOneWidget);
      expect(
          find.text('Mis bolsillos'), desktop ? findsNothing : findsOneWidget);
      if (desktop) {
        final bar = find.descendant(
            of: find.byType(DesktopSidebar), matching: find.byType(Scrollbar));
        expect(bar, findsNothing);
        await tester.tap(
            find.byTooltip(width == 900 ? 'Expandir menú' : 'Plegar menú'));
        await tester.pumpAndSettle();
        expect(bar, findsNothing);
      }
      await tester.tap(find.byIcon(Icons.edit_outlined).first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'demo');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No se guardó el nombre'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
