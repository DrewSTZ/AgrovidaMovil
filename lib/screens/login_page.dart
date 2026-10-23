import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/auth_repository.dart';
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

class _LoginPageState extends State<LoginPage>
    with SingleTickerProviderStateMixin {
  static const _green = Color(0xFF14452F);
  static const _systemUiStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarBrightness: Brightness.dark,
    statusBarIconBrightness: Brightness.light,
    systemStatusBarContrastEnforced: false,
    systemNavigationBarColor: Color(0xFFF6F7F5),
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarContrastEnforced: false,
  );

  late final AnimationController _entranceController;
  final _formKey = GlobalKey<FormState>();
  final _usuarioController = TextEditingController();
  final _contrasenaController = TextEditingController();
  bool _hidePassword = true;
  bool _rememberSession = true;
  bool _isEntering = false;
  String? _loginError;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    )..forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _entranceController.value = 1;
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _usuarioController.dispose();
    _contrasenaController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _systemUiStyle,
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F7F5),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 760;
              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.fromLTRB(
                          24,
                          MediaQuery.paddingOf(context).top +
                              (compact ? 30 : 52),
                          24,
                          compact ? 34 : 44,
                        ),
                        decoration: const BoxDecoration(
                          color: _green,
                          borderRadius: BorderRadius.vertical(
                            bottom: Radius.circular(28),
                          ),
                        ),
                        child: _EntranceTransition(
                          animation: _interval(0, 0.5),
                          offset: 18,
                          child: _buildBrand(compact),
                        ),
                      ),
                      Transform.translate(
                        offset: const Offset(0, -22),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 460),
                              child: _EntranceTransition(
                                animation: _interval(0.18, 0.82),
                                offset: 28,
                                child: _buildLoginCard(context, compact),
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                        child: Text(
                          'Acceso seguro · AgroVida',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Animation<double> _interval(double begin, double end) {
    return CurvedAnimation(
      parent: _entranceController,
      curve: Interval(begin, end, curve: Curves.easeOutCubic),
    );
  }

  Widget _buildBrand(bool compact) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: compact ? 54 : 60,
          height: compact ? 54 : 60,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.3),
              width: 1.5,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 24,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Image.asset(
            'assets/branding/agrovida_logo.png',
            fit: BoxFit.contain,
            semanticLabel: 'Logo de AgroVida',
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'AgroVida',
          style: TextStyle(
            color: Colors.white,
            fontSize: compact ? 28 : 32,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Agricultura de precisión',
          textAlign: TextAlign.left,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.78),
            fontSize: 14,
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
        borderRadius: BorderRadius.circular(16),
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
                const Text(
                  'Iniciar sesión',
                  style: TextStyle(
                    color: Color(0xFF102219),
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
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
                            duration: const Duration(milliseconds: 180),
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
                  duration: const Duration(milliseconds: 180),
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
                    duration: const Duration(milliseconds: 200),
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

class _EntranceTransition extends StatelessWidget {
  const _EntranceTransition({
    required this.animation,
    required this.child,
    required this.offset,
  });

  final Animation<double> animation;
  final Widget child;
  final double offset;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, child) {
        return Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(0, offset * (1 - animation.value)),
            child: child,
          ),
        );
      },
    );
  }
}
