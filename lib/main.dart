import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/agrovida_app.dart';

export 'app/agrovida_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const AgroVidaApp());
}
