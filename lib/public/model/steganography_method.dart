/// Steganography algorithm applied to the image carrier.
enum SteganographyMethod {
  /// Least significant bits in RGB channels. High capacity, PNG/JPEG.
  lsb,

  /// JPEG luma DCT coefficients, 1 bit per 8×8 block. Uses STG2 robust pack.
  dct,

  /// Robust DCT with pseudo-random block order for lossy channels (STG2).
  telegramRobust2,

  /// Residual modulation for heavy social-network recompression (STG4).
  dctResidualModulation,
}

/// Human-readable labels for [SteganographyMethod] values.
const Map<SteganographyMethod, String> steganographyMethodLabel = {
  SteganographyMethod.lsb: 'LSB',
  SteganographyMethod.dct: 'DCT',
  SteganographyMethod.telegramRobust2: 'TelegramRobust2',
  SteganographyMethod.dctResidualModulation: 'DCT Residual Modulation',
};

/// Maps [SteganographyMethod] to the native method channel integer.
int steganographyMethodToInt(SteganographyMethod m) {
  switch (m) {
    case SteganographyMethod.lsb:
      return 0;
    case SteganographyMethod.dct:
      return 1;
    case SteganographyMethod.telegramRobust2:
      return 2;
    case SteganographyMethod.dctResidualModulation:
      return 3;
  }
}
