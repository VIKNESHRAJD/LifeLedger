# AEON design research
Sources:
- Apple Human Interface Guidelines, Materials:
  https://developer.apple.com/design/human-interface-guidelines/materials
- Apple Human Interface Guidelines, Color:
  https://developer.apple.com/design/human-interface-guidelines/color
- Apple developer overview of Liquid Glass:
  https://developer.apple.com/documentation/technologyoverviews/liquid-glass

Implementation: use layered controls and selected states instead of decorative
copy; retain the existing Atlas glass material and user-selected palette; use
sturdier metric surfaces, responsive wrapping, visible values on chart bars,
and consistent 16-point page padding. Glass is a Flutter approximation, not
native Apple Liquid Glass. Light and dark appearance inherit the current app
theme. Keep financial visibility as an explicit control, not a new settings page.
