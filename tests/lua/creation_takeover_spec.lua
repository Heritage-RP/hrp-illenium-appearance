-- Character creation held by another resource (PRODUCTION-SERVER#931, #933): while the resource that called
-- takeOverCreation is started, a new character gets no editor here and waits for that resource's finishCreation, saved
-- like the editor's submit; getCreationClothes and getTattoosByName give it the lists it needs.
-- Run: tests/run.sh (from the resource folder).

local H = dofile("tests/lua/harness.lua")
local check = H.check

local OWNER = "character-selector"

local function sentCount(client, name)
    local n = 0
    for _, sent in ipairs(client.sent) do
        if sent == name then n = n + 1 end
    end
    return n
end

local function warned(client, text)
    for _, record in ipairs(client.logs) do
        if record.level == "warn" and record.msg:find(text, 1, true) then return true end
    end
    return false
end

local function deepEqual(a, b)
    if type(a) ~= type(b) then return false end
    if type(a) ~= "table" then return a == b end
    for k, v in pairs(a) do
        if not deepEqual(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

---A client whose ped clothes are kept in `worn`, the owner resource present in the given state, the character just
---created on the server
local function newCreation(ownerState)
    local world = H.newWorld({ resources = { { name = OWNER, state = ownerState or "started" } } })
    local client = world.connect()
    local C = client.env
    local worn = {}
    C.GetNumberOfPedDrawableVariations = function() return 20 end
    C.GetNumberOfPedPropDrawableVariations = function() return 10 end
    C.GetPedDrawableVariation = function(_, id) return worn[id] or 0 end
    C.GetPedTextureVariation = function() return 0 end
    C.GetPedPropIndex = function(_, id) return worn["p" .. id] or -1 end
    C.GetPedPropTextureIndex = function() return 0 end
    C.SetPedComponentVariation = function(_, id, drawable) worn[id] = drawable end
    C.SetPedPropIndex = function(_, id, drawable) worn["p" .. id] = drawable end
    C.GetInvokingResource = function() return OWNER end
    world.server.trigger("ox:createdCharacter", world.playerId, nil, world.charId)
    return world, client, C
end

---The appearance a player picks: a jacket, trousers, a hat
local function pick(appearance)
    for _, part in ipairs(appearance.components) do
        if part.component_id == 11 then part.drawable, part.texture = 5, 2 end
        if part.component_id == 4 then part.drawable, part.texture = 3, 1 end
    end
    for _, part in ipairs(appearance.props) do
        if part.prop_id == 0 then part.drawable, part.texture = 4, 0 end
    end
    return appearance
end

-- The editor of this resource, for comparison: what its submit sends ----------------------------------------------------
local editorAppearance, editorClothing, editorSaved
do
    local world, client, C = newCreation("stopped")
    check("takeOverCreation from a resource: true", client.exports.takeOverCreation() == true)
    local initial = 0
    local setInitialClothes = C.SetInitialClothes
    C.SetInitialClothes = function(...)
        initial = initial + 1
        return setInitialClothes(...)
    end
    C.InitializeCharacter("Male")
    check("owner stopped: the starting clothes put on", initial == 1)
    check("owner stopped: the editor opens", C.client.isPlayerCustomizing() == true)
    check("owner stopped: the routing bucket asked", sentCount(client, "illenium-appearance:server:ChangeRoutingBucket") == 1)
    client.ui.open()
    pick(client.ui.data)
    editorAppearance = H.deepcopy(client.ui.data)
    local waited = false
    C.Wait = function(ms) if ms == 1000 then waited = true end end
    client.ui.save()
    check("editor: no wait before the starting clothing", not waited)
    check("editor: the appearance saved", sentCount(client, "illenium-appearance:server:saveAppearance") == 1)
    check("editor: the starting clothing asked", sentCount(client, "clothes:GiveFirstClothing") == 1)
    editorClothing = world.server.firstClothing
    editorSaved = world.server.db[world.charId]
    check("editor: the starting lists hold the pieces worn", editorClothing ~= nil
        and deepEqual(editorClothing.components.jacket, { 5, 2 }) and deepEqual(editorClothing.components.pants, { 3, 1 })
        and deepEqual(editorClothing.props.hat, { 4, 0 }) and editorClothing.props.glasses == nil)
    check("editor: no finishCreation after it", client.exports.finishCreation(editorAppearance) == false)
end

-- Held by the owner ----------------------------------------------------------------------------------------------------
do
    local world, client, C = newCreation("started")
    C.Wait = function() end
    check("finishCreation refused before any new character", client.exports.finishCreation(editorAppearance) == false)
    client.exports.takeOverCreation()
    check("finishCreation refused while no new character waits",
        client.exports.finishCreation(editorAppearance) == false and warned(client, "no new character waiting"))

    local initial = 0
    C.SetInitialClothes = function() initial = initial + 1 end
    local submitted = 0
    C.InitializeCharacter("Female", function() submitted = submitted + 1 end)
    check("owner started: no starting clothes", initial == 0)
    check("owner started: no editor", C.client.isPlayerCustomizing() == false)
    check("owner started: no routing bucket", sentCount(client, "illenium-appearance:server:ChangeRoutingBucket") == 0)
    check("owner started: nothing saved yet", #client.sent == 0)

    C.GetInvokingResource = function() return "another-resource" end
    check("finishCreation refused from another resource",
        client.exports.finishCreation(editorAppearance) == false and warned(client, "not the creation owner"))
    C.GetInvokingResource = function() return OWNER end
    check("finishCreation refused with no appearance", client.exports.finishCreation(nil) == false)

    local appearance = H.deepcopy(editorAppearance)
    appearance.model = "mp_f_freemode_01"
    -- Wait(1000): the server reads the sex of the starting clothes from the ped it sees, synced after the model change
    local waitedBetween = false
    C.Wait = function(ms)
        if ms == 1000 and sentCount(client, "illenium-appearance:server:saveAppearance") == 1
            and sentCount(client, "clothes:GiveFirstClothing") == 0 then
            waitedBetween = true
        end
    end
    check("finishCreation accepted from the owner", client.exports.finishCreation(appearance) == true)
    check("the server given time to see the new ped between the save and the starting clothing", waitedBetween)
    check("the appearance put on the player's ped, model included", client.ped.model == H.joaat("mp_f_freemode_01"))
    check("the appearance saved once", sentCount(client, "illenium-appearance:server:saveAppearance") == 1)
    check("the starting clothing asked once", sentCount(client, "clothes:GiveFirstClothing") == 1)
    check("the framework's submit callback run", submitted == 1)
    local clothing = world.server.firstClothing
    check("the starting lists the editor would have sent", clothing ~= nil
        and deepEqual(clothing.props, editorClothing.props) and deepEqual(clothing.components, editorClothing.components))
    local saved = world.server.db[world.charId]
    check("saved as a creation save", saved ~= nil and saved.model == "mp_f_freemode_01"
        and deepEqual(saved.components, editorSaved.components) and deepEqual(saved.props, editorSaved.props))
    check("finishCreation once only", client.exports.finishCreation(appearance) == false)
end

do -- tattoos of the creation put on and saved for free
    local world, client, C = newCreation("started")
    client.exports.takeOverCreation()
    C.InitializeCharacter("Male")
    local tattoo = H.tattoo("ZONE_TORSO", 1)
    local appearance = H.deepcopy(editorAppearance)
    appearance.tattoos = { ZONE_TORSO = { { name = tattoo.name, label = tattoo.label, zone = tattoo.zone,
        collection = tattoo.collection, hashMale = tattoo.hashMale, hashFemale = tattoo.hashFemale, opacity = 0.1 } } }
    check("finishCreation with a tattoo", client.exports.finishCreation(appearance) == true)
    check("the tattoo put on the ped", client.wears(tattoo))
    local saved = world.server.db[world.charId]
    check("the tattoo saved with the creation", saved ~= nil and H.has(saved.tattoos, tattoo))
end

do -- the owner stopped: the editor comes back
    local world, client, C = newCreation("started")
    client.exports.takeOverCreation()
    C.InitializeCharacter("Male")
    check("held: no editor", C.client.isPlayerCustomizing() == false)
    world.resources[1].state = "stopped"
    C.InitializeCharacter("Male")
    check("owner stopped: the next new character gets the editor", C.client.isPlayerCustomizing() == true)
    client.ui.open()
    client.ui.save()
    check("owner stopped: no finishCreation for it", client.exports.finishCreation(editorAppearance) == false)
end

do -- the owner stops with a new character waiting: the editor opens for it
    local world, client, C = newCreation("started")
    client.exports.takeOverCreation()
    C.InitializeCharacter("Male")
    world.resources[1].state = "stopped"
    client.trigger("onClientResourceStop", "some-other-resource")
    check("another resource stopping: still waiting", C.client.isPlayerCustomizing() == false)
    client.trigger("onClientResourceStop", OWNER)
    check("owner stopping: the waiting character gets the editor", C.client.isPlayerCustomizing() == true)
    check("owner stopping: logged", warned(client, "creation owner stopped"))
end

do -- a second resource takes over
    local world, client, C = newCreation("started")
    table.insert(world.resources, { name = "second-selector", state = "started" })
    client.exports.takeOverCreation()
    C.GetInvokingResource = function() return "second-selector" end
    check("a second resource takes over", client.exports.takeOverCreation() == true and warned(client, "creation owner replaced"))
    C.InitializeCharacter("Male")
    check("held by the second resource", C.client.isPlayerCustomizing() == false)
    C.GetInvokingResource = function() return OWNER end
    check("the first owner is refused now", client.exports.finishCreation(editorAppearance) == false)
    C.GetInvokingResource = function() return "second-selector" end
    check("the second owner finishes", client.exports.finishCreation(editorAppearance) == true)
end

do -- the owner's call before the framework's: finishCreation waits for the new character
    local world, client, C = newCreation("started")
    client.exports.takeOverCreation()
    local waits = 0
    C.Wait = function(ms)
        if ms == 50 then
            waits = waits + 1
            if waits == 3 then C.InitializeCharacter("Male") end
        end
    end
    check("finishCreation before InitializeCharacter: accepted once it comes",
        client.exports.finishCreation(editorAppearance) == true and waits == 3)
    check("finishCreation before InitializeCharacter: saved", sentCount(client, "illenium-appearance:server:saveAppearance") == 1)
    waits = 0
    C.Wait = function(ms) if ms == 50 then waits = waits + 1 end end
    check("finishCreation with no new character at all: refused after the wait",
        client.exports.finishCreation(editorAppearance) == false and waits == 100)
end

do -- releaseCreation: no look made by the owner, the editor here
    local world, client, C = newCreation("started")
    client.exports.takeOverCreation()
    C.Wait = function() end
    check("releaseCreation with no new character: false", client.exports.releaseCreation() == false
        and warned(client, "releaseCreation: no new character waiting"))
    local submitted = 0
    C.InitializeCharacter("Female", function() submitted = submitted + 1 end)
    C.GetInvokingResource = function() return "another-resource" end
    check("releaseCreation refused from another resource", client.exports.releaseCreation() == false
        and C.client.isPlayerCustomizing() == false)
    C.GetInvokingResource = function() return OWNER end
    local initial = 0
    local setInitialClothes = C.SetInitialClothes
    C.SetInitialClothes = function(...)
        initial = initial + 1
        return setInitialClothes(...)
    end
    check("releaseCreation from the owner: the editor opens", client.exports.releaseCreation() == true
        and C.client.isPlayerCustomizing() == true)
    check("released: the starting clothes put on and the routing bucket asked", initial == 1
        and sentCount(client, "illenium-appearance:server:ChangeRoutingBucket") == 1)
    check("released: no finishCreation after it", client.exports.finishCreation(editorAppearance) == false)
    client.ui.open()
    client.ui.save()
    check("released: the editor's submit saves and runs the framework's callback",
        sentCount(client, "illenium-appearance:server:saveAppearance") == 1 and submitted == 1)
end

-- Lists ------------------------------------------------------------------------------------------------------------------
do -- tattoos by name
    local world = H.newWorld()
    local client = world.connect()
    local torso = H.tattoo("ZONE_TORSO", 2)
    local hair = H.tattoo("ZONE_HAIR", 1)
    local found = client.exports.getTattoosByName({ torso.name, "NOT_A_TATTOO", hair.name })
    local entry = found[torso.name]
    check("getTattoosByName: a known tattoo with its fields", entry ~= nil and entry.name == torso.name
        and entry.label == torso.label and entry.zone == "ZONE_TORSO" and entry.collection == torso.collection
        and entry.hashMale == torso.hashMale and entry.hashFemale == torso.hashFemale and entry.opacity == nil)
    check("getTattoosByName: an unknown name absent", found.NOT_A_TATTOO == nil)
    check("getTattoosByName: hair fades left out", found[hair.name] == nil)
    local n = 0
    for _ in pairs(found) do n = n + 1 end
    check("getTattoosByName: the names found only", n == 1)
    check("getTattoosByName: no list, nothing", next(client.exports.getTattoosByName(nil)) == nil)
end

do -- creation clothes
    local world = H.newWorld()
    local client = world.connect()
    check("getCreationClothes: nil without a declaration", client.exports.getCreationClothes("male") == nil)

    local LISTS = {
        male = { components = { ["11"] = { 7, 5 }, ["4"] = { 1 } }, props = { ["0"] = { 3 } } },
        female = { components = { ["11"] = { 4 } } },
    }
    world = H.newWorld({
        resources = { { name = "server-config", metadata = { hrp_appearance_creation_clothes = { "clothes.json" } },
            files = { ["clothes.json"] = LISTS } } },
    })
    client = world.connect()
    local male = client.exports.getCreationClothes("male")
    check("getCreationClothes: the male lists, string ids, sorted drawables", male ~= nil
        and deepEqual(male, { components = { ["11"] = { 5, 7 }, ["4"] = { 1 } }, props = { ["0"] = { 3 } } }))
    local female = client.exports.getCreationClothes("female")
    check("getCreationClothes: the female lists", female ~= nil
        and deepEqual(female, { components = { ["11"] = { 4 } }, props = {} }))
    check("getCreationClothes: an invalid sex, nil", client.exports.getCreationClothes("Male") == nil)
end

H.done()
