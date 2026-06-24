/// Symmetric cipher used to protect the payload before embedding.
enum SteganographyCipher {
  /// AES-256-GCM (12-byte nonce + ciphertext + 16-byte MAC).
  aes256Gcm,

  /// GOST R 34.12-2015 «Магма» in CTR mode, 256-bit key.
  gostMagmaCtr,
}

/// Human-readable labels for [SteganographyCipher] values.
const Map<SteganographyCipher, String> steganographyCipherLabel = {
  SteganographyCipher.aes256Gcm: 'AES-256-GCM',
  SteganographyCipher.gostMagmaCtr: 'ГОСТ Магма (CTR)',
};
