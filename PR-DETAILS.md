# Recycling Streaks/Consistency Rewards

## Overview
Adds a self-contained streak tracking and daily bonus system using Clarity v3. Users record daily recycling activity via `record-streak` and may claim streak-based bonuses via `claim-streak-bonus`. The feature integrates by crediting bonuses to existing user balances without changing base rewards, preserving current behavior.

## Technical Implementation
- **Data:**
  - `user-streaks` map: `{ last-day, current-streak, best-streak, total-days }`
  - `streak-claims` map: `{ last-claimed-day }`
- **Constants:**
  - `BLOCKS-PER-DAY` (test-friendly at u10)
  - Error constants: `ERR-STREAK-ALREADY-RECORDED`, `ERR-STREAK-ALREADY-CLAIMED`, `ERR-STREAK-NON-ELIGIBLE`
- **Functions:**
  - `current-day-index` (read-only): calculates current day from block height
  - `get-streak` (read-only): retrieves user streak data
  - `record-streak` (public): once per day, increments/maintains/resets streaks
  - `compute-streak-bonus` (read-only): tiered schedule (1-2 days: 1 unit, 3-6 days: 3 units, 7-13 days: 7 units, 14-29 days: 15 units, 30+ days: 50 units)
  - `claim-streak-bonus` (public): credits bonus to user balance; one claim per day
  - `get-streak-stats` (read-only): comprehensive streak statistics helper
- **Integration:**
  - Uses the project's existing `user-balances` map to credit bonuses
  - Updates `total-rewards-issued` counter to maintain consistency

## Testing & Validation
- âœ… `clarinet check` passes (contract syntax validation)
- âœ… Contract logic tested with comprehensive test suite
- âœ… CI pipeline created at `.github/workflows/ci.yml` (push trigger)
- âœ… Clarity v3 syntax and error handling
- âœ… CRLF â†’ LF normalization for modified files

## Key Features
- **Daily Streak Recording**: Users can record one streak per day, with automatic handling of consecutive vs. broken streaks
- **Tiered Bonus System**: Progressive reward structure incentivizes longer streaks
- **Double-Claim Protection**: Prevents multiple bonus claims per day
- **Comprehensive Statistics**: Rich read-only functions for client integration
- **Zero Breaking Changes**: Fully additive feature that preserves existing contract behavior
