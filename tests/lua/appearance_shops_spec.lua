-- Shops run by another resource (PRODUCTION-SERVER#934, #936): the convar hrp_appearance_disabled_shops turns this
-- menu's stores off by type, and the server export allowTattoos lets the saves keep the tattoos that resource sold.
-- Run: tests/run.sh (from the resource folder).

local H = dofile("tests/lua/harness.lua")
local check = H.check

local function countTypes(stores)
    local counts = {}
    for _, store in ipairs(stores) do counts[store.type] = (counts[store.type] or 0) + 1 end
    return counts
end

do -- default: every store, the upstream behaviour
    local world = H.newWorld()
    local client = world.connect()
    local counts = countTypes(client.env.Config.Stores)
    check("default: clothing stores kept", (counts.clothing or 0) > 0)
    check("default: barber, tattoo and surgeon kept", (counts.barber or 0) > 0 and (counts.tattoo or 0) > 0
        and (counts.surgeon or 0) > 0)
end

do -- three types turned off on the client and the server
    local world = H.newWorld({ convars = { hrp_appearance_disabled_shops = "clothing, Barber,tattoo" } })
    local client = world.connect()
    local counts = countTypes(client.env.Config.Stores)
    check("off: no clothing, barber or tattoo store on the client", counts.clothing == nil and counts.barber == nil
        and counts.tattoo == nil)
    check("off: the surgeon stays", (counts.surgeon or 0) > 0)
    check("off: the same list on the server", countTypes(world.server.env.Config.Stores).clothing == nil)
end

do -- the parser
    local env = H.newWorld().server.env
    local disabled = env.DisabledShopTypes(" tattoo,,barber ")
    check("parser: names trimmed, empty items skipped", disabled.tattoo and disabled.barber and not disabled[""])
    check("parser: nothing for an empty value", next(env.DisabledShopTypes("")) == nil)
end

do -- allowTattoos: what another resource sold is kept by the next save
    local world = H.newWorld()
    local S = world.server.env
    S.GetPlayerName = function() return "player" end
    local allow = world.server.exports.allowTattoos
    local A = H.tattoo("ZONE_TORSO", 1)
    local B = H.tattoo("ZONE_HEAD", 1)
    local function save(tattoos)
        world.server.emit("illenium-appearance:server:saveAppearance", { model = "mp_m_freemode_01", tattoos = tattoos })
        return world.server.db[world.charId]
    end

    check("export: declared", type(allow) == "function")
    local saved = save({ ZONE_TORSO = { A } })
    check("save: a tattoo nobody sold is dropped", saved and not H.has(saved.tattoos, A))

    check("export: an unknown tattoo refuses the whole list", allow(world.playerId, {
        { zone = A.zone, name = A.name }, { zone = "ZONE_TORSO", name = "NOPE" },
    }) == false)
    saved = save({ ZONE_TORSO = { A } })
    check("export: nothing recorded after a refusal", not H.has(saved.tattoos, A))

    check("export: an empty list refused", allow(world.playerId, {}) == false)
    S.GetPlayerName = function() return nil end
    check("export: a player not connected refused", allow(world.playerId, { { zone = A.zone, name = A.name } }) == false)
    S.GetPlayerName = function() return "player" end

    check("export: allowed", allow(world.playerId, { { zone = A.zone, name = A.name }, { zone = B.zone, name = B.name } }))
    saved = save({ ZONE_TORSO = { A }, ZONE_HEAD = { B } })
    check("save: both sold tattoos kept", H.has(saved.tattoos, A) and H.has(saved.tattoos, B))
    saved = save({ ZONE_HEAD = { B } })
    check("save: a tattoo removed is gone", not H.has(saved.tattoos, A) and H.has(saved.tattoos, B))
end

H.done()
