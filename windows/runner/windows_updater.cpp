#include "windows_updater.h"

#include <flutter/standard_method_codec.h>
#include <flutter/method_result_functions.h>
#include <winsparkle.h>
#include <string>
#include "update_config.h"

WindowsUpdater* WindowsUpdater::instance_ = nullptr;

WindowsUpdater::WindowsUpdater(flutter::BinaryMessenger* messenger, HWND window)
    : window_(window) {
  instance_ = this;
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "pulse/windows_updates", &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    if (call.method_name() == "initialize") {
      if (!initialized_) {
        const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
        if (!args) { result->Error("arguments", "Missing update settings"); return; }
        const auto automatic = args->find(flutter::EncodableValue("automatic"));
        const auto language = args->find(flutter::EncodableValue("language"));
        if (automatic == args->end() || !std::holds_alternative<bool>(automatic->second)) {
          result->Error("arguments", "Missing automatic setting"); return;
        }
        win_sparkle_set_appcast_url("https://github.com/Chelovek7545/life_os/releases/latest/download/windows-appcast.xml");
        if (!win_sparkle_set_eddsa_public_key(PULSE_UPDATE_PUBLIC_KEY)) {
          result->Error("public_key", "Invalid update public key"); return;
        }
        if (language != args->end() && std::holds_alternative<std::string>(language->second)) {
          win_sparkle_set_lang(std::get<std::string>(language->second).c_str());
        }
        win_sparkle_set_update_check_interval(24 * 60 * 60);
        const auto build = std::to_wstring(FLUTTER_VERSION_MAJOR) + L"." +
            std::to_wstring(FLUTTER_VERSION_MINOR) + L"." +
            std::to_wstring(FLUTTER_VERSION_PATCH) + L"." + std::to_wstring(FLUTTER_VERSION_BUILD);
        win_sparkle_set_app_build_version(build.c_str());
        win_sparkle_set_automatic_check_for_updates(std::get<bool>(automatic->second) ? 1 : 0);
        win_sparkle_set_can_shutdown_callback(CanShutdown);
        win_sparkle_set_shutdown_request_callback(RequestShutdown);
        win_sparkle_set_error_callback(UpdateError);
        win_sparkle_set_user_run_installer_callback(RunInstaller);
        win_sparkle_init();
        initialized_ = true;
      }
      result->Success(flutter::EncodableValue(FLUTTER_VERSION));
    } else if (!initialized_) {
      result->Error("not_initialized", "Updater is not initialized");
    } else if (call.method_name() == "download") {
      // The Flutter dialog has already obtained consent to download.
      win_sparkle_check_update_with_ui_and_install();
      result->Success();
    } else if (call.method_name() == "setAutomatic") {
      const auto* enabled = std::get_if<bool>(call.arguments());
      if (!enabled) { result->Error("arguments", "Expected a boolean"); return; }
      win_sparkle_set_automatic_check_for_updates(*enabled ? 1 : 0);
      result->Success();
    } else {
      result->NotImplemented();
    }
  });
}

WindowsUpdater::~WindowsUpdater() {
  preparation_->closing = true;
  preparation_->accepted = false;
  SetEvent(preparation_->event);
  if (initialized_) win_sparkle_cleanup();
  channel_->SetMethodCallHandler(nullptr);
  instance_ = nullptr;
}

int __cdecl WindowsUpdater::CanShutdown() {
  auto* self = instance_;
  if (!self) return 0;
  const auto state = self->preparation_;
  if (state->closing) return 0;
  state->accepted = false;
  ResetEvent(state->event);
  if (!PostMessageW(self->window_, kPrepare, 0, 0)) return 0;
  // WinSparkle invokes this on its worker thread. Flutter remains responsive.
  WaitForSingleObject(state->event, INFINITE);
  return !state->closing && state->accepted ? 1 : 0;
}

void __cdecl WindowsUpdater::RequestShutdown() {
  if (instance_) PostMessageW(instance_->window_, kShutdown, 0, 0);
}

void __cdecl WindowsUpdater::UpdateError() {
  if (instance_) PostMessageW(instance_->window_, kError, 0, 0);
}

int __cdecl WindowsUpdater::RunInstaller(const wchar_t* path) {
  // WinSparkle has already verified the payload and queried CanShutdown().
  std::wstring command = L"\"" + std::wstring(path) +
      L"\" /SILENT /SP- /NORESTART /PULSEUPDATE=1 /WAITPID=" + std::to_wstring(GetCurrentProcessId());
  STARTUPINFOW startup = {};
  startup.cb = sizeof(startup);
  PROCESS_INFORMATION process = {};
  if (!CreateProcessW(path, command.data(), nullptr, nullptr, FALSE, 0, nullptr, nullptr, &startup, &process)) {
    return WINSPARKLE_RETURN_ERROR;
  }
  CloseHandle(process.hThread);
  CloseHandle(process.hProcess);
  return 1;
}

void WindowsUpdater::HandleMessage(UINT message) {
  const auto state = preparation_;
  if (message == kPrepare) {
    ShowWindow(window_, SW_RESTORE);
    SetForegroundWindow(window_);
    channel_->InvokeMethod("prepareForUpdate", nullptr,
      std::make_unique<flutter::MethodResultFunctions<flutter::EncodableValue>>(
        [state](const auto* result) {
          state->accepted = !state->closing && result && std::holds_alternative<bool>(*result) && std::get<bool>(*result);
          SetEvent(state->event);
        },
        [state](const auto&, const auto&, const auto*) { SetEvent(state->event); },
        [state]() { SetEvent(state->event); }));
  } else if (message == kError) {
    channel_->InvokeMethod("updateError", nullptr);
  } else if (message == kShutdown) {
    const auto window = window_;
    channel_->InvokeMethod("shutdownForUpdate", nullptr,
      std::make_unique<flutter::MethodResultFunctions<flutter::EncodableValue>>(
        [window](const auto*) { PostMessageW(window, WM_CLOSE, 0, 0); },
        [](const auto&, const auto&, const auto*) {},
        []() {}));
  }
}
