# 📘 Flutter UI Design Context Document

## Project Context

This Flutter project follows a clean, scalable design system based on
the **Montserrat** font family, with defined font sizes, spacing scales,
and text hierarchy for consistent UI styling.

------------------------------------------------------------------------

## 🎨 Typography

**Font Family:**\
- `Montserrat` (include via `pubspec.yaml` or Google Fonts)

**Font Weights:**\
- Regular → `FontWeight.w400`\
- Bold → `FontWeight.w700`

**Text Hierarchy:**

  ------------------------------------------------------------------------------------------------------------
  Style Name    Font Family    Weight    Size (px)    Flutter Equivalent
  ------------- -------------- --------- ------------ --------------------------------------------------------
  H1            Montserrat     Bold      48           `TextStyle(fontSize: 48, fontWeight: FontWeight.bold)`

  H2 (Screen    Montserrat     Bold      36           `TextStyle(fontSize: 36, fontWeight: FontWeight.bold)`
  Title)                                              

  Body          Montserrat     Regular   16           `TextStyle(fontSize: 16)`
  ------------------------------------------------------------------------------------------------------------

**Font Sizes Available:**\
`[12, 16, 24, 32, 36, 48]`

> **Implementation Tip:**\
> Use a central typography class or theme extension for consistency,
> e.g. `AppTextStyles.h1`, `AppTextStyles.body`.

------------------------------------------------------------------------

## 📏 Spacing System

Define a unified spacing scale (for padding, margin, and layout gaps):

  Token      Value (px)
  ---------- ------------
  space4     4
  space8     8
  space12    12
  space16    16
  space24    24
  space32    32
  space48    48
  space64    64
  space96    96
  space128   128
  space192   192
  space384   384
  space512   512
  space640   640
  space768   768

> **Implementation Tip:**\
> Create a Dart class `AppSpacing` to hold constants like
> `AppSpacing.s16 = 16.0`.

------------------------------------------------------------------------

## 🧩 Flutter Implementation Reference

### `pubspec.yaml`

``` yaml
dependencies:
  google_fonts: ^6.2.0
```

### `theme.dart` Example

``` dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AppTextStyles {
  static final h1 = GoogleFonts.montserrat(
    fontSize: 48,
    fontWeight: FontWeight.bold,
  );

  static final h2 = GoogleFonts.montserrat(
    fontSize: 36,
    fontWeight: FontWeight.bold,
  );

  static final body = GoogleFonts.montserrat(
    fontSize: 16,
    fontWeight: FontWeight.w400,
  );
}

class AppSpacing {
  static const s4 = 4.0;
  static const s8 = 8.0;
  static const s12 = 12.0;
  static const s16 = 16.0;
  static const s24 = 24.0;
  static const s32 = 32.0;
  static const s48 = 48.0;
  static const s64 = 64.0;
  static const s96 = 96.0;
  static const s128 = 128.0;
  static const s192 = 192.0;
  static const s384 = 384.0;
  static const s512 = 512.0;
  static const s640 = 640.0;
  static const s768 = 768.0;
}
```

### Usage Example

``` dart
Text('Welcome to QLBridge', style: AppTextStyles.h1),
SizedBox(height: AppSpacing.s24),
Text('Connect your devices easily.', style: AppTextStyles.body),
```

------------------------------------------------------------------------

## 🧠 Developer Notes

-   Always use `AppTextStyles` and `AppSpacing` instead of raw values.\
-   Follow Material 3 guidelines for adaptive typography (scale using
    `MediaQuery.textScaleFactor`).\
-   Keep future scalability in mind --- this structure can be extended
    to include color tokens or component themes later.
-   Add app theme changes b/w lines // NEW UI START and // NEW UI END