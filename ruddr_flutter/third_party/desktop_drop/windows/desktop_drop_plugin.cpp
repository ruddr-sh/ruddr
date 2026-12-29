#include "include/desktop_drop/desktop_drop_plugin.h"

#include <windows.h>
#include <shellapi.h>
#include <shlobj.h>

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>

#include <memory>
#include <sstream>
#include <algorithm>
#include <iostream>
#include <string>
#include <vector>

namespace {

    using FlutterMethodChannel = std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>;


    using namespace std::literals::string_literals;

    std::string ws2s(const std::wstring &wstr) {
        if (wstr.empty()) {
            return {};
        }
        size_t pos;
        size_t begin = 0;
        std::string ret;

        int size;
        pos = wstr.find(static_cast<wchar_t>(0), begin);
        while (pos != std::wstring::npos && begin < wstr.length()) {
            std::wstring segment = std::wstring(&wstr[begin], pos - begin);
            size = WideCharToMultiByte(CP_UTF8,
                                       WC_ERR_INVALID_CHARS,
                                       &segment[0],
                                       (int) segment.size(),
                                       nullptr,
                                       0,
                                       nullptr,
                                       nullptr);
            std::string converted = std::string(size, 0);
            WideCharToMultiByte(CP_UTF8,
                                WC_ERR_INVALID_CHARS,
                                &segment[0],
                                (int) segment.size(),
                                &converted[0],
                                (int) converted.size(),
                                nullptr,
                                nullptr);
            ret.append(converted);
            ret.append({0});
            begin = pos + 1;
            pos = wstr.find(static_cast<wchar_t>(0), begin);
        }
        if (begin <= wstr.length()) {
            std::wstring segment = std::wstring(&wstr[begin], wstr.length() - begin);
            size =
                    WideCharToMultiByte(CP_UTF8,
                                        WC_ERR_INVALID_CHARS,
                                        &segment[0],
                                        (int) segment.size(),
                                        nullptr,
                                        0,
                                        nullptr,
                                        nullptr);
            std::string converted = std::string(size, 0);
            WideCharToMultiByte(CP_UTF8,
                                WC_ERR_INVALID_CHARS,
                                &segment[0],
                                (int) segment.size(),
                                &converted[0],
                                (int) converted.size(),
                                nullptr,
                                nullptr);
            ret.append(converted);
        }

        return ret;
    }


    class DesktopDropTarget : public IDropTarget {
    public:

        DesktopDropTarget(FlutterMethodChannel channel, HWND window_handle);

        HRESULT DragEnter(IDataObject *pDataObj, DWORD grfKeyState, POINTL pt, DWORD *pdwEffect) override;

        HRESULT DragOver(DWORD grfKeyState, POINTL pt, DWORD *pdwEffect) override;

        HRESULT DragLeave() override;

        HRESULT Drop(IDataObject *pDataObj, DWORD grfKeyState, POINTL pt, DWORD *pdwEffect) override;

        HRESULT QueryInterface(const IID &riid, void **ppvObject) override;

        ULONG AddRef() override;

        ULONG Release() override;

        virtual ~DesktopDropTarget();

    private:
        FlutterMethodChannel channel_;
        HWND window_handle_;
        LONG ref_count_;
        bool need_revoke_ole_initialize_;

        // Ruddr (A541): whether what's dragged holds files, asked as it comes.
        bool takes_ = false;

        void Tell(const char *method, POINTL pt);
    };

    class DesktopDropPlugin : public flutter::Plugin {

    public:
        static void RegisterWithRegistrar(flutter::PluginRegistrarWindows *registrar);

        explicit DesktopDropPlugin(DesktopDropTarget *target);

        ~DesktopDropPlugin() override;

    private:

        DesktopDropTarget *target_;

    };

    DesktopDropPlugin::DesktopDropPlugin(DesktopDropTarget *target) : target_(target) {
        target_->AddRef();
    }

    DesktopDropPlugin::~DesktopDropPlugin() {
        target_->Release();
    }


    // static
    void DesktopDropPlugin::RegisterWithRegistrar(
            flutter::PluginRegistrarWindows *registrar) {
        auto channel =
                std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
                        registrar->messenger(), "desktop_drop",
                        &flutter::StandardMethodCodec::GetInstance());

        HWND hwnd = nullptr;
        if (registrar->GetView()) {
            hwnd = registrar->GetView()->GetNativeWindow();
        }

        if (hwnd == nullptr) {
            // no window, no drop.
            return;
        }

        channel->SetMethodCallHandler([](const auto &call, auto result) {
            result->NotImplemented();
        });

        auto drop_target = new DesktopDropTarget(std::move(channel), hwnd);

        auto plugin = std::make_unique<DesktopDropPlugin>(drop_target);

