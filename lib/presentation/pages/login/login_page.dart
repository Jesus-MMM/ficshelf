import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/ui_constants.dart';
import '../../../core/errors/result.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/theme/typography.dart';
import '../../providers/auth_provider.dart';

/// Inicio de sesión de AO3.
///
/// El formulario sólo hace lo que la API permite (usuario y contraseña), pero
/// con el resto de detalles resueltos: validación por campo, envío desde el
/// teclado, estado de carga y el error real del servidor en vez de un mensaje
/// genérico. Las credenciales siguen guardándose cifradas en el dispositivo.
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _passwordFocus = FocusNode();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();

    await ref
        .read(authStateProvider.notifier)
        .login(_usernameCtrl.text.trim(), _passwordCtrl.text);

    if (!mounted) return;
    final state = ref.read(authStateProvider);
    if (state.hasValue && state.value != null) {
      context.pop(true);
      return;
    }
    // El mensaje distingue un rechazo de credenciales de un bloqueo de
    // Cloudflare: mandar a revisar el password cuando el problema es el reto
    // manda al usuario a un bucle sin salida.
    final error = state.error;
    final message = switch (error) {
      AppFailure(:final message)
          when message.toLowerCase().contains('cloudflare') =>
        'Blocked by Cloudflare. Complete the challenge and try again.',
      AppFailure(:final message)
          when message.contains('rejected the credentials') =>
        'Sign in failed. Check your username and password.',
      _ => 'Sign in failed. Check your connection and try again.',
    };
    context.showSnackBar(message);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final isLoading = ref.watch(authStateProvider).isLoading;

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(UiConstants.spaceXl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: UiConstants.maxCardWidth,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _BrandMark(),
                    const SizedBox(height: UiConstants.spaceXl),
                    Text(
                      'Welcome back',
                      textAlign: TextAlign.center,
                      style: AppTypography.display(
                        fontSize: 28,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: UiConstants.spaceXs),
                    Text(
                      'Sign in to your Archive of Our Own account',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: UiConstants.sectionPadding),
                    TextFormField(
                      controller: _usernameCtrl,
                      enabled: !isLoading,
                      autofillHints: const [AutofillHints.username],
                      textInputAction: TextInputAction.next,
                      onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                      decoration: const InputDecoration(
                        labelText: 'Username',
                        prefixIcon: Icon(Icons.person_outline_rounded),
                      ),
                      validator: (value) => (value?.trim().isEmpty ?? true)
                          ? 'Enter your username'
                          : null,
                    ),
                    const SizedBox(height: UiConstants.spaceMd),
                    TextFormField(
                      controller: _passwordCtrl,
                      focusNode: _passwordFocus,
                      enabled: !isLoading,
                      obscureText: _obscurePassword,
                      autofillHints: const [AutofillHints.password],
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => isLoading ? null : _login(),
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline_rounded),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Show password'
                              : 'Hide password',
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                      ),
                      validator: (value) => (value?.isEmpty ?? true)
                          ? 'Enter your password'
                          : null,
                    ),
                    const SizedBox(height: UiConstants.spaceXl),
                    FilledButton(
                      onPressed: isLoading ? null : _login,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(
                          UiConstants.minTapTarget + 4,
                        ),
                      ),
                      child: isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Sign in'),
                    ),
                    const SizedBox(height: UiConstants.spaceLg),
                    Text(
                      'Your credentials are stored securely on this device and are only used '
                      'to authenticate against AO3.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Marca de la app: el mismo lenguaje visual que el resto de pantallas, sin
/// degradados inventados.
class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 80,
        height: 80,
        decoration: BoxDecoration(
          color: context.colorScheme.primary,
          borderRadius: BorderRadius.circular(UiConstants.dialogBorderRadius),
        ),
        child: Icon(
          Icons.auto_stories_rounded,
          size: 34,
          color: context.colorScheme.onPrimary,
        ),
      ),
    );
  }
}
