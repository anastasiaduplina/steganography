#ifndef JPEG_STEGO_API_H
#define JPEG_STEGO_API_H

#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

uint8_t* jpeg_stego_dct_embed(const uint8_t* jpeg_in, size_t jpeg_len,
                              const uint8_t* payload, size_t payload_len, size_t* out_len);
uint8_t* jpeg_stego_dct_extract(const uint8_t* jpeg_in, size_t jpeg_len, int max_bytes,
                                size_t* out_len);
void jpeg_stego_dct_free(uint8_t* ptr);

int jpeg_stego_robust2_embed(const uint8_t* jpeg_in, int jpeg_len, const uint8_t* payload,
                              int payload_len, uint8_t** out_jpeg, int* out_len);
int jpeg_stego_robust2_extract(const uint8_t* jpeg_in, int jpeg_len, uint8_t** out_payload,
                               int* out_len);
void jpeg_stego_robust2_free(void* ptr);

int jpeg_stego_residual_embed(const uint8_t* jpeg_in, int jpeg_len, const uint8_t* payload,
                              int payload_len, uint8_t** out_jpeg, int* out_len);
int jpeg_stego_residual_extract(const uint8_t* jpeg_in, int jpeg_len, uint8_t** out_payload,
                                int* out_len);
void jpeg_stego_residual_free(void* ptr);

#ifdef __cplusplus
}
#endif

#endif
