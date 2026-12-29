#include "audio_analyzer.h"

#include <windows.h>

// initguid.h makes DEFINE_GUID / DEFINE_PROPERTYKEY emit definitions in this
// translation unit, so PKEY_Device_FriendlyName and the MMDevice GUIDs resolve
// without extra libraries.
#include <initguid.h>

#include <audioclient.h>
#include <mmdeviceapi.h>
#include <mmreg.h>
#include <objbase.h>
#include <propkeydef.h>
#include <functiondiscoverykeys_devpkey.h>
#include <wrl/client.h>

#include <algorithm>
#include <array>
#include <atomic>
#include <chrono>
#include <cmath>
#include <complex>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <mutex>
#include <thread>
#include <utility>
#include <vector>

namespace ykn {

namespace {

using Microsoft::WRL::ComPtr;
using Clock = std::chrono::steady_clock;
using Complex = std::complex<float>;

constexpr int kFftSize = 2048;
constexpr int kHopSize = 1024;
constexpr float kPi = 3.14159265358979323846f;
constexpr float kSilenceDb = -58.0f;

enum class SampleEncoding { kFloat32, kInt16, kInt24, kInt32 };

struct FormatInfo {
  SampleEncoding encoding = SampleEncoding::kFloat32;
  int bytes_per_sample = 4;
  int channels = 2;
  int sample_rate = 48000;
  int block_align = 8;
};

std::string FormatHresult(HRESULT hr) {
  char buffer[48];
  std::snprintf(buffer, sizeof(buffer), "0x%08X",
                static_cast<unsigned int>(hr));
  return std::string(buffer);
}

// KSDATAFORMAT_SUBTYPE_* GUIDs share this fixed suffix and use the legacy
// WAVE_FORMAT_* tag as their first field. Declaring them locally avoids a
// link-time dependency on ksguid.lib.
constexpr GUID kSubformatBase = {
    0x00000000, 0x0000, 0x0010,
    {0x80, 0x00, 0x00, 0xAA, 0x00, 0x38, 0x9B, 0x71}};

bool IsSubformat(const GUID& guid, DWORD format_tag) {
  GUID expected = kSubformatBase;
  expected.Data1 = format_tag;
  return IsEqualGUID(guid, expected) != 0;
}

bool IsFloatFormat(const WAVEFORMATEX* format) {
  WORD tag = format->wFormatTag;
  if (tag == WAVE_FORMAT_EXTENSIBLE && format->cbSize >= 22) {
    const auto* ext = reinterpret_cast<const WAVEFORMATEXTENSIBLE*>(format);
    if (IsSubformat(ext->SubFormat, WAVE_FORMAT_IEEE_FLOAT)) {
      return true;
    }
    if (IsSubformat(ext->SubFormat, WAVE_FORMAT_PCM)) {
      return false;
    }
    return false;
  }
  return tag == WAVE_FORMAT_IEEE_FLOAT;
}

bool ParseFormat(const WAVEFORMATEX* format, FormatInfo* out) {
  if (!format || !out) {
    return false;
  }
  out->channels = static_cast<int>(format->nChannels);
  out->sample_rate = static_cast<int>(format->nSamplesPerSec);
  out->block_align = static_cast<int>(format->nBlockAlign);
  if (out->channels < 1 || out->sample_rate < 8000 || out->block_align <= 0) {
    return false;
  }

  if (IsFloatFormat(format)) {
    if (format->wBitsPerSample != 32) {
      return false;
    }
    out->encoding = SampleEncoding::kFloat32;
    out->bytes_per_sample = 4;
    return out->block_align >= out->channels * 4;
  }

  switch (format->wBitsPerSample) {
    case 16:
      out->encoding = SampleEncoding::kInt16;
      out->bytes_per_sample = 2;
      break;
    case 24:
      out->encoding = SampleEncoding::kInt24;
      out->bytes_per_sample = 3;
      break;
    case 32:
      out->encoding = SampleEncoding::kInt32;
      out->bytes_per_sample = 4;
      break;
    default:
      return false;
  }
  return out->block_align >= out->channels * out->bytes_per_sample;
}

float ReadSample(const BYTE* pointer, SampleEncoding encoding) {
  switch (encoding) {
    case SampleEncoding::kFloat32: {
      float value = 0.0f;
      std::memcpy(&value, pointer, sizeof(value));
      return value;
    }
    case SampleEncoding::kInt16: {
      int16_t value = 0;
      std::memcpy(&value, pointer, sizeof(value));
      return static_cast<float>(value) / 32768.0f;
    }
    case SampleEncoding::kInt24: {
      int32_t value =
          static_cast<int32_t>(pointer[0]) |
          (static_cast<int32_t>(pointer[1]) << 8) |
          (static_cast<int32_t>(pointer[2]) << 16);
      if (value & 0x800000) {
        value |= ~0xFFFFFF;
      }
      return static_cast<float>(value) / 8388608.0f;
    }
    case SampleEncoding::kInt32: {
      int32_t value = 0;
      std::memcpy(&value, pointer, sizeof(value));
      return static_cast<float>(static_cast<double>(value) / 2147483648.0);
    }
  }
  return 0.0f;
}

float Clamp01(float value) {
  return std::max(0.0f, std::min(1.0f, value));
}

float AmplitudeToDb(float amplitude) {
  return 20.0f * std::log10(std::max(amplitude, 1.0e-7f));
}

std::wstring GetDeviceId(IMMDevice* device) {
  if (!device) {
    return std::wstring();
  }
  LPWSTR id = nullptr;
  if (FAILED(device->GetId(&id)) || !id) {
    return std::wstring();
  }
  std::wstring result(id);
  CoTaskMemFree(id);
  return result;
}

std::string GetDeviceName(IMMDevice* device) {
  if (!device) {
    return std::string();
  }
  ComPtr<IPropertyStore> store;
  if (FAILED(device->OpenPropertyStore(STGM_READ, store.GetAddressOf()))) {
    return std::string();
  }
  PROPVARIANT value;
  PropVariantInit(&value);
  std::string name;
  if (SUCCEEDED(store->GetValue(PKEY_Device_FriendlyName, &value)) &&
      value.vt == VT_LPWSTR && value.pwszVal) {
    const std::wstring wide(value.pwszVal);
    int length = WideCharToMultiByte(CP_UTF8, 0, wide.c_str(),
                                     static_cast<int>(wide.size()), nullptr, 0,
                                     nullptr, nullptr);
    if (length > 0) {
      name.resize(static_cast<size_t>(length));
      WideCharToMultiByte(CP_UTF8, 0, wide.c_str(),
                          static_cast<int>(wide.size()), name.data(), length,
                          nullptr, nullptr);
    }
  }
  PropVariantClear(&value);
  return name;
}

}  // namespace

struct AudioAnalyzer::Impl {
  std::atomic<bool> started{false};
  std::atomic<bool> stop{false};
  std::thread worker;

