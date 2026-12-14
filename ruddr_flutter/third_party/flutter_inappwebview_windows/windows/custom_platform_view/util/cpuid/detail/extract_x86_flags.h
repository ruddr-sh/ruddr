// Copyright (c) 2013 Steinwurf ApS
// All Rights Reserved
//
// Distributed under the "BSD License". See the accompanying LICENSE.rst file.
//
// Ruddr (S444): the head above is this file's own in cpuid, by Steinwurf
// (github.com/steinwurf/cpuid at d4eb66f), and util/cpuid/LICENSE.rst the
// license it names; 0.6.0 carries neither. The file came to 0.6.0 as
// windows/util/cpuid/detail/extract_x86_flags.h of flutter-webview-windows,
// by Niklas Schulze (github.com/jnschulze/flutter-webview-windows at
// 288d1dc), whose notice follows:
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

#include <cstdint>

#include "cpuinfo_impl.h"

namespace cpuid {

void extract_x86_flags(cpuinfo::impl& info, uint32_t ecx, uint32_t edx) {
  info.m_has_fpu = (edx & (1 << 0)) != 0;
  info.m_has_mmx = (edx & (1 << 23)) != 0;
  info.m_has_sse = (edx & (1 << 25)) != 0;
  info.m_has_sse2 = (edx & (1 << 26)) != 0;
  info.m_has_sse3 = (ecx & (1 << 0)) != 0;
  info.m_has_ssse3 = (ecx & (1 << 9)) != 0;
  info.m_has_sse4_1 = (ecx & (1 << 19)) != 0;
  info.m_has_sse4_2 = (ecx & (1 << 20)) != 0;
  info.m_has_pclmulqdq = (ecx & (1 << 1)) != 0;
  info.m_has_avx = (ecx & (1 << 28)) != 0;
  info.m_has_f16c = (ecx & (1 << 29)) != 0;
}

void extract_x86_extended_flags(cpuinfo::impl& info, uint32_t ebx, uint32_t ecx,
                                uint32_t edx) {
  info.m_has_avx2 = (ebx & (1 << 5)) != 0;
  info.m_has_avx512_f = (ebx & (1 << 16)) != 0;
  info.m_has_avx512_dq = (ebx & (1 << 17)) != 0;
  info.m_has_avx512_ifma = (ebx & (1 << 21)) != 0;
  info.m_has_avx512_pf = (ebx & (1 << 26)) != 0;
  info.m_has_avx512_er = (ebx & (1 << 27)) != 0;
  info.m_has_avx512_cd = (ebx & (1 << 28)) != 0;
  info.m_has_avx512_bw = (ebx & (1 << 30)) != 0;
  info.m_has_avx512_vl = (ebx & (1 << 31)) != 0;
  info.m_has_avx512_vbmi = (ecx & (1 << 1)) != 0;
  info.m_has_avx512_vbmi2 = (ecx & (1 << 6)) != 0;
  info.m_has_avx512_vnni = (ecx & (1 << 11)) != 0;
  info.m_has_avx512_bitalg = (ecx & (1 << 12)) != 0;
  info.m_has_avx512_vpopcntdq = (ecx & (1 << 14)) != 0;
  info.m_has_avx512_4vnniw = (edx & (1 << 2)) != 0;
  info.m_has_avx512_4fmaps = (edx & (1 << 3)) != 0;
  info.m_has_avx512_vp2intersect = (edx & (1 << 8)) != 0;
}
}  // namespace cpuid
