import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'local_api.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    runApp(MyApp(service: LocalDentalApi()));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Configure o endereço da API local de testes conforme o README.',
              ),
            ),
          ),
        ),
      ),
    );
  }
}