  mutable std::mutex mutex;
  AudioMetrics metrics;

  // DSP state (only touched by the worker thread unless noted).
  FormatInfo format;
  std::array<float, kFftSize> window{};
  std::array<float, kFftSize> mid_ring{};
  std::array<float, kFftSize> side_ring{};
  std::array<Complex, kFftSize> fft_mid{};
  std::array<Complex, kFftSize> fft_side{};
  int ring_pos = 0;
  int ring_fill = 0;
  int hop_count = 0;

  bool active = false;
  float vocal_env_db = -120.0f;
  float vocal_floor_db = -120.0f;
  float vocal_peak_db = -120.0f;
  float bass_env_db = -120.0f;
  float bass_floor_db = -120.0f;
  float bass_peak_db = -120.0f;
  float vocal_target = 0.0f;
  float bass_target = 0.0f;
  float level_target = 0.0f;
  float vocal_smoothed = 0.0f;
  float bass_smoothed = 0.0f;
  float level_smoothed = 0.0f;
  float center_smoothed = 0.0f;
  Clock::time_point last_analysis{};
  Clock::time_point last_active{};
  Clock::time_point last_output{};
  Clock::time_point last_device_check{};

  Impl() {
    for (int i = 0; i < kFftSize; ++i) {
      window[static_cast<size_t>(i)] =
          0.5f *
          (1.0f - std::cos(2.0f * kPi * static_cast<float>(i) /
                           static_cast<float>(kFftSize - 1)));
    }
  }

