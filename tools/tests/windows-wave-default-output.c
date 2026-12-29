#define WIN32_LEAN_AND_MEAN
#define _WIN32_WINNT 0x0A00
#include <windows.h>
#include <mmsystem.h>
#include <mmddk.h>
#include <stdio.h>
#include <string.h>

static DWORD fake_preferred = 0;
static UINT device_count = 2;
static int has_endpoint_ids = 1;
static MMRESULT mapper_result = MMSYSERR_NOERROR;
static const wchar_t *const endpoint_ids[] = { L"speakers", L"headphones" };
static DWORD wait_result;
static int watch_arms;

static UINT fake_device_count(void) { return device_count; }

static MMRESULT fake_message(HWAVEOUT device, UINT message, DWORD_PTR first, DWORD_PTR second);

static MMRESULT fake_caps(UINT_PTR device, LPWAVEOUTCAPSW caps, UINT size) {
    if (device >= device_count || size != sizeof(*caps)) return MMSYSERR_BADDEVICEID;
    memcpy(caps->szPname, L"USB Audio", sizeof(L"USB Audio"));
    return MMSYSERR_NOERROR;
}

static LSTATUS fake_notify(HKEY key, BOOL subtree, DWORD filter, HANDLE event, BOOL asynchronous) {
    if (!key || !subtree || filter == 0 || !event || !asynchronous) return ERROR_INVALID_PARAMETER;
    ++watch_arms;
    return ERROR_SUCCESS;
}

static DWORD fake_wait(DWORD count, const HANDLE *events, BOOL all, DWORD timeout) {
    if (count == 0 || !events[0] || all || timeout == INFINITE) return WAIT_FAILED;
    return wait_result;
}

#define waveOutGetNumDevs fake_device_count
#define waveOutMessage fake_message
#define waveOutGetDevCapsW fake_caps
#define RegNotifyChangeKeyValue fake_notify
#define WaitForMultipleObjects fake_wait
#include "../../packages/PlatformServices/Sources/PlatformWindowsAudioNative/PlatformWindowsAudioNative.c"
#undef waveOutGetNumDevs
#undef waveOutMessage
#undef waveOutGetDevCapsW
#undef RegNotifyChangeKeyValue
#undef WaitForMultipleObjects

static MMRESULT fake_message(HWAVEOUT device, UINT message, DWORD_PTR first, DWORD_PTR second) {
    const UINT_PTR index = (UINT_PTR)device;
    if (index == WAVE_MAPPER && message == DRVM_MAPPER_PREFERRED_GET) {
        *(DWORD *)first = fake_preferred;
        *(DWORD *)second = 0;
        return mapper_result;
    }
    if (!has_endpoint_ids || index >= device_count) return MMSYSERR_BADDEVICEID;
    const wchar_t *id = endpoint_ids[index];
    const DWORD bytes = (DWORD)((wcslen(id) + 1) * sizeof(wchar_t));
    if (message == DRV_QUERYFUNCTIONINSTANCEIDSIZE) {
        *(DWORD *)first = bytes;
        return MMSYSERR_NOERROR;
    }
    if (message != DRV_QUERYFUNCTIONINSTANCEID || second < bytes) return MMSYSERR_INVALPARAM;
    memcpy((void *)first, id, bytes);
    return MMSYSERR_NOERROR;
}

static int check(int passes, const char *step) {
    printf("%s: %s\n", step, passes ? "pass" : "FAIL");
    return passes;
}

static int read_endpoint(const wchar_t *expected, const char *step) {
    wchar_t actual[64] = {0};
    const int32_t length = platform_windows_audio_default_id(actual, ARRAYSIZE(actual) - 1);
    const int passes = length == (int32_t)wcslen(expected) && wcscmp(actual, expected) == 0;
    printf("%s: %s (%ls)\n", step, passes ? "pass" : "FAIL", actual);
    return passes;
}

static int check_watch(void) {
    platform_windows_audio_watch watch = {0};
    InitializeCriticalSection(&watch.lock);
    watch.key = HKEY_CURRENT_USER;
    watch.stop_event = watch.change_event = GetCurrentProcess();
    wait_result = WAIT_TIMEOUT;
    int passes = check(platform_windows_audio_watch_wait(&watch) == 1, "a quiet registry still lets the watcher check");
    passes &= check(platform_windows_audio_watch_wait(&watch) == 1 && watch_arms == 1, "timeout leaves one registry subscription armed");
    wait_result = WAIT_OBJECT_0 + 1;
    passes &= check(platform_windows_audio_watch_wait(&watch) == 1 && watch_arms == 1, "a registry notification also wakes the watcher");
    wait_result = WAIT_TIMEOUT;
    passes &= check(platform_windows_audio_watch_wait(&watch) == 1 && watch_arms == 2, "a registry notification rearms the subscription");
    wait_result = WAIT_OBJECT_0;
    passes &= check(platform_windows_audio_watch_wait(&watch) == 0, "stop ends the watcher");
    DeleteCriticalSection(&watch.lock);
    return passes;
}

int main(void) {
    int passes = read_endpoint(L"speakers", "speakers are initially preferred");
    fake_preferred = 1;
    passes &= read_endpoint(L"headphones", "default changes with speakers still connected");
    mapper_result = MMSYSERR_BADDEVICEID;
    passes &= read_endpoint(L"", "there is no default while the device is absent");
    mapper_result = MMSYSERR_NOERROR;
    fake_preferred = 2;
    passes &= read_endpoint(L"", "the preferred device disappeared during enumeration");
    fake_preferred = 0;
    passes &= read_endpoint(L"speakers", "speakers become preferred again");
    has_endpoint_ids = 0;
    passes &= read_endpoint(L"0:USB Audio", "the first device without an endpoint ID uses its own fallback");
    fake_preferred = 1;
    passes &= read_endpoint(L"1:USB Audio", "a same-name device without an endpoint ID remains distinct");
    passes &= check_watch();
    return !passes;
}
