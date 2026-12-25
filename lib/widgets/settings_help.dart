import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/app_theme.dart';
import '../utils/modal_motion.dart';
import 'app_toast.dart';

const _email = 'appmonedo@gmail.com';
Uri supportDraft({String? id, String? version}) {
  final lines = [
    'Hola, necesito ayuda con…',
    '',
    if (version != null) 'Monedo v$version',
    if (id != null && id.isNotEmpty) 'ID de usuario: $id'
  ];
  return Uri(
      scheme: 'mailto',
      path: _email,
      query: 'subject=' +
          Uri.encodeComponent('Ayuda con Monedo') +
          '&body=' +
          Uri.encodeComponent(lines.join('\n')));
}

class SettingsHelp extends StatefulWidget {
  final String userId;
  final String? joined;
  const SettingsHelp({super.key, required this.userId, this.joined});
  @override
  State<SettingsHelp> createState() => _SettingsHelpState();
}

class _SettingsHelpState extends State<SettingsHelp> {
  late final info = PackageInfo.fromPlatform();
  bool includeId = false;
  Future<void> copy(String text, String message) async {
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) showAppToast(context, message: message);
    } catch (_) {
      if (mounted)
        showAppToast(context, message: 'Selecciona el texto para copiarlo.');
    }
  }

  Future<void> open(Uri url) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted)
      showAppToast(context,
          message: url.scheme == 'mailto'
              ? 'No se pudo abrir el correo. Copia la dirección de soporte.'
              : 'No se pudo abrir el enlace.');
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<PackageInfo>(
      future: info,
      builder: (context, snap) {
        final version = snap.data?.version;
        return Material(
            color: AppTheme.surfaceContainerLowest,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: AppTheme.surfaceVariant)),
            child: Theme(
                data: Theme.of(context)
                    .copyWith(dividerColor: Colors.transparent),
                child: Column(children: [
                  ExpansionTile(
                      expansionAnimationStyle: modalMotion(context),
                      leading: Icon(Icons.support_agent_rounded,
                          color: AppTheme.secondary),
                      title: const Text('Ayuda y soporte',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: const Text('Contactar o consultar mi ID'),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [
                        ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Correo de soporte'),
                            subtitle: const SelectableText(_email),
                            trailing: IconButton(
                                tooltip: 'Copiar correo',
                                onPressed: () => copy(_email, 'Correo copiado'),
                                icon:
                                    const Icon(Icons.copy_rounded, size: 19))),
                        if (widget.joined != null)
                          ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Cuenta creada el'),
                              subtitle: Text(widget.joined!)),
                        if (widget.userId.isNotEmpty) ...[
                          ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('ID de usuario'),
                              subtitle: SelectableText(widget.userId),
                              trailing: IconButton(
                                  tooltip: 'Copiar ID',
                                  onPressed: () =>
                                      copy(widget.userId, 'ID copiado'),
                                  icon: const Icon(Icons.copy_rounded,
                                      size: 19))),
                          CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: includeId,
                              onChanged: (v) =>
                                  setState(() => includeId = v ?? false),
                              title: const Text('Incluir mi ID en el correo'))
                        ],
                        const SizedBox(height: 8),
                        FilledButton.icon(
                            onPressed: () => open(supportDraft(
                                id: includeId ? widget.userId : null,
                                version: version)),
                            icon: const Icon(Icons.mail_outline_rounded,
                                size: 18),
                            label: const Text('Redactar correo'))
                      ]),
                  Divider(
                      height: 1,
                      color: AppTheme.surfaceVariant,
                      indent: 16,
                      endIndent: 16),
                  ExpansionTile(
                      expansionAnimationStyle: modalMotion(context),
                      leading: Image.asset('assets/images/logomonedo_new.png',
                          width: 28, height: 28),
                      title: const Text('Acerca de Monedo',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      subtitle:
                          version == null ? null : Text('Versión $version'),
                      children: [
                        ListTile(
                            title: const Text('Portafolio del creador'),
                            trailing: const Icon(Icons.open_in_new_rounded),
                            onTap: () => open(
                                Uri.parse('https://ericknvp-dev.vercel.app'))),
                        ListTile(
                            title: const Text('Instagram · @ericknvp'),
                            trailing: const Icon(Icons.open_in_new_rounded),
                            onTap: () => open(
                                Uri.parse('https://instagram.com/ericknvp'))),
                        ListTile(
                            title: const Text('Licencias de software'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => showLicensePage(
                                context: context,
                                applicationName: 'Monedo',
                                applicationVersion: version))
                      ])
                ])));
      });
}