  ~Impl() { Stop(); }

  void Start() {
    bool expected = false;
    if (!started.compare_exchange_strong(expected, true)) {
      return;
    }
    stop.store(false);
    worker = std::thread([this]() { ThreadMain(); });
  }

  void Stop() {
    if (!started.exchange(false)) {
      return;
    }
    stop.store(true);
    if (worker.joinable()) {
      worker.join();
    }
  }

  void SetErrorLocked(const std::string& error, bool ready) {
    std::lock_guard<std::mutex> lock(mutex);
    metrics.error = error;
    metrics.ready = ready;
    metrics.playing = false;
    metrics.vocal = 0.0f;
    metrics.bass = 0.0f;
    metrics.level = 0.0f;
    metrics.center = 0.0f;
  }

  void ResetDsp(int sample_rate) {
    // Called once per capture session; keep the window intact.
    ring_pos = 0;
    ring_fill = 0;
    hop_count = 0;
    active = false;
    vocal_env_db = -120.0f;
    vocal_floor_db = -120.0f;
    vocal_peak_db = -120.0f;
    bass_env_db = -120.0f;
    bass_floor_db = -120.0f;
    bass_peak_db = -120.0f;
    vocal_target = 0.0f;
    bass_target = 0.0f;
    level_target = 0.0f;
    vocal_smoothed = 0.0f;
    bass_smoothed = 0.0f;
    level_smoothed = 0.0f;
    center_smoothed = 0.0f;
    auto now = Clock::now();
    last_analysis = now;
    // Start idle; only a processed frame with real signal marks us active.
    last_active = now - std::chrono::seconds(10);
    last_output = now;
    last_device_check = now;
    mid_ring.fill(0.0f);
    side_ring.fill(0.0f);

    std::lock_guard<std::mutex> lock(mutex);
    metrics.sample_rate = sample_rate;
    metrics.playing = false;
    metrics.level = 0.0f;
    metrics.vocal = 0.0f;
    metrics.bass = 0.0f;
    metrics.center = 0.0f;
  }

  void ThreadMain() {
    HRESULT com_result = CoInitializeEx(nullptr, COINIT_MULTITHREADED);
    while (!stop.load()) {
      HRESULT result = CaptureOnce();
      if (stop.load()) {
        break;
      }
      if (result != E_ABORT) {
        SetErrorLocked("正在重新连接音频设备…", false);
      }
      // Wait a little before trying again, while staying responsive to Stop().
      for (int i = 0; i < 30 && !stop.load(); ++i) {
        Sleep(25);
      }
    }
    {
      std::lock_guard<std::mutex> lock(mutex);
      metrics.ready = false;
      metrics.playing = false;
      metrics.vocal = 0.0f;
      metrics.bass = 0.0f;
      metrics.level = 0.0f;
    }
    if (SUCCEEDED(com_result)) {
      CoUninitialize();
    }
  }

