import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../domain.dart';
import 'feedback_page.dart';

class ReferencePage extends StatelessWidget {
  final DentalService service;
  final RequestReceipt request;
  final Dentist dentist;
  const ReferencePage({
    super.key,
    required this.service,
    required this.request,
    required this.dentist,
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Referência selecionada')),
    body: Column(
      children: [
        const LocalNotice(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 86,
                      color: Color(0xff6153ff),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      dentist.name,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 14),
                    Text(dentist.address, style: const TextStyle(fontSize: 18)),
                    const SizedBox(height: 24),
                    const Text(
                      'Referência fictícia do teste local. A integração do mapa do projeto original permanece separada, sem chave ou serviço externo ativo nesta revisão.',
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              FeedbackPage(service: service, request: request),
                        ),
                      ),
                      icon: const Icon(Icons.star_outline),
                      label: const Text('Avaliar o protótipo'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
