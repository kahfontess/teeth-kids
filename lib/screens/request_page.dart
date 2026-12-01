import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../domain.dart';
import '../camera_screen.dart';
import 'dentists_page.dart';

class RequestPage extends StatefulWidget {
  final DentalService service;
  const RequestPage({super.key, required this.service});
  @override
  State<RequestPage> createState() => _RequestPageState();
}

class _RequestPageState extends State<RequestPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _address = TextEditingController(),
      _phone = TextEditingController();
  final List<PhotoDraft> _photos = [];
  late final String _submissionId;
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    _submissionId = widget.service.newSubmissionId();
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _photo() async {
    final photo = await Navigator.of(context).push<PhotoDraft>(
      MaterialPageRoute(builder: (_) => const TakePictureScreen()),
    );
    if (mounted && photo != null && _photos.length < 3) {
      setState(() => _photos.add(photo));
    }
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) {
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final receipt = await widget.service.submit(
        RequestDraft(
          submissionId: _submissionId,
          name: _name.text,
          address: _address.text,
          phone: _phone.text,
          photos: _photos,
        ),
      );
      if (!mounted) {
        return;
      }
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) =>
              DentistsPage(service: widget.service, request: receipt),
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

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Solicitação de teste')),
      body: Column(
        children: [
          const LocalNotice(),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Form(
                    key: _form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Dados fictícios',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          controller: _name,
                          enabled: !_busy,
                          maxLength: 100,
                          validator: validateName,
                          decoration: const InputDecoration(
                            labelText: 'Nome de teste',
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _address,
                          enabled: !_busy,
                          maxLength: 200,
                          validator: validateAddress,
                          decoration: const InputDecoration(
                            labelText: 'Endereço fictício',
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _phone,
                          enabled: !_busy,
                          maxLength: 30,
                          keyboardType: TextInputType.phone,
                          validator: validatePhone,
                          decoration: const InputDecoration(
                            labelText: 'Telefone de teste',
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Imagens opcionais',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Use até três imagens de teste, JPEG ou PNG, de até 1 MB cada. Não envie documentos, fotos de crianças ou informações reais.',
                        ),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            for (var i = 0; i < _photos.length; i++)
                              SizedBox(
                                width: 120,
                                child: Column(
                                  children: [
                                    Image.memory(
                                      _photos[i].bytes,
                                      width: 120,
                                      height: 100,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) => const SizedBox(
                                        height: 100,
                                        child: Icon(Icons.broken_image),
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: _busy
                                          ? null
                                          : () => setState(
                                              () => _photos.removeAt(i),
                                            ),
                                      child: Text('Remover ${i + 1}'),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        if (_photos.length < 3)
                          OutlinedButton.icon(
                            onPressed: _busy ? null : _photo,
                            icon: const Icon(Icons.add_a_photo_outlined),
                            label: const Text('Adicionar imagem de teste'),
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
                          onPressed: _busy ? null : _submit,
                          child: Text(
                            _busy
                                ? 'Registrando…'
                                : 'Registrar solicitação local',
                          ),
                        ),
                      ],
                    ),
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