  HRESULT CaptureOnce() {
    ComPtr<IMMDeviceEnumerator> enumerator;
    HRESULT hr = CoCreateInstance(
        __uuidof(MMDeviceEnumerator), nullptr, CLSCTX_ALL,
        IID_PPV_ARGS(enumerator.GetAddressOf()));
    if (FAILED(hr)) {
      SetErrorLocked("无法初始化系统音频服务", false);
      return hr;
    }

    ComPtr<IMMDevice> device;
    hr = enumerator->GetDefaultAudioEndpoint(eRender, eConsole,
                                             device.GetAddressOf());
    if (FAILED(hr)) {
      device.Reset();
      hr = enumerator->GetDefaultAudioEndpoint(eRender, eMultimedia,
                                               device.GetAddressOf());
    }
    if (FAILED(hr) || !device) {
      SetErrorLocked("未检测到音频输出设备", false);
      return E_ABORT;
    }

    const std::wstring endpoint_id = GetDeviceId(device.Get());
    const std::string device_name = GetDeviceName(device.Get());

    ComPtr<IAudioClient> client;
    hr = device->Activate(__uuidof(IAudioClient), CLSCTX_ALL, nullptr,
                          reinterpret_cast<void**>(client.GetAddressOf()));
    if (FAILED(hr)) {
      SetErrorLocked("无法访问音频输出设备 " + FormatHresult(hr), false);
      return E_ABORT;
    }

    WAVEFORMATEX* mix_format = nullptr;
    hr = client->GetMixFormat(&mix_format);
    if (FAILED(hr) || !mix_format) {
      if (mix_format) {
        CoTaskMemFree(mix_format);
      }
      SetErrorLocked("无法读取音频输出格式", false);
      return E_ABORT;
    }

    FormatInfo current_format;
    const bool format_ok = ParseFormat(mix_format, &current_format);
    const WAVEFORMATEX* init_format = mix_format;
    if (!format_ok) {
      CoTaskMemFree(mix_format);
      SetErrorLocked("当前音频输出格式暂不支持", false);
      return E_ABORT;
    }

    // 100 ms shared-mode loopback buffer.
    constexpr REFERENCE_TIME kBufferDuration = 1000000;
    hr = client->Initialize(AUDCLNT_SHAREMODE_SHARED,
                            AUDCLNT_STREAMFLAGS_LOOPBACK, kBufferDuration, 0,
                            init_format, nullptr);
    CoTaskMemFree(mix_format);
    if (FAILED(hr)) {
      SetErrorLocked("无法启动系统音频监听 " + FormatHresult(hr), false);
      return E_ABORT;
    }

    ComPtr<IAudioCaptureClient> capture;
    hr = client->GetService(IID_PPV_ARGS(capture.GetAddressOf()));
    if (FAILED(hr)) {
      SetErrorLocked("无法创建音频捕获客户端", false);
      return E_ABORT;
    }

    format = current_format;
    ResetDsp(format.sample_rate);
    {
      std::lock_guard<std::mutex> lock(mutex);
      metrics.device = device_name;
      metrics.error.clear();
      metrics.ready = true;
    }

    hr = client->Start();
    if (FAILED(hr)) {
      SetErrorLocked("无法开始音频监听 " + FormatHresult(hr), false);
      return E_ABORT;
    }

    hr = S_OK;
    while (!stop.load()) {
      UINT32 packet_frames = 0;
      hr = capture->GetNextPacketSize(&packet_frames);
      if (FAILED(hr)) {
        break;
      }

      while (packet_frames > 0) {
        BYTE* data = nullptr;
        UINT32 frames = 0;
        DWORD flags = 0;
        hr = capture->GetBuffer(&data, &frames, &flags, nullptr, nullptr);
        if (hr == AUDCLNT_S_BUFFER_EMPTY) {
          hr = S_OK;
          break;
        }
        if (FAILED(hr)) {
          break;
        }
        if (frames > 0 && data && (flags & AUDCLNT_BUFFERFLAGS_SILENT) == 0) {
          FeedFrames(data, frames);
        }
        hr = capture->ReleaseBuffer(frames);
        if (FAILED(hr)) {
          break;
        }
        hr = capture->GetNextPacketSize(&packet_frames);
        if (FAILED(hr)) {
          break;
        }
      }
      if (FAILED(hr)) {
        break;
      }

      auto now = Clock::now();
      if (now - last_output >= std::chrono::milliseconds(10)) {
        UpdateOutput(now);
      }

      if (now - last_device_check >= std::chrono::milliseconds(900)) {
        last_device_check = now;
        ComPtr<IMMDevice> latest;
        HRESULT check = enumerator->GetDefaultAudioEndpoint(
            eRender, eConsole, latest.GetAddressOf());
        if (FAILED(check)) {
          check = enumerator->GetDefaultAudioEndpoint(eRender, eMultimedia,
                                                      latest.GetAddressOf());
        }
        if (FAILED(check) || !latest ||
            GetDeviceId(latest.Get()) != endpoint_id) {
          hr = S_OK;
          break;
        }
      }

      Sleep(5);
    }

    client->Stop();
    UpdateOutput(Clock::now(), true);
    return hr;
  }

