import 'package:material_ui/material_ui.dart';

import 'domain.dart';
import 'screens/request_page.dart';

class LocalNotice extends StatelessWidget {
  const LocalNotice({super.key});
  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: Color(0xffe9e5ff),
    child: Padding(
      padding: EdgeInsets.all(14),
      child: Text(
        'Ambiente local de testes · use dados fictícios. Nenhum atendimento real é acionado.',
        style: TextStyle(fontSize: 14, color: Color(0xff302664)),
        textAlign: TextAlign.center,
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  final DentalService service;
  const MyApp({super.key, required this.service});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Teeth Kids · local',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff6153ff)),
      useMaterial3: true,
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
      scaffoldBackgroundColor: const Color(0xfff7f6ff),
    ),
    home: Entrance(service: service),
  );
}

class Entrance extends StatefulWidget {
  final DentalService service;
  const Entrance({super.key, required this.service});
  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> {
  bool _busy = false;
  String? _error;
  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service.signIn();
      if (!mounted) {
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RequestPage(service: widget.service),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Não foi possível iniciar. Abra a API local e tente novamente.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          const LocalNotice(),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 500),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.health_and_safety_outlined,
                        size: 86,
                        color: Color(0xff6153ff),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        'Teeth Kids',
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Boas-vindas!',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Explore o registro de uma solicitação, imagens opcionais, referências cadastradas e avaliação do protótipo.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16),
                      ),
                      const SizedBox(height: 28),
                      FilledButton.icon(
                        onPressed: _busy ? null : _start,
                        icon: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.play_arrow),
                        label: Text(
                          _busy ? 'Iniciando sessão local…' : 'Começar teste',
                        ),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 20),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              _error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
