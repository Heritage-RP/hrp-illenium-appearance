# illenium-appearance

A replacement for clothing resources for various frameworks

<div align='center'><h1><a href='https://docs.illenium.dev/free-resources/illenium-appearance/installation/'>Documentation</a></h3></div>
<br>

<img src="https://i.imgur.com/ltLSMmh.png" alt="illenium-appearance with Tattoos" />

Discord: https://discord.illenium.dev

**Note:** Do **NOT** use the `main` branch as it will most likely be broken for you. NO SUPPORT WILL BE PROVIDED IF YOU USE IT. Only use the [latest release](https://github.com/iLLeniumStudios/illenium-appearance/releases/latest)

## Supported Frameworks

- qb-core
- ESX
- ox_core

## Dependencies

- [qb-core](https://github.com/qbcore-framework/qb-core) (Latest) (Only for qb-core based servers)
- [es_extended](https://github.com/esx-framework/esx-legacy) (Latest) (Only for ESX based servers)
- [ox_core](https://github.com/overextended/ox_core) (experimental) (Only for ox_core based servers)
- [ox_lib](https://github.com/overextended/ox_lib)
- [qb-target](https://github.com/BerkieBb/qb-target) (Optional) (Only for qb-core based servers)

## Features

- Everything from standalone fivem-appearance
- UI from OX Lib
- Player outfits
- Rank based Clothing Rooms for Jobs / Gangs
- Job / Gang locked Stores
- Tattoo's Support
- Hair Textures
- Polyzone Support
- Ped Menu command (/pedmenu) (Configurable)
- Reload Skin command (/reloadskin)
- Improved code quality
- Plastic Surgeons
- qb-target Support
- Skin migration support (qb-clothing / old fivem-appearance / esx_skin)
- Player specific outfit locations (Restricted via CitizenID)
- Makeup Secondary Color
- Blacklist / Limit Components & Props to certain Jobs / Gangs / CitizenIDs / ACEs (Allows you to have VIP clothing on your Server)
- Blacklist / Limit Peds to certain Jobs / Gangs / CitizenIDs / ACEs
- Persist Job / Gang Clothes on reconnects / logout
- Themes Support (Default & QBCore provided out of the box)
- Disable Components / Props Entirely (Clothing as items support)

## New Preview (with Tattoos)

https://streamable.com/qev2h7

## Documentation

Read the docs here: https://docs.illenium.dev

## Credits
- Original Script: https://github.com/pedr0fontoura/fivem-appearance
- Tattoo's Support: https://github.com/franfdezmorales/fivem-appearance
- Last Maintained Fork for QB: https://github.com/mirrox1337/aj-fivem-appearance

## Fork (Heritage-RP)

This fork keeps only generic patches, listed in [PATCHES.md](PATCHES.md). The menu theme follows the replicated convar
`hrp_ui_theme`: a theme a started resource declares (`hrp_ui_theme '<path>/<name>.css'`, the stylesheet every NUI of the
server loads, and `hrp_ui_theme` + `hrp_appearance_theme '<path>.json'` for this menu: an object with the fields of a
`Config.Theme.themes` entry, `id` = the theme name) themes the menu, anything else keeps upstream's. Any started resource
can add ped models to the ped menu with `hrp_appearance_ped '<model>'` lines in its `fxmanifest.lua`.

The dice button of the menu draws a random face on a freemode character (only the sections the menu shows): parents, a
likeness, face features close to neutral, hair, eyebrows, eyes and a beard with a chance, picked from the lists of
`Config.RandomFace` per sex. A server gives its own lists from one of its resources: `hrp_appearance_random_face
'<path>.json'` in its `fxmanifest.lua` (listed in its `files`), a JSON object of the same shape as `Config.RandomFace`;
the first valid declaration of a started resource wins, an invalid one is skipped (game/random_face.lua checks every
list). Each draw logs `random face drawn` (client, business).

A server may limit the editor of a new character to simple pieces: `hrp_appearance_creation_clothes '<path>.json'` in
the `fxmanifest.lua` of one of its resources (listed in its `files`; `Config.CreationClothes` otherwise, `false` = no
limit), the drawables allowed per sex for each clothing component and prop:
`{ "male": { "components": { "11": [0, 5], "4": [1] }, "props": { "0": [5] } }, "female": { … } }` (component ids 1,
3–11, prop ids 0, 1, 2, 6, 7; the first valid declaration of a started resource wins). A part the lists leave out loses
its section and keeps the starting clothes (`Config.InitialPlayerClothes`), a listed part skips every other drawable (any
texture, a prop may be taken off). The server puts back a piece sent outside the lists when it saves the creation and
gives no clothing item of it (shared/creation_clothes.lua). Shops are not limited. The editor logs `creation clothes
limited` (client, business); a save put back logs `appearance save: pieces outside the creation clothes put back`.

A server resource may impose features on a player's character (a rule of its world, a mark):
`exports['illenium-appearance']:setRequiredAppearance(playerId, { eyeColor = 26, headOverlays = { ageing = { style =
14, opacity = 1.0 } } })` (eye colour 0–31, head overlays by their appearance names, style 0–254, opacity 0–1; `nil`
clears them, logout clears them; returns false for an invalid value or a player not connected). On a freemode ped the
editor puts them on and holds their sliders on that value (random face and model change included), and every save of
that player puts them back (`appearance save: required features put back`, server, business). Set them again after a
restart of this resource (shared/required_appearance.lua).

Other resources follow the editor on the client: the local events `illenium-appearance:client:customizationStarted` and
`illenium-appearance:client:customizationEnded` (one argument, `saved`: false when the player left without saving), and
`exports['illenium-appearance']:isPlayerCustomizing()`.

Another resource may run the whole character creation itself (identity, face, clothes, tattoos on a local ped, before
the character exists) with these client exports:
- `takeOverCreation()` → `true`: the calling resource holds the creation. While it is started, a new character opens no
  editor here (no starting clothes, no routing bucket) and waits for its appearance; once it stops, the editor comes
  back (also for a new character still waiting). A call from another resource replaces it (`creation owner replaced`).
- `getCreationClothes(sex)` (`'male'` or `'female'`) → the drawables allowed at creation,
  `{ components = { ["<id>"] = { drawable, … } }, props = { ["<id>"] = { drawable, … } } }` (ids as strings, drawables
  sorted; a prop may always be taken off; a part absent keeps the starting clothes), or `nil` when the server declares no
  creation clothes (any piece allowed).
- `getTattoosByName(names)` → `{ [name] = { name, label, zone, collection, hashMale, hashFemale } }` for the names of
  `Config.Tattoos` found (hair fades, `ZONE_HAIR`, left out).
- `finishCreation(appearance)` → boolean, only from that resource while a new character waits: puts the appearance on the
  player's ped (model and tattoos included), saves it as the creation save (free tattoos, creation clothes checked) and
  gives the starting clothing items, like the editor's submit (a second after the save: the server reads their sex from
  the ped it sees). It waits for the model and that second, and up to 5 s for the new character (the owner may hear it
  is active before this resource does): await it from JavaScript. `false` (and a warning) from another resource, with no
  new character waiting or without an appearance.
- `releaseCreation()` → boolean, only from that resource: the new character waiting gets the editor here, when that
  resource made no appearance for it (no scene for its origin, a failed `finishCreation`). Waits for the new character
  like `finishCreation`. `false` (and a warning) from another resource or with no new character waiting.

A server whose own resource runs the shops turns this menu's stores off by type: the replicated convar
`setr hrp_appearance_disabled_shops "clothing,barber,tattoo"` (also `surgeon`; empty, the default, keeps every store).
Their zones, targets, peds and blips are not created; the character editor, outfits and clothing rooms stay
(shared/disabled_shops.lua). That resource tells the server which tattoos it sold, so the next saves keep them:
`exports['illenium-appearance']:allowTattoos(playerId, { { zone = "ZONE_TORSO", name = "<name of shared/tattoos.lua>" } })`
(1 to 50; false and nothing recorded for an unknown tattoo or a player not connected; logged `tattoos allowed`).

The menu's source is [Heritage-RP/hrp-illenium-appearance-ui](https://github.com/Heritage-RP/hrp-illenium-appearance-ui)
(fork of iLLeniumStudios/illenium-appearance-source): build it there (`cd web && npm ci --legacy-peer-deps && npm test &&
npm run build`), copy `web/dist/assets/index.<hash>.js` into `web/dist/assets/` here, delete the old bundle and update
the `<script>` tag of `web/dist/index.html` (keep that file: it holds the themed rules). Lua tests:
`tests/run.sh` (Lua 5.4 in docker, `LUA=lua5.4 tests/run.sh` for a local one).
