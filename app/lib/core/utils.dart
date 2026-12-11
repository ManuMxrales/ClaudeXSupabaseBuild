import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

const _codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // sin 0/O ni 1/I
final _rng = Random.secure();

String generateCode([int length = 6]) =>
    List.generate(length, (_) => _codeAlphabet[_rng.nextInt(_codeAlphabet.length)]).join();

String newId() => const Uuid().v4();

const participantColors = [
  '#6366f1',
  '#f59e0b',
  '#10b981',
  '#ef4444',
  '#06b6d4',
  '#ec4899',
  '#8b5cf6',
  '#84cc16',
];

String formatMoney(double amount, [String currency = 'MXN']) {
  try {
    return NumberFormat.simpleCurrency(locale: 'es_MX', name: currency).format(amount);
  } catch (_) {
    return '\$${amount.toStringAsFixed(2)}';
  }
}

/// Reduce la foto (menos tokens y subida más rápida) y la devuelve como JPEG en base64.
/// La Edge Function asume `image/jpeg`, así que siempre re-codificamos.
Future<String> toJpegBase64(Uint8List bytes, {int maxSide = 1568}) =>
    compute(_encodeJpegBase64, (bytes, maxSide));

String _encodeJpegBase64((Uint8List, int) args) {
  final (bytes, maxSide) = args;
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('La imagen no es válida.');
  final image = img.bakeOrientation(decoded);
  final longest = max(image.width, image.height);
  final resized = longest <= maxSide
      ? image
      : image.width >= image.height
          ? img.copyResize(image, width: maxSide)
          : img.copyResize(image, height: maxSide);
  return base64Encode(img.encodeJpg(resized, quality: 85));
}
