import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/auth_repository.dart';
import '../theme/agrovida_motion.dart';
import '../theme/agrovida_theme.dart';
import 'password_recovery_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.onContinue,
    required this.authRepository,
  });

  final Future<void> Function(AuthenticatedUser, bool rememberSession)
  onContinue;
  final AuthRepository authRepository;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  static const _systemUiStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: Brightness.light,
    statusBarIconBrightness: Brightness.dark,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarColor: AgroVidaColors.background,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );

  final _formKey = GlobalKey<FormState>();
  final _usuarioController = TextEditingController();
  final _contrasenaController = TextEditingController();
  bool _hidePassword = true;
  bool _rememberSession = true;
  bool _isEntering = false;
  String? _loginError;

  @override
  void dispose() {
    _usuarioController.dispose();
    _contrasenaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _systemUiStyle,
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 720;
              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(16, compact ? 18 : 38, 16, 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: AgroVidaEntrance(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 22,
                        children: [
                          _buildBrand(context),
                          _buildLoginCard(context, compact),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBrand(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Row(
      spacing: 12,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.primary,
            borderRadius: BorderRadius.circular(AgroVidaTheme.cardRadius),
          ),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Image.asset(
              'assets/branding/agrovida_logo.png',
              width: 38,
              height: 38,
              semanticLabel: 'Logo de AgroVida',
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'AgroVida',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: colors.primary,
                ),
              ),
              Text(
                'Agricultura de precisión',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLoginCard(BuildContext context, bool compact) {
    return Material(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AgroVidaTheme.largeRadius),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          compact ? 20 : 26,
          compact ? 22 : 28,
          compact ? 20 : 26,
          compact ? 20 : 26,
        ),
        child: AutofillGroup(
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Iniciar sesión',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Accede a tus parcelas, actividades y diagnósticos de campo.',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                SizedBox(height: compact ? 20 : 26),
                TextFormField(
                  controller: _usuarioController,
                  enabled: !_isEntering,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  autocorrect: false,
                  validator: _validateUsuario,
                  decoration: _inputDecoration(
                    label: 'Usuario o correo',
                    hint: 'nombre@finca.com',
                    icon: Icons.person_outline_rounded,
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _contrasenaController,
                  enabled: !_isEntering,
                  obscureText: _hidePassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  validator: _validateContrasena,
                  onFieldSubmitted: (_) => _login(),
                  decoration:
                      _inputDecoration(
                        label: 'Contraseña',
                        hint: 'Ingresa tu contraseña',
                        icon: Icons.lock_outline_rounded,
                      ).copyWith(
                        suffixIcon: IconButton(
                          tooltip: _hidePassword
                              ? 'Mostrar contraseña'
                              : 'Ocultar contraseña',
                          onPressed: _isEntering
                              ? null
                              : () => setState(
                                  () => _hidePassword = !_hidePassword,
                                ),
                          icon: AnimatedSwitcher(
                            duration: AgroVidaMotion.duration(
                              context,
                              AgroVidaMotion.state,
                            ),
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                                  opacity: animation,
                                  child: child,
                                ),
                            child: Icon(
                              _hidePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              key: ValueKey(_hidePassword),
                            ),
                          ),
                        ),
                      ),
                ),
                AnimatedSwitcher(
                  duration: AgroVidaMotion.duration(
                    context,
                    AgroVidaMotion.state,
                  ),
                  child: _loginError == null
                      ? const SizedBox.shrink(key: ValueKey('without-error'))
                      : Padding(
                          key: const ValueKey('login-error'),
                          padding: const EdgeInsets.only(top: 14),
                          child: Semantics(
                            liveRegion: true,
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Theme.of(
                                  context,
                                ).colorScheme.errorContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.error_outline_rounded,
                                    size: 20,
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onErrorContainer,
                                  ),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      _loginError!,
                                      style: TextStyle(
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onErrorContainer,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  value: _rememberSession,
                  onChanged: _isEntering
                      ? null
                      : (value) =>
                            setState(() => _rememberSession = value ?? true),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text(
                    'Mantener sesión iniciada',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _isEntering ? null : _login,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: AnimatedSwitcher(
                    duration: AgroVidaMotion.duration(
                      context,
                      AgroVidaMotion.state,
                    ),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(scale: animation, child: child),
                    ),
                    child: _isEntering
                        ? const Row(
                            key: ValueKey('loading'),
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 19,
                                height: 19,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.3,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 12),
                              Text('Ingresando…'),
                            ],
                          )
                        : const Row(
                            key: ValueKey('ready'),
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [Text('Iniciar sesión')],
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _isEntering ? null : _openPasswordRecovery,
                  child: const Text('¿Olvidó su contraseña?'),
                ),
                const SizedBox(height: 16),
                Text(
                  '¿Necesita acceso? Solicítelo a su administrador.\nAgroVida v1.0',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
    );
  }

  String? _validateUsuario(String? value) {
    final usuario = value?.trim() ?? '';
    if (usuario.isEmpty) return 'Ingrese su correo electrónico.';
    final separator = usuario.indexOf('@');
    if (separator <= 0 || separator == usuario.length - 1) {
      return 'Ingrese un correo electrónico válido.';
    }
    return null;
  }

  String? _validateContrasena(String? value) {
    if (value == null || value.isEmpty) return 'Ingrese su contraseña.';
    return null;
  }

  Future<void> _login() async {
    if (_isEntering) return;
    setState(() => _loginError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _isEntering = true);

    final result = await widget.authRepository.login(
      usuario: _usuarioController.text.trim(),
      contrasena: _contrasenaController.text,
    );
    if (!mounted) return;
    if (result.isSuccess) {
      final authenticatedUser = AuthenticatedUser.fromLoginData(
        result.data,
        fallbackIdentifier: _usuarioController.text.trim(),
      );
      _contrasenaController.clear();
      TextInput.finishAutofillContext();
      await widget.onContinue(authenticatedUser, _rememberSession);
      return;
    }

    setState(() {
      _isEntering = false;
      _loginError = result.message ?? 'No se pudo iniciar sesión.';
    });
  }

  void _openPasswordRecovery() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) =>
            PasswordRecoveryPage(initialEmail: _usuarioController.text.trim()),
      ),
    );
  }
}
