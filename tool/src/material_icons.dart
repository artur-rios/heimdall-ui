/// The Material icons the static home page draws, as SVG paths, so the page
/// shows the welcome screen's icons without loading an icon font.
///
/// Each path is the outline of the icon's glyph in the `MaterialIcons` font
/// that Flutter bundles (`bin/cache/artifacts/material_fonts/
/// MaterialIcons-Regular.otf` in the SDK, 512 units to the em), scaled to a
/// 24-unit view box with y pointing down. The glyphs are Google's Material
/// Icons, licensed under the Apache License 2.0
/// (https://github.com/google/material-design-icons/blob/master/LICENSE).
///
/// [MaterialIcon.codePoint] is the glyph's code point, as `Icons` names it; a
/// test (`test/tool/static_pages_test.dart`) holds each one to the icon the
/// welcome screen shows. To add one, read the glyph's outline from the font
/// at its code point, for instance with fontTools' `SVGPathPen`, through a
/// transform of (24 / 512, 0, 0, -24 / 512, 0, 24).
library;

/// An icon: its name in `Icons`, its code point and its SVG path in a 24-unit
/// view box.
typedef MaterialIcon = ({String name, int codePoint, String path});

/// `Icons.login`.
const MaterialIcon loginIcon = (
  name: 'login',
  codePoint: 0xe3b2,
  path:
      'M11.02 6.98 9.61 8.39 12.19 11.02H2.02V12.98H12.19L9.61 '
      '15.61L11.02 17.02L15.98 12L11.02 6.98ZM20.02 '
      '18.98H12V21H20.02C21.09 21 21.98 20.11 21.98 18.98V5.02C21.98 3.89 '
      '21.09 3 20.02 3H12V5.02H20.02V18.98Z',
);

/// `Icons.apps`.
const MaterialIcon appsIcon = (
  name: 'apps',
  codePoint: 0xe08f,
  path:
      'M3.98 8.02H8.02V3.98H3.98V8.02ZM9.98 '
      '20.02H14.02V15.98H9.98V20.02ZM3.98 '
      '20.02H8.02V15.98H3.98V20.02ZM3.98 14.02H8.02V9.98H3.98V14.02ZM9.98 '
      '14.02H14.02V9.98H9.98V14.02ZM15.98 '
      '3.98V8.02H20.02V3.98H15.98ZM9.98 8.02H14.02V3.98H9.98V8.02ZM15.98 '
      '14.02H20.02V9.98H15.98V14.02ZM15.98 20.02H20.02V15.98H15.98V20.02Z',
);

/// `Icons.key_outlined`.
const MaterialIcon keyOutlinedIcon = (
  name: 'key_outlined',
  codePoint: 0xf0624,
  path:
      'M21 9.98H12.66C11.81 7.69 9.61 6 6.98 6C3.7 6 0.98 8.67 0.98 '
      '12C0.98 15.33 3.7 18 6.98 18C9.61 18 11.81 16.31 12.66 '
      '14.02H12.98L15 15.98L17.02 14.02L18.98 15.98L23.02 11.95L21 '
      '9.98ZM6.98 15C5.34 15 3.98 13.64 3.98 12C3.98 10.36 5.34 9 6.98 '
      '9C8.67 9 9.98 10.36 9.98 12C9.98 13.64 8.67 15 6.98 15Z',
);

/// `Icons.groups_outlined`.
const MaterialIcon groupsOutlinedIcon = (
  name: 'groups_outlined',
  codePoint: 0xf0db,
  path:
      'M3.98 12.98C5.11 12.98 6 12.09 6 11.02C6 9.89 5.11 9 3.98 9C2.91 9 '
      '2.02 9.89 2.02 11.02C2.02 12.09 2.91 12.98 3.98 12.98ZM5.11 '
      '14.11C4.78 14.06 4.41 14.02 3.98 14.02C3 14.02 2.06 14.2 1.22 '
      '14.58C0.47 14.91 0 15.61 0 16.45V18H4.5V16.41C4.5 15.56 4.73 14.77 '
      '5.11 14.11ZM20.02 12.98C21.09 12.98 21.98 12.09 21.98 11.02C21.98 '
      '9.89 21.09 9 20.02 9C18.89 9 18 9.89 18 11.02C18 12.09 18.89 12.98 '
      '20.02 12.98ZM24 16.45C24 15.61 23.53 14.91 22.78 14.58C21.94 14.2 '
      '21 14.02 20.02 14.02C19.59 14.02 19.22 14.06 18.89 14.11C19.27 '
      '14.77 19.5 15.56 19.5 16.41V18H24V16.45ZM16.22 13.64C15.05 13.12 '
      '13.64 12.75 12 12.75C10.36 12.75 8.95 13.12 7.78 13.64C6.7 14.11 6 '
      '15.19 6 16.41V18H18V16.41C18 15.19 17.3 14.11 16.22 13.64ZM8.06 '
      '15.98C8.16 15.75 8.2 15.61 9 15.33C9.94 14.95 10.97 14.77 12 '
      '14.77C13.03 14.77 14.06 14.95 15 15.33C15.8 15.61 15.84 15.75 '
      '15.94 15.98H8.06ZM12 8.02C12.56 8.02 12.98 8.44 12.98 9C12.98 9.56 '
      '12.56 9.98 12 9.98C11.44 9.98 11.02 9.56 11.02 9C11.02 8.44 11.44 '
      '8.02 12 8.02ZM12 6C10.36 6 9 7.36 9 9C9 10.64 10.36 12 12 12C13.64 '
      '12 15 10.64 15 9C15 7.36 13.64 6 12 6Z',
);

