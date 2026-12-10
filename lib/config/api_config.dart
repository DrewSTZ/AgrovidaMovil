class ApiConfig {
  const ApiConfig._();

  static const _mobileBaseUrl =
      'https://breeding-brute-antirust.ngrok-free.dev/AgroVida/Mobile';

  static final loginUrl = Uri.parse('$_mobileBaseUrl/MobileLogin.php');
  static final parcelasUrl = Uri.parse('$_mobileBaseUrl/MobileParcelas.php');
  static final parcelasGetUrl = Uri.parse(
    '$_mobileBaseUrl/MobileGetParcelas.php',
  );
  static final trabajadoresAsignablesUrl =
      _urlOpcional(
        const String.fromEnvironment('AGROVIDA_TRABAJADORES_ASIGNABLES_URL'),
      ) ??
      parcelasGetUrl;
  static final actividadesUrl = Uri.parse(
    '$_mobileBaseUrl/MobileActivities.php',
  );
  static final actividadesGetUrl = Uri.parse(
    '$_mobileBaseUrl/MobileGetActivities.php',
  );
  static final diagnosticosUrl = Uri.parse(
    '$_mobileBaseUrl/MobileDiagnostics.php',
  );
  static final mensajesGetUrl = Uri.parse(
    '$_mobileBaseUrl/MobileGetMessage.php',
  );
  static final mensajesUrl = Uri.parse('$_mobileBaseUrl/MobileMessage.php');
  static final observacionesUrl = Uri.parse(
    '$_mobileBaseUrl/MobileObservation.php',
  );

  static Uri? _urlOpcional(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null && uri.scheme == 'https' && uri.host.isNotEmpty
        ? uri
        : null;
  }
}
