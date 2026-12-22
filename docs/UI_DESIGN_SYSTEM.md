# Veyra design system

**Express. Connect. Discover.** The geometric V identifies Veyra. The emerald waveform is used for brand motion and connection graph details.

## Colors

Use the theme for controls, text and surfaces. Reserve emerald for primary actions, selection and identity. The conversation background has quiet contours at the edges so words stay easy to read.

| Role | Dark | Light |
| --- | --- | --- |
| Canvas | #080C0B | #F7FAF9 |
| Navigation | #060908 | #FFFFFF |
| Panel | #101715 | #FFFFFF |
| Second surface | #151F1C | #F0F6F3 |
| Border | #263730 | #DFE9E4 |
| Action | #10B981 | #047857 |
| Selection | #12382B | #E3F5ED |
| Text | #F2F7F5 | #10251D |
| Supporting text | #A3B5AD | #52665C |
| Mint | #A7F3D0 | #D1FAE5 |

Bright emerald uses a dark foreground. Deep emerald uses white. In dark conversations, outgoing messages use #065F46 and incoming messages use #17221E. Pair color with labels, icons or alignment. Never infer delivery or online status from color.

## Type and motion

Inter is bundled locally. Use 32 for display text, 26 for page titles, 20 for section headings, 16 for reading, 14 for supporting text and 12–13 for metadata. Start with a four-point spacing grid. Allow labels and actions to wrap before shrinking text. Target 48 logical pixels for primary controls.

The shared corner radii are 12 for buttons, 14 for inputs, 16 for cards, 18 for messages and 20 for dialogs. Motion tokens are 140, 220 and 300 milliseconds. The splash uses a short scale and fade. Reduced motion removes the splash transition and stops waveform animation. Controls should remain useful without movement.

## Where to make changes

The existing directory `lib/core/design_system/` owns the shared components.

- `palette.dart` holds colors, motion and size tokens. `theme.dart` builds the Material color scheme and the Veyra surface extension.
- `ui.dart` adapts controls to native platforms. The legacy `blue` identifier resolves to the current accent.
- `brand.dart` paints the V and waveform. `signal.dart` draws the welcome artwork and conversation surfaces. Run `flutter test --no-pub tool/render_icons.dart` after changing the mark.

New installations use dark mode. A saved light, dark or system choice takes precedence. Legacy Ink and Plum accents map to Emerald and Forest. Sage remains available. No account migration is needed.
