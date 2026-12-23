extends Node
## Background colours of the full-screen scenes. One colour for every screen:
## the UI style (docs/ui-style.md) lives in DesignTokens.

const _Tokens = preload("res://scripts/utils/design_tokens.gd")

const BG_SCREEN := _Tokens.SCREEN_BG
const BG_DIALOGUE := Color(_Tokens.SCREEN_BG, 0.9)
