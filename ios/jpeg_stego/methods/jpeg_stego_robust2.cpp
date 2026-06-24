#include "jpeg_stego_api.h"

#include <algorithm>
#include <cstdlib>
#include <cstring>
#include <vector>

#include "jpeg_coef_io.h"
#include "jpeg_stego_util.h"

namespace {

using namespace jpeg_stego;

constexpr int kZigMin = 8;
constexpr int kZigMax = 15;
constexpr int kZigCount = kZigMax - kZigMin + 1;
constexpr int kBitRepeat = 3;
constexpr uint32_t kShuffleSeed = 0x4A50454Cu;
constexpr uint8_t kMagic[4] = {0x53, 0x54, 0x47, 0x32};
constexpr int kHeaderBytes = 20;

int abs_coef(int value) { return value < 0 ? -value : value; }

int extract_parity(JCOEF coef) { return abs_coef(static_cast<int>(coef)) & 1; }

void embed_parity(JCOEF& coef, int bit) {
  int value = static_cast<int>(coef);
  const int abs_value = abs_coef(value);
  if ((abs_value & 1) == bit) return;

  if (abs_value == 0 && bit == 1) {
    coef = 1;
    return;
  }
  if (abs_value == 1 && bit == 0) {
    coef = static_cast<JCOEF>(value > 0 ? 2 : -2);
    return;
  }
  if (bit == 1) {
    coef = static_cast<JCOEF>(value > 0 ? value + 1 : value - 1);
    return;
  }
  if (abs_value >= 2) {
    coef = static_cast<JCOEF>(value > 0 ? value - 1 : value + 1);
  } else {
    coef = static_cast<JCOEF>(value > 0 ? 2 : -2);
  }
}

std::vector<int> hamming_encode(const std::vector<int>& data_bits) {
  std::vector<int> bits = data_bits;
  while (bits.size() % 4 != 0) bits.push_back(0);

  std::vector<int> coded;
  coded.reserve(bits.size() / 4 * 7);
  for (size_t i = 0; i < bits.size(); i += 4) {
    const int d1 = bits[i];
    const int d2 = bits[i + 1];
    const int d3 = bits[i + 2];
    const int d4 = bits[i + 3];
    coded.push_back(d1 ^ d2 ^ d4);
    coded.push_back(d1 ^ d3 ^ d4);
    coded.push_back(d1);
    coded.push_back(d2 ^ d3 ^ d4);
    coded.push_back(d2);
    coded.push_back(d3);
    coded.push_back(d4);
  }
  return coded;
}

std::vector<int> hamming_decode(const std::vector<int>& coded, size_t max_bits) {
  const size_t n = std::min(max_bits, coded.size());
  std::vector<int> data;
  data.reserve(n / 7 * 4);
  for (size_t i = 0; i + 6 < n; i += 7) {
    int p1 = coded[i];
    int p2 = coded[i + 1];
    int d1 = coded[i + 2];
    int p4 = coded[i + 3];
    int d2 = coded[i + 4];
    int d3 = coded[i + 5];
    int d4 = coded[i + 6];
    const int syndrome = (p1 ^ d1 ^ d2 ^ d4) |
                         ((p2 ^ d1 ^ d3 ^ d4) << 1) |
                         ((p4 ^ d2 ^ d3 ^ d4) << 2);
    switch (syndrome) {
      case 1: p1 ^= 1; break;
      case 2: p2 ^= 1; break;
      case 3: d1 ^= 1; break;
      case 4: p4 ^= 1; break;
      case 5: d2 ^= 1; break;
      case 6: d3 ^= 1; break;
      case 7: d4 ^= 1; break;
      default: break;
    }
    data.push_back(d1);
    data.push_back(d2);
    data.push_back(d3);
    data.push_back(d4);
  }
  return data;
}

size_t hamming_len_from_data_bytes(size_t data_bytes) {
  const size_t bits = data_bytes * 8;
  const size_t padded = bits + (4 - bits % 4) % 4;
  return padded / 4 * 7;
}

std::vector<int> repeat_encode(const std::vector<int>& logical) {
  std::vector<int> out;
  out.reserve(logical.size() * static_cast<size_t>(kBitRepeat));
  for (int bit : logical) {
    for (int rep = 0; rep < kBitRepeat; ++rep) out.push_back(bit);
  }
  return out;
}

std::vector<int> repeat_decode(const std::vector<int>& raw) {
  if (raw.empty()) return {};
  std::vector<int> out;
  out.reserve(raw.size() / static_cast<size_t>(kBitRepeat));
  for (size_t i = 0; i < raw.size(); i += static_cast<size_t>(kBitRepeat)) {
    int votes = 0;
    const size_t end = std::min(i + static_cast<size_t>(kBitRepeat), raw.size());
    for (size_t j = i; j < end; ++j) votes += raw[j];
    out.push_back(votes * 2 >= static_cast<int>(end - i) ? 1 : 0);
  }
  return out;
}

std::vector<int> encode_channel_bits(const uint8_t* payload, int payload_len) {
  return repeat_encode(hamming_encode(bytes_to_bits(payload, static_cast<size_t>(payload_len))));
}

std::vector<int> decode_physical_to_logical(const std::vector<int>& physical) {
  return repeat_decode(physical);
}

std::vector<int> build_fixed_carriers(int width_blocks, int height_blocks) {
  const int total_blocks = width_blocks * height_blocks;
  std::vector<int> carriers;
  carriers.reserve(static_cast<size_t>(total_blocks) * kZigCount);
  for (int block = 0; block < total_blocks; ++block) {
    const int base = block * DCTSIZE2;
    for (int zig_index = kZigMin; zig_index <= kZigMax; ++zig_index) {
      carriers.push_back(base + zig_index);
    }
  }
  return carriers;
}

void shuffle_carriers(std::vector<int>& carriers) {
  uint32_t seed = kShuffleSeed;
  for (int i = static_cast<int>(carriers.size()) - 1; i > 0; --i) {
    seed = seed * 1664525u + 1013904223u;
    const int j = static_cast<int>((seed >> 1) % static_cast<uint32_t>(i + 1));
    std::swap(carriers[i], carriers[j]);
  }
}

std::vector<uint8_t> decode_channel_bits(const std::vector<int>& raw_physical) {
  const std::vector<int> logical = decode_physical_to_logical(raw_physical);
  const size_t header_hamming = hamming_len_from_data_bytes(static_cast<size_t>(kHeaderBytes));
  if (logical.size() < header_hamming) return {};

  const std::vector<int> header_bits = hamming_decode(logical, header_hamming);
  if (static_cast<int>(header_bits.size()) < kHeaderBytes * 8) return {};

  const std::vector<uint8_t> header = bits_to_bytes(header_bits, kHeaderBytes);
  if (!magic_matches(header.data(), static_cast<int>(header.size()), kMagic)) return {};

  const int encoded_len = be32(header.data() + 12);
  if (encoded_len < 0 || encoded_len > 1'000'000) return {};

  const int total_bytes = kHeaderBytes + encoded_len;
  const size_t total_hamming = hamming_len_from_data_bytes(static_cast<size_t>(total_bytes));
  if (logical.size() < total_hamming) return {};

  const std::vector<int> all_bits = hamming_decode(logical, total_hamming);
  if (static_cast<int>(all_bits.size()) < total_bytes * 8) return {};
  return bits_to_bytes(all_bits, total_bytes);
}

}  // namespace

