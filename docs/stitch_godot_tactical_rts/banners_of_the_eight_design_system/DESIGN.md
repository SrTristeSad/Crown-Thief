---
name: Banners of the Eight Design System
colors:
  surface: '#131313'
  surface-dim: '#131313'
  surface-bright: '#393939'
  surface-container-lowest: '#0e0e0e'
  surface-container-low: '#1b1c1c'
  surface-container: '#1f2020'
  surface-container-high: '#2a2a2a'
  surface-container-highest: '#353535'
  on-surface: '#e4e2e1'
  on-surface-variant: '#d3c4b4'
  inverse-surface: '#e4e2e1'
  inverse-on-surface: '#303030'
  outline: '#9b8f80'
  outline-variant: '#4f4539'
  surface-tint: '#eebf7a'
  primary: '#eebf7a'
  on-primary: '#442b00'
  primary-container: '#b58b4c'
  on-primary-container: '#3d2700'
  inverse-primary: '#7b581e'
  secondary: '#d8c49d'
  on-secondary: '#3b2f13'
  secondary-container: '#534527'
  on-secondary-container: '#c6b38d'
  tertiary: '#c6c7c2'
  on-tertiary: '#2f312e'
  tertiary-container: '#92938f'
  on-tertiary-container: '#2a2c29'
  error: '#ffb4ab'
  on-error: '#690005'
  error-container: '#93000a'
  on-error-container: '#ffdad6'
  primary-fixed: '#ffddb1'
  primary-fixed-dim: '#eebf7a'
  on-primary-fixed: '#291800'
  on-primary-fixed-variant: '#604006'
  secondary-fixed: '#f5e0b7'
  secondary-fixed-dim: '#d8c49d'
  on-secondary-fixed: '#241a02'
  on-secondary-fixed-variant: '#534527'
  tertiary-fixed: '#e3e3de'
  tertiary-fixed-dim: '#c6c7c2'
  on-tertiary-fixed: '#1a1c19'
  on-tertiary-fixed-variant: '#454744'
  background: '#131313'
  on-background: '#e4e2e1'
  surface-variant: '#353535'
typography:
  headline-lg:
    fontFamily: Libre Caslon Text
    fontSize: 48px
    fontWeight: '700'
    lineHeight: 56px
    letterSpacing: -0.02em
  headline-md:
    fontFamily: Libre Caslon Text
    fontSize: 32px
    fontWeight: '600'
    lineHeight: 40px
  headline-sm:
    fontFamily: Libre Caslon Text
    fontSize: 24px
    fontWeight: '600'
    lineHeight: 32px
  body-lg:
    fontFamily: Work Sans
    fontSize: 18px
    fontWeight: '400'
    lineHeight: 28px
  body-md:
    fontFamily: Work Sans
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  label-caps:
    fontFamily: Work Sans
    fontSize: 12px
    fontWeight: '700'
    lineHeight: 16px
    letterSpacing: 0.1em
  headline-lg-mobile:
    fontFamily: Libre Caslon Text
    fontSize: 32px
    fontWeight: '700'
    lineHeight: 40px
spacing:
  unit: 4px
  gutter: 24px
  margin-edge: 40px
  panel-padding: 16px
  stack-sm: 8px
  stack-md: 16px
  stack-lg: 32px
---

## Brand & Style

The design system establishes a grounded, tactile aesthetic for a medieval-fantasy RTS. The visual narrative focuses on the weight of history and the grit of warfare, moving away from "high-magic" glow effects in favor of physical materials: weathered oak, hammered iron, and stained parchment.

The design style is **Tactile / Skeuomorphic**, utilizing high-resolution textures and material-accurate lighting to make UI elements feel like physical objects placed upon a strategist's war table. The interface must evoke a sense of permanence and consequence, as if every button press is a command carved into wood or forged in fire.

## Colors

This design system utilizes a palette rooted in natural and forged materials.

