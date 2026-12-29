#ifndef RUNNER_AUDIO_ANALYZER_H_
#define RUNNER_AUDIO_ANALYZER_H_

#include <memory>
#include <string>

namespace ykn {

struct AudioMetrics {
  float level = 0.0f;
  float vocal = 0.0f;
  float bass = 0.0f;
  float center = 0.0f;
  bool playing = false;
  bool ready = false;
  std::string device;
  std::string error;
  int sample_rate = 0;
};

// Captures the default playback device through WASAPI loopback and extracts
// lightweight, vocal-focused features on a background thread.
class AudioAnalyzer {
 public:
  AudioAnalyzer();
  ~AudioAnalyzer();

  AudioAnalyzer(const AudioAnalyzer&) = delete;
  AudioAnalyzer& operator=(const AudioAnalyzer&) = delete;

  void Start();
  void Stop();
  AudioMetrics GetMetrics() const;

 private:
  struct Impl;
  std::unique_ptr<Impl> impl_;
};

}  // namespace ykn

#endif  // RUNNER_AUDIO_ANALYZER_H_