  void FeedFrames(const BYTE* data, UINT32 frame_count) {
    const BYTE* cursor = data;
    for (UINT32 i = 0; i < frame_count; ++i) {
      const float left = ReadSample(cursor, format.encoding);
      const float right =
          format.channels >= 2
              ? ReadSample(cursor + format.bytes_per_sample, format.encoding)
              : left;
      const float center =
          format.channels >= 3
              ? ReadSample(cursor + format.bytes_per_sample * 2, format.encoding)
              : 0.0f;
      const float mid = 0.5f * (left + right) + 0.70710678f * center;
      const float side = 0.5f * (left - right);
      cursor += format.block_align;

      mid_ring[static_cast<size_t>(ring_pos)] = mid;
      side_ring[static_cast<size_t>(ring_pos)] = side;
      ring_pos = (ring_pos + 1) % kFftSize;
      if (ring_fill < kFftSize) {
        ++ring_fill;
      }
      ++hop_count;
      if (hop_count >= kHopSize) {
        hop_count = 0;
        if (ring_fill == kFftSize) {
          ProcessFrame();
        }
      }
    }
  }

  void ReinterpretAsFft(std::array<Complex, kFftSize>& buffer) {
    // In-place iterative radix-2 Cooley-Tukey FFT.
    for (int i = 1, j = 0; i < kFftSize; ++i) {
      int bit = kFftSize >> 1;
      for (; j & bit; bit >>= 1) {
        j ^= bit;
      }
      j ^= bit;
      if (i < j) {
        std::swap(buffer[static_cast<size_t>(i)],
                  buffer[static_cast<size_t>(j)]);
      }
    }
    for (int length = 2; length <= kFftSize; length <<= 1) {
      const float angle = -2.0f * kPi / static_cast<float>(length);
      const Complex step(std::cos(angle), std::sin(angle));
      for (int start = 0; start < kFftSize; start += length) {
        Complex twiddle(1.0f, 0.0f);
        const int half = length >> 1;
        for (int j = 0; j < half; ++j) {
          const Complex u = buffer[static_cast<size_t>(start + j)];
          const Complex v =
              buffer[static_cast<size_t>(start + j + half)] * twiddle;
          buffer[static_cast<size_t>(start + j)] = u + v;
          buffer[static_cast<size_t>(start + j + half)] = u - v;
          twiddle *= step;
        }
      }
    }
  }