- **Primary (Burnished Brass):** Reserved for critical interactive elements, selection highlights, and victorious states. It represents value and authority.
- **Secondary (Weathered Wood):** Used for structural containers, panels, and large UI surfaces that require a natural, grounded feel.
- **Neutral (Deep Iron):** The foundational color for heavy borders, backgrounds, and "forged" elements.
- **Accent (Bone White):** Used primarily for typography and iconography to ensure high legibility against dark, textured backgrounds.

Backgrounds must utilize dark, atmospheric overlays to maintain focus on the tactical map while providing a "fog of war" depth to the interface.

## Typography

The typography strategy balances historical immersion with modern RTS legibility.

**Libre Caslon Text** is utilized for all headings, quest titles, and narrative beats. Its sturdy serifs and classical proportions evoke the feel of early printing presses and royal decrees.

**Work Sans** is used for all functional data, unit stats, and body descriptions. As a clean sans-serif, it ensures that even in the heat of a high-APM (actions per minute) battle, the player can instantly parse resource counts and unit health. Labels use a heavy-weight, all-caps treatment to mimic stamped metal or engraved wood.

## Layout & Spacing

This design system employs a **Fixed Grid** philosophy for the primary HUD and a **Fluid Overlay** for narrative and management menus.

- **HUD:** Fixed to the screen edges with a 40px margin. Elements like the minimap and resource bar are anchored in "heavy" iron-bound containers.
- **Modals:** Centralized parchment scrolls or wooden slabs that scale based on content but maintain a 24px gutter from screen edges.
- **Rhythm:** A 4px base unit governs all internal spacing, ensuring that even "weathered" elements feel intentional and structured. Large-scale menus use generous 32px stacking to allow the textures of the materials to breathe.

## Elevation & Depth

Depth in this design system is achieved through **Tonal Layers** and **Physical Shadowing** rather than modern blurs.

1.  **Base Level (The Map):** The ground plane of the game world.
2.  **Level 1 (The Table):** Dark, iron-framed panels and wooden containers that sit directly on the atmospheric overlay.
3.  **Level 2 (The Documents):** Parchment strips, scrolls, and "bone" cards that appear to sit on top of the wooden panels. These use sharp, dark drop-shadows (90-degree angle) to imply they are physically resting on the surface.
4.  **Level 3 (Interaction):** Burnished brass highlights and tooltips. Tooltips use a slight "lift" effect with a wider, more diffused shadow to indicate they are floating closer to the player's eye.

## Shapes

The shape language is strictly **Sharp (0px)** or **Irregular**.

In this design system, standard geometric rounding is avoided to maintain the "grounded" medieval feel. Iron frames use hard 90-degree corners. Parchment and wood elements should use "organic" edges—slight fraying, nicks, or wood-grain clipping—rather than mathematical corner radii. Interaction states (like button hovers) should use chiseled bevels rather than rounded corners.

## Components

### Buttons
- **Primary (The Slab):** Heavy, dark wood rectangles with a 2px "hammered iron" border. On click, the element should visually depress (1px downward shift).
- **Secondary (The Scroll):** Bone-white parchment strips with torn horizontal edges. Text is dark charcoal.
- **Action (The Seal):** Circular brass buttons with embossed icons, used for high-level commander abilities.

### Inputs & Selection
- **Input Fields:** Recessed "carved" slots in dark wood with a flickering inner glow when focused.
- **Checkboxes:** Iron latches that slide or "click" into place.
- **Radio Buttons:** Wax seals that appear "pressed" when selected.

### Cards & Lists
- **Unit Cards:** Portrait-heavy layouts using a "bone white" background for the stat area and a "weathered wood" frame.
- **Lists:** Items separated by thin, horizontal "forged wire" dividers or wood-grain grooves.

### Additional Components
- **The Banner (Headers):** A hanging fabric component used for menu titles, featuring the player's faction colors and frayed bottom edges.
- **Resource Bar:** An iron-bound horizontal bar with physical slots for stone, gold, and wood icons.