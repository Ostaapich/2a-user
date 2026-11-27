import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/ui/cargo_design.dart';

class WideNavigationIcon extends StatelessWidget {
  const WideNavigationIcon(
    this.name, {
    super.key,
    required this.size,
    required this.color,
  });

  final String name;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final vector = _pixsoVectors[name];
    if (vector == null) {
      return CargoIcon(name, width: size, height: size, color: color);
    }
    return SvgPicture.string(
      vector,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      excludeFromSemantics: true,
    );
  }
}

// Exported from Pixso page 23 · Десктоп и планшет.
const _pixsoVectors = <String, String>{
  'wideBell':
      '''<svg viewBox="0 0 19 19" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M9.49998 3.61C12.35 3.61 14.25 4.75 14.25 7.6C14.25 10.925 15.2 11.4 16.15 12.825L2.84998 12.825C3.79998 11.4 4.74998 10.925 4.74998 7.6C4.74998 4.75 6.64998 3.61 9.49998 3.61Z" fill-rule="nonzero" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.567500" />
<path d="M7.59998 15.2C8.07498 16.53 10.925 16.53 11.4 15.2M9.49998 2.375L9.50948 2.375" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.567500" />
</svg>''',
  'wideBox':
      '''<svg viewBox="0 0 19 19" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M9.5 2.375L16.15 5.7L16.15 13.3L9.5 16.625L2.85 13.3L2.85 5.7L9.5 2.375ZM2.85 5.7L9.5 9.025L16.15 5.7M9.5 9.025L9.5 16.625M6.175 4.085L12.825 7.41" fill-rule="nonzero" stroke="rgb(255,255,255)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.567500" />
</svg>''',
  'wideCalculator':
      '''<svg viewBox="0 0 18 18" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M13.5 2.70001C14.1 2.70001 14.4 3.00001 14.4 3.60001L14.4 14.4C14.4 15 14.1 15.3 13.5 15.3L4.5 15.3C3.9 15.3 3.6 15 3.6 14.4L3.6 3.60001C3.6 3.00001 3.9 2.70001 4.5 2.70001L13.5 2.70001ZM5.4 5.40001L12.6 5.40001M6.3 9.00001L6.39 9.00001M9 9.00001L9.09 9.00001M11.7 9.00001L11.79 9.00001M6.3 12.15L6.39 12.15M9 12.15L9.09 12.15M11.7 12.15L11.79 12.15" fill-rule="nonzero" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
</svg>''',
  'wideChevron':
      '''<svg viewBox="0 0 15 15" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M3.375 5.625L7.5 9.75L11.625 5.625" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.237500" />
</svg>''',
  'wideClient':
      '''<svg viewBox="0 0 20 20" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M16 5C16.6667 5 17 5.33333 17 6L17 14C17 14.6667 16.6667 15 16 15L4 15C3.33333 15 3 14.6667 3 14L3 6C3 5.33333 3.33333 5 4 5L16 5ZM8 10C7.50294 10 7.07868 9.82426 6.72721 9.47279C6.37574 9.12132 6.2 8.69706 6.2 8.2C6.2 7.70294 6.37574 7.27868 6.72721 6.92721C7.07868 6.57574 7.50294 6.4 8 6.4C8.49706 6.4 8.92132 6.57574 9.27279 6.92721C9.62426 7.27868 9.8 7.70294 9.8 8.2C9.8 8.69706 9.62426 9.12132 9.27279 9.47279C8.92132 9.82426 8.49706 10 8 10M5.6 13C5.6 10.8 10.4 10.8 10.4 13M12 8L15 8M12 11L15 11" fill-rule="nonzero" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.650000" />
</svg>''',
  'wideInvoice':
      '''<svg viewBox="0 0 18 18" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M10.62 2.7L13.5 5.58L13.5 14.58C13.5 15.06 13.26 15.3 12.78 15.3L4.68 15.3C4.2 15.3 3.96 15.06 3.96 14.58L3.96 3.42C3.96 2.94 4.2 2.7 4.68 2.7L10.62 2.7ZM9.9 3.06L9.9 6.3L13.14 6.3M6.3 9L11.25 9M6.3 11.7L11.25 11.7" fill-rule="nonzero" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
</svg>''',
  'wideJoint':
      '''<svg viewBox="0 0 18 18" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M9 6.30001C9 7.04559 8.7364 7.68199 8.20919 8.20919C7.68198 8.7364 7.04558 9.00001 6.3 9.00001C5.55442 9.00001 4.91802 8.7364 4.39081 8.20919C3.8636 7.68199 3.6 7.04559 3.6 6.30001C3.6 5.55442 3.8636 4.91803 4.39081 4.39082C4.91802 3.86361 5.55442 3.60001 6.3 3.60001C7.04558 3.60001 7.68198 3.86361 8.20919 4.39082C8.7364 4.91803 9 5.55442 9 6.30001M2.25 14.4C2.25 11.97 4.05 10.53 6.3 10.53C8.55 10.53 10.35 11.97 10.35 14.4M10.8 4.05001C14.4 4.05001 14.4 8.55 11.07 8.73001M12.06 10.8C14.04 11.07 15.3 12.42 15.3 14.4" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
</svg>''',
  'widePhoto':
      '''<svg viewBox="0 0 18 18" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M14.4 3.14999C15 3.14999 15.3 3.44999 15.3 4.04999L15.3 13.95C15.3 14.55 15 14.85 14.4 14.85L3.6 14.85C3 14.85 2.7 14.55 2.7 13.95L2.7 4.04999C2.7 3.44999 3 3.14999 3.6 3.14999L14.4 3.14999Z" fill-rule="nonzero" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
<path d="M3.6 12.6L7.65 8.55L9.9 10.8L11.7 9L14.85 12.15" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
<path d="M11.61 6.48L11.7 6.48" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485060" />
</svg>''',
  'wideProfile':
      '''<svg viewBox="0 0 18 18" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M9 9.45002C7.2 9.45002 5.85 8.10002 5.85 6.30002C5.85 4.50002 7.2 3.15002 9 3.15002C10.8 3.15002 12.15 4.50002 12.15 6.30002C12.15 8.10002 10.8 9.45002 9 9.45002Z" fill-rule="nonzero" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
<path d="M3.6 14.85C3.6 12.51 5.85 11.07 9 11.07C12.15 11.07 14.4 12.51 14.4 14.85" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
</svg>''',
  'widePurchase':
      '''<svg viewBox="0 0 18 18" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M10.62 2.70001L13.5 5.58001L13.5 14.58C13.5 15.06 13.26 15.3 12.78 15.3L4.68 15.3C4.2 15.3 3.96 15.06 3.96 14.58L3.96 3.42001C3.96 2.94001 4.2 2.70001 4.68 2.70001L10.62 2.70001ZM9.9 3.06001L9.9 6.30001L13.14 6.30001M6.3 9.00001L11.25 9.00001M6.3 11.7L11.25 11.7" fill-rule="nonzero" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
</svg>''',
  'wideSelfBuyout':
      '''<svg viewBox="0 0 18 18" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M13.5 4.50001C14.7 4.50001 15.3 5.10001 15.3 6.30001L15.3 13.5C15.3 14.7 14.7 15.3 13.5 15.3L3.6 15.3C3 15.3 2.7 14.7 2.7 13.5L2.7 6.30001C2.7 5.10001 3 4.50001 3.6 4.50001L13.5 4.50001ZM15.3 8.10001L11.7 8.10001C10.5 8.10001 9.9 8.70001 9.9 9.90001C9.9 11.1 10.5 11.7 11.7 11.7L15.3 11.7M12.24 9.90001L12.33 9.90001M3.6 4.50001L11.7 2.70001" fill-rule="nonzero" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
</svg>''',
  'wideStore':
      '''<svg viewBox="0 0 18 18" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M7.2 3.60001L7.2 7.20001L3.6 7.20001L3.6 3.60001L7.2 3.60001ZM14.4 3.60001L14.4 7.20001L10.8 7.20001L10.8 3.60001L14.4 3.60001ZM7.2 10.8L7.2 14.4L3.6 14.4L3.6 10.8L7.2 10.8ZM14.4 10.8L14.4 14.4L10.8 14.4L10.8 10.8L14.4 10.8Z" fill-rule="nonzero" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
</svg>''',
  'wideSupport':
      '''<svg viewBox="0 0 18 18" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M14.4 3.95999C15 3.95999 15.3 4.25999 15.3 4.85999L15.3 11.43C15.3 12.03 15 12.33 14.4 12.33L7.2 12.33L3.6 15.03L3.6 12.33C3 12.33 2.7 12.03 2.7 11.43L2.7 4.85999C2.7 4.25999 3 3.95999 3.6 3.95999L14.4 3.95999Z" fill-rule="nonzero" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
<path d="M5.4 7.20001L12.6 7.20001M5.4 9.63001L9.9 9.63001" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
</svg>''',
  'wideTracks':
      '''<svg viewBox="0 0 18 18" xmlns="http://www.w3.org/2000/svg" fill="none">
<path d="M10.35 4.5L10.35 11.7L2.25 11.7L2.25 4.5L10.35 4.5ZM10.35 7.2L13.23 7.2L15.75 9.45L15.75 11.7L10.35 11.7" fill-rule="nonzero" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
<path d="M6.3 13.05C6.3 13.4476 6.15941 13.7871 5.87823 14.0682C5.59705 14.3494 5.25764 14.49 4.86 14.49C4.46235 14.49 4.12294 14.3494 3.84176 14.0682C3.56059 13.7871 3.42 13.4476 3.42 13.05C3.42 12.6524 3.56059 12.3129 3.84176 12.0318C4.12294 11.7506 4.46235 11.61 4.86 11.61C5.25764 11.61 5.59705 11.7506 5.87823 12.0318C6.15941 12.3129 6.3 12.6524 6.3 13.05M14.85 13.05C14.85 13.4476 14.7094 13.7871 14.4282 14.0682C14.1471 14.3494 13.8076 14.49 13.41 14.49C13.0124 14.49 12.6729 14.3494 12.3918 14.0682C12.1106 13.7871 11.97 13.4476 11.97 13.05C11.97 12.6524 12.1106 12.3129 12.3918 12.0318C12.6729 11.7506 13.0124 11.61 13.41 11.61C13.8076 11.61 14.1471 11.7506 14.4282 12.0318C14.7094 12.3129 14.85 12.6524 14.85 13.05" stroke="rgb(41,40,34)" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.485000" />
</svg>''',
};
