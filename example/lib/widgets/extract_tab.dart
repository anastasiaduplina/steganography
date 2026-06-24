import 'package:flutter/material.dart';
import 'package:steganography/steganography.dart';

class ExtractTab extends StatelessWidget {
  const ExtractTab({
    required this.keyController,
    required this.extractBusy,
    required this.onPickExtractPngFromGallery,
    required this.extractMethod,
    required this.onExtractMethodChanged,
    required this.onRunExtract,
    required this.extractStatus,
    required this.extractOutputController,
    super.key,
  });

  final TextEditingController keyController;
  final bool extractBusy;
  final VoidCallback onPickExtractPngFromGallery;
  final SteganographyMethod extractMethod;
  final ValueChanged<SteganographyMethod> onExtractMethodChanged;
  final VoidCallback onRunExtract;
  final String? extractStatus;
  final TextEditingController extractOutputController;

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
            decoration: const InputDecoration(
              labelText: 'Тот же ключ (hex, 64 символа)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: extractBusy ? null : onPickExtractPngFromGallery,
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Выбрать PNG/JPEG из галереи'),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<SteganographyMethod>(
            initialValue: extractMethod,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Метод (как при вшивании)',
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
            onChanged: extractBusy
                ? null
                : (value) {
                    if (value != null) onExtractMethodChanged(value);
                  },
          ),
          const SizedBox(height: 8),
          Text(
            'Шифр полезной нагрузки (AES-256-GCM или ГОСТ Магма) выбирается автоматически '
            'по формату извлечённого пакета; укажите тот же ключ, что при вшивании.',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: extractBusy ? null : onRunExtract,
            child: Text(extractBusy ? 'Обработка…' : 'Извлечь и расшифровать'),
          ),
          if (extractStatus != null) ...[
            const SizedBox(height: 12),
            Text(extractStatus!),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: extractOutputController,
            minLines: 5,
            maxLines: 12,
            readOnly: true,
            decoration: const InputDecoration(
              labelText: 'Расшифрованные данные (UTF-8)',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