extern "C" int jpeg_stego_robust2_embed(const uint8_t* jpeg_in, int jpeg_len, const uint8_t* payload,
                                 int payload_len, uint8_t** out_jpeg, int* out_len) {
  if (!jpeg_in || jpeg_len <= 0 || !payload || payload_len <= 0 || !out_jpeg || !out_len) {
    return -1;
  }
  *out_jpeg = nullptr;
  *out_len = 0;

  LumaGrid grid;
  if (!jpeg_stego::read_luma_grid(jpeg_in, static_cast<size_t>(jpeg_len), grid)) return -2;

  std::vector<int> carriers = build_fixed_carriers(grid.width_blocks, grid.height_blocks);
  shuffle_carriers(carriers);

  std::vector<int> channel_bits = encode_channel_bits(payload, payload_len);
  if (channel_bits.size() > carriers.size()) return -3;
  channel_bits.resize(carriers.size(), 0);

  for (size_t i = 0; i < carriers.size(); ++i) {
    embed_parity(grid.coefs[static_cast<size_t>(carriers[i])], channel_bits[i]);
  }

  std::vector<uint8_t> encoded_jpeg;
  if (!jpeg_stego::write_luma_grid(jpeg_in, static_cast<size_t>(jpeg_len), grid, encoded_jpeg)) {
    return -4;
  }

  auto* buffer = static_cast<uint8_t*>(malloc(encoded_jpeg.size()));
  if (!buffer) return -5;
  memcpy(buffer, encoded_jpeg.data(), encoded_jpeg.size());
  *out_jpeg = buffer;
  *out_len = static_cast<int>(encoded_jpeg.size());
  return 0;
}

extern "C" int jpeg_stego_robust2_extract(const uint8_t* jpeg_in, int jpeg_len,
                                     uint8_t** out_payload, int* out_len) {
  if (!jpeg_in || jpeg_len <= 0 || !out_payload || !out_len) return -1;
  *out_payload = nullptr;
  *out_len = 0;

  LumaGrid grid;
  if (!jpeg_stego::read_luma_grid(jpeg_in, static_cast<size_t>(jpeg_len), grid)) return -2;

  std::vector<int> carriers = build_fixed_carriers(grid.width_blocks, grid.height_blocks);
  shuffle_carriers(carriers);

  std::vector<int> raw_bits;
  raw_bits.reserve(carriers.size());
  for (size_t i = 0; i < carriers.size(); ++i) {
    raw_bits.push_back(extract_parity(grid.coefs[static_cast<size_t>(carriers[i])]));
  }

  const size_t min_need = hamming_len_from_data_bytes(static_cast<size_t>(kHeaderBytes)) *
                          static_cast<size_t>(kBitRepeat);
  if (raw_bits.size() < min_need) return -3;

  const std::vector<uint8_t> payload = decode_channel_bits(raw_bits);
  if (payload.empty()) return -4;

  auto* buffer = static_cast<uint8_t*>(malloc(payload.size()));
  if (!buffer) return -5;
  memcpy(buffer, payload.data(), payload.size());
  *out_payload = buffer;
  *out_len = static_cast<int>(payload.size());
  return 0;
}

extern "C" void jpeg_stego_robust2_free(void* ptr) { free(ptr); }
