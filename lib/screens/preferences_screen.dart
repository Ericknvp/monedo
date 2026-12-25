import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/preferences_section.dart';

/// Sección "Preferencias" como su propio destino del menú (escritorio).
class PreferencesScreen extends StatelessWidget {
  /// Se llama tras guardar un nombre de usuario nuevo, para que el dashboard
  /// refresque el usuario que tiene en caché (saludo, avatar, etc.).
  final VoidCallback? onUsernameChanged;

  const PreferencesScreen({super.key, this.onUsernameChanged});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(28, 22, 28, 36),
        child: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: PreferencesSection(
                    showQuickLinks: false,
                    onUsernameChanged: onUsernameChanged))));
  }
}
