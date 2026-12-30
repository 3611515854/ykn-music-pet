#include "flutter_window.h"

#include <flutter/standard_method_codec.h>
#include <windows.h>

#include <optional>

#include "desktop_multi_window/desktop_multi_window_plugin.h"
#include "flutter/generated_plugin_registrant.h"

namespace {

constexpr UINT kRefreshSurfaceMessage = WM_APP + 0x51;

flutter::EncodableMap MetricsToMap(const ykn::AudioMetrics& metrics) {
  flutter::EncodableMap map;
  map[flutter::EncodableValue("level")] =
      flutter::EncodableValue(static_cast<double>(metrics.level));
  map[flutter::EncodableValue("vocal")] =
      flutter::EncodableValue(static_cast<double>(metrics.vocal));
  map[flutter::EncodableValue("bass")] =
      flutter::EncodableValue(static_cast<double>(metrics.bass));
  map[flutter::EncodableValue("center")] =
      flutter::EncodableValue(static_cast<double>(metrics.center));
  map[flutter::EncodableValue("playing")] =
      flutter::EncodableValue(metrics.playing);
  map[flutter::EncodableValue("ready")] =
      flutter::EncodableValue(metrics.ready);
  map[flutter::EncodableValue("device")] =
      flutter::EncodableValue(metrics.device);
  map[flutter::EncodableValue("error")] =
      flutter::EncodableValue(metrics.error);
  map[flutter::EncodableValue("sampleRate")] =
      flutter::EncodableValue(metrics.sample_rate);
  return map;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() = default;

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  // The main window hosts the desktop pet: make it a borderless popup so the
  // WS_OVERLAPPEDWINDOW frame (caption, thick resize frame, system menu) never
  // appears or intercepts clicks. window_manager is intentionally left with
  // its default resizable flag because setting it to false makes the plugin
  // answer WM_NCHITTEST with HTNOWHERE (the window would ignore the mouse).
  if (HWND handle = GetHandle()) {
    LONG_PTR style = GetWindowLongPtr(handle, GWL_STYLE);
    style &= ~(WS_CAPTION | WS_THICKFRAME | WS_MINIMIZEBOX | WS_MAXIMIZEBOX |
               WS_SYSMENU | WS_BORDER | WS_DLGFRAME);
    style |= WS_POPUP;
    SetWindowLongPtr(handle, GWL_STYLE, style);
    SetWindowPos(handle, nullptr, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE |
                     SWP_FRAMECHANGED);
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());

  // Child windows (settings, etc.) host their own Flutter engines; register
  // the generated plugins for each of them as well.
  DesktopMultiWindowSetWindowCreatedCallback([](void* controller) {
    auto* flutter_view_controller =
        reinterpret_cast<flutter::FlutterViewController*>(controller);
    auto* registry = flutter_view_controller->engine();
    RegisterPlugins(registry);
  });

  audio_analyzer_ = std::make_unique<ykn::AudioAnalyzer>();
  audio_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "ykn_pet/audio",
          &flutter::StandardMethodCodec::GetInstance());
  audio_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "start") {
          audio_analyzer_->Start();
          result->Success(flutter::EncodableValue(true));
        } else if (call.method_name() == "stop") {
          audio_analyzer_->Stop();
          result->Success(flutter::EncodableValue(true));
        } else if (call.method_name() == "getMetrics") {
          result->Success(flutter::EncodableValue(
              MetricsToMap(audio_analyzer_->GetMetrics())));
        } else {
          result->NotImplemented();
        }
      });

  // Called by the Dart side once settings are flushed and the tray icon is
  // removed. TerminateProcess stops the process immediately; dart:io's exit()
  // runs CRT atexit / DLL detach handlers, which can stall for 10+ seconds
  // while the settings window's Flutter engine is still alive.
  lifecycle_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), "ykn_pet/lifecycle",
          &flutter::StandardMethodCodec::GetInstance());
  lifecycle_channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
             result) {
        if (call.method_name() == "quit") {
          result->Success(flutter::EncodableValue(true));
          ::TerminateProcess(::GetCurrentProcess(), 0);
        } else {
          result->NotImplemented();
        }
      });

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // The Dart side resizes the hidden window to the persisted pet bounds before
  // the first Flutter frame. On Windows that can leave the embedder's first
  // presentation surface with mismatched dimensions, showing a stretched pet
  // until the window is resized again. Once the first frame has completed, ask
  // the message loop to nudge the still hidden window and only reveal it after
  // the next frame has been rendered with a fresh surface. The work is posted
  // instead of done inside the engine callback to avoid re-entering the engine
  // while it is finishing the frame.
  flutter_controller_->engine()->SetNextFrameCallback([this]() {
    if (HWND handle = GetHandle()) {
      ::PostMessage(handle, kRefreshSurfaceMessage, 0, 0);
    }
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  lifecycle_channel_.reset();
  audio_channel_.reset();
  audio_analyzer_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case kRefreshSurfaceMessage: {
      if (flutter_controller_) {
        RECT rect{};
        if (GetWindowRect(hwnd, &rect)) {
          const int width = rect.right - rect.left;
          const int height = rect.bottom - rect.top;
          if (width > 1 && height > 0) {
            SetWindowPos(hwnd, nullptr, 0, 0, width + 1, height,
                         SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
            SetWindowPos(hwnd, nullptr, 0, 0, width, height,
                         SWP_NOMOVE | SWP_NOZORDER | SWP_NOACTIVATE);
          }
        }
        flutter_controller_->engine()->SetNextFrameCallback([this]() {
          this->Show();
        });
        flutter_controller_->ForceRedraw();
      }
      return 0;
    }
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
