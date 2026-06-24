#include "jpeg_coef_io.h"

#include <csetjmp>
#include <cstdlib>

extern "C" {
#include <jerror.h>
}

namespace jpeg_stego {
namespace {

struct JpegErrorHandler {
  jpeg_error_mgr pub;
  jmp_buf jump_buffer;
};

void on_jpeg_error(j_common_ptr cinfo) {
  auto* handler = reinterpret_cast<JpegErrorHandler*>(cinfo->err);
  (*cinfo->err->output_message)(cinfo);
  longjmp(handler->jump_buffer, 1);
}

void bind_error_handler(jpeg_common_struct* info, JpegErrorHandler* handler) {
  info->err = jpeg_std_error(&handler->pub);
  info->err->error_exit = on_jpeg_error;
}

}  // namespace

bool read_luma_grid(const uint8_t* jpeg, size_t jpeg_len, LumaGrid& out) {
  if (!jpeg || jpeg_len == 0) return false;

  JpegErrorHandler handler{};
  jpeg_decompress_struct dinfo{};
  bind_error_handler(reinterpret_cast<jpeg_common_struct*>(&dinfo), &handler);

  if (setjmp(handler.jump_buffer)) {
    jpeg_destroy_decompress(&dinfo);
    return false;
  }

  jpeg_create_decompress(&dinfo);
  jpeg_mem_src(&dinfo, jpeg, static_cast<unsigned long>(jpeg_len));
  jpeg_read_header(&dinfo, TRUE);

  jvirt_barray_ptr* coef_arrays = jpeg_read_coefficients(&dinfo);
  if (!coef_arrays || dinfo.num_components < 1) {
    jpeg_finish_decompress(&dinfo);
    jpeg_destroy_decompress(&dinfo);
    return false;
  }

  const jpeg_component_info* comp = &dinfo.comp_info[0];
  out.width_blocks = static_cast<int>(comp->width_in_blocks);
  out.height_blocks = static_cast<int>(comp->height_in_blocks);
  out.coefs.assign(static_cast<size_t>(out.width_blocks) * out.height_blocks * DCTSIZE2, 0);

  size_t offset = 0;
  jvirt_barray_ptr barray = coef_arrays[0];
  for (JDIMENSION by = 0; by < comp->height_in_blocks; ++by) {
    JBLOCKARRAY block_row = (*dinfo.mem->access_virt_barray)(
        reinterpret_cast<j_common_ptr>(&dinfo), barray, by, 1, TRUE);
    for (JDIMENSION bx = 0; bx < comp->width_in_blocks; ++bx) {
      const JCOEFPTR block = (*block_row)[bx];
      for (int k = 0; k < DCTSIZE2; ++k) {
        out.coefs[offset++] = block[k];
      }
    }
  }

  jpeg_finish_decompress(&dinfo);
  jpeg_destroy_decompress(&dinfo);
  return true;
}

bool write_luma_grid(const uint8_t* template_jpeg, size_t template_len,
                     const LumaGrid& grid, std::vector<uint8_t>& out_jpeg) {
  if (!template_jpeg || template_len == 0) return false;

  JpegErrorHandler handler{};
  jpeg_decompress_struct dinfo{};
  jpeg_compress_struct cinfo{};
  bind_error_handler(reinterpret_cast<jpeg_common_struct*>(&dinfo), &handler);
  bind_error_handler(reinterpret_cast<jpeg_common_struct*>(&cinfo), &handler);

  if (setjmp(handler.jump_buffer)) {
    jpeg_destroy_compress(&cinfo);
    jpeg_destroy_decompress(&dinfo);
    return false;
  }

  jpeg_create_decompress(&dinfo);
  jpeg_mem_src(&dinfo, template_jpeg, static_cast<unsigned long>(template_len));
  jpeg_read_header(&dinfo, TRUE);

  jvirt_barray_ptr* coef_arrays = jpeg_read_coefficients(&dinfo);
  const jpeg_component_info* comp = &dinfo.comp_info[0];
  if (static_cast<int>(comp->width_in_blocks) != grid.width_blocks ||
      static_cast<int>(comp->height_in_blocks) != grid.height_blocks) {
    jpeg_finish_decompress(&dinfo);
    jpeg_destroy_decompress(&dinfo);
    return false;
  }

  size_t offset = 0;
  jvirt_barray_ptr barray = coef_arrays[0];
  for (JDIMENSION by = 0; by < comp->height_in_blocks; ++by) {
    JBLOCKARRAY block_row = (*dinfo.mem->access_virt_barray)(
        reinterpret_cast<j_common_ptr>(&dinfo), barray, by, 1, TRUE);
    for (JDIMENSION bx = 0; bx < comp->width_in_blocks; ++bx) {
      JCOEFPTR block = (*block_row)[bx];
      for (int k = 0; k < DCTSIZE2; ++k, ++offset) {
        if (offset < grid.coefs.size()) {
          block[k] = grid.coefs[offset];
        }
      }
    }
  }

  unsigned char* jpeg_buffer = nullptr;
  unsigned long jpeg_size = 0;
  jpeg_create_compress(&cinfo);
  jpeg_mem_dest(&cinfo, &jpeg_buffer, &jpeg_size);
  jpeg_copy_critical_parameters(&dinfo, &cinfo);
  jpeg_write_coefficients(&cinfo, coef_arrays);
  jpeg_finish_compress(&cinfo);
  jpeg_destroy_compress(&cinfo);
  jpeg_finish_decompress(&dinfo);
  jpeg_destroy_decompress(&dinfo);

  if (!jpeg_buffer || jpeg_size == 0) return false;
  out_jpeg.assign(jpeg_buffer, jpeg_buffer + jpeg_size);
  free(jpeg_buffer);
  return true;
}

}  // namespace jpeg_stego
