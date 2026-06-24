import 'dart:io';

import 'package:args/args.dart';
import 'package:steganography/cli/cli_engine.dart';
import 'package:steganography/cli/jpeg_stego_native.dart';
import 'package:steganography/cli/key_parser.dart';
import 'package:steganography/public/model/steganography_cipher.dart';
import 'package:steganography/public/model/steganography_method.dart';

Future<void> main(List<String> arguments) async {
  final parser = ArgParser()
    ..addCommand('encrypt', _encryptParser())
    ..addCommand('decrypt', _decryptParser())
    ..addCommand('embed', _encryptParser())
    ..addCommand('extract', _decryptParser());

  try {
    final results = parser.parse(arguments);
    final command = results.command;
    if (command == null) {
      _printUsage(parser);
      exitCode = 64;
      return;
    }

    final engine = const CliSteganographyEngine();
    final key = parseSteganographyKey(command['key'] as String);
    final method = _parseMethod(command['method'] as String);

    switch (command.name) {
      case 'encrypt':
      case 'embed':
        final cipher = _parseCipher(command['cipher'] as String);
        final inputPath = command['input'] as String;
        final outputPath = command['output'] as String;
        final message = await _readMessage(command['message'] as String);
        final imageBytes = await File(inputPath).readAsBytes();
        final stegoBytes = await engine.encrypt(
          imageBytes: imageBytes,
          text: message,
          key: key,
          method: method,
          cipher: cipher,
        );
        await File(outputPath).writeAsBytes(stegoBytes);
        stderr.writeln('Wrote stego image to $outputPath');
      case 'decrypt':
      case 'extract':
        final inputPath = command['input'] as String;
        final imageBytes = await File(inputPath).readAsBytes();
        final text = await engine.decrypt(
          imageBytes: imageBytes,
          key: key,
          method: method,
        );
        stdout.writeln(text);
    }
  } on UnsupportedError catch (e) {
    stderr.writeln('Error: ${e.message}');
    exitCode = 64;
  } on JpegStegoNativeException catch (e) {
    stderr.writeln('Error: $e');
    exitCode = 64;
  } on ArgumentError catch (e) {
    stderr.writeln('Error: ${e.message}');
    exitCode = 64;
  } on StateError catch (e) {
    stderr.writeln('Error: $e');
    exitCode = 1;
  } on IOException catch (e) {
    stderr.writeln('IO error: $e');
    exitCode = 1;
  }
}

ArgParser _encryptParser() {
  return ArgParser()
    ..addOption(
      'input',
      abbr: 'i',
      help: 'Path to carrier PNG image',
      mandatory: true,
    )
    ..addOption(
      'output',
      abbr: 'o',
      help: 'Path for the stego PNG output',
      mandatory: true,
    )
    ..addOption(
      'key',
      abbr: 'k',
      help: '32-byte key: 64 hex chars, key file path, or 32-char UTF-8 string',
      mandatory: true,
    )
    ..addOption(
      'message',
      abbr: 'm',
      help: 'Text to hide (use @file.txt to read from file)',
      mandatory: true,
    )
    ..addOption(
      'method',
      defaultsTo: 'lsb',
      help: 'Steganography method: lsb | dct | telegramRobust2',
    )
    ..addOption(
      'cipher',
      defaultsTo: 'aes',
      help: 'Payload cipher: aes | gost',
    );
}

ArgParser _decryptParser() {
  return ArgParser()
    ..addOption(
      'input',
      abbr: 'i',
      help: 'Path to stego PNG image',
      mandatory: true,
    )
    ..addOption(
      'key',
      abbr: 'k',
      help: '32-byte key: 64 hex chars, key file path, or 32-char UTF-8 string',
      mandatory: true,
    )
    ..addOption(
      'method',
      defaultsTo: 'lsb',
      help: 'Steganography method: lsb | dct | telegramRobust2',
    );
}

Future<String> _readMessage(String value) async {
  if (value.startsWith('@')) {
    return File(value.substring(1)).readAsString();
  }
  return value;
}

SteganographyMethod _parseMethod(String name) {
  return switch (name.toLowerCase()) {
    'lsb' => SteganographyMethod.lsb,
    'dct' => SteganographyMethod.dct,
    'telegramrobust2' ||
    'telegram' ||
    'robust2' =>
      SteganographyMethod.telegramRobust2,
    'dctresidualmodulation' ||
    'drm' ||
    'residual' =>
      SteganographyMethod.dctResidualModulation,
    _ => throw ArgumentError('Unknown method: $name'),
  };
}

SteganographyCipher _parseCipher(String name) {
  return switch (name.toLowerCase()) {
    'aes' || 'aes256gcm' || 'aes-256-gcm' => SteganographyCipher.aes256Gcm,
    'gost' ||
    'magma' ||
    'gostmagma' ||
    'gost-magma' =>
      SteganographyCipher.gostMagmaCtr,
    _ => throw ArgumentError('Unknown cipher: $name'),
  };
}

void _printUsage(ArgParser parser) {
  stderr.writeln('Hide or extract encrypted text in PNG images.\n');
  stderr.writeln('Usage:');
  stderr
      .writeln('  dart run steganography encrypt -i cover.png -o stego.png \\');
  stderr.writeln('    -k <key> -m "secret message"');
  stderr.writeln('  dart run steganography decrypt -i stego.png -k <key>\n');
  stderr.writeln(parser.usage);
}
