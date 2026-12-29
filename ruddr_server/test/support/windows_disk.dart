import 'dart:io';

import 'package:test/test.dart';

/// Why Windows' disk has no stand-in here ([windowsDisk]); false where it
/// has one, on a Linux with a C compiler.
final Object noWindowsDisk =
    !Platform.isLinux || Process.runSync('which', ['cc']).exitCode != 0
    ? 'the stand-in for Windows\' disk is Linux\'s, built with cc'
    : false;

/// Has [folder] stand in for one on Windows' disk while WSL's memory is in
/// pieces: the environment a program runs with, in which a read or a write
/// there whose message is larger than 32 KB fails with "Cannot allocate
/// memory", and a smaller one goes through.
///
/// Linux reaches that disk over 9p, with one stretch of memory for each
/// message. It keeps trying for one of up to 32 KB, and gives up on a
/// larger one when none is free (S817, from the kernel's own log).
Future<Map<String, String>> windowsDisk(String folder) async {
  final built = await Directory.systemTemp.createTemp('windows-disk.');
  addTearDown(() => built.delete(recursive: true));
  final source = File('${built.path}/disk.c');
  await source.writeAsString(_source);
  final library = '${built.path}/disk.so';
  final made = await Process.run('cc', [
    '-shared',
    '-fPIC',
    '-o',
    library,
    source.path,
    '-ldl',
  ]);
  if (made.exitCode != 0) throw StateError('cc: ${made.stderr}');
  return {
    'LD_PRELOAD': library,
    'WINDOWS_DISK': await Directory(folder).resolveSymbolicLinks(),
  };
}

const _source = r'''
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

/* A message is its header, 24 bytes at most, and what it moves. */
static int refused(int fd, size_t count) {
  const char *disk = getenv("WINDOWS_DISK");
  char link[64], path[4096];
  if (!disk || count + 24 <= 32768) return 0;
  snprintf(link, sizeof link, "/proc/self/fd/%d", fd);
  ssize_t length = readlink(link, path, sizeof path - 1);
  if (length < 0) return 0;
  path[length] = 0;
  if (strncmp(path, disk, strlen(disk)) != 0) return 0;
  errno = ENOMEM;
  return 1;
}

ssize_t read(int fd, void *into, size_t count) {
  static ssize_t (*next)(int, void *, size_t);
  if (!next) next = dlsym(RTLD_NEXT, "read");
  return refused(fd, count) ? -1 : next(fd, into, count);
}

ssize_t write(int fd, const void *from, size_t count) {
  static ssize_t (*next)(int, const void *, size_t);
  if (!next) next = dlsym(RTLD_NEXT, "write");
  return refused(fd, count) ? -1 : next(fd, from, count);
}
''';
