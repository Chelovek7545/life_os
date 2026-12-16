#include "canvas_clipboard.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <shellapi.h>
#include <wincodec.h>
#include <wrl/client.h>

#include <cstdint>
#include <string>
#include <utility>
#include <vector>

#include "utils.h"

namespace {

using Microsoft::WRL::ComPtr;

flutter::EncodableList ReadFilePaths(HDROP files) {
  flutter::EncodableList paths;
  const UINT count = DragQueryFileW(files, 0xFFFFFFFF, nullptr, 0);
  for (UINT index = 0; index < count; ++index) {
    const UINT length = DragQueryFileW(files, index, nullptr, 0);
    std::wstring path(length + 1, L'\0');
    if (DragQueryFileW(files, index, path.data(), length + 1) != 0) {
      paths.emplace_back(Utf8FromUtf16(path.c_str()));
    }
  }
  return paths;
}

std::vector<uint8_t> ReadBytes(HGLOBAL memory, size_t size) {
  if (!memory || size == 0) return {};
  const auto* bytes = static_cast<const uint8_t*>(GlobalLock(memory));
  if (!bytes) return {};
  std::vector<uint8_t> copy(bytes, bytes + size);
  GlobalUnlock(memory);
  return copy;
}

std::vector<uint8_t> EncodeBitmap(HBITMAP bitmap, HPALETTE palette) {
  ComPtr<IWICImagingFactory> factory;
  ComPtr<IWICBitmap> source;
  ComPtr<IWICFormatConverter> rgb;
  ComPtr<IStream> stream;
  ComPtr<IWICBitmapEncoder> encoder;
  ComPtr<IWICBitmapFrameEncode> frame;
  if (FAILED(CoCreateInstance(CLSID_WICImagingFactory, nullptr,
                              CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&factory))) ||
      FAILED(factory->CreateBitmapFromHBITMAP(bitmap, palette,
                                              WICBitmapIgnoreAlpha, &source)) ||
      FAILED(factory->CreateFormatConverter(&rgb)) ||
      FAILED(rgb->Initialize(source.Get(), GUID_WICPixelFormat24bppBGR,
                             WICBitmapDitherTypeNone, nullptr, 0,
                             WICBitmapPaletteTypeCustom)) ||
      FAILED(CreateStreamOnHGlobal(nullptr, TRUE, &stream)) ||
      FAILED(factory->CreateEncoder(GUID_ContainerFormatPng, nullptr,
                                    &encoder)) ||
      FAILED(encoder->Initialize(stream.Get(), WICBitmapEncoderNoCache)) ||
      FAILED(encoder->CreateNewFrame(&frame, nullptr)) ||
      FAILED(frame->Initialize(nullptr)) ||
      FAILED(frame->WriteSource(rgb.Get(), nullptr)) ||
      FAILED(frame->Commit()) || FAILED(encoder->Commit())) {
    return {};
  }

  HGLOBAL memory = nullptr;
  STATSTG stat = {};
  if (FAILED(GetHGlobalFromStream(stream.Get(), &memory)) ||
      FAILED(stream->Stat(&stat, STATFLAG_NONAME))) {
    return {};
  }
  return ReadBytes(memory, static_cast<size_t>(stat.cbSize.QuadPart));
}

struct ClipboardCloser {
  ~ClipboardCloser() { CloseClipboard(); }
};

}  // namespace

void RegisterCanvasClipboard(flutter::BinaryMessenger* messenger, HWND window) {
  flutter::MethodChannel<flutter::EncodableValue> channel(
      messenger, "pulse/canvas_clipboard",
      &flutter::StandardMethodCodec::GetInstance());
  channel.SetMethodCallHandler([window](const auto& call, auto result) {
    if (call.method_name() != "read") {
      result->NotImplemented();
      return;
    }
    if (!OpenClipboard(window)) {
      result->Error("clipboard_unavailable", "Could not open the clipboard.");
      return;
    }
    const ClipboardCloser clipboard;
    if (const auto files = static_cast<HDROP>(GetClipboardData(CF_HDROP))) {
      result->Success(flutter::EncodableValue(ReadFilePaths(files)));
      return;
    }
    const UINT png_format = RegisterClipboardFormatW(L"PNG");
    if (const auto png = GetClipboardData(png_format)) {
      auto bytes = ReadBytes(png, GlobalSize(png));
      if (!bytes.empty()) {
        result->Success(flutter::EncodableValue(std::move(bytes)));
        return;
      }
    }
    // Windows also synthesizes CF_BITMAP for DIB and DIBV5 clipboard images.
    if (const auto bitmap = static_cast<HBITMAP>(GetClipboardData(CF_BITMAP))) {
      auto bytes = EncodeBitmap(
          bitmap, static_cast<HPALETTE>(GetClipboardData(CF_PALETTE)));
      if (bytes.empty()) {
        result->Error("clipboard_image", "Could not read the clipboard image.");
      } else {
        result->Success(flutter::EncodableValue(std::move(bytes)));
      }
      return;
    }
    result->Success();
  });
}
