import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:gal/gal.dart';
import 'package:image_picker/image_picker.dart';
import 'package:steganography/steganography.dart';

import 'utils/image_utils.dart';
import 'widgets/embed_tab.dart';
import 'widgets/experiment_tab.dart';
import 'widgets/extract_tab.dart';

const String kExampleHexKey =
    '000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

class DemoHomePage extends StatefulWidget {
  const DemoHomePage({super.key});

  @override
  State<DemoHomePage> createState() => _DemoHomePageState();
}

class _DemoHomePageState extends State<DemoHomePage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _keyController = TextEditingController(text: kExampleHexKey);
  final TextEditingController _plainTextController = TextEditingController(
    text: 'Секретное сообщение',
  );
  final TextEditingController _extractOutputController = TextEditingController();

  SteganographyMethod _embedMethod = SteganographyMethod.lsb;
  SteganographyMethod _extractMethod = SteganographyMethod.lsb;
  SteganographyCipher _embedCipher = SteganographyCipher.aes256Gcm;

  Uint8List? _embedPngBytes;
  String? _embedStatus;
  String? _extractStatus;

  Uint8List? _extractGalleryBytes;

  bool _embedBusy = false;
  bool _extractBusy = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    _keyController.dispose();
    _plainTextController.dispose();
    _extractOutputController.dispose();
    super.dispose();
  }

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

  Future<void> _pickEmbedPngFromGallery() async {
    setState(() => _embedStatus = null);
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 100,
      );
      if (x == null) {
        setState(() => _embedStatus = 'Выбор отменён.');
        return;
      }
      final raw = await x.readAsBytes();
      final carrier = await prepareCarrierBytes(raw);
      if (carrier == null) {
        setState(() {
          _embedPngBytes = null;
          _embedStatus = 'Не удалось открыть файл как изображение.';
        });
        return;
      }
      setState(() {
        _embedPngBytes = carrier;
        final fmt = isJpeg(carrier) ? 'JPEG' : 'PNG';
        _embedStatus =
            'Изображение из галереи подготовлено ($fmt, ${carrier.length} байт). '
            'Если исходник был небольшим, при DCT может не хватить места — увеличьте кадр или используйте LSB.';
      });
    } on PlatformException catch (e) {
      setState(() => _embedStatus = 'Доступ к галерее: ${e.message ?? e.code}');
    }
  }

  Future<void> _pickExtractPngFromGallery() async {
    setState(() => _extractStatus = null);
    try {
      final x = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 100,
      );
      if (x == null) {
        setState(() => _extractStatus = 'Выбор отменён.');
        return;
      }
      final raw = await x.readAsBytes();
      final carrier = await prepareCarrierBytes(raw);
      if (carrier == null) {
        setState(() {
          _extractGalleryBytes = null;
          _extractStatus = 'Не удалось открыть файл как изображение.';
        });
        return;
      }
      setState(() {
        _extractGalleryBytes = carrier;
        final fmt = isJpeg(carrier) ? 'JPEG' : 'PNG';
        _extractStatus = '$fmt для извлечения готов (${carrier.length} байт).';
      });
    } on PlatformException catch (e) {
      setState(
        () => _extractStatus = 'Доступ к галерее: ${e.message ?? e.code}',
      );
    }
  }

  Future<void> _runEmbed() async {
    final key = _parseHexKey(_keyController.text);
    if (key == null) {
      setState(
        () => _embedStatus = 'Ключ: нужно ровно 64 hex-символа (32 байта).',
      );
      return;
    }
    if (_embedPngBytes == null) {
      setState(
        () => _embedStatus = 'Сначала выберите изображение из галереи.',
      );
      return;
    }
    if (_plainTextController.text.isEmpty) {
      setState(() => _embedStatus = 'Введите данные для вшивания.');
      return;
    }

    setState(() {
      _embedBusy = true;
      _embedStatus = null;
    });
    try {
      final controller = SteganographyController(
        key: key,
        method: _embedMethod,
        cipher: _embedCipher,
      );
      final outBytes = await controller.encrypt(
        imageBytes: _embedPngBytes!,
        text: _plainTextController.text,
      );
      controller.dispose();
      if (!mounted) return;

      var galleryLine = '';
      try {
        if (!await Gal.hasAccess(toAlbum: true)) {
          final ok = await Gal.requestAccess(toAlbum: true);
          if (!ok) {
            galleryLine =
                '\n\nВ галерею не сохранено: нет разрешения на запись.';
          }
        }
        if (galleryLine.isEmpty) {
          final ext = isJpeg(outBytes) ? 'jpg' : 'png';
          final fileName =
              'steganography_${DateTime.now().millisecondsSinceEpoch}.$ext';
          await Gal.putImageBytes(
            outBytes,
            name: fileName,
            album: 'Steganography',
          );
          galleryLine =
              '\n\nИзображение сохранено в галерею, альбом «Steganography».';
        }
      } on GalException catch (e) {
        galleryLine = '\n\nНе удалось сохранить в галерею: ${e.type}';
      }

      if (!mounted) return;
      setState(() {
        _embedStatus =
            'Готово. Результат сохранён как изображение.$galleryLine';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            galleryLine.contains('сохранено в галерею')
                ? 'Изображение сохранено в галерею (альбом Steganography)'
                : 'Изображение создано, но сохранить в галерею не удалось',
          ),
        ),
      );
    } catch (e, st) {
      if (!mounted) return;
      setState(() => _embedStatus = 'Ошибка: $e\n$st');
    } finally {
      if (mounted) setState(() => _embedBusy = false);
    }
  }

  Future<void> _runExtract() async {
    final key = _parseHexKey(_keyController.text);
    if (key == null) {
      setState(
        () => _extractStatus = 'Ключ: нужно ровно 64 hex-символа (32 байта).',
      );
      return;
    }
    if (_extractGalleryBytes == null) {
      setState(
        () => _extractStatus = 'Сначала выберите изображение из галереи.',
      );
      return;
    }

    setState(() {
      _extractBusy = true;
      _extractStatus = null;
      _extractOutputController.clear();
    });
    try {
      final controller = SteganographyController(
        key: key,
        method: _extractMethod,
      );
      final text = await controller.decrypt(imageBytes: _extractGalleryBytes!);
      controller.dispose();
      if (!mounted) return;
      _extractOutputController.text = text;
      setState(
        () => _extractStatus = 'Данные извлечены и расшифрованы (UTF-8).',
      );
    } catch (e, st) {
      if (!mounted) return;
      setState(() {
        _extractStatus = 'Ошибка: $e\n$st';
      });
    } finally {
      if (mounted) setState(() => _extractBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Steganography example'),
        bottom: TabBar(
          controller: _tabs,
          tabs: const [
            Tab(text: 'Вшить'),
            Tab(text: 'Извлечь'),
            Tab(text: 'Эксперимент'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: [
          EmbedTab(
            keyController: _keyController,
            exampleHexKey: kExampleHexKey,
            embedBusy: _embedBusy,
            onPickEmbedPngFromGallery: _pickEmbedPngFromGallery,
            embedMethod: _embedMethod,
            onEmbedMethodChanged: (value) =>
                setState(() => _embedMethod = value),
            embedCipher: _embedCipher,
            onEmbedCipherChanged: (value) =>
                setState(() => _embedCipher = value),
            plainTextController: _plainTextController,
            onRunEmbed: _runEmbed,
            embedStatus: _embedStatus,
          ),
          ExtractTab(
            keyController: _keyController,
            extractBusy: _extractBusy,
            onPickExtractPngFromGallery: _pickExtractPngFromGallery,
            extractMethod: _extractMethod,
            onExtractMethodChanged: (value) =>
                setState(() => _extractMethod = value),
            onRunExtract: _runExtract,
            extractStatus: _extractStatus,
            extractOutputController: _extractOutputController,
          ),
          ExperimentTab(keyController: _keyController),
        ],
      ),
    );
  }
}
