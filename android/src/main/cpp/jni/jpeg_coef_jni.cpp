#include <jni.h>

#include <cstdlib>
#include <cstdint>
#include <vector>

#include "jpeg_stego_api.h"

namespace {

template <typename EmbedFn>
jbyteArray run_embed(JNIEnv* env, jbyteArray jpeg_in, jbyteArray payload, EmbedFn embed_fn) {
  if (!jpeg_in || !payload) return nullptr;

  const jsize jpeg_len = env->GetArrayLength(jpeg_in);
  const jsize payload_len = env->GetArrayLength(payload);
  if (jpeg_len <= 0 || payload_len <= 0) return nullptr;

  std::vector<uint8_t> jpeg(static_cast<size_t>(jpeg_len));
  std::vector<uint8_t> data(static_cast<size_t>(payload_len));
  env->GetByteArrayRegion(jpeg_in, 0, jpeg_len, reinterpret_cast<jbyte*>(jpeg.data()));
  env->GetByteArrayRegion(payload, 0, payload_len, reinterpret_cast<jbyte*>(data.data()));

  uint8_t* out = nullptr;
  int out_len = 0;
  if (!embed_fn(jpeg.data(), static_cast<int>(jpeg_len), data.data(),
                static_cast<int>(payload_len), &out, &out_len)) {
    return nullptr;
  }

  jbyteArray arr = env->NewByteArray(out_len);
  if (arr) {
    env->SetByteArrayRegion(arr, 0, out_len, reinterpret_cast<jbyte*>(out));
  }
  free(out);
  return arr;
}

template <typename ExtractFn>
jbyteArray run_extract(JNIEnv* env, jbyteArray jpeg_in, ExtractFn extract_fn) {
  if (!jpeg_in) return nullptr;

  const jsize jpeg_len = env->GetArrayLength(jpeg_in);
  if (jpeg_len <= 0) return nullptr;

  std::vector<uint8_t> jpeg(static_cast<size_t>(jpeg_len));
  env->GetByteArrayRegion(jpeg_in, 0, jpeg_len, reinterpret_cast<jbyte*>(jpeg.data()));

  uint8_t* out = nullptr;
  int out_len = 0;
  if (!extract_fn(jpeg.data(), static_cast<int>(jpeg_len), &out, &out_len)) {
    return nullptr;
  }

  jbyteArray arr = env->NewByteArray(out_len);
  if (arr) {
    env->SetByteArrayRegion(arr, 0, out_len, reinterpret_cast<jbyte*>(out));
  }
  free(out);
  return arr;
}

bool embed_dct(const uint8_t* jpeg, int jpeg_len, const uint8_t* payload, int payload_len,
               uint8_t** out, int* out_len) {
  size_t len = 0;
  *out = jpeg_stego_dct_embed(jpeg, static_cast<size_t>(jpeg_len), payload,
                              static_cast<size_t>(payload_len), &len);
  *out_len = static_cast<int>(len);
  return *out && len > 0;
}

bool extract_dct(const uint8_t* jpeg, int jpeg_len, int max_bytes, uint8_t** out,
                 int* out_len) {
  size_t len = 0;
  *out = jpeg_stego_dct_extract(jpeg, static_cast<size_t>(jpeg_len), max_bytes, &len);
  *out_len = static_cast<int>(len);
  return *out && len > 0;
}

bool embed_robust2(const uint8_t* jpeg, int jpeg_len, const uint8_t* payload, int payload_len,
                   uint8_t** out, int* out_len) {
  return jpeg_stego_robust2_embed(jpeg, jpeg_len, payload, payload_len, out, out_len) == 0;
}

bool extract_robust2(const uint8_t* jpeg, int jpeg_len, uint8_t** out, int* out_len) {
  return jpeg_stego_robust2_extract(jpeg, jpeg_len, out, out_len) == 0;
}

bool embed_residual(const uint8_t* jpeg, int jpeg_len, const uint8_t* payload, int payload_len,
                    uint8_t** out, int* out_len) {
  return jpeg_stego_residual_embed(jpeg, jpeg_len, payload, payload_len, out, out_len) == 0;
}

bool extract_residual(const uint8_t* jpeg, int jpeg_len, uint8_t** out, int* out_len) {
  return jpeg_stego_residual_extract(jpeg, jpeg_len, out, out_len) == 0;
}

}  // namespace

extern "C" JNIEXPORT jbyteArray JNICALL
Java_com_example_steganography_JpegCoefNative_embedPayload(JNIEnv* env, jclass, jbyteArray jpeg_in,
                                                         jbyteArray payload) {
  return run_embed(env, jpeg_in, payload, embed_dct);
}

extern "C" JNIEXPORT jbyteArray JNICALL
Java_com_example_steganography_JpegCoefNative_extractPayload(JNIEnv* env, jclass, jbyteArray jpeg_in,
                                                           jint max_bytes) {
  if (!jpeg_in || max_bytes <= 0) return nullptr;

  const jsize jpeg_len = env->GetArrayLength(jpeg_in);
  if (jpeg_len <= 0) return nullptr;

  std::vector<uint8_t> jpeg(static_cast<size_t>(jpeg_len));
  env->GetByteArrayRegion(jpeg_in, 0, jpeg_len, reinterpret_cast<jbyte*>(jpeg.data()));

  uint8_t* out = nullptr;
  int out_len = 0;
  if (!extract_dct(jpeg.data(), static_cast<int>(jpeg_len), max_bytes, &out, &out_len)) {
    return nullptr;
  }

  jbyteArray arr = env->NewByteArray(out_len);
  if (arr) {
    env->SetByteArrayRegion(arr, 0, out_len, reinterpret_cast<jbyte*>(out));
  }
  jpeg_stego_dct_free(out);
  return arr;
}

extern "C" JNIEXPORT jbyteArray JNICALL
Java_com_example_steganography_JpegCoefNative_embedPayloadRobust2(JNIEnv* env, jclass,
                                                                jbyteArray jpeg_in,
                                                                jbyteArray payload) {
  return run_embed(env, jpeg_in, payload, embed_robust2);
}

extern "C" JNIEXPORT jbyteArray JNICALL
Java_com_example_steganography_JpegCoefNative_extractPayloadRobust2(JNIEnv* env, jclass,
                                                                    jbyteArray jpeg_in) {
  return run_extract(env, jpeg_in, extract_robust2);
}

extern "C" JNIEXPORT jbyteArray JNICALL
Java_com_example_steganography_JpegCoefNative_embedPayloadDrm(JNIEnv* env, jclass, jbyteArray jpeg_in,
                                                            jbyteArray payload) {
  return run_embed(env, jpeg_in, payload, embed_residual);
}

extern "C" JNIEXPORT jbyteArray JNICALL
Java_com_example_steganography_JpegCoefNative_extractPayloadDrm(JNIEnv* env, jclass,
                                                              jbyteArray jpeg_in) {
  return run_extract(env, jpeg_in, extract_residual);
}
