class ApiConfig {
  const ApiConfig._();

  static const _mobileBaseUrl =
      'https://breeding-brute-antirust.ngrok-free.dev/AgroVida/Mobile';

  static final loginUrl = Uri.parse('$_mobileBaseUrl/MobileLogin.php');
  static final parcelasUrl = Uri.parse('$_mobileBaseUrl/MobileParcelas.php');
  static final parcelasGetUrl = Uri.parse(
    '$_mobileBaseUrl/MobileGetParcelas.php',
  );
  static final actividadesUrl = Uri.parse(
    '$_mobileBaseUrl/MobileActivities.php',
  );
  static final diagnosticosUrl = Uri.parse(
    '$_mobileBaseUrl/MobileDiagnostics.php',
  );
}
