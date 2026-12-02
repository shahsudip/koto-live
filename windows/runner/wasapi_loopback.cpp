#include "wasapi_loopback.h"

#include <audioclient.h>
#include <ksmedia.h>
#include <mmdeviceapi.h>

#include <flutter/event_stream_handler_functions.h>
#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <cmath>
#include <cstring>

namespace {

constexpr uint32_t kTargetSampleRate = 16000;

void ConvertAndResampleTo16kMono(
    const BYTE* data,
    UINT32 num_frames,
    const WAVEFORMATEX* fmt,
    std::vector<uint8_t>& out_pcm16) {
  if (num_frames == 0 || fmt == nullptr || fmt->nChannels == 0) {
    return;
  }

  const uint16_t channels = fmt->nChannels;
  const uint32_t src_rate = fmt->nSamplesPerSec;
  bool is_float = (fmt->wFormatTag == WAVE_FORMAT_IEEE_FLOAT);
  if (fmt->wFormatTag == WAVE_FORMAT_EXTENSIBLE &&
      fmt->cbSize >= sizeof(WAVEFORMATEXTENSIBLE) - sizeof(WAVEFORMATEX)) {
    const auto* ext = reinterpret_cast<const WAVEFORMATEXTENSIBLE*>(fmt);
    if (ext->SubFormat == KSDATAFORMAT_SUBTYPE_IEEE_FLOAT) {
      is_float = true;
    }
  }

  std::vector<float> mono(num_frames, 0.0f);
  if (is_float && fmt->wBitsPerSample == 32) {
    const auto* samples = reinterpret_cast<const float*>(data);
    for (UINT32 i = 0; i < num_frames; ++i) {
      float sum = 0.0f;
      for (uint16_t c = 0; c < channels; ++c) {
        sum += samples[i * channels + c];
      }
      mono[i] = sum / static_cast<float>(channels);
    }
  } else if (fmt->wBitsPerSample == 16) {
    const auto* samples = reinterpret_cast<const int16_t*>(data);
    for (UINT32 i = 0; i < num_frames; ++i) {
      float sum = 0.0f;
      for (uint16_t c = 0; c < channels; ++c) {
        sum += static_cast<float>(samples[i * channels + c]) / 32768.0f;
      }
      mono[i] = sum / static_cast<float>(channels);
    }
  } else {
    return;
  }

  const double ratio = static_cast<double>(kTargetSampleRate) /
                       static_cast<double>(src_rate);
  const size_t dst_frames =
      std::max<size_t>(1, static_cast<size_t>(std::llround(num_frames * ratio)));
  out_pcm16.resize(dst_frames * 2);

  for (size_t i = 0; i < dst_frames; ++i) {
    const double src_pos = static_cast<double>(i) / ratio;
    const size_t idx0 = std::min<size_t>(static_cast<size_t>(src_pos), num_frames - 1);
    const size_t idx1 = std::min<size_t>(idx0 + 1, num_frames - 1);
    const double frac = src_pos - static_cast<double>(idx0);
    const float sample = static_cast<float>(
        mono[idx0] * (1.0 - frac) + mono[idx1] * frac);
    const float clamped = std::clamp(sample, -1.0f, 1.0f);
    const auto pcm = static_cast<int16_t>(clamped * 32767.0f);
    out_pcm16[i * 2] = static_cast<uint8_t>(pcm & 0xFF);
    out_pcm16[i * 2 + 1] = static_cast<uint8_t>((pcm >> 8) & 0xFF);
  }
}

}  // namespace

WasapiLoopbackChannel::WasapiLoopbackChannel(
    flutter::BinaryMessenger* messenger, HWND hwnd)
    : hwnd_(hwnd) {
  const auto& codec = flutter::StandardMethodCodec::GetInstance();

  method_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          messenger, "dev.sudip.koto_live/loopback_ctrl", &codec);

  method_channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                 result) {
        if (call.method_name() == "isAvailable") {
          result->Success(flutter::EncodableValue(true));
        } else if (call.method_name() == "start") {
          if (StartCapture()) {
            result->Success(flutter::EncodableValue(true));
          } else {
            result->Error("WASAPI_START_FAILED",
                          "Could not start Windows WASAPI system audio loopback.");
          }
        } else if (call.method_name() == "stop") {
          StopCapture();
          result->Success(flutter::EncodableValue(true));
        } else {
          result->NotImplemented();
        }
      });

  event_channel_ =
      std::make_unique<flutter::EventChannel<flutter::EncodableValue>>(
          messenger, "dev.sudip.koto_live/loopback_stream", &codec);

  auto handler = std::make_unique<
      flutter::StreamHandlerFunctions<flutter::EncodableValue>>(
      [this](const flutter::EncodableValue* /*arguments*/,
             std::unique_ptr<flutter::EventSink<flutter::EncodableValue>>&&
                 events) -> std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>> {
        std::lock_guard<std::mutex> lock(sink_mutex_);
        event_sink_ = std::move(events);
        return nullptr;
      },
      [this](const flutter::EncodableValue* /*arguments*/)
          -> std::unique_ptr<flutter::StreamHandlerError<flutter::EncodableValue>> {
        std::lock_guard<std::mutex> lock(sink_mutex_);
        event_sink_.reset();
        return nullptr;
      });

  event_channel_->SetStreamHandler(std::move(handler));
}

WasapiLoopbackChannel::~WasapiLoopbackChannel() {
  StopCapture();
}

