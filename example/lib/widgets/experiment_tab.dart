import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:steganography/steganography.dart';

import '../utils/image_utils.dart';

const _kTestMethods = [
  SteganographyMethod.lsb,
  SteganographyMethod.dct,
  SteganographyMethod.telegramRobust2,
];

class _MethodResult {
  _MethodResult({required this.method});

  final SteganographyMethod method;
  bool running = false;
  String? status;
  bool? success;
  int? outputBytes;
}

class ExperimentTab extends StatefulWidget {
  const ExperimentTab({required this.keyController, super.key});

  final TextEditingController keyController;

  @override
  State<ExperimentTab> createState() => _ExperimentTabState();
}

class _ExperimentTabState extends State<ExperimentTab> {
  final _messageController = TextEditingController(
    text: 'EXP:test_message_2026',
  );

  Uint8List? _carrierBytes;
  String? _carrierStatus;
  bool _busy = false;

  late final List<_MethodResult> _results =
      _kTestMethods.map((m) => _MethodResult(method: m)).toList();

  Uint8List? _parseHexKey(String input) {
    final cleaned = input.replaceAll(RegExp(r'\s'), '');
    if (cleaned.length != 64) return null;
    try {
      final out = Uint8List(32);
      for (var i = 0; i < 32; i++) {
        out[i] = int.parse(cleaned.substring(i * 2, i * 2 + 2), radix: 16);
      }
      return out;
    } catch (_) {
      return null;
    }
  }

  Future<void> _pickImage() async {
    setState(() => _carrierStatus = null);
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 100,
      );
      if (x == null) {
        setState(() => _carrierStatus = 'Выбор отменён.');
        return;
      }
      final raw = await x.readAsBytes();
      final carrier = await prepareCarrierBytes(raw);
      if (carrier == null) {
        setState(() => _carrierStatus = 'Не удалось открыть изображение.');
        return;
      }
      setState(() {
        _carrierBytes = carrier;
        final fmt = isJpeg(carrier) ? 'JPEG' : 'PNG';
        _carrierStatus = 'Готово ($fmt, ${_kb(carrier.length)}).';
      });
    } on PlatformException catch (e) {
      setState(() => _carrierStatus = 'Доступ к галерее: ${e.message ?? e.code}');
    }
  }

  Future<void> _runExperiment() async {
    final key = _parseHexKey(widget.keyController.text);
    if (key == null) {
      _showSnack('Ключ: нужно ровно 64 hex-символа.');
      return;
    }
    if (_carrierBytes == null) {
      _showSnack('Сначала выберите изображение.');
      return;
    }
    if (_messageController.text.isEmpty) {
      _showSnack('Введите тестовое сообщение.');
      return;
    }

    setState(() {
      _busy = true;
      for (final r in _results) {
        r.running = true;
        r.status = 'Обработка…';
        r.success = null;
        r.outputBytes = null;
      }
    });

    final ts = DateTime.now().millisecondsSinceEpoch;
    bool hasGalleryAccess = false;
    try {
      hasGalleryAccess = await Gal.hasAccess(toAlbum: true);
      if (!hasGalleryAccess) {
        hasGalleryAccess = await Gal.requestAccess(toAlbum: true);
      }
    } catch (_) {}

    for (final result in _results) {
      final methodName = (steganographyMethodLabel[result.method] ?? result.method.name);
      try {
        final controller = SteganographyController(
          key: key,
          method: result.method,
          cipher: SteganographyCipher.aes256Gcm,
        );
        final outBytes = await controller.encrypt(
          imageBytes: _carrierBytes!,
          text: _messageController.text,
        );
        controller.dispose();

        String savedNote = '';
        if (hasGalleryAccess) {
          try {
            final ext = isJpeg(outBytes) ? 'jpg' : 'png';
            final fileName = 'exp_${result.method.name}_$ts.$ext';
            await Gal.putImageBytes(outBytes, name: fileName, album: 'Experiment');
            savedNote = ' → сохранено в «Experiment»';
          } on GalException catch (e) {
            savedNote = ' (галерея: ${e.type})';
          }
        }

        setState(() {
          result.running = false;
          result.success = true;
          result.outputBytes = outBytes.length;
          result.status = '${_kb(outBytes.length)}$savedNote';
        });
      } catch (e) {
        setState(() {
          result.running = false;
          result.success = false;
          result.status = 'Ошибка: $e';
        });
      }
    }

    setState(() => _busy = false);
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  String _kb(int bytes) => '${(bytes / 1024).toStringAsFixed(1)} КБ';

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHeader(title: 'Носитель'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : _pickImage,
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Выбрать изображение'),
          ),
          if (_carrierStatus != null) ...[
            const SizedBox(height: 6),
            Text(_carrierStatus!, style: TextStyle(color: cs.outline, fontSize: 13)),
          ],
          const SizedBox(height: 20),
          _SectionHeader(title: 'Тестовое сообщение'),
          const SizedBox(height: 8),
          TextField(
            controller: _messageController,
            enabled: !_busy,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              helperText: 'Будет вшито одинаково всеми тремя методами',
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _busy ? null : _runExperiment,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.science_outlined),
            label: Text(_busy ? 'Выполняется…' : 'Запустить эксперимент'),
          ),
          const SizedBox(height: 24),
          _SectionHeader(title: 'Результаты'),
          const SizedBox(height: 8),
          ..._results.map((r) => _MethodResultTile(result: r)),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context)
          .textTheme
          .titleSmall
          ?.copyWith(color: Theme.of(context).colorScheme.primary),
    );
  }
}

class _MethodResultTile extends StatelessWidget {
  const _MethodResultTile({required this.result});
  final _MethodResult result;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final label = steganographyMethodLabel[result.method] ?? result.method.name;

    Widget? trailing;
    if (result.running) {
      trailing = const SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    } else if (result.success == true) {
      trailing = Icon(Icons.check_circle_outline, color: cs.primary);
    } else if (result.success == false) {
      trailing = Icon(Icons.error_outline, color: cs.error);
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: trailing,
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: result.status != null
            ? Text(result.status!, style: const TextStyle(fontSize: 13))
            : const Text('—', style: TextStyle(fontSize: 13)),
      ),
    );
  }
}
