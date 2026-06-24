## 0.1.0

* Initial release.
* `SteganographyController` — encrypt/decrypt text with a 32-byte key.
* Four steganography methods: LSB, DCT, TelegramRobust2, DCT Residual Modulation.
* Payload encryption: AES-256-GCM and GOST R 34.12-2015 Magma (CTR).
* Native JPEG coefficient embedding via libjpeg-turbo (Android/iOS).
