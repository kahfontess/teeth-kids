import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../domain.dart';
import 'reference_page.dart';

class DentistsPage extends StatefulWidget {
  final DentalService service;
  final RequestReceipt request;
  const DentistsPage({super.key, required this.service, required this.request});
  @override
  State<DentistsPage> createState() => _DentistsPageState();
}

class _DentistsPageState extends State<DentistsPage> {
  late Future<List<Dentist>> _future;
  String? _selecting, _error;
  @override
  void initState() {
    super.initState();
    _future = widget.service.listDentists();
  }

  Future<void> _select(Dentist dentist) async {
    setState(() {
      _selecting = dentist.id;
      _error = null;
    });
    try {
      await widget.service.selectDentist(widget.request.id, dentist.id);
      if (!mounted) {
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReferencePage(
            service: widget.service,
            request: widget.request,
            dentist: dentist,
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _selecting = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Referências de teste')),
    body: Column(
      children: [
        const LocalNotice(),
        Expanded(
          child: FutureBuilder<List<Dentist>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Não foi possível carregar as referências locais.',
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => setState(() {
                            _future = widget.service.listDentists();
                          }),
                          child: const Text('Tentar novamente'),
                        ),
                      ],
                    ),
                  ),
                );
              }
              final dentists = snapshot.data ?? const <Dentist>[];
              return ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    'Solicitação registrada',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  SelectableText('Protocolo local: ${widget.request.id}'),
                  Text(
                    '${widget.request.photoCount} imagem(ns) registrada(s).',
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Os perfis abaixo são fictícios. A seleção registra apenas uma referência no teste; não agenda consultas nem contata profissionais.',
                  ),
                  const SizedBox(height: 18),
                  if (dentists.isEmpty)
                    const Text(
                      'Nenhuma referência cadastrada no ambiente local.',
                    ),
                  for (final dentist in dentists)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dentist.name,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(dentist.address),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: _selecting != null
                                  ? null
                                  : () => _select(dentist),
                              child: Text(
                                _selecting == dentist.id
                                    ? 'Registrando seleção…'
                                    : 'Selecionar referência',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (_error != null)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}
