import 'package:flutter/widgets.dart';

import 'app.dart';

export 'app.dart' show MiauCrocheApp;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MiauCrocheApp());
}
