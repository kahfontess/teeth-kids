import 'dart:async';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import 'domain.dart';

class TakePictureScreen extends StatefulWidget {
  const TakePictureScreen({super.key});
  @override
  State<TakePictureScreen> createState() => _TakePictureScreenState();
}

class _TakePictureScreenState extends State<TakePictureScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  PhotoDraft? _preview;
  String? _error;
  bool _capturing = false;
  int _generation = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initialize());
  }

  Future<void> _initialize() async {
    final generation = ++_generation, old = _controller;
    _controller = null;
    if (mounted) {
      setState(() {
        _error = null;
        _preview = null;
      });
    }
    await old?.dispose();
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw StateError('No camera');
      }
      if (!mounted || generation != _generation) {
        return;
      }
      final controller = CameraController(
        cameras.first,
        ResolutionPreset.low,
        enableAudio: false,
      );
      _controller = controller;
      await controller.initialize();
      if (mounted && generation == _generation) {
        setState(() {});
      }
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(
          () => _error = 'Câmera indisponível ou acesso não autorizado. Você pode voltar e continuar sem uma imagem.',
        );
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_preview != null) {
      return;
    }
    if (state == AppLifecycleState.inactive) {
      _generation++;
      final controller = _controller;
      _controller = null;
      unawaited(controller?.dispose());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_initialize());
    }
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (_capturing || controller == null || !controller.value.isInitialized) {
      return;
    }
    setState(() => _capturing = true);
    try {
      final file = await controller.takePicture();
      final photo = PhotoDraft(await file.readAsBytes());
      if (!mounted) {
        return;
      }
      _controller = null;
      _generation++;
      await controller.dispose();
      if (mounted) {
        setState(() => _preview = photo);
      }
    } on FormatException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Não foi possível capturar a imagem. Tente novamente ou continue sem uma imagem.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _capturing = false);
      }
    }
  }

  @override
  void dispose() {
    _generation++;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller, photo = _preview;
    return Scaffold(
      appBar: AppBar(
        title: Text(photo == null ? 'Imagem de teste' : 'Revisar imagem'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const Text(
                'Use apenas uma imagem fictícia. Não fotografe pessoas, documentos ou informações reais.',
              ),
              const SizedBox(height: 18),
              Expanded(
                child: Center(
                  child: photo != null
                      ? Image.memory(
                          photo.bytes,
                          errorBuilder: (_, _, _) => const Text(
                            'Não foi possível exibir esta imagem. Tente outra.',
                          ),
                        )
                      : _error != null
                      ? Text(_error!, textAlign: TextAlign.center)
                      : controller != null && controller.value.isInitialized
                      ? CameraPreview(controller)
                      : const CircularProgressIndicator(),
                ),
              ),
              const SizedBox(height: 18),
              if (photo != null) ...[
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(photo),
                  child: const Text('Usar imagem de teste'),
                ),
                TextButton(
                  onPressed: _initialize,
                  child: const Text('Capturar outra imagem'),
                ),
              ] else if (_error != null)
                FilledButton(
                  onPressed: _initialize,
                  child: const Text('Tentar novamente'),
                )
              else
                FilledButton.icon(
                  onPressed:
                      _capturing ||
                          controller == null ||
                          !controller.value.isInitialized
                      ? null
                      : _capture,
                  icon: const Icon(Icons.camera_alt),
                  label: Text(
                    _capturing ? 'Capturando…' : 'Capturar imagem de teste',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