bool WasapiLoopbackChannel::StartCapture() {
  StopCapture();
  running_.store(true);
  worker_ = std::thread(&WasapiLoopbackChannel::CaptureLoop, this);
  return true;
}

void WasapiLoopbackChannel::StopCapture() {
  running_.store(false);
  if (worker_.joinable()) {
    worker_.join();
  }
  std::lock_guard<std::mutex> lock(queue_mutex_);
  pending_chunks_.clear();
}

void WasapiLoopbackChannel::DrainToFlutter() {
  std::vector<std::vector<uint8_t>> batch;
  {
    std::lock_guard<std::mutex> lock(queue_mutex_);
    batch.swap(pending_chunks_);
  }

  std::lock_guard<std::mutex> lock(sink_mutex_);
  if (!event_sink_) {
    return;
  }
  for (auto& chunk : batch) {
    event_sink_->Success(flutter::EncodableValue(std::move(chunk)));
  }
}

void WasapiLoopbackChannel::CaptureLoop() {
  const HRESULT com_hr = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
  const bool com_owned = SUCCEEDED(com_hr);

  while (running_.load()) {
    IMMDeviceEnumerator* enumerator = nullptr;
    IMMDevice* device = nullptr;
    IAudioClient* audio_client = nullptr;
    IAudioCaptureClient* capture_client = nullptr;
    WAVEFORMATEX* mix_format = nullptr;
    bool device_invalidated = false;

    do {
      if (FAILED(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr,
                                  CLSCTX_ALL, __uuidof(IMMDeviceEnumerator),
                                  reinterpret_cast<void**>(&enumerator)))) {
        break;
      }

      if (FAILED(enumerator->GetDefaultAudioEndpoint(eRender, eConsole, &device))) {
        break;
      }

      if (FAILED(device->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr,
                                  reinterpret_cast<void**>(&audio_client)))) {
        break;
      }

      if (FAILED(audio_client->GetMixFormat(&mix_format))) {
        break;
      }

      // 100 ms buffer in 100-nanosecond units
      constexpr REFERENCE_TIME kBufferDuration = 1000000;
      if (FAILED(audio_client->Initialize(AUDCLNT_SHAREMODE_SHARED,
                                          AUDCLNT_STREAMFLAGS_LOOPBACK,
                                          kBufferDuration, 0, mix_format,
                                          nullptr))) {
        break;
      }

      if (FAILED(audio_client->GetService(__uuidof(IAudioCaptureClient),
                                          reinterpret_cast<void**>(&capture_client)))) {
        break;
      }

      if (FAILED(audio_client->Start())) {
        break;
      }

      std::vector<uint8_t> pcm_buf;
      while (running_.load()) {
        Sleep(25);
        UINT32 packet_length = 0;
        const HRESULT next_hr = capture_client->GetNextPacketSize(&packet_length);
        if (FAILED(next_hr)) {
          if (next_hr == AUDCLNT_E_DEVICE_INVALIDATED ||
              next_hr == AUDCLNT_E_SERVICE_NOT_RUNNING) {
            device_invalidated = true;
          }
          break;
        }

        bool queued_any = false;
        while (packet_length > 0 && running_.load()) {
          BYTE* data = nullptr;
          UINT32 num_frames = 0;
          DWORD flags = 0;
          const HRESULT buf_hr =
              capture_client->GetBuffer(&data, &num_frames, &flags, nullptr, nullptr);
          if (FAILED(buf_hr)) {
            if (buf_hr == AUDCLNT_E_DEVICE_INVALIDATED ||
                buf_hr == AUDCLNT_E_SERVICE_NOT_RUNNING) {
              device_invalidated = true;
            }
            break;
          }

          if (num_frames > 0) {
            if (flags & AUDCLNT_BUFFERFLAGS_SILENT) {
              const size_t dst_frames = std::max<size_t>(
                  1, static_cast<size_t>(
                         std::llround(num_frames * (static_cast<double>(kTargetSampleRate) /
                                                    static_cast<double>(mix_format->nSamplesPerSec)))));
              pcm_buf.assign(dst_frames * 2, 0);
            } else {
              ConvertAndResampleTo16kMono(data, num_frames, mix_format, pcm_buf);
            }

            if (!pcm_buf.empty()) {
              std::lock_guard<std::mutex> lock(queue_mutex_);
              if (pending_chunks_.size() < 200) {
                pending_chunks_.push_back(pcm_buf);
                queued_any = true;
              }
            }
          }

          capture_client->ReleaseBuffer(num_frames);
          const HRESULT loop_hr = capture_client->GetNextPacketSize(&packet_length);
          if (FAILED(loop_hr)) {
            if (loop_hr == AUDCLNT_E_DEVICE_INVALIDATED ||
                loop_hr == AUDCLNT_E_SERVICE_NOT_RUNNING) {
              device_invalidated = true;
            }
            break;
          }
        }

        if (queued_any && hwnd_ != nullptr) {
          PostMessage(hwnd_, kWasapiLoopbackMessage, 0, 0);
        }
        if (device_invalidated) {
          break;
        }
      }

      audio_client->Stop();
    } while (false);

    if (mix_format) CoTaskMemFree(mix_format);
    if (capture_client) capture_client->Release();
    if (audio_client) audio_client->Release();
    if (device) device->Release();
    if (enumerator) enumerator->Release();

    // Auto-reattach to the new Windows default playback device on headphone/speaker switch.
    if (running_.load() && device_invalidated) {
      Sleep(250);
      continue;
    }
    break;
  }

  if (com_owned) CoUninitialize();
}
