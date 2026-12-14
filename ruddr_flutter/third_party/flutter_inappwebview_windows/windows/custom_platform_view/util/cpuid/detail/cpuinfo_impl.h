// Copyright (c) 2013 Steinwurf ApS
// All Rights Reserved
//
// Distributed under the "BSD License". See the accompanying LICENSE.rst file.
//
// Ruddr (S444): the head above is this file's own in cpuid, by Steinwurf
// (github.com/steinwurf/cpuid at d4eb66f), and util/cpuid/LICENSE.rst the
// license it names; 0.6.0 carries neither. The file came to 0.6.0 as
// windows/util/cpuid/detail/cpuinfo_impl.h of flutter-webview-windows, by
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

#include "../cpuinfo.h"

namespace cpuid {

struct cpuinfo::impl {
  impl()
      : m_has_fpu(false),
        m_has_mmx(false),
        m_has_sse(false),
        m_has_sse2(false),
        m_has_sse3(false),
        m_has_ssse3(false),
        m_has_sse4_1(false),
        m_has_sse4_2(false),
        m_has_pclmulqdq(false),
        m_has_avx(false),
        m_has_avx2(false),
        m_has_avx512_f(false),
        m_has_avx512_dq(false),
        m_has_avx512_ifma(false),
        m_has_avx512_pf(false),
        m_has_avx512_er(false),
        m_has_avx512_cd(false),
        m_has_avx512_bw(false),
        m_has_avx512_vl(false),
        m_has_avx512_vbmi(false),
        m_has_avx512_vbmi2(false),
        m_has_avx512_vnni(false),
        m_has_avx512_bitalg(false),
        m_has_avx512_vpopcntdq(false),
        m_has_avx512_4vnniw(false),
        m_has_avx512_4fmaps(false),
        m_has_avx512_vp2intersect(false),
        m_has_f16c(false),
        m_has_neon(false) {}

  bool m_has_fpu;
  bool m_has_mmx;
  bool m_has_sse;
  bool m_has_sse2;
  bool m_has_sse3;
  bool m_has_ssse3;
  bool m_has_sse4_1;
  bool m_has_sse4_2;
  bool m_has_pclmulqdq;
  bool m_has_avx;
  bool m_has_avx2;
  bool m_has_avx512_f;
  bool m_has_avx512_dq;
  bool m_has_avx512_ifma;
  bool m_has_avx512_pf;
  bool m_has_avx512_er;
  bool m_has_avx512_cd;
  bool m_has_avx512_bw;
  bool m_has_avx512_vl;
  bool m_has_avx512_vbmi;
  bool m_has_avx512_vbmi2;
  bool m_has_avx512_vnni;
  bool m_has_avx512_bitalg;
  bool m_has_avx512_vpopcntdq;
  bool m_has_avx512_4vnniw;
  bool m_has_avx512_4fmaps;
  bool m_has_avx512_vp2intersect;
  bool m_has_f16c;
  bool m_has_neon;
};
}  // namespace cpuid
