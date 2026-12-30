import 'dart:io';

import '../server_start_test.dart' show StartedServer;
import 'scratch_files.dart' show newScratch;

/// A disk that answers as a test has it (S749), for a server the test starts
/// as a process, in place of a small file system, which needs root: the
/// system's own calls that write, `write`, `pwrite`, `ftruncate`, `fsync`
/// and their like, answer the server with [answers]'s error for any file in
/// its folder, and, on a read-only one, those that open a file to write,
/// make one or take one away. So its database, its files and what a try of
/// the disk writes all meet what a broken, read-only or full disk says, and
/// SQLite makes of it what it made of real ones (a `tmpfs` filled, then made
/// read-only, in a namespace of its own): 778, 8 and 13, its database opened
/// and read all the same. It reads one file slowly too, as a long one's read
/// takes minutes ([readsSlowly]). It's a small library in C, built for each
/// world of a test's, which the server's process loads first (`LD_PRELOAD`).
final class AnsweringDisk {
  AnsweringDisk._(this._library, this._answer, this._slow, this.runtime);

  final File _library;
  final File _answer;
  final File _slow;

  /// A folder off that disk, the server's `XDG_RUNTIME_DIR`, as the
  /// system's own memory holds it.
  final String runtime;

  static Future<AnsweringDisk> make() async {
    final folder = await newScratch('answering-disk');
    final source = File('$folder/answers.c');
    await source.writeAsString(_source);
    final library = File('$folder/answers.so');
    final built = await Process.run('cc', [
      '-shared',
      '-fPIC',
      '-O1',
      '-o',
      library.path,
      source.path,
      '-ldl',
    ]);
    if (built.exitCode != 0) throw StateError('${built.stderr}');
    final runtime = await Directory('$folder/run').create();
    return AnsweringDisk._(
      library,
      File('$folder/answer'),
      File('$folder/slow'),
      runtime.path,
    );
  }

  /// What a server on this disk runs with ([StartedServer.start]), its folder
  /// one of [StartedServer]'s own, by their name.
  Map<String, String> get environment => {
    'LD_PRELOAD': _library.path,
    'DISK_FOLDER': '/ruddr_server.',
    'DISK_ANSWER': _answer.path,
    'DISK_SLOW': _slow.path,
    'XDG_RUNTIME_DIR': runtime,
  };

  /// From now on, each write in the server's folder ends with [error].
  void answers(DiskError error) =>
      _answer.writeAsStringSync('${error.number}', flush: true);

  /// From now on, it takes writes again.
  void takesWrites() {
    if (_answer.existsSync()) _answer.deleteSync();
  }

  /// From now on, each read of a file whose path ends with [path] takes [each]
  /// more, however much of it is asked for.
  void readsSlowly(String path, {required Duration each}) =>
      _slow.writeAsStringSync('${each.inMicroseconds} $path', flush: true);