  void ProcessFrame() {
    for (int i = 0; i < kFftSize; ++i) {
      const int index = (ring_pos + i) % kFftSize;
      const float w = window[static_cast<size_t>(i)];
      fft_mid[static_cast<size_t>(i)] = Complex(mid_ring[static_cast<size_t>(index)] * w, 0.0f);
      fft_side[static_cast<size_t>(i)] = Complex(side_ring[static_cast<size_t>(index)] * w, 0.0f);
    }
    ReinterpretAsFft(fft_mid);
    ReinterpretAsFft(fft_side);

    double total_power = 0.0;
    double vocal_mid_power = 0.0;
    double vocal_side_power = 0.0;
    double bass_power = 0.0;

    const double bin_hz =
        static_cast<double>(format.sample_rate) / static_cast<double>(kFftSize);
    for (int k = 1; k < kFftSize / 2; ++k) {
      const double frequency = static_cast<double>(k) * bin_hz;
      const double mid_power = static_cast<double>(std::norm(fft_mid[static_cast<size_t>(k)]));
      const double side_power = static_cast<double>(std::norm(fft_side[static_cast<size_t>(k)]));
      if (frequency >= 30.0 && frequency <= 12000.0) {
        total_power += mid_power + side_power;
      }
      if (frequency >= 45.0 && frequency <= 180.0) {
        bass_power += mid_power + side_power;
      }
      if (frequency >= 180.0 && frequency <= 3800.0) {
        vocal_mid_power += mid_power;
        vocal_side_power += side_power;
      }
    }

    // Window power correction: Hann window mean square is 0.375.
    const double scale = std::sqrt(2.0 / (static_cast<double>(kFftSize) *
                                          static_cast<double>(kFftSize) * 0.375));
    const float total_amp = static_cast<float>(scale * std::sqrt(total_power));
    const float vocal_amp = static_cast<float>(scale * std::sqrt(vocal_mid_power));
    const float bass_amp = static_cast<float>(scale * std::sqrt(bass_power));
    const float coherence = static_cast<float>(
        vocal_mid_power / (vocal_mid_power + vocal_side_power + 1.0e-12));

    const float total_db = AmplitudeToDb(total_amp);
    const float dt = static_cast<float>(kHopSize) /
                     static_cast<float>(format.sample_rate);
    auto now = Clock::now();

    if (total_db > kSilenceDb) {
      last_active = now;
      const float vocal_db = AmplitudeToDb(vocal_amp);
      const float bass_db = AmplitudeToDb(bass_amp);
      if (!active) {
        active = true;
        vocal_env_db = vocal_db;
        vocal_floor_db = vocal_db - 14.0f;
        vocal_peak_db = vocal_db;
        bass_env_db = bass_db;
        bass_floor_db = bass_db - 12.0f;
        bass_peak_db = bass_db;
      }

      // Smooth loudness envelope: quick attack, relaxed release.
      const float vocal_attack = 1.0f - std::exp(-dt / 0.045f);
      const float vocal_release = 1.0f - std::exp(-dt / 0.220f);
      vocal_env_db += (vocal_db - vocal_env_db) *
                      (vocal_db > vocal_env_db ? vocal_attack : vocal_release);

      // Noise-floor estimate: falls fast, creeps up only in quiet passages.
      if (vocal_env_db < vocal_floor_db) {
        vocal_floor_db += (vocal_env_db - vocal_floor_db) * 0.35f;
      } else if (vocal_env_db - vocal_floor_db < 7.0f) {
        vocal_floor_db += (vocal_env_db - vocal_floor_db) *
                          (1.0f - std::exp(-dt / 1.8f));
      }
      if (vocal_peak_db < vocal_env_db) {
        vocal_peak_db = vocal_env_db;
      } else {
        vocal_peak_db =
            std::max(vocal_env_db, vocal_peak_db - 2.4f * dt);
      }
      const float vocal_span =
          std::max(vocal_peak_db - vocal_floor_db, 12.0f);
      const float normalized =
          Clamp01((vocal_env_db - vocal_floor_db) / vocal_span);

      // Vocals are usually mixed to the center; wide instruments are not.
      const float center_focus = Clamp01((coherence - 0.22f) / 0.56f);
      const float center_factor = 0.58f + 0.42f * center_focus;
      vocal_target = Clamp01(normalized * center_factor);

      const float bass_attack = 1.0f - std::exp(-dt / 0.02f);
      const float bass_release = 1.0f - std::exp(-dt / 0.16f);
      bass_env_db += (bass_db - bass_env_db) *
                     (bass_db > bass_env_db ? bass_attack : bass_release);
      if (bass_env_db < bass_floor_db) {
        bass_floor_db += (bass_env_db - bass_floor_db) * 0.30f;
      } else if (bass_env_db - bass_floor_db < 6.0f) {
        bass_floor_db += (bass_env_db - bass_floor_db) *
                         (1.0f - std::exp(-dt / 2.0f));
      }
      if (bass_peak_db < bass_env_db) {
        bass_peak_db = bass_env_db;
      } else {
        bass_peak_db = std::max(bass_env_db, bass_peak_db - 2.8f * dt);
      }
      const float bass_span = std::max(bass_peak_db - bass_floor_db, 12.0f);
      bass_target = Clamp01((bass_env_db - bass_floor_db) / bass_span);

      level_target = Clamp01((total_db + 52.0f) / 42.0f);
      center_smoothed += (coherence - center_smoothed) * 0.2f;
    } else {
      vocal_target *= 0.5f;
      bass_target *= 0.5f;
      level_target *= 0.5f;
    }
    last_analysis = now;
  }

