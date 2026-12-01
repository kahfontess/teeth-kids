import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../domain.dart';

class FeedbackPage extends StatefulWidget {
  final DentalService service;
  final RequestReceipt request;
  const FeedbackPage({super.key, required this.service, required this.request});
  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> {
  int _dentistRating = 0, _appRating = 0;
  bool _busy = false;
  String? _error;
  final _dentistComment = TextEditingController(),
      _appComment = TextEditingController();
  @override
  void dispose() {
    _dentistComment.dispose();
    _appComment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.service.review(
        widget.request.id,
        FeedbackDraft(
          dentistRating: _dentistRating,
          appRating: _appRating,
          dentistComment: _dentistComment.text,
          appComment: _appComment.text,
        ),
      );
      try {
        await widget.service.signOut();
      } catch (_) {
        /* The saved feedback is independent from session cleanup. */
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).popUntil((route) => route.isFirst);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Avaliação registrada no ambiente local.'),
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Widget _stars(String label, int value, ValueChanged<int> changed) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600),
      ),
      Wrap(
        children: List.generate(
          5,
          (index) => IconButton(
            tooltip: '$label: nota ${index + 1}',
            onPressed: _busy ? null : () => changed(index + 1),
            isSelected: value >= index + 1,
            icon: const Icon(Icons.star_outline),
            selectedIcon: const Icon(Icons.star, color: Color(0xff6651bc)),
          ),
        ),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Avaliação do protótipo')),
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
                      const Text(
                        'As notas descrevem sua experiência no teste, não um atendimento real.',
                      ),
                      const SizedBox(height: 24),
                      _stars(
                        'Referência de teste',
                        _dentistRating,
                        (value) => setState(() => _dentistRating = value),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _dentistComment,
                        enabled: !_busy,
                        maxLength: 1000,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Comentário sobre a referência (opcional)',
                        ),
                      ),
                      const SizedBox(height: 24),
                      _stars(
                        'Aplicativo',
                        _appRating,
                        (value) => setState(() => _appRating = value),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _appComment,
                        enabled: !_busy,
                        maxLength: 1000,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Comentário sobre o aplicativo (opcional)',
                        ),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              _error!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed:
                            _busy || _dentistRating == 0 || _appRating == 0
                            ? null
                            : _save,
                        child: Text(
                          _busy ? 'Salvando…' : 'Salvar avaliação local',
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
