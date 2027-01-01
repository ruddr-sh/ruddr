import 'dart:convert' show utf8;

import 'package:flutter/foundation.dart' show Uint8List;

// The two pictures of design page 162's issue as the page draws them, made up, for
// the captures the coordinator holds to it (A813): a tide chart with no depths, in a
// window and on a phone.

const _head = 'font-family="Geist, system-ui, sans-serif"';

/// The chart in a window, 1440 by 560.
final Uint8List chartDrawn = utf8.encode(
  [
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1440 560" $_head>',
    '<rect width="1440" height="560" fill="#FFFFFF"/>',
    '<rect width="1440" height="76" fill="#F2F5F8"/>',
    '<text x="48" y="49" font-size="29" font-weight="600" fill="#1D2530">Harbor Point</text>',
    '<text x="250" y="49" font-size="24" fill="#6B7480">Depth today</text>',
    '<rect x="1224" y="19" width="168" height="40" rx="9" fill="#1F6FEB"/>',
    '<text x="1308" y="47" font-size="22" font-weight="600" text-anchor="middle" fill="#FFFFFF">Synced 9:12</text>',
    for (var line = 0; line < 4; line++) ...[
      '<text x="196" y="${157 + 108 * line}" font-size="21" text-anchor="end" fill="#7C828C">${6 - 2 * line} m</text>',
      '<path d="M220 ${150 + 108 * line}H1392" stroke="#E7EAEE" stroke-width="2"/>',
    ],
    for (var hour = 0; hour < 12; hour++) ...[
      '<text x="${250 + 96 * hour}" y="520" font-size="21" fill="#7C828C">${'${2 * hour}'.padLeft(2, '0')}:00</text>',
      '<path d="M${276 + 96 * hour} 120V480" stroke="#E7EAEE" stroke-width="2"/>',
    ],
    '<text x="806" y="318" font-size="30" font-weight="500" text-anchor="middle" fill="#8A929D">No depths for this station</text>',
    '</svg>',
  ].join(),
);

/// The chart on a phone, 390 by 844.
final Uint8List phoneDrawn = utf8.encode(
  [
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 390 844" $_head>',
    '<rect width="390" height="844" fill="#FFFFFF"/>',
    '<text x="30" y="36" font-size="16" font-weight="600" fill="#1D2530">9:12</text>',
    '<rect y="56" width="390" height="64" fill="#F2F5F8"/>',
    '<text x="24" y="96" font-size="21" font-weight="600" fill="#1D2530">Harbor Point</text>',
    for (var line = 0; line < 4; line++) ...[
      '<path d="M52 ${180 + 70 * line}H366" stroke="#E7EAEE" stroke-width="1.5"/>',
      '<text x="42" y="${185 + 70 * line}" font-size="12" text-anchor="end" fill="#7C828C">${6 - 2 * line} m</text>',
    ],
    '<text x="209" y="291" font-size="16" font-weight="500" text-anchor="middle" fill="#8A929D">No depths for this station</text>',
    for (final (at, wide) in const [128, 96, 148, 112, 84].indexed) ...[
      '<rect x="24" y="${440 + 74 * at}" width="342" height="58" rx="12" fill="#F2F5F8"/>',
      '<rect x="42" y="${463 + 74 * at}" width="$wide" height="12" rx="6" fill="#CBD2DA"/>',
      '<rect x="306" y="${463 + 74 * at}" width="42" height="12" rx="6" fill="#DDE2E8"/>',
    ],
    '</svg>',
  ].join(),
);
