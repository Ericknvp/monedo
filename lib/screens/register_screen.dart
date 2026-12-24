import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../utils/onboarding_tour.dart';
import '../widgets/app_toast.dart';
import '../widgets/app_text_field.dart';
import '../widgets/auth_layout.dart';
import '../widgets/setup_gate.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';
import 'onboarding_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _usernameFocus = FocusNode();
  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmFocus = FocusNode();
  final _authService = AuthService();
  bool _isLoading = false;
  bool _usingGoogle = false;
  String? _usernameError;
  String? _emailError;
  String? _passwordError;
  String? _confirmError;

  bool _validate() {
    setState(() {
      _usernameError = _usernameController.text.trim().isEmpty
          ? 'Ingresa un nombre de usuario'
          : null;
      _emailError = authEmailError(_emailController.text);
      _passwordError = _passwordController.text.trim().isEmpty
          ? 'Ingresa una contraseña'
          : _passwordController.text.trim().length < 6
              ? 'Debe tener al menos 6 caracteres'
              : null;
      _confirmError = _confirmPasswordController.text.trim().isEmpty
          ? 'Confirma tu contraseña'
          : _passwordController.text != _confirmPasswordController.text
              ? 'Las contraseñas no coinciden'
              : null;
    });
    if (_usernameError != null) {
      _usernameFocus.requestFocus();
      return false;
    }
    if (_emailError != null) {
      _emailFocus.requestFocus();
      return false;
    }
    if (_passwordError != null) {
      _passwordFocus.requestFocus();
      return false;
    }
    if (_confirmError != null) {
      _confirmFocus.requestFocus();
      return false;
    }
    return true;
  }

  Future<void> _register() async {
    if (_isLoading || !_validate()) return;
    _usingGoogle = false;
    setState(() => _isLoading = true);
    final error = await _authService.register(
      username: _usernameController.text.trim(),
      email: _emailController.text.trim(),
      password: _passwordController.text.trim(),
    );
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (error != null) {
      _showError(error);
    } else if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const PostAuthOnboarding()),
      );
    }
  }

  Future<void> _signInWithGoogle() async {
    if (_isLoading) return;
    _usingGoogle = true;
    setState(() => _isLoading = true);
    final (error, isNewUser) = await _authService.signInWithGoogle();
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (error != null) {
      _showError(error);
    } else if (mounted && _authService.currentUser != null) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => isNewUser
              ? const PostAuthOnboarding()
              : const SetupGate(child: DashboardScreen()),
        ),
      );
    }
  }

  void _showError(String message) {
    showAppToast(
      context,
      message: message,
      icon: Icons.error_outline_rounded,
      accentColor: AppTheme.errorRed,
    );
  }

  @override
  void dispose() {
    _usernameFocus.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AuthLayout(
      register: true,
      fields: _buildFormFields(),
      submit: _register,
      google: _signInWithGoogle,
      loading: _isLoading,
      usingGoogle: _usingGoogle,
      switchScreen: () {
        if (Navigator.canPop(context)) {
          Navigator.pop(context);
          return;
        }
        Navigator.pushReplacement(
            context, authRoute(context, const LoginScreen()));
      });
  Widget _buildFormFields() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AppTextField(
        controller: _usernameController,
        focusNode: _usernameFocus,
        label: 'Nombre de usuario',
        icon: Icons.person_outline_rounded,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.username],
        errorText: _usernameError,
        onChanged: (_) {
          if (_usernameError != null) setState(() => _usernameError = null);
        },
        onSubmitted: (_) => _emailFocus.requestFocus(),
      ),
      const SizedBox(height: 14),
      AppTextField(
        controller: _emailController,
        focusNode: _emailFocus,
        label: 'Correo electrónico',
        icon: Icons.email_outlined,
        keyboardType: TextInputType.emailAddress,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.email],
        errorText: _emailError,
        onChanged: (_) {
          if (_emailError != null) setState(() => _emailError = null);
        },
        onSubmitted: (_) => _passwordFocus.requestFocus(),
      ),
      const SizedBox(height: 14),
      AppTextField(
        controller: _passwordController,
        focusNode: _passwordFocus,
        label: 'Contraseña',
        icon: Icons.lock_outlined,
        obscureText: true,
        showObscureToggle: true,
        textInputAction: TextInputAction.next,
        autofillHints: const [AutofillHints.newPassword],
        errorText: _passwordError,
        onChanged: (_) {
          if (_passwordError != null || _confirmError != null) {
            setState(() {
              _passwordError = null;
              _confirmError = null;
            });
          }
        },
        onSubmitted: (_) => _confirmFocus.requestFocus(),
      ),
      if (_passwordError == null)
        Padding(
            padding: const EdgeInsets.only(left: 4, top: 6),
            child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: _passwordController,
                builder: (context, value, _) {
                  final ready = value.text.trim().length >= 6;
                  return AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      layoutBuilder: (child, old) => Stack(
                          alignment: Alignment.centerLeft,
                          children: [...old, if (child != null) child]),
                      child: Row(key: ValueKey(ready), children: [
                        Icon(
                            ready
                                ? Icons.check_circle_rounded
                                : Icons.radio_button_unchecked_rounded,
                            size: 15,
                            color: ready
                                ? AppTheme.secondary
                                : AppTheme.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Flexible(
                            child: Text(
                                ready
                                    ? 'Longitud mínima cumplida'
                                    : 'Usa al menos 6 caracteres.',
                                style: TextStyle(
                                    fontSize: 13,
                                    color: ready
                                        ? AppTheme.secondary
                                        : AppTheme.onSurfaceVariant)))
                      ]));
                })),
      const SizedBox(height: 14),
      AppTextField(
        controller: _confirmPasswordController,
        focusNode: _confirmFocus,
        label: 'Confirmar contraseña',
        icon: Icons.lock_outlined,
        obscureText: true,
        showObscureToggle: true,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.newPassword],
        errorText: _confirmError,
        onChanged: (_) {
          if (_confirmError != null) setState(() => _confirmError = null);
        },
        onSubmitted: (_) => _register(),
      ),
    ]);
  }
}

/// Muestra el onboarding siempre después de un registro nuevo (sin
/// importar si ya se vio antes en este dispositivo) y luego el Dashboard.
/// También se usa tras un primer inicio de sesión con Google.
class PostAuthOnboarding extends StatefulWidget {
  const PostAuthOnboarding({super.key});

  @override
  State<PostAuthOnboarding> createState() => _PostAuthOnboardingState();
}

class _PostAuthOnboardingState extends State<PostAuthOnboarding> {
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    if (_done) return const DashboardScreen();
    // La bienvenida ya se muestra antes de registrarse (OnboardingGate
    // delante de RegisterScreen). Aquí, con la cuenta recién creada, solo
    // falta moneda y bolsillos.
    return OnboardingScreen(
      showWelcome: false,
      showCurrency: true,
      showAccounts: true,
      showCategories: true,
      onFinish: () async {
        final uid = AuthService().currentUser?.uid;
        if (uid != null) await OnboardingTour.markNewAccount(uid);
        if (mounted) setState(() => _done = true);
      },
    );
  }
}
