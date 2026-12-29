#include <app_links/app_links_plugin_c_api.h>
#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>
#include <shellapi.h>

#include <algorithm>
#include <cwchar>
#include <string>
#include <vector>

#include "flutter_window.h"
#include "utils.h"

namespace {

// Must match app_links-7.2.2/windows/app_links_plugin.h.
constexpr ULONG_PTR kAppLinkMsgId = WM_USER + 2;
constexpr UINT kAppLinkSendTimeoutMs = 5000;

bool EndsWithCaseInsensitive(const std::wstring& str,
                             const std::wstring& suffix) {
  if (str.size() < suffix.size()) {
    return false;
  }
  return _wcsicmp(str.c_str() + (str.size() - suffix.size()),
                  suffix.c_str()) == 0;
}

bool StartsWithCaseInsensitive(const std::wstring& str,
                               const std::wstring& prefix) {
  if (str.size() < prefix.size()) {
    return false;
  }
  return _wcsnicmp(str.c_str(), prefix.c_str(), prefix.size()) == 0;
}

std::string PercentEncodePathChars(const std::string& utf8_path,
                                   bool keep_drive_colon) {
  static constexpr char kHex[] = "0123456789ABCDEF";
  std::string out;
  out.reserve(utf8_path.size() * 2);

  for (size_t i = 0; i < utf8_path.size(); ++i) {
    const unsigned char c = static_cast<unsigned char>(utf8_path[i]);
    const bool is_unreserved =
        (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z') ||
        (c >= '0' && c <= '9') || c == '-' || c == '.' || c == '_' ||
        c == '~' || c == '/';
    const bool is_drive_colon = keep_drive_colon && i == 1 && c == ':';
    if (is_unreserved || is_drive_colon) {
      out.push_back(static_cast<char>(c));
    } else {
      out.push_back('%');
      out.push_back(kHex[(c >> 4) & 0x0F]);
      out.push_back(kHex[c & 0x0F]);
    }
  }
  return out;
}

std::string WindowsPathToFileUri(const std::wstring& raw_path) {
  DWORD required = ::GetFullPathNameW(raw_path.c_str(), 0, nullptr, nullptr);
  std::wstring full_path;
  if (required > 0) {
    std::vector<wchar_t> buffer(required);
    DWORD written =
        ::GetFullPathNameW(raw_path.c_str(), required, buffer.data(), nullptr);
    if (written > 0 && written < required) {
      full_path.assign(buffer.data(), written);
    } else {
      full_path = raw_path;
    }
  } else {
    full_path = raw_path;
  }

  if (StartsWithCaseInsensitive(full_path, L"\\\\?\\UNC\\")) {
    full_path = L"\\\\" + full_path.substr(8);
  } else if (StartsWithCaseInsensitive(full_path, L"\\\\?\\")) {
    full_path = full_path.substr(4);
  }

  std::string utf8 = Utf8FromUtf16(full_path.c_str());
  if (utf8.empty()) {
    return std::string();
  }

  std::replace(utf8.begin(), utf8.end(), '\\', '/');

  if (utf8.size() >= 2 && utf8[0] == '/' && utf8[1] == '/') {
    return "file://" + PercentEncodePathChars(utf8.substr(2), false);
  }
  return "file:///" + PercentEncodePathChars(utf8, true);
}

HWND FindExistingInstanceWindow() {
  struct State {
    HWND found = nullptr;
    wchar_t our_exe[MAX_PATH] = {};
  };
  State state;
  if (::GetModuleFileNameW(nullptr, state.our_exe, MAX_PATH) == 0) {
    return nullptr;
  }

  ::EnumWindows(
      [](HWND hwnd, LPARAM lp) -> BOOL {
        auto* s = reinterpret_cast<State*>(lp);
        wchar_t cls[64] = {};
        ::GetClassNameW(hwnd, cls, 64);
        if (_wcsicmp(cls, L"FLUTTER_RUNNER_WIN32_WINDOW") != 0) {
          return TRUE;
        }

        DWORD pid = 0;
        ::GetWindowThreadProcessId(hwnd, &pid);
        HANDLE proc =
            ::OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
        if (!proc) {
          return TRUE;
        }
        wchar_t exe[MAX_PATH] = {};
        DWORD len = MAX_PATH;
        const BOOL ok = ::QueryFullProcessImageNameW(proc, 0, exe, &len);
        ::CloseHandle(proc);
        if (ok && _wcsicmp(exe, s->our_exe) == 0) {
          s->found = hwnd;
          return FALSE;
        }
        return TRUE;
      },
      reinterpret_cast<LPARAM>(&state));

  return state.found;
}

void BringWindowToForeground(HWND hwnd) {
  WINDOWPLACEMENT place = {sizeof(WINDOWPLACEMENT)};
  ::GetWindowPlacement(hwnd, &place);
  switch (place.showCmd) {
    case SW_SHOWMAXIMIZED:
      ::ShowWindow(hwnd, SW_SHOWMAXIMIZED);
      break;
    case SW_SHOWMINIMIZED:
      ::ShowWindow(hwnd, SW_RESTORE);
      break;
    default:
      ::ShowWindow(hwnd, SW_NORMAL);
      break;
  }
  ::SetWindowPos(hwnd, HWND_TOP, 0, 0, 0, 0,
                 SWP_SHOWWINDOW | SWP_NOSIZE | SWP_NOMOVE);
  ::SetForegroundWindow(hwnd);
}

bool ForwardLaunchToExistingInstance() {
  int argc = 0;
  wchar_t** argv = ::CommandLineToArgvW(::GetCommandLineW(), &argc);
  std::wstring file_arg;
  if (argv != nullptr) {
    for (int i = 1; i < argc; ++i) {
      std::wstring arg(argv[i]);
      if (EndsWithCaseInsensitive(arg, L".vielich") &&
          !StartsWithCaseInsensitive(arg, L"file:") &&
          !StartsWithCaseInsensitive(arg, L"vielich:")) {
        file_arg = std::move(arg);
        break;
      }
    }
    ::LocalFree(argv);
  }

  if (file_arg.empty()) {
    return SendAppLinkToInstance();
  }

  HWND target = FindExistingInstanceWindow();
  if (target == nullptr) {
    return false;
  }

  const std::string file_uri = WindowsPathToFileUri(file_arg);
  if (file_uri.empty()) {
    return false;
  }

  COPYDATASTRUCT cds = {};
  cds.dwData = kAppLinkMsgId;
  cds.cbData = static_cast<DWORD>(file_uri.size() + 1);
  cds.lpData = const_cast<char*>(file_uri.c_str());

  DWORD_PTR result = FALSE;
  const LRESULT sent = ::SendMessageTimeoutW(
      target, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&cds), SMTO_ABORTIFHUNG,
      kAppLinkSendTimeoutMs, &result);

  if (sent != 0 && result == TRUE) {
    BringWindowToForeground(target);
    return true;
  }
  return false;
}

void SetRegSz(const wchar_t* sub_key, const wchar_t* value_name,
              const std::wstring& value) {
  HKEY key = nullptr;
  if (::RegCreateKeyExW(HKEY_CURRENT_USER, sub_key, 0, nullptr, 0,
                        KEY_SET_VALUE, nullptr, &key,
                        nullptr) == ERROR_SUCCESS) {
    ::RegSetValueExW(key, value_name, 0, REG_SZ,
                     reinterpret_cast<const BYTE*>(value.c_str()),
                     static_cast<DWORD>((value.size() + 1) * sizeof(wchar_t)));
    ::RegCloseKey(key);
  }
}

// Đăng ký scheme vielich:// và định dạng file .vielich ở HKCU (không cần Admin).
void RegisterVieLichAssociations() {
  wchar_t exe_path[MAX_PATH] = {};
  if (::GetModuleFileNameW(nullptr, exe_path, MAX_PATH) == 0) {
    return;
  }

  const std::wstring exe(exe_path);
  const std::wstring open_cmd = L"\"" + exe + L"\" \"%1\"";

  SetRegSz(L"Software\\Classes\\vielich", nullptr, L"URL:VIE Lich Protocol");
  SetRegSz(L"Software\\Classes\\vielich", L"URL Protocol", L"");
  SetRegSz(L"Software\\Classes\\vielich\\shell\\open\\command", nullptr,
           open_cmd);

  SetRegSz(L"Software\\Classes\\.vielich", nullptr, L"VIELich.Package");
  SetRegSz(L"Software\\Classes\\.vielich", L"Content Type",
           L"application/vnd.vielich");
  SetRegSz(L"Software\\Classes\\VIELich.Package", nullptr, L"VIE Lich Package");
  SetRegSz(L"Software\\Classes\\VIELich.Package\\DefaultIcon", nullptr,
           L"\"" + exe + L"\",0");
  SetRegSz(L"Software\\Classes\\VIELich.Package\\shell\\open\\command", nullptr,
           open_cmd);
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Nếu app đã chạy và mở bằng link vielich:// hoặc file .vielich → chuyển sang instance cũ
  if (ForwardLaunchToExistingInstance()) {
    return EXIT_SUCCESS;
  }

  RegisterVieLichAssociations();
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");
  project.set_impeller_switch(flutter::ImpellerSwitch::Disabled);

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"VIE L\x1ecb" L"ch", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
