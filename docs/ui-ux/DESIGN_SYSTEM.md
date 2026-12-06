# Design system

Warm minimalist café visual language. English UI copy. Mobile reference 390 × 844 px; desktop reference 1440 × 900 px. These are design reference sizes, not fixed responsive implementation requirements.

| Token | Value |
|---|---|
| Espresso | #493326 |
| Espresso dark | #35241B |
| Caramel | #A67B5B |
| Caramel light | #EFE2D5 |
| Cream | #F8F4ED |
| White | #FFFFFF |
| Sand | #E8DFD3 |
| Ink | #292524 |
| Stone | #786B60 |
| Success | #32936F |
| Vacant / success surface and text | #E7F5ED / #216647 |
| Occupied / destructive surface and text | #FCEBE9 / #A32E2B |
| Reserved / information surface and text | #E8F1FA / #24577F |
| Warning surface and text | #FFF3D6 / #805600 |

## Typography and geometry
Intended typography: Playfair Display for display headings and Inter for interface text; exported SVGs may use fallback fonts or outlined glyphs. Heading sizes 28/24/20, body 16/14, caption 12, price 18 semibold. Spacing scale 4, 8, 12, 16, 24, 32, 48, 64 px. Radius 8, 10, 12, 16 px. Minimum mobile touch target 44 px.

## Components
Primary espresso buttons; secondary outlined buttons; red destructive actions; inputs and validation; category chips; product cards; allergen labels; cart summary; timer; status labels; table cards; navigation; confirmation dialogs; empty/error states. Use text labels alongside status colors. Preserve visible keyboard focus and accessible names in implementation. Validate contrast, responsive layout and keyboard access during development; these have not been audited.

SVGs are visual references, not native design tokens or reusable code components. Outlined text should be implemented as real accessible text.
