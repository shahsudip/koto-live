#include "window_overlay.h"

#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <cmath>

WindowOverlayChannel::WindowOverlayChannel(
    flutter::BinaryMessenger* messenger, HWND hwnd)
    : hwnd_(hwnd) {
  const auto& codec = flutter::StandardMethodCodec::GetInstance();
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "dev.sudip.koto_live/window_overlay", &codec);

  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "isSupported") {
          result->Success(flutter::EncodableValue(true));
        } else if (call.method_name() == "setAlwaysOnTop") {
          bool enabled = false;
          if (const auto* val = std::get_if<bool>(call.arguments())) {
            enabled = *val;
          }
          SetAlwaysOnTop(enabled);
          result->Success(flutter::EncodableValue(true));
        } else if (call.method_name() == "setOpacity") {
          double opacity = 1.0;
          if (const auto* val = std::get_if<double>(call.arguments())) {
            opacity = *val;
          }
          SetOpacity(opacity);
          result->Success(flutter::EncodableValue(true));
        } else if (call.method_name() == "setMiniMode") {
          bool enabled = false;
          if (const auto* val = std::get_if<bool>(call.arguments())) {
            enabled = *val;
          }
          SetMiniMode(enabled);
          result->Success(flutter::EncodableValue(true));
        } else if (call.method_name() == "startDrag") {
          StartDrag();
          result->Success(flutter::EncodableValue(true));
        } else {
          result->NotImplemented();
        }
      });
}

void WindowOverlayChannel::SetAlwaysOnTop(bool enabled) {
  if (!hwnd_) return;
  SetWindowPos(
      hwnd_,
      enabled ? HWND_TOPMOST : HWND_NOTOPMOST,
      0, 0, 0, 0,
      SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
}

void WindowOverlayChannel::SetOpacity(double opacity) {
  if (!hwnd_) return;
  const double clamped = std::clamp(opacity, 0.35, 1.0);
  const auto alpha = static_cast<BYTE>(std::lround(clamped * 255.0));
  LONG_PTR ex_style = GetWindowLongPtr(hwnd_, GWL_EXSTYLE);
  if ((ex_style & WS_EX_LAYERED) == 0) {
    SetWindowLongPtr(hwnd_, GWL_EXSTYLE, ex_style | WS_EX_LAYERED);
  }
  SetLayeredWindowAttributes(hwnd_, 0, alpha, LWA_ALPHA);
}

void WindowOverlayChannel::SetMiniMode(bool enabled) {
  if (!hwnd_ || enabled == in_mini_mode_) return;

  if (enabled) {
    GetWindowRect(hwnd_, &saved_rect_);
    saved_style_ = GetWindowLong(hwnd_, GWL_STYLE);

    // Borderless resizable floating caption box tucked into bottom-right corner
    const LONG mini_style =
        (saved_style_ & ~(WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX | WS_MAXIMIZEBOX)) |
        WS_POPUP | WS_THICKFRAME;
    SetWindowLong(hwnd_, GWL_STYLE, mini_style);

    RECT work_area{};
    SystemParametersInfo(SPI_GETWORKAREA, 0, &work_area, 0);
    const int mini_w = 560;
    const int mini_h = 185;
    const int x = std::max<int>(work_area.left + 16, work_area.right - mini_w - 24);
    const int y = std::max<int>(work_area.top + 16, work_area.bottom - mini_h - 24);

    SetWindowPos(
        hwnd_,
        HWND_TOPMOST,
        x, y, mini_w, mini_h,
        SWP_FRAMECHANGED | SWP_SHOWWINDOW);
    in_mini_mode_ = true;
  } else {
    SetWindowLong(hwnd_, GWL_STYLE, saved_style_);
    const int w = std::max<int>(900, saved_rect_.right - saved_rect_.left);
    const int h = std::max<int>(640, saved_rect_.bottom - saved_rect_.top);
    SetWindowPos(
        hwnd_,
        HWND_NOTOPMOST,
        saved_rect_.left, saved_rect_.top, w, h,
        SWP_FRAMECHANGED | SWP_SHOWWINDOW);
    SetOpacity(1.0);
    in_mini_mode_ = false;
  }
}

void WindowOverlayChannel::StartDrag() {
  if (!hwnd_) return;
  ReleaseCapture();
  SendMessage(hwnd_, WM_NCLBUTTONDOWN, HTCAPTION, 0);
}
