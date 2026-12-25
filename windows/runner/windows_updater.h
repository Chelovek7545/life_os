#pragma once

#include <flutter/method_channel.h>
#include <flutter/encodable_value.h>
#include <windows.h>
#include <atomic>
#include <memory>

class WindowsUpdater {
 public:
  static constexpr UINT kPrepare = WM_APP + 71;
  static constexpr UINT kShutdown = WM_APP + 72;
  static constexpr UINT kError = WM_APP + 73;
  WindowsUpdater(flutter::BinaryMessenger* messenger, HWND window);
  ~WindowsUpdater();
  void HandleMessage(UINT message);

 private:
  struct Preparation {
    HANDLE event = CreateEventW(nullptr, TRUE, FALSE, nullptr);
    std::atomic<bool> accepted{false};
    std::atomic<bool> closing{false};
    ~Preparation() { CloseHandle(event); }
  };
  static int __cdecl CanShutdown();
  static void __cdecl RequestShutdown();
  static void __cdecl UpdateError();
  static int __cdecl RunInstaller(const wchar_t* path);
  static WindowsUpdater* instance_;
  HWND window_;
  bool initialized_ = false;
  std::shared_ptr<Preparation> preparation_ = std::make_shared<Preparation>();
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};
