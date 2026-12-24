# Ruddr (A485): this file is Ruddr's own, from 0.1.0-beta.1's. The plugin
# itself needs WebKit, which this plugin's library doesn't, so that the app
# starts with none loaded, and on a system where none can be:
#
# - ${PLUGIN_NAME}, which the app links, is carried_web_kit.cc alone: it loads
#   the other once the app asks;
# - ruddr_web_view is 0.1.0-beta.1's plugin, built against the WebKit staged in
#   ruddr_flutter/webkit/dev (linux/webkit/stage.sh). With none staged it isn't
#   built, and the app's pages open in the browser.
#
# Left out of 0.1.0-beta.1's: the WPEBackend-FDO backend and older WebKits, the
# copies of WebKit's libraries beside the app's, which the app carries in a
# folder of their own (tool/carry_webkit.cmake), and the tests.
cmake_minimum_required(VERSION 3.13)

set(PROJECT_NAME "flutter_inappwebview_linux")
project(${PROJECT_NAME} LANGUAGES CXX C)

# This value is used when generating builds using this plugin, so it must
# not be changed.
set(PLUGIN_NAME "flutter_inappwebview_linux_plugin")

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(PkgConfig REQUIRED)
pkg_check_modules(GTK REQUIRED IMPORTED_TARGET gtk+-3.0)

set(flutter_inappwebview_linux_bundled_libraries "")

add_library(${PLUGIN_NAME} SHARED "carried_web_kit.cc")
apply_standard_settings(${PLUGIN_NAME})
set_target_properties(${PLUGIN_NAME} PROPERTIES CXX_VISIBILITY_PRESET hidden)
target_compile_definitions(${PLUGIN_NAME} PRIVATE FLUTTER_PLUGIN_IMPL)
target_include_directories(${PLUGIN_NAME} INTERFACE
  "${CMAKE_CURRENT_SOURCE_DIR}/include")
target_link_libraries(${PLUGIN_NAME} PRIVATE
  flutter PkgConfig::GTK ${CMAKE_DL_LIBS})

