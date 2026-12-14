/* ScummVM - Graphic Adventure Engine
 *
 * Native AAudio mixer implementation for mSCUMM (Android API 31+ / Huion Note E).
 * Replaces the external Oboe wrapper with direct Android NDK AAudio (<aaudio/AAudio.h>).
 */

#define FORBIDDEN_SYMBOL_EXCEPTION_time_h

#include <aaudio/AAudio.h>
#include <android/log.h>
#include <pthread.h>
#include <string.h>
#include <sys/time.h>
#include <time.h>

#include <atomic>

#include "backends/mixer/android/ringbuffer.h"
#include "backends/mixer/android/android-mixer.h"
#include "backends/platform/android/android.h"
#include "backends/platform/android/jni-android.h"

extern const char *android_log_tag;

static std::atomic<int32_t> sDefaultSampleRate(48000);
static std::atomic<int32_t> sDefaultFramesPerBurst(192);

class AndroidMixerManagerImpl : public AndroidMixerManager {
public:
	AndroidMixerManagerImpl()
		: _chunkSize(0),
		  _sampleRate(48000),
		  _buffer(nullptr),
		  _stream(nullptr),
		  _audio_thread_exit(false),
		  _underflows(0),
		  _plugEvent(false) {}

	~AndroidMixerManagerImpl() override {
		closeStream();
		delete _buffer;
		_buffer = nullptr;
	}

	void init() override {
		initStream();
		_audio_thread_exit.store(false, std::memory_order_release);
		pthread_create(&_audio_thread, nullptr, audioThreadFunc, this);
	}

	void signalQuit() override {
		_audio_thread_exit.store(true, std::memory_order_release);
	}

	void quit() override {
		_audio_thread_exit.store(true, std::memory_order_release);
		pthread_join(_audio_thread, nullptr);
		closeStream();
	}

	void notifyAudioDisconnect() {
		_plugEvent.store(true, std::memory_order_release);
	}

private:
	static constexpr size_t kChannelCount = 2;
	typedef int16 frame_t[kChannelCount];

	static aaudio_data_callback_result_t aaudioDataCallback(
		AAudioStream *stream, void *userData, void *audioData, int32_t numFrames) {
		AndroidMixerManagerImpl *self = static_cast<AndroidMixerManagerImpl *>(userData);
		return self->onAudioReady(stream, audioData, numFrames);
	}

	static void aaudioErrorCallback(AAudioStream *stream, void *userData, aaudio_result_t error) {
		AndroidMixerManagerImpl *self = static_cast<AndroidMixerManagerImpl *>(userData);
		if (error == AAUDIO_ERROR_DISCONNECTED) {
			self->notifyAudioDisconnect();
		}
	}

	aaudio_data_callback_result_t onAudioReady(AAudioStream *stream, void *audioData, int32_t numFrames) {
		if (_stream.load(std::memory_order_acquire) != stream || !_buffer) {
			memset(audioData, 0, (size_t)numFrames * sizeof(frame_t));
			return AAUDIO_CALLBACK_RESULT_STOP;
		}

		frame_t *out = static_cast<frame_t *>(audioData);
		size_t remaining = (size_t)numFrames;
		while (remaining > 0) {
			size_t avail = remaining;
			const frame_t *src = _buffer->try_consume(&avail);
			if (!src || avail == 0) {
				memset(out, 0, remaining * sizeof(frame_t));
				_underflows.fetch_add(remaining, std::memory_order_relaxed);
				break;
			}
			memcpy(out, src, avail * sizeof(frame_t));
			_buffer->consumed();
			out += avail;
			remaining -= avail;
		}
		return AAUDIO_CALLBACK_RESULT_CONTINUE;
	}

	void closeStream() {
		AAudioStream *s = _stream.exchange(nullptr, std::memory_order_acq_rel);
		if (s) {
			AAudioStream_requestStop(s);
			AAudioStream_close(s);
		}
	}

