#ifndef JPEG_COEF_IO_H
#define JPEG_COEF_IO_H

#include <cstddef>
#include <cstdint>
#include <vector>

extern "C" {
#include <jpeglib.h>
}

namespace jpeg_stego {

struct LumaGrid {
  std::vector<JCOEF> coefs;
  int width_blocks = 0;
  int height_blocks = 0;

  int block_count() const { return width_blocks * height_blocks; }

  JCOEF* block(int index) {
    return coefs.data() + static_cast<size_t>(index) * DCTSIZE2;
  }

  const JCOEF* block(int index) const {
    return coefs.data() + static_cast<size_t>(index) * DCTSIZE2;
  }
};

bool read_luma_grid(const uint8_t* jpeg, size_t jpeg_len, LumaGrid& out);

bool write_luma_grid(const uint8_t* template_jpeg, size_t template_len,
                     const LumaGrid& grid, std::vector<uint8_t>& out_jpeg);

}  // namespace jpeg_stego

#endif
