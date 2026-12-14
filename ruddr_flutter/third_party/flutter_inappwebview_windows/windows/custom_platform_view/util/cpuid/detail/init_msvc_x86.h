// Copyright (c) 2013 Steinwurf ApS
// All Rights Reserved
//
// Distributed under the "BSD License". See the accompanying LICENSE.rst file.
//
// Ruddr (S444): the head above is this file's own in cpuid, by Steinwurf
// (github.com/steinwurf/cpuid at d4eb66f), and util/cpuid/LICENSE.rst the
// license it names; 0.6.0 carries neither. The file came to 0.6.0 as
// windows/util/cpuid/detail/init_msvc_x86.h of flutter-webview-windows, by
// Niklas Schulze (github.com/jnschulze/flutter-webview-windows at 288d1dc),
// whose notice follows:
//
// BSD 3-Clause License
//
// Copyright (c) 2021 Niklas Schulze
// All rights reserved.
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are met:
//
// 1. Redistributions of source code must retain the above copyright notice, this
//    list of conditions and the following disclaimer.
//
// 2. Redistributions in binary form must reproduce the above copyright notice,
//    this list of conditions and the following disclaimer in the documentation
//    and/or other materials provided with the distribution.
//
// 3. Neither the name of the copyright holder nor the names of its
//    contributors may be used to endorse or promote products derived from
//    this software without specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
// AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
// IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
// DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
// FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
// DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
// SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
// CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
// OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
// OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

#pragma once

#include <intrin.h>

#include "cpuinfo_impl.h"
#include "extract_x86_flags.h"

namespace cpuid {

void init_cpuinfo(cpuinfo::impl& info) {
  int registers[4];

  // The register information per input can be extracted from here:
  // http://en.wikipedia.org/wiki/CPUID
  //
  // CPUID should be called with EAX=0 first, as this will return the
  // maximum supported EAX input value for future calls
  __cpuid(registers, 0);
  uint32_t maximum_eax = registers[0];

  // Set registers for basic flag extraction, eax=1
  // All CPUs should support index=1
  if (maximum_eax >= 1U) {
    __cpuid(registers, 1);
    extract_x86_flags(info, registers[2], registers[3]);
  }

  // Set registers for extended flags extraction, eax=7 and ecx=0
  // This operation is not supported on older CPUs, so it should be skipped
  // to avoid incorrect results
  if (maximum_eax >= 7U) {
    __cpuidex(registers, 7, 0);
    extract_x86_extended_flags(info, registers[1], registers[2], registers[3]);
  }
}
}  // namespace cpuid
