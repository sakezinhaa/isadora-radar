-- Isadora Radar Glassmorphism notifications: blur only this plugin's layer.
hl.layer_rule({
  match = { namespace = "^isadora-radar-notification$" },
  blur = true,
  ignore_alpha = 0.3,
})