  void UpdateOutput(Clock::time_point now, bool force_silent = false) {
    float dt = std::chrono::duration<float>(now - last_output).count();
    dt = std::max(0.001f, std::min(dt, 0.1f));
    last_output = now;

    // When no fresh spectrum has arrived (loopback stops delivering packets
    // while nothing plays, or delivers silent ones), let everything decay.
    const bool recent_analysis =
        !force_silent && (now - last_analysis) < std::chrono::milliseconds(120);
    if (!recent_analysis) {
      vocal_target *= std::exp(-dt / 0.12f);
      bass_target *= std::exp(-dt / 0.16f);
      level_target *= std::exp(-dt / 0.18f);
    }

    const bool active_now =
        !force_silent &&
        (now - last_active) < std::chrono::milliseconds(450);
    if (!active_now) {
      active = false;
      vocal_target = 0.0f;
      bass_target = 0.0f;
      level_target = 0.0f;
    }

    const float target_vocal = active_now ? vocal_target : 0.0f;
    const float vocal_tau = target_vocal > vocal_smoothed ? 0.055f : 0.20f;
    vocal_smoothed +=
        (target_vocal - vocal_smoothed) * (1.0f - std::exp(-dt / vocal_tau));

    const float target_bass = active_now ? bass_target : 0.0f;
    bass_smoothed +=
        (target_bass - bass_smoothed) * (1.0f - std::exp(-dt / 0.10f));

    const float target_level = active_now ? level_target : 0.0f;
    level_smoothed +=
        (target_level - level_smoothed) * (1.0f - std::exp(-dt / 0.12f));

    if (!active_now) {
      center_smoothed *= std::exp(-dt / 0.4f);
    }

    std::lock_guard<std::mutex> lock(mutex);
    metrics.vocal = Clamp01(vocal_smoothed);
    metrics.bass = Clamp01(bass_smoothed);
    metrics.level = Clamp01(level_smoothed);
    metrics.center = Clamp01(center_smoothed);
    metrics.playing = active_now;
  }
};

AudioAnalyzer::AudioAnalyzer() : impl_(std::make_unique<Impl>()) {}

AudioAnalyzer::~AudioAnalyzer() = default;

void AudioAnalyzer::Start() {
  impl_->Start();
}

void AudioAnalyzer::Stop() {
  impl_->Stop();
}

AudioMetrics AudioAnalyzer::GetMetrics() const {
  std::lock_guard<std::mutex> lock(impl_->mutex);
  return impl_->metrics;
}

}  // namespace ykn
