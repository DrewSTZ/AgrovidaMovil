part of 'agrovida_app.dart';

class _AppEntry extends StatefulWidget {
  const _AppEntry({
    this.terrenoStore,
    this.authRepository,
    this.parcelaRepository,
    this.actividadApiRepository,
    this.diagnosticoApiRepository,
    this.sessionRepository,
    required this.bypassLogin,
  });

  final TerrenoStore? terrenoStore;
  final AuthRepository? authRepository;
  final ParcelaRepository? parcelaRepository;
  final ActividadApiRepository? actividadApiRepository;
  final DiagnosticoApiRepository? diagnosticoApiRepository;
  final SessionRepository? sessionRepository;
  final bool bypassLogin;

  @override
  State<_AppEntry> createState() => _AppEntryState();
}

class _AppEntryState extends State<_AppEntry> {
  static const _temporaryUser = AuthenticatedUser(
    username: 'prueba_local',
    email: 'prueba@agrovida.local',
    names: 'Cuenta',
    lastNames: 'de prueba',
    role: 'Pruebas',
  );

  late final TerrenoStore _terrenoStore;
  late final bool _ownsStore;
  late final AuthRepository _authRepository;
  late final bool _ownsAuthRepository;
  late final ParcelaRepository _parcelaRepository;
  late final bool _ownsParcelaRepository;
  late final ActividadApiRepository _actividadApiRepository;
  late final bool _ownsActividadApiRepository;
  late final DiagnosticoApiRepository _diagnosticoApiRepository;
  late final bool _ownsDiagnosticoApiRepository;
  late final SessionRepository _sessionRepository;
  bool _splashFinished = false;
  bool _sessionRestored = false;
  AuthenticatedUser? _authenticatedUser;

  @override
  void initState() {
    super.initState();
    _ownsStore = widget.terrenoStore == null;
    _terrenoStore =
        widget.terrenoStore ?? TerrenoStore(SqliteTerrenoRepository.instance);
    _ownsAuthRepository = widget.authRepository == null;
    _authRepository = widget.authRepository ?? HttpAuthRepository();
    _ownsParcelaRepository = widget.parcelaRepository == null;
    _parcelaRepository =
        widget.parcelaRepository ??
        HttpParcelaRepository(sesionActual: () => _authenticatedUser);
    _ownsActividadApiRepository = widget.actividadApiRepository == null;
    _actividadApiRepository =
        widget.actividadApiRepository ??
        HttpActividadApiRepository(sesionActual: () => _authenticatedUser);
    _ownsDiagnosticoApiRepository = widget.diagnosticoApiRepository == null;
    _diagnosticoApiRepository =
        widget.diagnosticoApiRepository ??
        HttpDiagnosticoApiRepository(sesionActual: () => _authenticatedUser);
    _sessionRepository = widget.sessionRepository ?? SecureSessionRepository();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final user = await _sessionRepository.read();
    if (!mounted) return;
    setState(() {
      _authenticatedUser = user;
      _sessionRestored = true;
    });
  }

  Future<void> _handleLogin(
    AuthenticatedUser user,
    bool rememberSession,
  ) async {
    try {
      if (rememberSession) {
        await _sessionRepository.save(user);
      } else {
        await _sessionRepository.clear();
      }
    } catch (_) {
      // El acceso continúa aunque el almacenamiento seguro no esté disponible.
    }
    if (mounted) setState(() => _authenticatedUser = user);
  }

  Future<void> _logout() async {
    try {
      await _sessionRepository.clear();
    } finally {
      if (mounted) setState(() => _authenticatedUser = null);
    }
  }

  @override
  void dispose() {
    if (_ownsStore) _terrenoStore.dispose();
    if (_ownsAuthRepository) _authRepository.dispose();
    if (_ownsParcelaRepository) _parcelaRepository.dispose();
    if (_ownsActividadApiRepository) _actividadApiRepository.dispose();
    if (_ownsDiagnosticoApiRepository) _diagnosticoApiRepository.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Widget page;
    if (!_splashFinished || !_sessionRestored) {
      page = SplashPage(
        key: const ValueKey('splash'),
        onFinished: () {
          if (mounted) setState(() => _splashFinished = true);
        },
      );
    } else if (_authenticatedUser case final authenticatedUser?) {
      page = AppShell(
        key: const ValueKey('app'),
        terrenoStore: _terrenoStore,
        ownsStore: false,
        authenticatedUser: authenticatedUser,
        onLogout: _logout,
        parcelaRepository: _parcelaRepository,
        actividadApiRepository: _actividadApiRepository,
        diagnosticoApiRepository: _diagnosticoApiRepository,
      );
    } else if (widget.bypassLogin) {
      page = AppShell(
        key: const ValueKey('app-test-access'),
        terrenoStore: _terrenoStore,
        ownsStore: false,
        authenticatedUser: _temporaryUser,
        onLogout: _logout,
        parcelaRepository: _parcelaRepository,
        actividadApiRepository: _actividadApiRepository,
        diagnosticoApiRepository: _diagnosticoApiRepository,
      );
    } else {
      page = LoginPage(
        key: const ValueKey('login'),
        authRepository: _authRepository,
        onContinue: _handleLogin,
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      reverseDuration: const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: page,
    );
  }
}
