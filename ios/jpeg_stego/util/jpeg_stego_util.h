#ifndef JPEG_STEGO_UTIL_H
#define JPEG_STEGO_UTIL_H

#include <cstdint>
#include <cstring>
#include <vector>

extern "C" {
#include <jpeglib.h>
}

namespace jpeg_stego {

inline constexpr int kCoefLimit = 2047;

inline constexpr int kNatToZig[64] = {
    0,  1,  8,  16, 9,  2,  3,  10, 17, 24, 32, 25, 18, 11, 4,  5,
    12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6,  7,  14, 21, 28,
    35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51,
    58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63,
};

inline int zig(int u, int v) { return kNatToZig[u + v * 8]; }

inline JCOEF clamp_coef(int value) {
  if (value < -kCoefLimit) return static_cast<JCOEF>(-kCoefLimit);
  if (value > kCoefLimit) return static_cast<JCOEF>(kCoefLimit);
  return static_cast<JCOEF>(value);
}

inline void embed_pair_delta(JCOEF* block, int za, int zb, int bit, int delta) {
  int a = block[za];
  int b = block[zb];
  const int target = (bit == 1) ? delta : -delta;
  const int adjust = (target - (a - b)) / 2;
  block[za] = clamp_coef(a + adjust);
  block[zb] = clamp_coef(b - adjust);
}

inline int extract_pair_bit(const JCOEF* block, int za, int zb) {
  return (block[za] >= block[zb]) ? 1 : 0;
}

inline int read_payload_bit(const uint8_t* payload, int bit_index) {
  return (payload[bit_index / 8] >> (7 - (bit_index % 8))) & 1;
}

inline std::vector<int> bytes_to_bits(const uint8_t* data, size_t byte_count) {
  std::vector<int> bits;
  bits.reserve(byte_count * 8);
  for (size_t i = 0; i < byte_count; ++i) {
    for (int shift = 7; shift >= 0; --shift) {
      bits.push_back((data[i] >> shift) & 1);
    }
  }
  return bits;
}

inline std::vector<uint8_t> bits_to_bytes(const std::vector<int>& bits, int byte_count) {
  std::vector<uint8_t> out(static_cast<size_t>(byte_count));
  for (int i = 0; i < byte_count; ++i) {
    int value = 0;
    for (int j = 0; j < 8; ++j) {
      value = (value << 1) | bits[static_cast<size_t>(i * 8 + j)];
    }
    out[static_cast<size_t>(i)] = static_cast<uint8_t>(value);
  }
  return out;
}

inline bool magic_matches(const uint8_t* data, int len, const uint8_t magic[4]) {
  return len >= 4 && data[0] == magic[0] && data[1] == magic[1] &&
         data[2] == magic[2] && data[3] == magic[3];
}

inline int be32(const uint8_t* bytes) {
  return (static_cast<int>(bytes[0]) << 24) |
         (static_cast<int>(bytes[1]) << 16) |
         (static_cast<int>(bytes[2]) << 8) |
         static_cast<int>(bytes[3]);
}

template <typename Alloc>
inline uint8_t* copy_to_heap(const std::vector<uint8_t, Alloc>& data, size_t* out_len) {
  if (out_len) *out_len = 0;
  if (data.empty()) return nullptr;
  auto* buffer = static_cast<uint8_t*>(malloc(data.size()));
  if (!buffer) return nullptr;
  memcpy(buffer, data.data(), data.size());
  if (out_len) *out_len = data.size();
  return buffer;
}

}  // namespace jpeg_stego

#endif