        registrar->AddPlugin(std::move(plugin));
    }


    DesktopDropTarget::DesktopDropTarget(FlutterMethodChannel channel, HWND window_handle) : channel_(
            std::move(channel)), window_handle_(window_handle), ref_count_(0), need_revoke_ole_initialize_(false) {
        auto ret = RegisterDragDrop(window_handle_, this);
        if (ret == E_OUTOFMEMORY) {
            OleInitialize(nullptr);
            ret = RegisterDragDrop(window_handle_, this);
            if (ret == 0) {
                need_revoke_ole_initialize_ = true;
            }
        }

        if (ret != 0) {
            std::cout << "RegisterDragDrop failed: " << ret << std::endl;
        }
    }

    // Ruddr (A541): the files [data] names by their paths, whole.
    std::vector<std::string> PathsIn(IDataObject *data) {
        std::vector<std::string> paths;
        FORMATETC format = {CF_HDROP, nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
        STGMEDIUM medium;
        if (data->GetData(&format, &medium) != S_OK) return paths;
        if (auto drop = static_cast<HDROP>(GlobalLock(medium.hGlobal))) {
            auto files = DragQueryFileW(drop, 0xFFFFFFFF, nullptr, 0);
            for (UINT i = 0; i < files; ++i) {
                std::wstring path(DragQueryFileW(drop, i, nullptr, 0) + 1, L'\0');
                path.resize(DragQueryFileW(drop, i, &path[0], static_cast<UINT>(path.size())));
                if (!path.empty()) paths.push_back(ws2s(path));
            }
            GlobalUnlock(medium.hGlobal);
        }
        ReleaseStgMedium(&medium);
        return paths;
    }

    // Ruddr (A541): what tells a file with no path by its name, and what
    // gives its bytes, as a browser drags a picture.
    CLIPFORMAT NamesFormat() {
        static const auto format = static_cast<CLIPFORMAT>(RegisterClipboardFormatW(CFSTR_FILEDESCRIPTORW));
        return format;
    }

    CLIPFORMAT BytesFormat() {
        static const auto format = static_cast<CLIPFORMAT>(RegisterClipboardFormatW(CFSTR_FILECONTENTS));
        return format;
    }

    // Ruddr (A541): writes [medium]'s bytes to [file], up to 64 MB. Whether
    // they were all written.
    bool WriteBytes(const STGMEDIUM &medium, const FILEDESCRIPTORW &named, HANDLE file) {
        constexpr ULONGLONG most = 64ull * 1024 * 1024;
        DWORD wrote = 0;
        if (medium.tymed == TYMED_HGLOBAL) {
            ULONGLONG size = GlobalSize(medium.hGlobal);
            if (named.dwFlags & FD_FILESIZE) {
                auto told = (static_cast<ULONGLONG>(named.nFileSizeHigh) << 32) | named.nFileSizeLow;
                size = (std::min)(size, told);
            }
            auto bytes = GlobalLock(medium.hGlobal);
            if (bytes == nullptr) return false;
            auto whole = size <= most && WriteFile(file, bytes, static_cast<DWORD>(size), &wrote, nullptr) &&
                         wrote == size;
            GlobalUnlock(medium.hGlobal);
            return whole;
        }
        if (medium.tymed != TYMED_ISTREAM || medium.pstm == nullptr) return false;
        // Some hand over a stream that stands at its end.
        LARGE_INTEGER start = {};
        medium.pstm->Seek(start, STREAM_SEEK_SET, nullptr);
        std::vector<BYTE> part(64 * 1024);
        for (ULONGLONG all = 0; all <= most;) {
            ULONG read = 0;
            auto got = medium.pstm->Read(part.data(), static_cast<ULONG>(part.size()), &read);
            if (FAILED(got)) return false;
            if (read == 0) return all > 0;
            if (!WriteFile(file, part.data(), read, &wrote, nullptr) || wrote != read) return false;
            all += read;
        }
        return false;
    }

    // Ruddr (A541): the files [data] holds with no path, written into a
    // folder of their own, by their names alone.
    std::vector<std::string> WrittenFrom(IDataObject *data) {
        std::vector<std::string> paths;
        FORMATETC names = {NamesFormat(), nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
        STGMEDIUM named;
        if (data->GetData(&names, &named) != S_OK) return paths;
        wchar_t temporary[MAX_PATH + 1];
        auto length = GetTempPathW(MAX_PATH + 1, temporary);
        auto group = static_cast<FILEGROUPDESCRIPTORW *>(GlobalLock(named.hGlobal));
        if (group != nullptr && length > 0 && length <= MAX_PATH) {
            auto folder = std::wstring(temporary) + L"ruddr-drops";
            CreateDirectoryW(folder.c_str(), nullptr);
            folder += L"\\" + std::to_wstring(GetTickCount64());
            CreateDirectoryW(folder.c_str(), nullptr);
            for (UINT i = 0; i < group->cItems; ++i) {
                const auto &each = group->fgd[i];
                if ((each.dwFlags & FD_ATTRIBUTES) && (each.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY)) continue;
                std::wstring name(each.cFileName, wcsnlen(each.cFileName, MAX_PATH));
                auto slash = name.find_last_of(L"\\/:");
                if (slash != std::wstring::npos) name = name.substr(slash + 1);
                if (name.empty() || name == L"." || name == L"..") continue;
                FORMATETC bytes = {BytesFormat(), nullptr, DVASPECT_CONTENT, static_cast<LONG>(i),
                                   TYMED_ISTREAM | TYMED_HGLOBAL};
                STGMEDIUM medium;
                if (data->GetData(&bytes, &medium) != S_OK) continue;
                auto path = folder + L"\\" + name;
                auto file = CreateFileW(path.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_NEW,
                                        FILE_ATTRIBUTE_NORMAL, nullptr);
                if (file != INVALID_HANDLE_VALUE) {
                    auto whole = WriteBytes(medium, each, file);
                    CloseHandle(file);
                    if (whole) {
                        paths.push_back(ws2s(path));
                    } else {
                        DeleteFileW(path.c_str());
                    }
                }
                ReleaseStgMedium(&medium);
            }
        }
        if (group != nullptr) GlobalUnlock(named.hGlobal);
        ReleaseStgMedium(&named);
        return paths;
    }

    // Ruddr (A541): whether [data] holds files, by path or by their bytes.
    bool HoldsFiles(IDataObject *data) {
        FORMATETC paths = {CF_HDROP, nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
        FORMATETC names = {NamesFormat(), nullptr, DVASPECT_CONTENT, -1, TYMED_HGLOBAL};
        return data->QueryGetData(&paths) == S_OK || data->QueryGetData(&names) == S_OK;
    }

    void DesktopDropTarget::Tell(const char *method, POINTL pt) {
        POINT point = {pt.x, pt.y};
        ScreenToClient(window_handle_, &point);
        channel_->InvokeMethod(method, std::make_unique<flutter::EncodableValue>(
                flutter::EncodableList{
                        flutter::EncodableValue(double(point.x)),
                        flutter::EncodableValue(double(point.y))
                }
        ));
    }

    HRESULT DesktopDropTarget::DragEnter(IDataObject *pDataObj, DWORD grfKeyState, POINTL pt, DWORD *pdwEffect) {
        takes_ = HoldsFiles(pDataObj);
        *pdwEffect = takes_ ? (*pdwEffect & DROPEFFECT_COPY) : DROPEFFECT_NONE;
        if (takes_) Tell("entered", pt);
        return S_OK;
    }

    HRESULT DesktopDropTarget::DragOver(DWORD grfKeyState, POINTL pt, DWORD *pdwEffect) {
        *pdwEffect = takes_ ? (*pdwEffect & DROPEFFECT_COPY) : DROPEFFECT_NONE;
        if (takes_) Tell("updated", pt);
        return S_OK;
    }

    HRESULT DesktopDropTarget::DragLeave() {
        if (takes_) channel_->InvokeMethod("exited", std::make_unique<flutter::EncodableValue>());
        takes_ = false;
        return S_OK;
    }

    HRESULT DesktopDropTarget::Drop(IDataObject *pDataObj, DWORD grfKeyState, POINTL pt, DWORD *pdwEffect) {
        *pdwEffect = takes_ ? (*pdwEffect & DROPEFFECT_COPY) : DROPEFFECT_NONE;
        if (!takes_) return S_OK;
        takes_ = false;
        auto paths = PathsIn(pDataObj);
        if (paths.empty()) paths = WrittenFrom(pDataObj);
        flutter::EncodableList list;
        for (const auto &path : paths) list.push_back(flutter::EncodableValue(path));
        channel_->InvokeMethod("performOperation", std::make_unique<flutter::EncodableValue>(list));
        return S_OK;
    }

    HRESULT DesktopDropTarget::QueryInterface(const IID &iid, void **ppvObject) {
        if (iid == IID_IDropTarget || iid == IID_IUnknown) {
            AddRef();
            *ppvObject = this;
            return S_OK;
        } else {
            *ppvObject = nullptr;
            return E_NOINTERFACE;
        }
    }

    ULONG DesktopDropTarget::AddRef() {
        return InterlockedIncrement(&ref_count_);
    }

    ULONG DesktopDropTarget::Release() {
        LONG count = InterlockedDecrement(&ref_count_);

        if (count == 0) {
            delete this;
            return 0;
        } else {
            return count;
        }
    }

    DesktopDropTarget::~DesktopDropTarget() {
        RevokeDragDrop(window_handle_);
        if (need_revoke_ole_initialize_) {
            OleUninitialize();
        }
    }

}  // namespace

void DesktopDropPluginRegisterWithRegistrar(
        FlutterDesktopPluginRegistrarRef registrar) {
    DesktopDropPlugin::RegisterWithRegistrar(
            flutter::PluginRegistrarManager::GetInstance()
                    ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));

}
