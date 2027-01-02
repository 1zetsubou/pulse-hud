fx_version "cerulean"
game "gta5"
lua54 "yes"
use_experimental_fxv2_oal "yes"

name "pulse-hud"
description "Universal Multi-Framework FiveM HUD (Qbox / QBCore / ESX / Standalone) with 10 languages, moveable layout editor, 23 speedometers, calibrated minimap, interactive vehicle control menu, and universal fuel, engine telemetry & voice/phone bridges"
version "1.0.1"
author "pulse-hud"

ox_lib "locale"

shared_scripts {
  "@ox_lib/init.lua",
  "shared/*.lua",
  "config/shared.lua",
}

client_scripts {
  "config/client.lua",
  "client/bridges/*.lua",
  "client/modules/*.lua",
  "client/nui.lua",
  "client/main.lua",
}

server_scripts {
  "server/*.lua",
}

dependencies {
  "/server:10731",
  "/onesync",
  "ox_lib",
}

ui_page "web/build/index.html"

files {
  "web/build/**/*",
  "assets/*.png",
  "locales/*.json",
}
