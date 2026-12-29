#include "keeps_in.h"

#include <windows.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Storage.h>

std::wstring KeepsIn() {
  try {
    const std::wstring folder{winrt::Windows::Storage::ApplicationData::Current()
                                  .LocalFolder()
                                  .Path()};
    return folder + L"\\ruddr";
  } catch (const winrt::hresult_error&) {
    // It runs from no package.
  }
  wchar_t folder[MAX_PATH];
  const DWORD length = ::ExpandEnvironmentStringsW(L"%LOCALAPPDATA%\\ruddr",
                                                   folder, MAX_PATH);
  return length > 0 && length <= MAX_PATH ? folder : L"";
}
