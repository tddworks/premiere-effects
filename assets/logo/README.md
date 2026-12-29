# Logo

A "P" for Premiere Effects, drawn in Metal with the soft strands of Incense.

| Version | Idea |
| --- | --- |
| [black-hole](black-hole) | A black hole pulls smoke out of an ember. The smoke is the stem, and the glowing disk is the bowl. |
| [ember](ember) | One thread of smoke rises from an ember and cools into ice as it curls. |

Each folder holds the shader, a still for icons, a transparent still for dark backgrounds, and an 8-second loop.

## App icon

`black-hole/AppIcon.icon` is an Icon Composer document in Liquid Glass, and the icon of the Gallery app. Open it in Icon Composer to edit it. Its layers, from front to back:

| Layer | Material |
| --- | --- |
| Horizon | A black glass bead in the bowl |
| Ember | A small glowing bead at the foot of the stem |
| Glass | A clear shell in the shape of the "P" |
| Smoke | The Metal artwork, `logo-clear.png` |

`black-hole/icon-appearances.png` shows how iOS draws it in each appearance.

Export another size, time or loop with the renderer:

```sh
swiftc -O assets/logo/render.swift -o /tmp/render-logo
/tmp/render-logo assets/logo/black-hole/Logo.metal logo.png 2048
/tmp/render-logo assets/logo/black-hole/Logo.metal logo-clear.png 2048 0 clear
```
