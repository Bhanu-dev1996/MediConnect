# 12 — UI/UX Guidelines

## 1. Visual Direction
MediConnect uses a premium, minimal, and approachable Material 3 healthcare aesthetic with rounded cards, soft shadows, subtle gradients, animated transitions, clean **Plus Jakarta Sans** typography, and **light/dark mode** support.

## 2. Color Palette

### Light Mode
| Token | Hex | Usage |
|-------|-----|-------|
| Primary | `#087F72` | Primary CTAs, active tabs, selected chips, brand badge |
| Secondary | `#14B8A6` | Secondary accents, dark-mode primary highlights |
| Accent / Container | `#CCFBF1` | Subtle highlights, avatar backgrounds, active tags |
| Background | `#F8FAFC` | Main scaffold background |
| Surface | `#FFFFFF` | Rounded cards (`18dp` radius) with soft shadows |
| Text Primary | `#0F172A` | Headings, doctor names, medication titles |
| Text Secondary | `#475569` | Subtitles, timestamps, dosage instructions |
| Success | `#22C55E` | Confirmed appointments, normal lab readings |
| Warning | `#F59E0B` | Refill requested, borderline results |
| Error | `#EF4444` | Cancel actions, validation errors |

### Dark Mode
| Token | Hex | Usage |
|-------|-----|-------|
| Background | `#0B141A` | Dark scaffold background |
| Surface | `#132029` | Dark card and app-bar surfaces |
| Surface Alt | `#1A2B36` | Floating bottom-nav pill and subtle containers |
| Border | `#233644` | Subtle card and divider borders |
| Text Primary | `#F1F5F9` | Primary headings and body text |
| Text Secondary | `#94A3B8` | Supporting labels and metadata |

## 3. Typography
- **Font Family:** `Plus Jakarta Sans` (via `google_fonts`)
  - `headlineSmall` (22–24sp Bold): Screen titles, onboarding headlines, patient greeting.
  - `titleMedium` (16sp SemiBold): Card titles, doctor names, medication names.
  - `bodyMedium` (14sp Regular): Clinical notes, dosage schedules, bios.
  - `labelMedium` (12sp Medium): Status badges, specialty tags, bottom navigation labels.

## 4. Layout & Characteristics
- **Rounded Cards & Soft Shadows:** `18 dp` card radius with subtle elevation (`2`) and `0.06` black shadow in light mode.
- **Floating Mint Bottom Bar:** 5-tab rounded container (`Home`, `Doctors`, `Bookings`, `Records`, `Profile`).
- **Minimum Touch Target:** `48x48 dp` across all interactive controls.
- **Theme Switching:** User-toggleable Dark Mode switch in `Profile & Settings`.
