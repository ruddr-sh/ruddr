// Copyright (c) 2013 Steinwurf ApS
// All Rights Reserved
//
// Distributed under the "BSD License". See the accompanying LICENSE.rst file.
//
// Ruddr (S444): the head above is this file's own in cpuid, by Steinwurf
// (github.com/steinwurf/cpuid at d4eb66f), and util/cpuid/LICENSE.rst the
// license it names; 0.6.0 carries neither. The file came to 0.6.0 as
// windows/util/cpuid/cpuinfo.h of flutter-webview-windows, by Niklas Schulze
// (github.com/jnschulze/flutter-webview-windows at 288d1dc), whose notice
// follows:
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

#include <memory>

namespace cpuid {

class cpuinfo {
 public:
  struct impl;

  cpuinfo();
  ~cpuinfo();

  // Has X87 FPU
  bool has_fpu() const;

  // Return true if the CPU supports MMX
  bool has_mmx() const;

  // Return true if the CPU supports SSE
  bool has_sse() const;

  // Return true if the CPU supports SSE2
  bool has_sse2() const;

  // Return true if the CPU supports SSE3
  bool has_sse3() const;

  // Return true if the CPU supports SSSE3
  bool has_ssse3() const;

  // Return true if the CPU supports SSE 4.1
  bool has_sse4_1() const;

  // Return true if the CPU supports SSE 4.2
  bool has_sse4_2() const;

  // Return true if the CPU supports pclmulqdq
  bool has_pclmulqdq() const;

  // Return true if the CPU supports AVX
  bool has_avx() const;

  // Return true if the CPU supports AVX2
  bool has_avx2() const;

  // Return true if the CPU supports AVX512F
  bool has_avx512_f() const;

  // Return true if the CPU supports AVX512DQ
  bool has_avx512_dq() const;

  // Return true if the CPU supports AVX512_IFMA
  bool has_avx512_ifma() const;

  // Return true if the CPU supports AVX512PF
  bool has_avx512_pf() const;

  // Return true if the CPU supports AVX512ER
  bool has_avx512_er() const;

  // Return true if the CPU supports AVX512CD
  bool has_avx512_cd() const;

  // Return true if the CPU supports AVX512BW
  bool has_avx512_bw() const;

  // Return true if the CPU supports AVX512VL
  bool has_avx512_vl() const;

  // Return true if the CPU supports AVX512_VBMI
  bool has_avx512_vbmi() const;

  // Return true if the CPU supports AVX512_VBMI2
  bool has_avx512_vbmi2() const;

  // Return true if the CPU supports AVX512_VNNI
  bool has_avx512_vnni() const;

  // Return true if the CPU supports AVX512_BITALG
  bool has_avx512_bitalg() const;

  // Return true if the CPU supports AVX512_VPOPCNTDQ
  bool has_avx512_vpopcntdq() const;

  // Return true if the CPU supports AVX512_4VNNIW
  bool has_avx512_4vnniw() const;

  // Return true if the CPU supports AVX512_4FMAPS
  bool has_avx512_4fmaps() const;

  // Return true if the CPU supports AVX512_VP2INTERSECT
  bool has_avx512_vp2intersect() const;

  // Return true if the CPU supports F16C
  bool has_f16c() const;

  // Return true if the CPU supports NEON
  bool has_neon() const;

 private:
  // Private implementation
  std::unique_ptr<impl> impl_;
};
}  // namespace cpuid