set(WEBKIT_DEV "${CMAKE_SOURCE_DIR}/../webkit/dev")
if(EXISTS "${WEBKIT_DEV}")
  pkg_check_modules(EPOXY REQUIRED IMPORTED_TARGET epoxy)
  pkg_check_modules(LIBSECRET REQUIRED IMPORTED_TARGET libsecret-1)
  # WebKit's headers include them.
  pkg_check_modules(LIBSOUP REQUIRED IMPORTED_TARGET libsoup-3.0)

  include(FetchContent)
  # tool/gather_notices.dart reads the version, for its licence.
  set(NLOHMANN_JSON_VERSION "3.11.3")
  FetchContent_Declare(
    nlohmann_json
    URL https://github.com/nlohmann/json/releases/download/v${NLOHMANN_JSON_VERSION}/json.tar.xz
    URL_HASH SHA256=d6c65aca6b1ed68e7a182f4757257b107ae403032760ed6ef121c9d55e81757d
  )
  set(JSON_BuildTests OFF CACHE INTERNAL "")
  FetchContent_MakeAvailable(nlohmann_json)

  list(APPEND PLUGIN_SOURCES
    "flutter_inappwebview_linux_plugin.cc"
    "plugin_instance.cc"
    "cookie_manager.cc"
    "credential_database.cc"
    "proxy_manager.cc"
    "utils/software_rendering.cc"
    "web_storage_manager.cc"
    "webview_environment.cc"
    "content_blocker/content_blocker_handler.cc"
    "find_interaction/find_interaction_controller.cc"
    "find_interaction/find_interaction_channel_delegate.cc"
    "headless_in_app_webview/headless_in_app_webview.cc"
    "headless_in_app_webview/headless_in_app_webview_manager.cc"
    "headless_in_app_webview/headless_webview_channel_delegate.cc"
    "in_app_browser/in_app_browser.cc"
    "in_app_browser/in_app_browser_channel_delegate.cc"
    "in_app_browser/in_app_browser_manager.cc"
    "in_app_browser/in_app_browser_settings.cc"
    "in_app_webview/in_app_webview_manager.cc"
    "in_app_webview/custom_platform_view.cc"
    "in_app_webview/inappwebview_texture.cc"
    "in_app_webview/inappwebview_egl_texture.cc"
    "in_app_webview/in_app_webview.cc"
    "in_app_webview/in_app_webview_settings.cc"
    "in_app_webview/user_content_controller.cc"
    "in_app_webview/webview_channel_delegate.cc"
    "types/channel_delegate.cc"
    "types/client_cert_challenge.cc"
    "types/client_cert_response.cc"
    "types/content_world.cc"
    "types/context_menu_popup.cc"
    "types/create_window_action.cc"
    "types/custom_scheme_response.cc"
    "types/download_start_request.cc"
    "types/download_start_response.cc"
    "types/find_session.cc"
    "types/http_auth_response.cc"
    "types/http_authentication_challenge.cc"
    "types/javascript_handler_function_data.cc"
    "types/js_alert_request.cc"
    "types/js_alert_response.cc"
    "types/js_before_unload_response.cc"
    "types/js_confirm_request.cc"
    "types/js_confirm_response.cc"
    "types/js_prompt_request.cc"
    "types/js_prompt_response.cc"
    "types/hit_test_result.cc"
    "types/navigation_action.cc"
    "types/option_menu_popup.cc"
    "types/permission_request.cc"
    "types/permission_response.cc"
    "types/plugin_script.cc"
    "types/server_trust_auth_response.cc"
    "types/server_trust_challenge.cc"
    "types/show_file_chooser_response.cc"
    "types/ssl_certificate.cc"
    "types/url_credential.cc"
    "types/url_protection_space.cc"
    "types/url_request.cc"
    "types/user_script.cc"
    "types/web_resource_error.cc"
    "types/web_resource_request.cc"
    "types/web_resource_response.cc"
    "types/web_view_transport.cc"
    "web_message/web_message_channel.cc"
    "web_message/web_message_listener.cc"
    "web_message/web_message_listener_channel_delegate.cc"
  )

  add_library(ruddr_web_view SHARED ${PLUGIN_SOURCES})
  apply_standard_settings(ruddr_web_view)
  set_target_properties(ruddr_web_view PROPERTIES CXX_VISIBILITY_PRESET hidden)
  # simd_convert.h's, of x64.
  if(CMAKE_SYSTEM_PROCESSOR MATCHES "x86_64|AMD64|amd64")
    target_compile_options(ruddr_web_view PRIVATE -mssse3)
  endif()
  target_compile_definitions(ruddr_web_view PRIVATE
    FLUTTER_PLUGIN_IMPL
    HAVE_WPE_PLATFORM=1)
  target_include_directories(ruddr_web_view PRIVATE
    "${CMAKE_CURRENT_SOURCE_DIR}"
    "${CMAKE_CURRENT_SOURCE_DIR}/include"
    "${WEBKIT_DEV}/include/wpe-webkit-2.0"
    "${WEBKIT_DEV}/include/wpe-webkit-2.0/wpe-platform")
  target_link_libraries(ruddr_web_view PRIVATE
    flutter
    PkgConfig::GTK
    PkgConfig::EPOXY
    PkgConfig::LIBSECRET
    PkgConfig::LIBSOUP
    nlohmann_json::nlohmann_json
    "${WEBKIT_DEV}/lib/libWPEWebKit-2.0.so")
  # WebKit is loaded before it, from its own folder.
  set_target_properties(ruddr_web_view PROPERTIES SKIP_BUILD_RPATH TRUE)

  list(APPEND flutter_inappwebview_linux_bundled_libraries
    "$<TARGET_FILE:ruddr_web_view>")
endif()

set(flutter_inappwebview_linux_bundled_libraries
  ${flutter_inappwebview_linux_bundled_libraries}
  PARENT_SCOPE
)