/// `Icons.verified_user_outlined`.
const MaterialIcon verifiedUserOutlinedIcon = (
  name: 'verified_user_outlined',
  codePoint: 0xf47d,
  path:
      'M12 0.98 3 5.02V11.02C3 16.55 6.84 21.75 12 23.02C17.16 21.75 21 '
      '16.55 21 11.02V5.02L12 0.98ZM18.98 11.02C18.98 15.52 16.03 19.69 '
      '12 20.95C7.97 19.69 5.02 15.52 5.02 11.02V6.28L12 3.19L18.98 '
      '6.28V11.02ZM7.41 11.58 6 12.98 9.98 17.02 18 9 16.59 7.59 9.98 '
      '14.16 7.41 11.58Z',
);

/// `Icons.history`.
const MaterialIcon historyIcon = (
  name: 'history',
  codePoint: 0xe314,
  path:
      'M12.98 3C8.02 3 3.98 7.03 3.98 12H0.98L4.88 15.89L4.97 16.03L9 '
      '12H6C6 8.11 9.14 5.02 12.98 5.02C16.88 5.02 20.02 8.11 20.02 '
      '12C20.02 15.89 16.88 18.98 12.98 18.98C11.06 18.98 9.33 18.19 8.06 '
      '16.92L6.66 18.38C8.25 19.97 10.5 21 12.98 21C17.95 21 21.98 16.97 '
      '21.98 12C21.98 7.03 17.95 3 12.98 3ZM12 8.02V12.98L16.27 '
      '15.56L17.02 14.34L13.5 12.23V8.02H12Z',
);

/// `Icons.mark_email_unread_outlined`.
const MaterialIcon markEmailUnreadOutlinedIcon = (
  name: 'mark_email_unread_outlined',
  codePoint: 0xf1b6,
  path:
      'M21.98 9V18C21.98 19.08 21.09 20.02 20.02 20.02H3.98C2.91 20.02 '
      '2.02 19.08 2.02 18V6C2.02 4.92 2.91 3.98 3.98 3.98H14.11C14.06 '
      '4.31 14.02 4.64 14.02 5.02C14.02 5.34 14.06 5.67 14.11 6H3.98L12 '
      '11.02L15.66 8.72C16.12 9.14 16.69 9.47 17.3 9.7L12 12.98L3.98 '
      '8.02V18H20.02V9.89C20.72 9.75 21.42 9.42 21.98 9ZM15.98 5.02C15.98 '
      '6.66 17.34 8.02 18.98 8.02C20.67 8.02 21.98 6.66 21.98 5.02C21.98 '
      '3.33 20.67 2.02 18.98 2.02C17.34 2.02 15.98 3.33 15.98 5.02Z',
);

/// `Icons.menu_book_outlined`.
const MaterialIcon menuBookOutlinedIcon = (
  name: 'menu_book_outlined',
  codePoint: 0xf1c2,
  path:
      'M21 5.02C19.88 4.64 18.66 4.5 17.48 4.5C15.56 4.5 13.45 4.92 12 '
      '6C10.55 4.92 8.44 4.5 6.52 4.5C4.55 4.5 2.44 4.92 0.98 '
      '6V20.67C0.98 20.91 1.27 21.14 1.5 21.14C1.59 21.14 1.64 21.09 1.73 '
      '21.09C3.09 20.44 5.06 20.02 6.52 20.02C8.44 20.02 10.55 20.39 12 '
      '21.52C13.36 20.67 15.8 20.02 17.48 20.02C19.17 20.02 20.86 20.3 '
      '22.27 21.05C22.36 21.09 22.41 21.09 22.5 21.09C22.73 21.09 23.02 '
      '20.86 23.02 20.58V6C22.41 5.53 21.75 5.25 21 5.02ZM21 18.52C19.92 '
      '18.14 18.7 18 17.48 18C15.8 18 13.36 18.66 12 19.5V8.02C13.36 7.17 '
      '15.8 6.52 17.48 6.52C18.7 6.52 19.92 6.66 21 6.98V18.52ZM17.48 '
      '10.5C18.38 10.5 19.22 10.59 20.02 10.78V9.23C19.22 9.09 18.38 9 '
      '17.48 9C15.8 9 14.25 9.28 12.98 9.84V11.48C14.11 10.83 15.7 10.5 '
      '17.48 10.5ZM12.98 12.47V14.16C14.11 13.5 15.7 13.17 17.48 '
      '13.17C18.38 13.17 19.22 13.27 20.02 13.41V11.91C19.22 11.77 18.38 '
      '11.67 17.48 11.67C15.8 11.67 14.25 11.95 12.98 12.47ZM17.48 '
      '14.34C15.8 14.34 14.25 14.62 12.98 15.14V16.83C14.11 16.17 15.7 '
      '15.84 17.48 15.84C18.38 15.84 19.22 15.94 20.02 16.08V14.58C19.22 '
      '14.39 18.38 14.34 17.48 14.34Z',
);

/// `Icons.check_circle`.
const MaterialIcon checkCircleIcon = (
  name: 'check_circle',
  codePoint: 0xe159,
  path:
      'M12 2.02C6.47 2.02 2.02 6.47 2.02 12C2.02 17.53 6.47 21.98 12 '
      '21.98C17.53 21.98 21.98 17.53 21.98 12C21.98 6.47 17.53 2.02 12 '
      '2.02ZM9.98 17.02 5.02 12 6.42 10.59 9.98 14.16 17.58 6.56 18.98 '
      '8.02 9.98 17.02Z',
);

/// The icons of the welcome screen's feature tiles (`WelcomeFeatures.icons`),
/// in the same order as `productFeatures`.
const List<MaterialIcon> featureIcons = <MaterialIcon>[
  loginIcon,
  appsIcon,
  keyOutlinedIcon,
  groupsOutlinedIcon,
  verifiedUserOutlinedIcon,
  historyIcon,
];