	void initStream() {
		closeStream();

		AAudioStreamBuilder *builder = nullptr;
		if (AAudio_createStreamBuilder(&builder) != AAUDIO_OK || !builder) {
			__android_log_print(ANDROID_LOG_ERROR, android_log_tag, "AAudio_createStreamBuilder failed");
			return;
		}

		AAudioStreamBuilder_setDirection(builder, AAUDIO_DIRECTION_OUTPUT);
		AAudioStreamBuilder_setSharingMode(builder, AAUDIO_SHARING_MODE_SHARED);
		AAudioStreamBuilder_setPerformanceMode(builder, AAUDIO_PERFORMANCE_MODE_LOW_LATENCY);
		AAudioStreamBuilder_setChannelCount(builder, (int32_t)kChannelCount);
		AAudioStreamBuilder_setFormat(builder, AAUDIO_FORMAT_PCM_I16);
		AAudioStreamBuilder_setDataCallback(builder, aaudioDataCallback, this);
		AAudioStreamBuilder_setErrorCallback(builder, aaudioErrorCallback, this);

		if (_mixer) {
			AAudioStreamBuilder_setSampleRate(builder, (int32_t)_mixer->getOutputRate());
		} else {
			int32_t defRate = sDefaultSampleRate.load(std::memory_order_relaxed);
			if (defRate > 0) {
				AAudioStreamBuilder_setSampleRate(builder, defRate);
			}
		}

		AAudioStream *newStream = nullptr;
		aaudio_result_t res = AAudioStreamBuilder_openStream(builder, &newStream);
		AAudioStreamBuilder_delete(builder);

		if (res != AAUDIO_OK || !newStream) {
			__android_log_print(ANDROID_LOG_ERROR, android_log_tag, "AAudio openStream failed: %s", AAudio_convertResultToText(res));
			return;
		}

		int32_t rate = AAudioStream_getSampleRate(newStream);
		int32_t burst = AAudioStream_getFramesPerBurst(newStream);
		if (rate <= 0) rate = 48000;
		if (burst <= 0) burst = sDefaultFramesPerBurst.load(std::memory_order_relaxed);
		if (burst < 128) burst = 192;

		_sampleRate = (size_t)rate;
		_chunkSize = (size_t)burst;

		size_t cap = (size_t)AAudioStream_getBufferCapacityInFrames(newStream);
		size_t ringSize = cap > (_chunkSize * 8) ? cap : (_chunkSize * 8);
		if (ringSize < 4096) ringSize = 4096;

		AAudioStream_setBufferSizeInFrames(newStream, (int32_t)(_chunkSize * 2));

		if (!_buffer) {
			_buffer = new RingBuffer<frame_t>(ringSize);
		} else {
			RingBuffer<frame_t> *old = _buffer;
			_buffer = new RingBuffer<frame_t>(ringSize, Common::move(*old));
			delete old;
		}

		if (!_mixer) {
			_mixer = new Audio::MixerImpl((uint)_sampleRate, true, (uint)_chunkSize);
			_mixer->setReady(true);
		}

		_stream.store(newStream, std::memory_order_release);
		AAudioStream_requestStart(newStream);
	}

	static void *audioThreadFunc(void *arg) {
		AndroidMixerManagerImpl *self = static_cast<AndroidMixerManagerImpl *>(arg);
		JNI::attachThread();

		struct timespec sleepTs;
		sleepTs.tv_sec = 0;
		sleepTs.tv_nsec = 4 * 1000 * 1000; // 4 ms

		while (!self->_audio_thread_exit.load(std::memory_order_acquire)) {
			if (self->_plugEvent.exchange(false, std::memory_order_acq_rel)) {
				self->initStream();
			}

			AAudioStream *s = self->_stream.load(std::memory_order_acquire);
			if (!s || !self->_buffer || !self->_mixer) {
				nanosleep(&sleepTs, nullptr);
				continue;
			}

			aaudio_stream_state_t state = AAudioStream_getState(s);
			if (state == AAUDIO_STREAM_STATE_DISCONNECTED || state == AAUDIO_STREAM_STATE_CLOSED) {
				self->initStream();
				continue;
			}
			if (state == AAUDIO_STREAM_STATE_PAUSED || state == AAUDIO_STREAM_STATE_OPEN) {
				AAudioStream_requestStart(s);
			}

			size_t req = self->_chunkSize;
			frame_t *dst = self->_buffer->try_produce(&req);
			if (!dst || req == 0) {
				nanosleep(&sleepTs, nullptr);
				continue;
			}
			size_t chunk = req > self->_chunkSize ? self->_chunkSize : req;

			int samples = self->_mixer->mixCallback(reinterpret_cast<byte *>(dst), chunk * sizeof(frame_t));
			if (samples < 0) samples = 0;
			size_t producedFrames = (size_t)samples;
			if (producedFrames > chunk) producedFrames = chunk;
			if (producedFrames < chunk) {
				memset(dst + producedFrames, 0, (chunk - producedFrames) * sizeof(frame_t));
			}
			self->_buffer->produced(chunk);
		}

		JNI::detachThread();
		return nullptr;
	}

	size_t _chunkSize;
	size_t _sampleRate;
	RingBuffer<frame_t> *_buffer;
	std::atomic<AAudioStream *> _stream;
	std::atomic<bool> _audio_thread_exit;
	pthread_t _audio_thread;
	std::atomic<size_t> _underflows;
	std::atomic<bool> _plugEvent;
};

AndroidMixerManager *AndroidMixerManager::make() {
	return new AndroidMixerManagerImpl();
}

void JNI::setDefaultAudioValues(JNIEnv *env, jclass clazz, jint sampleRate, jint framesPerBurst) {
	if (sampleRate > 0) sDefaultSampleRate.store(sampleRate, std::memory_order_relaxed);
	if (framesPerBurst > 0) sDefaultFramesPerBurst.store(framesPerBurst, std::memory_order_relaxed);
}

void JNI::notifyAudioDisconnect(JNIEnv *env, jclass clazz) {
	if (!g_system) {
		return;
	}
	MixerManager *mm = dynamic_cast<OSystem_Android *>(g_system)->getMixerManager();
	if (!mm) {
		return;
	}
	dynamic_cast<AndroidMixerManagerImpl *>(mm)->notifyAudioDisconnect();
}
