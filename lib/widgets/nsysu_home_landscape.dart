import 'package:ap_common/ap_common.dart';
import 'package:flutter/material.dart';

/// Shoushan ridges and the Sizihwan coast, from back to front.
const ApLandscapeBackground nsysuHomeLandscape = ApLandscapeBackground(
  showStars: true,
  darkSkyTint: Colors.black54,
  landscapeHeightScale: 1.5,
  layers: <ApLandscapeLayer>[
    ApLandscapeLayer(
      bounds: Rect.fromLTWH(.42, .08, .58, .66),
      ridge: <Offset>[
        Offset(0, 1),
        Offset(.10, .85),
        Offset(.21, .73),
        Offset(.33, .64),
        Offset(.42, .47),
        Offset(.57, .35),
        Offset(.67, .19),
        Offset(.75, .09),
        Offset(.83, .15),
        Offset(.90, .07),
        Offset(1, .14),
      ],
      tone: ApLandscapeTone.far,
    ),
    ApLandscapeLayer(
      bounds: Rect.fromLTWH(.46, .20, .54, .57),
      ridge: <Offset>[
        Offset(0, 1),
        Offset(.10, .93),
        Offset(.21, .78),
        Offset(.34, .69),
        Offset(.47, .47),
        Offset(.61, .44),
        Offset(.69, .27),
        Offset(.76, .34),
        Offset(.85, .16),
        Offset(.93, .10),
        Offset(1, .13),
      ],
      tone: ApLandscapeTone.near,
    ),
    ApLandscapeLayer(
      bounds: Rect.fromLTWH(.23, .50, .77, .31),
      ridge: <Offset>[
        Offset(0, .88),
        Offset(.10, .80),
        Offset(.23, .66),
        Offset(.39, .51),
        Offset(.57, .34),
        Offset(.78, .23),
        Offset(1, .20),
      ],
      tone: ApLandscapeTone.shore,
      tint: Color(0x99E9D2A5),
      smooth: true,
    ),
    ApLandscapeLayer(
      bounds: Rect.fromLTWH(0, .59, 1, .41),
      ridge: <Offset>[
        Offset(0, .35),
        Offset(.22, .40),
        Offset(.46, .30),
        Offset(.69, .17),
        Offset(.86, .13),
        Offset(1, .17),
      ],
      tone: ApLandscapeTone.surface,
      smooth: true,
    ),
  ],
);
