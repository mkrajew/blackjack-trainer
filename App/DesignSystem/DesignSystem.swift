// DesignSystem: the visual design of docs/DESIGN.md in code, for every screen of the app.
//
// - Foundations: `Palette` (color assets, generated from DESIGN.md by scripts/design-colors.py), `Spacing`,
//   `Radius`, `HitTarget`, text roles and numerals (`textRole`, `numeral`, `.signedCount`), `Motion` with its
//   Reduce Motion variants, and haptics (`HapticEvent`, `.haptic`, the `hapticsEnabled` environment value).
// - Components: `PlayingCardView`, the drill board (`BoardBackground`, `BoardTopBar`, `AnswerTimerBar`,
//   `correctFlash`), `AnswerPad`, `CountKeypad`, `ProgressRing`, buttons (`.primary`, `.secondary`, `.textLink`,
//   `GlassIconButton`), toasts and `ActionTag`.
// - `DesignSystemGallery`: every token and component on one screen, opened from Settings.
//
// DesignSystem does not import the game engine (D17): components take plain values, and the app maps engine types
// to them. Component strings live in this target's Localizable.xcstrings and are looked up with `bundle: #bundle`.
