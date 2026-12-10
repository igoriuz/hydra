# Review log

Confirmed review findings and why they slipped through, so recurring misses become checks.

## 2026-12-10 - example shrink fix, HydraTransition.slide, HydraNavigationLayout

- **Content jumped left by the navigation width in the first frame below `medium`** (example `_FinalWidth`, aligned at the end). Slipped through: the tests checked overflow and title height, not position continuity between frames. Check now: per-frame position deltas in `example/test/showcase_test.dart`.
- **Search field overflowed at 290-330 px during a one-step jump.** Slipped through: jump targets stopped at 360 px. Check: jumps to 300/320 px.
- **Breakpoint flipping back mid-animation mounted the navigation twice** (`AnimatedSwitcher` keyed on a bool; a `GlobalKey` crashed). Slipped through: no test changed the breakpoint while a transition ran. Check: "turns a navigation around" test; for any new animated swap, test the reversal mid-flight.
- **README promised "not squeezed" for both axes; only the width holds.** Slipped through: wording written before measuring the vertical case. Check: claims in docs get a test or get narrowed.
