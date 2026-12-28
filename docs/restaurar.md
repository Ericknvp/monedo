# Restaurar Monedo en Windows

Instala Git, Flutter 3.47.2 estable y Android Studio con el SDK de Android. Agrega Flutter al PATH y abre PowerShell.

```powershell
git clone https://github.com/Ericknvp/monedo.git
Set-Location monedo
flutter doctor -v
flutter pub get
flutter test
flutter run -d web-server --web-hostname localhost --web-port 8080
```

Abre http://localhost:8080. Para generar la versión web de producción ejecuta `flutter build web --release`. La salida queda en `build/web`.

## Android

La configuración actual firma también la versión release con la clave de depuración. Para conservar la firma de los APK creados con esa clave, restaura tu copia privada de `%USERPROFILE%\.android\debug.keystore` antes de compilar. Mantén las claves fuera del repositorio. Ejecuta `flutter build apk --release` para generar el APK.

## Firebase y servicios externos

El repositorio incluye la configuración cliente de Firebase y las reglas locales. La base de datos, las cuentas, las credenciales de administración y los flujos activos de n8n se gestionan por separado. Para ejecutar la app no hace falta desplegar las reglas. Si necesitas administrar Firebase, instala Firebase CLI e inicia sesión con `firebase login`.
