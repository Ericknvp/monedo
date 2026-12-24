import '../utils/modal_motion.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/setup_gate.dart';
import '../widgets/app_toast.dart';
import '../widgets/app_text_field.dart';
import '../widgets/auth_layout.dart';
import '../widgets/forgot_password_dialog.dart';
import 'register_screen.dart';
import 'dashboard_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailFocus = FocusNode();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();
  final _authService = AuthService();
  bool _isLoading = false;
  bool _usingGoogle = false;
  String? _emailError;
  String? _passwordError;

  bool _validate() {
    setState(() {
      _emailError = authEmailError(_emailController.text);
      _passwordError =
          _passwordController.text.isEmpty ? 'Ingresa tu contraseña' : null;
    });
    if (_emailError != null) {
      _emailFocus.requestFocus();
      return false;
    }
    if (_passwordError != null) {
      _passwordFocus.requestFocus();
      return false;
    }
    return true;
  }

  Future<void> _login() async {
    if (_isLoading || !_validate()) return;
    _usingGoogle = false;
    setState(() => _isLoading = true);
    final error = await _authService.login(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );
    if (!mounted) return;
    setState(() => _isLoading = false);
    if (error != null) {
      _showError(error);
    } else if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const SetupGate(child: DashboardScreen()),
        ),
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
    _emailFocus.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AuthLayout(
      register: false,
      fields: _buildFormFields(),
      submit: _login,
      google: _signInWithGoogle,
      loading: _isLoading,
      usingGoogle: _usingGoogle,
      switchScreen: () =>
          Navigator.push(context, authRoute(context, const RegisterScreen())));
  Widget _buildFormFields() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.password],
        errorText: _passwordError,
        onChanged: (_) {
          if (_passwordError != null) setState(() => _passwordError = null);
        },
        onSubmitted: (_) => _login(),
      ),
      Align(
          alignment: Alignment.centerRight,
          child: TextButton(
              onPressed: _isLoading
                  ? null
                  : () => showDialog(
                      context: context,
                      animationStyle: modalMotion(context),
                      builder: (_) => const ForgotPasswordDialog()),
              style: TextButton.styleFrom(
                  foregroundColor: AppTheme.secondary,
                  padding: EdgeInsets.zero),
              child: const Text('¿Olvidaste tu contraseña?'))),
    ]);
  }
}
