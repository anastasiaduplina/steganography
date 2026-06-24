import 'package:flutter/material.dart';
import 'package:steganography/steganography.dart';

class EmbedTab extends StatelessWidget {
  const EmbedTab({
    required this.keyController,
    required this.exampleHexKey,
    required this.embedBusy,
    required this.onPickEmbedPngFromGallery,
    required this.embedMethod,
    required this.onEmbedMethodChanged,
    required this.embedCipher,
    required this.onEmbedCipherChanged,
    required this.plainTextController,
    required this.onRunEmbed,
    required this.embedStatus,
    super.key,
  });

  final TextEditingController keyController;
  final String exampleHexKey;
  final bool embedBusy;
  final VoidCallback onPickEmbedPngFromGallery;
  final SteganographyMethod embedMethod;
  final ValueChanged<SteganographyMethod> onEmbedMethodChanged;
  final SteganographyCipher embedCipher;
  final ValueChanged<SteganographyCipher> onEmbedCipherChanged;
  final TextEditingController plainTextController;
  final VoidCallback onRunEmbed;
  final String? embedStatus;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: keyController,
            maxLines: 2,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            decoration: InputDecoration(
              labelText: 'Ключ 256 бит (hex, 64 символа)',
              helperText: 'Пример: $exampleHexKey',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: embedBusy ? null : onPickEmbedPngFromGallery,
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Выбрать изображение из галереи'),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<SteganographyMethod>(
            initialValue: embedMethod,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Метод стеганографии',
              border: OutlineInputBorder(),
            ),
            items: SteganographyMethod.values
                .map(
                  (m) => DropdownMenuItem(
                    value: m,
                    child: Text(steganographyMethodLabel[m] ?? m.name),
                  ),
                )
                .toList(),
            onChanged: embedBusy
                ? null
                : (value) {
                    if (value != null) onEmbedMethodChanged(value);
                  },
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<SteganographyCipher>(
            initialValue: embedCipher,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Шифр полезной нагрузки',
              border: OutlineInputBorder(),
            ),
            items: SteganographyCipher.values
                .map(
                  (c) => DropdownMenuItem(
                    value: c,
                    child: Text(steganographyCipherLabel[c] ?? c.name),
                  ),
                )
                .toList(),
            onChanged: embedBusy
                ? null
                : (value) {
                    if (value != null) onEmbedCipherChanged(value);
                  },
          ),
          const SizedBox(height: 16),
          TextField(
            controller: plainTextController,
            minLines: 3,
            maxLines: 8,
            decoration: const InputDecoration(
              labelText: 'Данные для вшивания (UTF-8)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: embedBusy ? null : onRunEmbed,
            child: Text(embedBusy ? 'Обработка…' : 'Зашифровать и вшить в изображение'),
          ),
          if (embedStatus != null) ...[
            const SizedBox(height: 16),
            SelectableText(
              embedStatus!,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
            ),
          ],
        ],
      ),
    );
  }
}