  static const _source = r'''
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <sys/types.h>
#include <sys/uio.h>
#include <unistd.h>

#define NEXT(name) \
  static __typeof__(&name) next; \
  if (!next) next = (__typeof__(&name))dlsym(RTLD_NEXT, #name)

/* The error the disk ends each write with; 0 while it takes them. */
static int disk(void) {
  const char *says = getenv("DISK_ANSWER");
  char text[16] = {0};
  int was = errno, error = 0, file;
  NEXT(open);
  file = says ? next(says, O_RDONLY | O_CLOEXEC) : -1;
  if (file >= 0) {
    if (read(file, text, sizeof text - 1) > 0) error = atoi(text);
    close(file);
  }
  errno = was;
  return error;
}

/* Whether path, from the folder at if it's relative, is on that disk. */
static int on_disk(int at, const char *path) {
  const char *folder = getenv("DISK_FOLDER");
  char link[64], base[4096] = {0};
  if (!folder || !path) return 0;
  if (path[0] == '/') return strstr(path, folder) != 0;
  if (at == AT_FDCWD) return getcwd(base, sizeof base) && strstr(strcat(base, "/"), folder);
  snprintf(link, sizeof link, "/proc/self/fd/%d", at);
  return readlink(link, base, sizeof base - 1) > 0 && strstr(base, folder) != 0;
}

/* What a write to the open file fd ends with. A disk that's full or broken
   still takes what SQLite's shared memory writes over in blocks it has. */
static int to_file(int fd) {
  char link[64], path[4096] = {0};
  int was = errno, error = disk();
  if (error) {
    snprintf(link, sizeof link, "/proc/self/fd/%d", fd);
    /* A pipe's or a socket's link names no path. */
    if (readlink(link, path, sizeof path - 1) <= 0 || path[0] != '/' ||
        !on_disk(AT_FDCWD, path) ||
        (error != EROFS && strstr(path, "-shm")))
      error = 0;
  }
  errno = was;
  return error;
}

/* What a change of the folders ends with, which a read-only disk alone
   refuses. */
static int to_folder(int at, const char *path) {
  return disk() == EROFS && on_disk(at, path) ? EROFS : 0;
}

static int to_open(int at, const char *path, int flags) {
  struct stat found;
  if ((flags & O_ACCMODE) == O_RDONLY &&
      (!(flags & O_CREAT) || !fstatat(at, path, &found, 0)))
    return 0;
  return to_folder(at, path);
}

/* Waits as long as a read of the open file fd takes more, by calls of the
   system's that nothing here stands before. */
static void slowly(int fd) {
  const char *says = getenv("DISK_SLOW");
  char link[64], path[4096] = {0}, text[4200] = {0}, *slow;
  int was = errno;
  long file = says ? syscall(SYS_openat, AT_FDCWD, says, O_RDONLY | O_CLOEXEC) : -1;
  if (file >= 0) {
    if (syscall(SYS_read, file, text, sizeof text - 1) > 0) {
      useconds_t more = strtoul(text, &slow, 10);
      snprintf(link, sizeof link, "/proc/self/fd/%d", fd);
      if (readlink(link, path, sizeof path - 1) > 0) {
        size_t all = strlen(path), end = strlen(++slow);
        if (all >= end && !strcmp(path + all - end, slow)) usleep(more);
      }
    }
    syscall(SYS_close, file);
  }
  errno = was;
}

#define SLOWLY(name, types, args) \
  ssize_t name types { \
    slowly(fd); \
    NEXT(name); \
    return next args; \
  }

SLOWLY(read, (int fd, void *data, size_t size), (fd, data, size))
SLOWLY(pread, (int fd, void *data, size_t size, off_t at), (fd, data, size, at))
SLOWLY(pread64, (int fd, void *data, size_t size, off64_t at), (fd, data, size, at))

#define ANSWERED(result, name, types, args, says) \
  result name types { \
    int error = says; \
    if (error) { \
      errno = error; \
      return -1; \
    } \
    NEXT(name); \
    return next args; \
  }

ANSWERED(ssize_t, write, (int fd, const void *data, size_t size), (fd, data, size), to_file(fd))
ANSWERED(ssize_t, pwrite, (int fd, const void *data, size_t size, off_t at), (fd, data, size, at), to_file(fd))
ANSWERED(ssize_t, pwrite64, (int fd, const void *data, size_t size, off64_t at), (fd, data, size, at), to_file(fd))
ANSWERED(ssize_t, writev, (int fd, const struct iovec *data, int count), (fd, data, count), to_file(fd))
ANSWERED(int, ftruncate, (int fd, off_t size), (fd, size), to_file(fd))
ANSWERED(int, ftruncate64, (int fd, off64_t size), (fd, size), to_file(fd))
ANSWERED(int, fsync, (int fd), (fd), to_file(fd))
ANSWERED(int, fdatasync, (int fd), (fd), to_file(fd))
ANSWERED(int, unlink, (const char *path), (path), to_folder(AT_FDCWD, path))
ANSWERED(int, unlinkat, (int at, const char *path, int flags), (at, path, flags), to_folder(at, path))
ANSWERED(int, mkdir, (const char *path, mode_t mode), (path, mode), to_folder(AT_FDCWD, path))
ANSWERED(int, mkdirat, (int at, const char *path, mode_t mode), (at, path, mode), to_folder(at, path))
ANSWERED(int, rename, (const char *from, const char *to), (from, to), to_folder(AT_FDCWD, to))
ANSWERED(int, renameat, (int in, const char *from, int at, const char *to), (in, from, at, to), to_folder(at, to))

#define OPENS(name, types, args, at) \
  int name types { \
    va_list rest; \
    mode_t mode; \
    int error = to_open(at, path, flags); \
    va_start(rest, flags); \
    mode = va_arg(rest, mode_t); \
    va_end(rest); \
    if (error) { \
      errno = error; \
      return -1; \
    } \
    NEXT(name); \
    return next args; \
  }

OPENS(open, (const char *path, int flags, ...), (path, flags, mode), AT_FDCWD)
OPENS(open64, (const char *path, int flags, ...), (path, flags, mode), AT_FDCWD)
OPENS(openat, (int in, const char *path, int flags, ...), (in, path, flags, mode), in)
OPENS(openat64, (int in, const char *path, int flags, ...), (in, path, flags, mode), in)
''';
}

/// What a disk ends a write with, by its number.
enum DiskError {
  /// "Input/output error", as WSL's disk gave on 24 December 2026.
  inputOutput(5),

  /// "Read-only file system", as a disk its system mounted so after an
  /// error of it.
  readOnly(30),

  /// "No space left on device".
  noSpace(28);

  const DiskError(this.number);

  final int number;
}
