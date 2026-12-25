embedded_components {
  id: "jetpack_flame_l"
  type: "sprite"
  data: "default_animation: \"jetpack_flame\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "blend_mode: BLEND_MODE_ADD\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/assets/images/game.atlas\"\n"
  "}\n"
  position {
    x: -17.0
    y: -8.0
    z: -0.05
  }
  scale {
    x: 1.0
    y: 1.0
    z: 1.0
  }
}
embedded_components {
  id: "jetpack_flame_r"
  type: "sprite"
  data: "default_animation: \"jetpack_flame\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "blend_mode: BLEND_MODE_ADD\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/assets/images/game.atlas\"\n"
  "}\n"
  position {
    x: 17.0
    y: -8.0
    z: -0.05
  }
  scale {
    x: 1.0
    y: 1.0
    z: 1.0
  }
}
embedded_components {
  id: "leg_back"
  type: "sprite"
  data: "default_animation: \"player_leg\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "blend_mode: BLEND_MODE_ALPHA\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/assets/images/game.atlas\"\n"
  "}\n"
  position {
    x: -4.0
    y: -18.0
    z: -0.04
  }
  scale {
    x: 0.62
    y: 0.62
    z: 1.0
  }
}
embedded_components {
  id: "leg_front"
  type: "sprite"
  data: "default_animation: \"player_leg\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "blend_mode: BLEND_MODE_ALPHA\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/assets/images/game.atlas\"\n"
  "}\n"
  position {
    x: 4.0
    y: -18.0
    z: -0.02
  }
  scale {
    x: 0.62
    y: 0.62
    z: 1.0
  }
}
embedded_components {
  id: "body"
  type: "sprite"
  data: "default_animation: \"player_idle\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "blend_mode: BLEND_MODE_ALPHA\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/assets/images/game.atlas\"\n"
  "}\n"
  position {
    x: 0.0
    y: 0.0
    z: 0.0
  }
  scale {
    x: 0.78
    y: 0.78
    z: 1.0
  }
}
embedded_components {
  id: "head"
  type: "sprite"
  data: "default_animation: \"player_head\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "blend_mode: BLEND_MODE_ALPHA\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/assets/images/game.atlas\"\n"
  "}\n"
  position {
    x: 0.0
    y: 22.0
    z: 0.01
  }
  scale {
    x: 0.72
    y: 0.72
    z: 1.0
  }
}
embedded_components {
  id: "hp_bg"
  type: "sprite"
  data: "default_animation: \"particle\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "blend_mode: BLEND_MODE_ALPHA\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/assets/images/game.atlas\"\n"
  "}\n"
  position {
    x: 0.0
    y: 44.0
    z: 0.05
  }
  scale {
    x: 5.5
    y: 0.75
    z: 1.0
  }
}
embedded_components {
  id: "hp_fill"
  type: "sprite"
  data: "default_animation: \"particle\"\n"
  "material: \"/builtins/materials/sprite.material\"\n"
  "blend_mode: BLEND_MODE_ALPHA\n"
  "textures {\n"
  "  sampler: \"texture_sampler\"\n"
  "  texture: \"/assets/images/game.atlas\"\n"
  "}\n"
  position {
    x: 0.0
    y: 44.0
    z: 0.06
  }
  scale {
    x: 5.0
    y: 0.45
    z: 1.0
  }
}
embedded_components {
  id: "name_label"
  type: "label"
  data: "size {\n"
  "  x: 220.0\n"
  "  y: 32.0\n"
  "}\n"
  "text: \"Player\"\n"
  "font: \"/assets/fonts/game_font.font\"\n"
  "material: \"/builtins/fonts/label-df.material\"\n"
  position {
    x: 0.0
    y: 56.0
    z: 0.07
  }
}
