# The WebKit the Linux app carries (A485; platform.md, How people get it),
# which linux/CMakeLists.txt includes: what linux/webkit/stage.sh staged in
# ruddr_flutter/webkit/carried/, put beside the executable in a folder of its
# own name, webkit-<version>-<its hash>, as the bundle installs, and webkit, the
# link that names it, by which the app finds its own (linux/install.sh keeps
# more than one while an older Ruddr runs); page-sandbox, the program through
# which WebKit starts each page's sandbox; and allow-pages.sh, which lets it on
# an Ubuntu that refuses one. A build with nothing staged carries none, and its
# pages open in the browser.
file(GLOB CARRIED_WEBKIT_DIR LIST_DIRECTORIES true
  "${CMAKE_CURRENT_LIST_DIR}/../webkit/carried/webkit-*")

if(CARRIED_WEBKIT_DIR)
  add_executable(page-sandbox
    "${CMAKE_CURRENT_LIST_DIR}/../linux/webkit/page_sandbox.cc")
  apply_standard_settings(page-sandbox)
  # Its own folder, as the runner's: only the bundle's is run.
  set_target_properties(page-sandbox PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/page_sandbox")

  get_filename_component(CARRIED_WEBKIT_NAME "${CARRIED_WEBKIT_DIR}" NAME)
  install(DIRECTORY "${CARRIED_WEBKIT_DIR}" DESTINATION "${CMAKE_INSTALL_PREFIX}"
    USE_SOURCE_PERMISSIONS COMPONENT Runtime)
  install(CODE "
    file(CREATE_LINK \"${CARRIED_WEBKIT_NAME}\" \"${CMAKE_INSTALL_PREFIX}/webkit\" SYMBOLIC)
    file(CREATE_LINK ../page-sandbox \"${CMAKE_INSTALL_PREFIX}/${CARRIED_WEBKIT_NAME}/bwrap\" SYMBOLIC)
    " COMPONENT Runtime)
  install(TARGETS page-sandbox DESTINATION "${CMAKE_INSTALL_PREFIX}"
    COMPONENT Runtime)
  install(PROGRAMS "${CMAKE_CURRENT_LIST_DIR}/../linux/webkit/allow-pages.sh"
    DESTINATION "${CMAKE_INSTALL_PREFIX}" COMPONENT Runtime)
endif()
