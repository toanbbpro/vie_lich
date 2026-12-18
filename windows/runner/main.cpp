#include <app_links/app_links_plugin_c_api.h>
#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <string>

#include "flutter_window.h"
#include "utils.h"

namespace {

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
  if (SendAppLinkToInstance()) {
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
