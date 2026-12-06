# The server the Linux and Windows apps carry (S282; platform.md, The app
# sets up its own server at its first start), which linux/CMakeLists.txt and
# windows/CMakeLists.txt include last: what tool/stage_server.sh staged in
# ruddr_flutter/server/, copied beside the executable in server/ as the
# bundle installs. A Debug build carries none, so `flutter run` sets up no
# server, and neither does a build with nothing staged; each takes out what
# an earlier build into the same folder carried.
set(STAGED_SERVER_DIR "${CMAKE_CURRENT_LIST_DIR}/../server")
install(CODE "
  file(REMOVE_RECURSE \"${CMAKE_INSTALL_PREFIX}/server\")
  if(NOT CMAKE_INSTALL_CONFIG_NAME STREQUAL \"Debug\"
      AND EXISTS \"${STAGED_SERVER_DIR}/ruddr.tar.gz\")
    file(COPY \"${STAGED_SERVER_DIR}/\" DESTINATION \"${CMAKE_INSTALL_PREFIX}/server\")
  endif()
  " COMPONENT Runtime)
