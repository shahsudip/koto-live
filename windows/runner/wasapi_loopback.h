#ifndef RUNNER_WASAPI_LOOPBACK_H_
#define RUNNER_WASAPI_LOOPBACK_H_

#include <windows.h>

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/event_channel.h>
#include <flutter/method_channel.h>

#include <atomic>
#include <cstdint>
#include <memory>
#include <mutex>
#include <thread>
#include <vector>

constexpr UINT kWasapiLoopbackMessage = WM_APP + 42;

// Captures Windows default playback audio (Zoom, Teams, YouTube, Movies) via
// WASAPI Loopback and streams 16 kHz mono 16-bit PCM to Flutter via EventChannel.
class WasapiLoopbackChannel {
 public:
  WasapiLoopbackChannel(flutter::BinaryMessenger* messenger, HWND hwnd);
  ~WasapiLoopbackChannel();

  // Must be called on the Win32 UI thread when kWasapiLoopbackMessage arrives.
  void DrainToFlutter();

 private:
  bool StartCapture();
  void StopCapture();
  void CaptureLoop();

  HWND hwnd_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> method_channel_;
  std::unique_ptr<flutter::EventChannel<flutter::EncodableValue>> event_channel_;

  std::mutex sink_mutex_;
  std::unique_ptr<flutter::EventSink<flutter::EncodableValue>> event_sink_;

  std::mutex queue_mutex_;
  std::vector<std::vector<uint8_t>> pending_chunks_;

  std::atomic<bool> running_{false};
  std::thread worker_;
};

#endif  // RUNNER_WASAPI_LOOPBACK_H_
