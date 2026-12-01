#ifndef RUNNER_WINDOW_OVERLAY_H_
#define RUNNER_WINDOW_OVERLAY_H_

#include <windows.h>

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>

#include <memory>

// Native Win32 window controller for floating transparent mini-caption overlay mode.
class WindowOverlayChannel {
 public:
  WindowOverlayChannel(flutter::BinaryMessenger* messenger, HWND hwnd);
  ~WindowOverlayChannel() = default;

 private:
  void SetAlwaysOnTop(bool enabled);
  void SetOpacity(double opacity);
  void SetMiniMode(bool enabled);
  void StartDrag();

  HWND hwnd_;
  bool in_mini_mode_ = false;
  RECT saved_rect_{};
  LONG saved_style_ = 0;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_WINDOW_OVERLAY_H_
