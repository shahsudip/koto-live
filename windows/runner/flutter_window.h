#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>

#include <memory>

#include "wasapi_loopback.h"
#include "win32_window.h"
#include "window_overlay.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Native Windows WASAPI loopback audio channel (Zoom, Teams, YouTube, Movies).
  std::unique_ptr<WasapiLoopbackChannel> wasapi_loopback_;

  // Native Win32 floating transparent mini-caption overlay controller.
  std::unique_ptr<WindowOverlayChannel> window_overlay_;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
