# Ruddr (A405): this part of the plugin builds nothing and brings no library,
# as the app speaks to the desktop itself (../FORK.md).
cmake_minimum_required(VERSION 3.13)
project(flutter_local_notifications_linux LANGUAGES NONE)
set(flutter_local_notifications_linux_bundled_libraries "" PARENT_SCOPE)
