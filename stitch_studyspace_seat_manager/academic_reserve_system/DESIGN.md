---
name: Academic Reserve System
colors:
  surface: '#f8f9fa'
  surface-dim: '#d9dadb'
  surface-bright: '#f8f9fa'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f3f4f5'
  surface-container: '#edeeef'
  surface-container-high: '#e7e8e9'
  surface-container-highest: '#e1e3e4'
  on-surface: '#191c1d'
  on-surface-variant: '#444653'
  inverse-surface: '#2e3132'
  inverse-on-surface: '#f0f1f2'
  outline: '#757684'
  outline-variant: '#c4c5d5'
  surface-tint: '#3755c3'
  primary: '#00288e'
  on-primary: '#ffffff'
  primary-container: '#1e40af'
  on-primary-container: '#a8b8ff'
  inverse-primary: '#b8c4ff'
  secondary: '#0058be'
  on-secondary: '#ffffff'
  secondary-container: '#2170e4'
  on-secondary-container: '#fefcff'
  tertiary: '#611e00'
  on-tertiary: '#ffffff'
  tertiary-container: '#872d00'
  on-tertiary-container: '#ffa583'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#dde1ff'
  primary-fixed-dim: '#b8c4ff'
  on-primary-fixed: '#001453'
  on-primary-fixed-variant: '#173bab'
  secondary-fixed: '#d8e2ff'
  secondary-fixed-dim: '#adc6ff'
  on-secondary-fixed: '#001a42'
  on-secondary-fixed-variant: '#004395'
  tertiary-fixed: '#ffdbce'
  tertiary-fixed-dim: '#ffb59a'
  on-tertiary-fixed: '#380d00'
  on-tertiary-fixed-variant: '#802a00'
  background: '#f8f9fa'
  on-background: '#191c1d'
  surface-variant: '#e1e3e4'
typography:
  display-lg:
    fontFamily: Inter
    fontSize: 48px
    fontWeight: '700'
    lineHeight: 56px
    letterSpacing: -0.02em
  headline-lg:
    fontFamily: Inter
    fontSize: 32px
    fontWeight: '600'
    lineHeight: 40px
    letterSpacing: -0.01em
  headline-lg-mobile:
    fontFamily: Inter
    fontSize: 24px
    fontWeight: '600'
    lineHeight: 32px
  headline-md:
    fontFamily: Inter
    fontSize: 24px
    fontWeight: '600'
    lineHeight: 32px
  body-lg:
    fontFamily: Inter
    fontSize: 18px
    fontWeight: '400'
    lineHeight: 28px
  body-md:
    fontFamily: Inter
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  label-md:
    fontFamily: Inter
    fontSize: 14px
    fontWeight: '500'
    lineHeight: 20px
    letterSpacing: 0.01em
  label-sm:
    fontFamily: Inter
    fontSize: 12px
    fontWeight: '600'
    lineHeight: 16px
    letterSpacing: 0.05em
rounded:
  sm: 0.125rem
  DEFAULT: 0.25rem
  md: 0.375rem
  lg: 0.5rem
  xl: 0.75rem
  full: 9999px
spacing:
  unit: 4px
  xs: 4px
  sm: 8px
  md: 16px
  lg: 24px
  xl: 40px
  grid-gutter: 12px
  container-margin: 24px
---

## Brand & Style
The design system is anchored in trust, precision, and academic focus. It targets library administrators and students who require a friction-less, reliable method for managing and securing study spaces.

The visual direction follows a **Modern Corporate** aesthetic with a heavy emphasis on **Functional Minimalism**. Every UI element serves a specific purpose, eliminating visual noise to focus on the primary task: spatial awareness and seat status. The experience should feel like a premium institutional tool—sturdy, authoritative, and impeccably organized. We utilize high-contrast status indicators to provide immediate cognitive recognition of the seating grid, ensuring the system feels responsive and hyper-organized.

## Colors
The palette is engineered for high-trust utility and clear status communication. 

- **Primary (Navy):** Used for global navigation, primary actions, and branding to establish authority.
- **Functional States:** The core of the seating grid relies on distinct semantic colors. 
    - **Green (Occupied):** High visibility for active status.
    - **Amber (Assigned):** Distinguishes between "someone is there" and "someone is coming."
    - **Red (Expired):** Creates urgency for administrative intervention or student turnover.
- **Neutral/Backgrounds:** A tiered system of grays (`#F9FAFB` to `#E5E7EB`) ensures that the colorful status indicators pop against a quiet, professional backdrop.

## Typography
This design system utilizes **Inter** for its exceptional legibility and systematic feel. The type hierarchy is structured to favor data density without sacrificing clarity.

- **Headlines:** Use semi-bold weights with slight negative letter-spacing to appear modern and tight.
- **Seating Labels:** Use `label-sm` (uppercase) for seat identifiers (e.g., "ROW A - 12") to ensure they remain readable even when scaled down in a grid view.
- **Body Text:** Standardizes on 16px for optimal long-form reading of library policies or booking details.

## Layout & Spacing
The layout follows a **Fixed Grid** model for administrative dashboards and a **Fluid Cinema Grid** for the interactive seat map.

- **The Seating Map:** Utilizes a strict 12px gutter between "seat" components. This spacing is critical to maintain the "cinema-style" visual metaphor while allowing for touch-targets on mobile.
- **Breakpoints:**
    - **Desktop (1280px+):** Sidebar-driven layout with a wide central canvas for the seating map.
    - **Tablet (768px - 1279px):** Collapsed sidebar; map becomes zoomable/pannable.
    - **Mobile (Under 768px):** Bottom-sheet focused interactions. The grid reflows to prioritize the nearest available sections.

## Elevation & Depth
This design system uses **Tonal Layers** and **Low-contrast Outlines** to maintain a flat, professional profile that doesn't distract the user.

- **Level 0 (Background):** Base surface (`#F9FAFB`).
- **Level 1 (Cards/Seats):** White background with a 1px border (`#E5E7EB`). No shadow.
- **Level 2 (Active/Hover):** When a seat is selected or a card is hovered, apply a subtle ambient shadow: `0px 4px 12px rgba(30, 64, 175, 0.08)`.
- **Modals/Overlays:** High elevation with a 20% backdrop blur (glassmorphism Lite) to maintain context of the seat map behind the reservation form.

## Shapes
We use **Soft (0.25rem)** roundedness to strike a balance between a modern look and the structured, "architectural" feel of a library floor plan.

- **Seats:** Use a consistent 4px radius. This reinforces the "grid" feel while avoiding the harshness of sharp corners.
- **Buttons & Inputs:** Follow the `rounded-lg` (0.5rem) standard to make interactive elements more inviting.
- **Status Pills:** Use a full pill shape (100px) to distinguish status indicators from functional buttons.

## Components
- **Seat Component:** The primary unit. Square-ish aspect ratio. Background color changes based on status (Empty, Occupied, etc.). On hover, show a tooltip with seat ID and power outlet availability.
- **Buttons:**
    - **Primary:** Solid Navy with white text.
    - **Secondary:** White background, Navy border, Navy text.
- **Status Legend:** A persistent horizontal bar or floating dock showing the color-coded key.
- **Reservation Card:** Clean white card with a 1px border. Uses `label-sm` for metadata (time remaining, user ID) and `headline-md` for the seat number.
- **Inputs:** Underlined or lightly boxed with 1px border. Focus state uses a 2px Primary Navy ring.
- **Capacity Indicator:** A circular progress ring showing "Total Occupancy" for a specific room or floor.