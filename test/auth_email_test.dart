import 'package:flutter_test/flutter_test.dart';
import 'package:monedo/widgets/auth_layout.dart';

void main() {
  group('Correo de acceso y registro', () {
    test('distingue un campo vacío de un formato incorrecto', () {
      expect(authEmailError('  '), 'Ingresa tu correo');
      for (final email in [
        'ana',
        '@correo.co',
        'ana@',
        'a b@correo.co',
        'a@@b'
      ]) {
        expect(authEmailError(email), startsWith('Revisa el correo'));
      }
    });

    test('acepta alias y espacios exteriores al pegar un correo', () {
      expect(authEmailError('  ana+personal@correo.co '), isNull);
    });
  });
}
