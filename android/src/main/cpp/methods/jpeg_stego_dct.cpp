#include "jpeg_stego_api.h"

#include <cstdlib>
#include <vector>

#include "jpeg_coef_io.h"
#include "jpeg_stego_util.h"

namespace {

using namespace jpeg_stego;

constexpr int kDelta = 12;

constexpr int kPairs[3][2] = {
    {kNatToZig[2 + 3 * 8], kNatToZig[3 + 2 * 8]},
    {kNatToZig[1 + 2 * 8], kNatToZig[2 + 1 * 8]},
    {kNatToZig[2 + 2 * 8], kNatToZig[3 + 3 * 8]},
};

void embed_bit_in_block(JCOEF* block, int bit) {
  for (const auto& pair : kPairs) {
    embed_pair_delta(block, pair[0], pair[1], bit, kDelta);
  }
}

int extract_bit_from_block(const JCOEF* block) {
  int votes = 0;
  for (const auto& pair : kPairs) {
    votes += extract_pair_bit(block, pair[0], pair[1]);
  }
  return votes >= 2 ? 1 : 0;
}

bool embed_sequential_bits(LumaGrid& grid, const uint8_t* payload, size_t payload_len) {
  const int total_bits = static_cast<int>(payload_len * 8);
  int bit_index = 0;
  for (int by = 0; by < grid.height_blocks && bit_index < total_bits; ++by) {
    for (int bx = 0; bx < grid.width_blocks && bit_index < total_bits; ++bx) {
      const int block_index = by * grid.width_blocks + bx;
      embed_bit_in_block(grid.block(block_index), read_payload_bit(payload, bit_index));
      ++bit_index;
    }
  }
  return bit_index == total_bits;
}

void extract_sequential_bits(const LumaGrid& grid, int max_bits, std::vector<int>& bits) {
  for (int by = 0; by < grid.height_blocks && static_cast<int>(bits.size()) < max_bits; ++by) {
    for (int bx = 0; bx < grid.width_blocks && static_cast<int>(bits.size()) < max_bits; ++bx) {
      const int block_index = by * grid.width_blocks + bx;
      bits.push_back(extract_bit_from_block(grid.block(block_index)));
    }
  }
}

}  // namespace

extern "C" uint8_t* jpeg_stego_dct_embed(const uint8_t* jpeg_in, size_t jpeg_len,
                                     const uint8_t* payload, size_t payload_len,
                                     size_t* out_len) {
  if (!jpeg_in || !payload || !out_len) return nullptr;
  *out_len = 0;

  LumaGrid grid;
  if (!read_luma_grid(jpeg_in, jpeg_len, grid)) return nullptr;
  if (static_cast<int>(payload_len) * 8 > grid.block_count()) return nullptr;
  if (!embed_sequential_bits(grid, payload, payload_len)) return nullptr;

  std::vector<uint8_t> out_jpeg;
  if (!write_luma_grid(jpeg_in, jpeg_len, grid, out_jpeg)) return nullptr;
  return copy_to_heap(out_jpeg, out_len);
}

extern "C" uint8_t* jpeg_stego_dct_extract(const uint8_t* jpeg_in, size_t jpeg_len, int max_bytes,
                                       size_t* out_len) {
  if (!jpeg_in || max_bytes <= 0 || !out_len) return nullptr;
  *out_len = 0;

  LumaGrid grid;
  if (!read_luma_grid(jpeg_in, jpeg_len, grid)) return nullptr;

  const int max_bits = max_bytes * 8;
  std::vector<int> bits;
  bits.reserve(static_cast<size_t>(max_bits));
  extract_sequential_bits(grid, max_bits, bits);
  if (static_cast<int>(bits.size()) < max_bits) return nullptr;

  const auto bytes = bits_to_bytes(bits, max_bytes);
  return copy_to_heap(bytes, out_len);
}

extern "C" void jpeg_stego_dct_free(uint8_t* ptr) { free(ptr); }
