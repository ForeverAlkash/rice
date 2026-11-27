import QtQuick
import qs.common

// Surface gradient that leans toward the wallpaper's own colours at both ends,
// so panels pick up the wallpaper instead of sitting flat on top of it.
Gradient {
    id: g

    property color base: Theme.surface
    property real amount: 0.16
    property real alpha: 1
    property color from: Theme.grad1
    property color to: Theme.grad2

    orientation: Gradient.Horizontal

    // a flat theme paints the surface as it is: opaque, no tint; a non-flat
    // theme may scale the glassiness itself (shape.alpha, prism = 1)
    readonly property real mix: Themes.flat ? 0 : g.amount
    readonly property real opacity: Themes.flat ? 1 : g.alpha * Themes.surfAlpha

    GradientStop { position: 0; color: Theme.alpha(Theme.mix(g.base, g.from, mix), opacity) }
    GradientStop { position: 0.5; color: Theme.alpha(Theme.mix(g.base, g.from, mix * 0.25), opacity) }
    GradientStop { position: 1; color: Theme.alpha(Theme.mix(g.base, g.to, mix), opacity) }
}
