import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/ledger_audit_service.dart';

class LedgerAuditScreen extends StatefulWidget {
  const LedgerAuditScreen({super.key});
  @override
  State<LedgerAuditScreen> createState() => _LedgerAuditScreenState();
}

class _LedgerAuditScreenState extends State<LedgerAuditScreen> {
  late Future<List<String>> _report = _check();
  Future<List<String>> _check() =>
      LedgerAuditService().check(FirebaseAuth.instance.currentUser?.uid ?? '');
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Revisar mis datos')),
      body: Center(
          child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: FutureBuilder<List<String>>(
                  future: _report,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done)
                      return const Center(child: CircularProgressIndicator());
                    final issues = snapshot.data ?? [];
                    return ListView.builder(
                        padding: const EdgeInsets.all(20),
                        itemCount: issues.length + 1,
                        itemBuilder: (context, i) {
                          if (i > 0)
                            return ListTile(
                                leading: const Icon(Icons.info_outline),
                                title: Text(issues[i - 1]));
                          return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                    snapshot.hasError
                                        ? 'No se pudo completar la revisión'
                                        : issues.isEmpty
                                            ? 'Sin incidencias detectadas'
                                            : 'Avisos para revisar (${issues.length})',
                                    style:
                                        Theme.of(context).textTheme.titleLarge),
                                const SizedBox(height: 12),
                                const Text(
                                    'Se revisan vínculos, fechas, posibles duplicados y saldos de metas. Los saldos iniciales antiguos no siempre se pueden verificar. Si acabas de hacer cambios, repite la revisión con conexión. Ningún registro se modifica.'),
                                TextButton.icon(
                                    onPressed: () =>
                                        setState(() => _report = _check()),
                                    icon: const Icon(Icons.refresh),
                                    label: const Text('Revisar de nuevo'))
                              ]);
                        });
                  }))));
}
