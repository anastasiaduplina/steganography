#include "jpeg_stego_api.h"

#include <cstdlib>
#include <cstring>
#include <vector>

#include "jpeg_coef_io.h"
#include "jpeg_stego_util.h"

namespace {

using namespace jpeg_stego;

constexpr uint8_t kMagic[4] = {0x53, 0x54, 0x47, 0x34};
constexpr int kDelta = 28;
constexpr int kRepetition = 7;

constexpr int kPairs[4][2] = {
    {kNatToZig[0 + 1 * 8], kNatToZig[1 + 0 * 8]},
    {kNatToZig[0 + 2 * 8], kNatToZig[2 + 0 * 8]},
    {kNatToZig[1 + 2 * 8], kNatToZig[2 + 1 * 8]},
    {kNatToZig[1 + 3 * 8], kNatToZig[3 + 1 * 8]},
};

void embed_bit_with_repetition(LumaGrid& grid, int bit_index, int bit) {
  for (int rep = 0; rep < kRepetition; ++rep) {
    JCOEF* block = grid.block(bit_index * kRepetition + rep);
    for (const auto& pair : kPairs) {
      embed_pair_delta(block, pair[0], pair[1], bit, kDelta);
    }
  }
}

int extract_bit_with_repetition(const LumaGrid& grid, int bit_index) {
  int votes_for_one = 0;
  for (int rep = 0; rep < kRepetition; ++rep) {
    const JCOEF* block = grid.block(bit_index * kRepetition + rep);
    for (const auto& pair : kPairs) {
      votes_for_one += extract_pair_bit(block, pair[0], pair[1]);
    }
  }
  return votes_for_one * 2 >= kRepetition * 4 ? 1 : 0;
}

}  // namespace

extern "C" int jpeg_stego_residual_embed(const uint8_t* jpeg_in, int jpeg_len,
                                    const uint8_t* payload, int payload_len,
                                    uint8_t** out_jpeg, int* out_len) {
  if (!jpeg_in || jpeg_len <= 0 || !payload || payload_len <= 0 || !out_jpeg || !out_len) {
    return -1;
  }
  *out_jpeg = nullptr;
  *out_len = 0;
  if (!magic_matches(payload, payload_len, kMagic)) return -2;

  LumaGrid grid;
  if (!read_luma_grid(jpeg_in, static_cast<size_t>(jpeg_len), grid)) return -3;

  const int total_bits = payload_len * 8;
  if (total_bits > grid.block_count() / kRepetition) return -4;

  for (int bit_index = 0; bit_index < total_bits; ++bit_index) {
    embed_bit_with_repetition(grid, bit_index, read_payload_bit(payload, bit_index));
  }

  std::vector<uint8_t> encoded_jpeg;
  if (!write_luma_grid(jpeg_in, static_cast<size_t>(jpeg_len), grid, encoded_jpeg)) return -5;

  auto* buffer = static_cast<uint8_t*>(malloc(encoded_jpeg.size()));
  if (!buffer) return -6;
  memcpy(buffer, encoded_jpeg.data(), encoded_jpeg.size());
  *out_jpeg = buffer;
  *out_len = static_cast<int>(encoded_jpeg.size());
  return 0;
}

extern "C" int jpeg_stego_residual_extract(const uint8_t* jpeg_in, int jpeg_len,
                                      uint8_t** out_payload, int* out_len) {
  if (!jpeg_in || jpeg_len <= 0 || !out_payload || !out_len) return -1;
  *out_payload = nullptr;
  *out_len = 0;

  LumaGrid grid;
  if (!read_luma_grid(jpeg_in, static_cast<size_t>(jpeg_len), grid)) return -2;

  const int max_bits = grid.block_count() / kRepetition;
  if (max_bits < 64) return -3;

  std::vector<int> bits;
  bits.reserve(static_cast<size_t>(max_bits));
  for (int bit_index = 0; bit_index < max_bits; ++bit_index) {
    bits.push_back(extract_bit_with_repetition(grid, bit_index));
  }

  const auto header = bits_to_bytes(bits, 8);
  if (!magic_matches(header.data(), static_cast<int>(header.size()), kMagic)) return -5;

  const int payload_len = be32(header.data() + 4);
  if (payload_len < 0 || 8 + payload_len > 10'000'000) return -6;

  const int total_bytes = 8 + payload_len;
  if (total_bytes * 8 > static_cast<int>(bits.size())) return -7;

  const auto payload = bits_to_bytes(bits, total_bytes);
  auto* buffer = static_cast<uint8_t*>(malloc(payload.size()));
  if (!buffer) return -8;
  memcpy(buffer, payload.data(), payload.size());
  *out_payload = buffer;
  *out_len = static_cast<int>(payload.size());
  return 0;
}

extern "C" void jpeg_stego_residual_free(void* ptr) { free(ptr); }
