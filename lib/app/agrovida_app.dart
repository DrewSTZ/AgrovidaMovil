import 'package:flutter/material.dart';

import '../data/actividad_repository.dart';
import '../data/auth_repository.dart';
import '../data/diagnostico_repository.dart';
import '../data/parcela_repository.dart';
import '../data/session_repository.dart';
import '../data/secure_session_repository.dart';
import '../data/terreno_repository.dart';
import '../screens/app_shell.dart';
import '../screens/login_page.dart';
import '../screens/splash_page.dart';
import '../state/terreno_store.dart';
import '../theme/agrovida_theme.dart';

part 'app_entry.dart';

class AgroVidaApp extends StatelessWidget {
  const AgroVidaApp({
    super.key,
    this.terrenoStore,
    this.authRepository,
    this.parcelaRepository,
    this.actividadApiRepository,
    this.diagnosticoApiRepository,
    this.sessionRepository,
    this.bypassLogin = false,
  });

  final TerrenoStore? terrenoStore;
  final AuthRepository? authRepository;
  final ParcelaRepository? parcelaRepository;
  final ActividadApiRepository? actividadApiRepository;
  final DiagnosticoApiRepository? diagnosticoApiRepository;
  final SessionRepository? sessionRepository;
  final bool bypassLogin;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AgroVida',
      theme: AgroVidaTheme.light,
      home: _AppEntry(
        terrenoStore: terrenoStore,
        authRepository: authRepository,
        parcelaRepository: parcelaRepository,
        actividadApiRepository: actividadApiRepository,
        diagnosticoApiRepository: diagnosticoApiRepository,
        sessionRepository: sessionRepository,
        bypassLogin: bypassLogin,
      ),
    );
  }
}
