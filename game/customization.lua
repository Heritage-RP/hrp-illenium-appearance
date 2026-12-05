local reverseCamera

local function getRgbColors()
    local colors = {
        hair = {},
        makeUp = {}
    }

    for i = 0, GetNumHairColors() - 1 do
        colors.hair[i+1] = {GetPedHairRgbColor(i)}
    end

    for i = 0, GetNumMakeupColors() - 1 do
        colors.makeUp[i+1] = {GetPedMakeupRgbColor(i)}
    end

    return colors
end

local playerAppearance

local function getAppearance()
    if not playerAppearance then
        playerAppearance = client.getPedAppearance(cache.ped)
    end

    return playerAppearance
end
client.getAppearance = getAppearance

-- A tattoo paid in a shop belongs to the player even if the menu is left without saving (PRODUCTION-SERVER#12): it
-- goes into the entry snapshot that the cancel restores, and that snapshot is saved when the menu closes.
local tattooBought = false

local function keepBoughtTattoo(tattoo)
    local appearance = getAppearance()
    local tattoos = {}
    for zone, list in pairs(appearance.tattoos or {}) do
        tattoos[zone] = table.clone(list)
    end

    local zone = tattoos[tattoo.zone] or {}
    for i = 1, #zone do
        if zone[i].name == tattoo.name then return end
    end
    zone[#zone + 1] = tattoo
    tattoos[tattoo.zone] = zone

    appearance.tattoos = tattoos
    tattooBought = true
end
client.keepBoughtTattoo = keepBoughtTattoo

local function addToBlacklist(item, drawable, drawableId, blacklistSettings)
    if drawable == drawableId and item.textures then
        for i = 1, #item.textures do
            blacklistSettings.textures[#blacklistSettings.textures + 1] = item.textures[i]
        end
    end
    if not item.textures or #item.textures == 0 then
        blacklistSettings.drawables[#blacklistSettings.drawables + 1] = drawable
    end
end

local function listContains(items, item)
    for i = 1, #items do
        if items[i] == item then
            return true
        end
    end
    return false
end

local function listContainsAny(items, containedItems)
    for i = 1, #items do
        if listContains(containedItems, items[i]) then
            return true
        end
    end
    return false
end

local function allowedForPlayer(item, allowedAces)
    return (item.jobs and listContains(item.jobs, client.job.name)) or (item.gangs and listContains(item.gangs, client.gang.name)) or (item.aces and listContainsAny(item.aces, allowedAces) or (item.citizenids and listContains(item.citizenids, client.citizenid)))
end

local function filterPedModelsForPlayer(pedConfigs)
    local playerPeds = {}
    local allowedAces = lib.callback.await("illenium-appearance:server:GetPlayerAces", false)

    for i = 1, #pedConfigs do
        local config = pedConfigs[i]
        if (not config.jobs and not config.gangs and not config.aces and not config.citizenids) or allowedForPlayer(config, allowedAces) then
            for j = 1, #config.peds do
                playerPeds[#playerPeds + 1] = config.peds[j]
            end
        end
    end
    return playerPeds
end

local function filterTattoosByGender(tattoos)
    local filtered = {}
    local gender = client.getPedDecorationType()
    for k, v in pairs(tattoos) do
        filtered[k] = {}
        for i = 1, #v do
            local tattoo = v[i]
            if tattoo["hash" .. gender:gsub("^%l", string.upper)] ~= "" then
                filtered[k][#filtered[k] + 1] = tattoo
            end
        end
    end
    return filtered
end

local function filterBlacklistSettings(items, drawableId)
    local blacklistSettings = {
        drawables = {},
        textures = {}
    }

    local allowedAces = lib.callback.await("illenium-appearance:server:GetPlayerAces", false)

    for i = 1, #items do
        local item = items[i]
        if not allowedForPlayer(item, allowedAces) and item.drawables then
            for j = 0, #item.drawables do
                addToBlacklist(item, item.drawables[j], drawableId, blacklistSettings)
            end
        end
    end

    return blacklistSettings
end

local function componentBlacklistMap(gender, componentId)
    local genderSettings = Config.Blacklist[gender].components
    if componentId == 1 then
        return genderSettings.masks
    elseif componentId == 3 then
        return genderSettings.upperBody
    elseif componentId == 4 then
        return genderSettings.lowerBody
    elseif componentId == 5 then
        return genderSettings.bags
    elseif componentId == 6 then
        return genderSettings.shoes
    elseif componentId == 7 then
        return genderSettings.scarfAndChains
    elseif componentId == 8 then
        return genderSettings.shirts
    elseif componentId == 9 then
        return genderSettings.bodyArmor
    elseif componentId == 10 then
        return genderSettings.decals
    elseif componentId == 11 then
        return genderSettings.jackets
    end

    return {}
end

local function propBlacklistMap(gender, propId)
    local genderSettings = Config.Blacklist[gender].props

    if propId == 0 then
        return genderSettings.hats
    elseif propId == 1 then
        return genderSettings.glasses
    elseif propId == 2 then
        return genderSettings.ear
    elseif propId == 6 then
        return genderSettings.watches
    elseif propId == 7 then
        return genderSettings.bracelets
    end

    return {}
end

-- Clothes of the creation editor (shared/creation_clothes.lua): the lists while a new character's editor is open
local creationClothes
-- Features the server imposes on this character (shared/required_appearance.lua), read when the editor opens
local requiredAppearance

---Adds to the editor's blacklist the drawables the creation lists leave out for this part
local function limitToCreationClothes(blacklist, sex, kind, id, min, max)
    local lists = creationClothes and creationClothes[sex]
    local blocked = lists and CreationClothes.blocked(lists, kind, id, min, max)
    if not blocked then return end
    for i = 1, #blocked do blacklist.drawables[#blacklist.drawables + 1] = blocked[i] end
end

local function getComponentSettings(ped, componentId)
    local drawableId = GetPedDrawableVariation(ped, componentId)
    local gender = client.getPedDecorationType()

    local blacklistSettings = {
        drawables = {},
        textures = {}
    }

    if client.isPedFreemodeModel(ped) then
        blacklistSettings = filterBlacklistSettings(componentBlacklistMap(gender, componentId), drawableId)
        limitToCreationClothes(blacklistSettings, gender, "components", componentId, 0,
            GetNumberOfPedDrawableVariations(ped, componentId) - 1)
    end

    return {
        component_id = componentId,
        drawable = {
            min = 0,
            max = GetNumberOfPedDrawableVariations(ped, componentId) - 1
        },
        texture = {
            min = 0,
            max = GetNumberOfPedTextureVariations(ped, componentId, drawableId) - 1
        },
        blacklist = blacklistSettings
    }
end
client.getComponentSettings = getComponentSettings

local function getPropSettings(ped, propId)
    local drawableId = GetPedPropIndex(ped, propId)
    local gender = client.getPedDecorationType()

    local blacklistSettings = {
        drawables = {},
        textures = {}
    }

    if client.isPedFreemodeModel(ped) then
        blacklistSettings = filterBlacklistSettings(propBlacklistMap(gender, propId), drawableId)
        limitToCreationClothes(blacklistSettings, gender, "props", propId, -1,
            GetNumberOfPedPropDrawableVariations(ped, propId) - 1)
    end

    local settings = {
        prop_id = propId,
        drawable = {
            min = -1,
            max = GetNumberOfPedPropDrawableVariations(ped, propId) - 1
        },
        texture = {
            min = -1,
            max = GetNumberOfPedPropTextureVariations(ped, propId, drawableId) - 1
        },
        blacklist = blacklistSettings
    }
    return settings
end
client.getPropSettings = getPropSettings

local function getHairSettings(ped)
    local colors = getRgbColors()
    local gender = client.getPedDecorationType()
    local blacklistSettings = {
        drawables = {},
        textures = {}
    }

    if client.isPedFreemodeModel(ped) then
        blacklistSettings = filterBlacklistSettings(Config.Blacklist[gender].hair, GetPedDrawableVariation(ped, 2))
    end

    local settings = {
        style = {
            min = 0,
            max = GetNumberOfPedDrawableVariations(ped, 2) - 1
        },
        color = {
            items = colors.hair
        },
        highlight = {
            items = colors.hair
        },
        texture = {
            min = 0,
            max = GetNumberOfPedTextureVariations(ped, 2, GetPedDrawableVariation(ped, 2)) - 1
        },
        blacklist = blacklistSettings
    }

    return settings
end
client.getHairSettings = getHairSettings

-- Heads of the head blend: the game's 46 (0-45), and the heads a clothing DLC adds to the head component after them
-- (component 0 drawables 46 and up): the slider goes up to the last head the ped has.
local GAME_HEADS_MAX = 45
local function getHeadBlendSettings(ped)
    local headMax = math.max(GAME_HEADS_MAX, GetNumberOfPedDrawableVariations(ped, 0) - 1)
    local function parent() return { min = 0, max = headMax } end
    local function mix() return { min = 0, max = 1, factor = 0.1 } end
    return {
        shapeFirst = parent(),
        shapeSecond = parent(),
        shapeThird = parent(),
        skinFirst = parent(),
        skinSecond = parent(),
        skinThird = parent(),
        shapeMix = mix(),
        skinMix = mix(),
        thirdMix = mix(),
    }
end
client.getHeadBlendSettings = getHeadBlendSettings

local function getAppearanceSettings()
    local ped = {
        model = {
            -- With the models declared by the started resources (game/declared_peds.lua)
            items = filterPedModelsForPlayer(DeclaredPeds.withDeclared(Config.Peds.pedConfig))
        }
    }

    local tattoos = {
        items = filterTattoosByGender(Config.Tattoos),
        opacity = {
            min = 0.1,
            max = 1,
            factor = 0.1,
        }
    }

    local components = {}
    for i = 1, #constants.PED_COMPONENTS_IDS do
        components[i] = getComponentSettings(cache.ped, constants.PED_COMPONENTS_IDS[i])
    end

    local props = {}
    for i = 1, #constants.PED_PROPS_IDS do
        props[i] = getPropSettings(cache.ped, constants.PED_PROPS_IDS[i])
    end

    local headBlend = getHeadBlendSettings(cache.ped)

    local size = #constants.FACE_FEATURES
    local faceFeatures = table.create(0, size)
    for i = 1, size do
        local feature = constants.FACE_FEATURES[i]
        faceFeatures[feature] = { min = -1, max = 1, factor = 0.1}
    end

    local colors = getRgbColors()

    local colorMap = {
        beard = colors.hair,
        eyebrows = colors.hair,
        chestHair = colors.hair,
        makeUp = colors.makeUp,
        blush = colors.makeUp,
        lipstick = colors.makeUp,
    }

    size = #constants.HEAD_OVERLAYS
    local headOverlays = table.create(0, size)

    for i = 1, size do
        local overlay = constants.HEAD_OVERLAYS[i]
        local settings = {
            style = {
                min = 0,
                max = GetPedHeadOverlayNum(i - 1) - 1
            },
            opacity = {
                min = 0,
                max = 1,
                factor = 0.1,
            }
        }

        if colorMap[overlay] then
            settings.color = {
                items = colorMap[overlay]
            }
        end

        headOverlays[overlay] = settings
    end

    local eyeColor = {
        min = 0,
        max = 30
    }

    local settings = {
        ped = ped,
        components = components,
        props = props,
        headBlend = headBlend,
        faceFeatures = faceFeatures,
        headOverlays = headOverlays,
        hair = getHairSettings(cache.ped),
        eyeColor = eyeColor,
        tattoos = tattoos
    }
    if client.isPedFreemodeModel(cache.ped) then RequiredAppearance.lockSettings(settings, requiredAppearance) end
    return settings
end
client.getAppearanceSettings = getAppearanceSettings

local config
function client.getConfig() return config end

-- Random outfit (Heritage-RP/PRODUCTION-SERVER#14)
local COMPONENT_CONFIG_KEYS = {
    [1] = "masks", [3] = "upperBody", [4] = "lowerBody", [5] = "bags", [6] = "shoes",
    [7] = "scarfAndChains", [8] = "shirts", [9] = "bodyArmor", [10] = "decals", [11] = "jackets"
}
local PROP_CONFIG_KEYS = { [0] = "hats", [1] = "glasses", [2] = "ear", [6] = "watches", [7] = "bracelets" }
local RANDOM_PICK_TRIES = 20

-- Random value in [min, max] that isn't blacklisted; `fallback` when every try hits the blacklist
local function randomAllowed(min, max, blacklist, fallback)
    if max < min then return fallback end

    local blocked = {}
    for i = 1, #blacklist do blocked[blacklist[i]] = true end

    for _ = 1, RANDOM_PICK_TRIES do
        local value = math.random(min, max)
        if not blocked[value] then return value end
    end

    return fallback
end

local function randomizeComponent(ped, componentId)
    local settings = getComponentSettings(ped, componentId)
    local current = GetPedDrawableVariation(ped, componentId)
    local drawable = randomAllowed(settings.drawable.min, settings.drawable.max, settings.blacklist.drawables, current)
    client.setPedComponent(ped, { component_id = componentId, drawable = drawable, texture = 0 })

    -- Texture range and blacklist depend on the drawable just set
    settings = getComponentSettings(ped, componentId)
    local texture = randomAllowed(settings.texture.min, settings.texture.max, settings.blacklist.textures, 0)
    client.setPedComponent(ped, { component_id = componentId, drawable = drawable, texture = texture })
end

local function randomizeProp(ped, propId)
    if math.random() >= Config.RandomOutfit.PropChance then
        client.setPedProp(ped, { prop_id = propId, drawable = -1, texture = -1 })
        return
    end

    local settings = getPropSettings(ped, propId)
    local drawable = randomAllowed(0, settings.drawable.max, settings.blacklist.drawables, -1)
    if drawable == -1 then
        client.setPedProp(ped, { prop_id = propId, drawable = -1, texture = -1 })
        return
    end
    client.setPedProp(ped, { prop_id = propId, drawable = drawable, texture = 0 })

    settings = getPropSettings(ped, propId)
    local texture = randomAllowed(0, settings.texture.max, settings.blacklist.textures, 0)
    client.setPedProp(ped, { prop_id = propId, drawable = drawable, texture = texture })
end

--- Puts a random outfit on the ped: only the clothing sections open in the current menu, blacklist respected
function client.randomizeOutfit(ped)
    if not config then return end

    if config.components then
        for _, componentId in ipairs(Config.RandomOutfit.Components) do
            local key = COMPONENT_CONFIG_KEYS[componentId]
            local trackerLocked = componentId == 7 and config.hasTracker
            if key and config.componentConfig[key] and not trackerLocked then
                randomizeComponent(ped, componentId)
            end
        end
    end

    if config.props then
        for _, propId in ipairs(Config.RandomOutfit.Props) do
            local key = PROP_CONFIG_KEYS[propId]
            if key and config.propConfig[key] then
                randomizeProp(ped, propId)
            end
        end
    end
end

--- Puts a random face on a freemode ped (game/random_face.lua): only the sections open in the current menu (parents,
--- face features, then hair, eyebrows, beard and eyes with the head overlays), hair blacklist respected
function client.randomizeFace(ped)
    if not config or not client.isPedFreemodeModel(ped) then return end
    local settings = RandomFace.current()
    local lists = settings and settings[client.getPedDecorationType()]
    if not lists then return end

    local hairAllowed
    if config.headOverlays then
        local hair = getHairSettings(ped)
        local blocked = {}
        for _, style in ipairs(hair.blacklist.drawables) do blocked[style] = true end
        hairAllowed = function(style) return style <= hair.style.max and not blocked[style] end
    end
    local face = RandomFace.roll(lists, settings.FeatureRange, constants.FACE_FEATURES, math.random, hairAllowed)

    if config.headBlend then client.setPedHeadBlend(ped, face.headBlend) end
    if config.faceFeatures then client.setPedFaceFeatures(ped, face.faceFeatures) end
    if config.headOverlays then
        if face.hair then client.setPedHair(ped, face.hair) end
        local overlays = client.getPedAppearance(ped).headOverlays
        overlays.eyebrows = face.eyebrows
        overlays.beard = face.beard
        client.setPedHeadOverlays(ped, overlays)
        client.setPedEyeColor(ped, face.eyeColor)
    end
    client.applyRequiredAppearance(ped)
    HrpLog.business.info("random face drawn", {
        headBlend = config.headBlend == true, faceFeatures = config.faceFeatures == true,
        headOverlays = config.headOverlays == true,
    })
end

local isCameraInterpolating
local currentCamera
local cameraHandle
local function setCamera(key)
    if not isCameraInterpolating then
        if key ~= "current" then
            currentCamera = key
        end

        local coords, point = table.unpack(constants.CAMERAS[currentCamera])
        local reverseFactor = reverseCamera and -1 or 1

        if cameraHandle then
            local camCoords = GetOffsetFromEntityInWorldCoords(cache.ped, coords.x * reverseFactor, coords.y * reverseFactor, coords.z * reverseFactor)
            local camPoint = GetOffsetFromEntityInWorldCoords(cache.ped, point.x, point.y, point.z)
            local tmpCamera = CreateCameraWithParams("DEFAULT_SCRIPTED_CAMERA", camCoords.x, camCoords.y, camCoords.z, 0.0, 0.0, 0.0, 49.0, false, 0)

            PointCamAtCoord(tmpCamera, camPoint.x, camPoint.y, camPoint.z)
            SetCamActiveWithInterp(tmpCamera, cameraHandle, 1000, 1, 1)

            isCameraInterpolating = true

            CreateThread(function()
                repeat Wait(500)
                until not IsCamInterpolating(cameraHandle) and IsCamActive(tmpCamera)
                DestroyCam(cameraHandle, false)
                cameraHandle = tmpCamera
                isCameraInterpolating = false
            end)
        else
            local camCoords = GetOffsetFromEntityInWorldCoords(cache.ped, coords.x, coords.y, coords.z)
            local camPoint = GetOffsetFromEntityInWorldCoords(cache.ped, point.x, point.y, point.z)
            cameraHandle = CreateCameraWithParams("DEFAULT_SCRIPTED_CAMERA", camCoords.x, camCoords.y, camCoords.z, 0.0, 0.0, 0.0, 49.0, false, 0)

            PointCamAtCoord(cameraHandle, camPoint.x, camPoint.y, camPoint.z)
            SetCamActive(cameraHandle, true)
        end
    end
end
client.setCamera = setCamera

function client.rotateCamera(direction)
    if not isCameraInterpolating then
        local coords, point = table.unpack(constants.CAMERAS[currentCamera])
        local offset = constants.OFFSETS[currentCamera]
        local sideFactor = direction == "left" and 1 or -1
        local reverseFactor = reverseCamera and -1 or 1

        local camCoords = GetOffsetFromEntityInWorldCoords(
            cache.ped,
            (coords.x + offset.x) * sideFactor * reverseFactor,
            (coords.y + offset.y) * reverseFactor,
            coords.z
        )

        local camPoint = GetOffsetFromEntityInWorldCoords(cache.ped, point.x, point.y, point.z)
        local tmpCamera = CreateCameraWithParams("DEFAULT_SCRIPTED_CAMERA", camCoords.x, camCoords.y, camCoords.z, 0.0, 0.0, 0.0, 49.0, false, 0)

        PointCamAtCoord(tmpCamera, camPoint.x, camPoint.y, camPoint.z)
        SetCamActiveWithInterp(tmpCamera, cameraHandle, 1000, 1, 1)

        isCameraInterpolating = true

        CreateThread(function()
            repeat Wait(500)
            until not IsCamInterpolating(cameraHandle) and IsCamActive(tmpCamera)
            DestroyCam(cameraHandle, false)
            cameraHandle = tmpCamera
            isCameraInterpolating = false
        end)
    end
end

local playerCoords
local function pedTurn(ped, angle)
    reverseCamera = not reverseCamera
    local sequenceTaskId = OpenSequenceTask()
    if sequenceTaskId then
        TaskGoStraightToCoord(0, playerCoords.x, playerCoords.y, playerCoords.z, 8.0, -1, GetEntityHeading(ped) - angle, 0.1)
        TaskStandStill(0, -1)
        CloseSequenceTask(sequenceTaskId)
        ClearPedTasks(ped)
        TaskPerformSequence(ped, sequenceTaskId)
        ClearSequenceTask(sequenceTaskId)
    end
end
client.pedTurn = pedTurn

local function wearClothes(data, typeClothes)
    local dataClothes = constants.DATA_CLOTHES[typeClothes]
    local animationsOn = dataClothes.animations.on
    local components = dataClothes.components[client.getPedDecorationType()]
    local appliedComponents = data.components
    local props = dataClothes.props[client.getPedDecorationType()]
    local appliedProps = data.props

    RequestAnimDict(animationsOn.dict)
    while not HasAnimDictLoaded(animationsOn.dict) do
        Wait(0)
    end

    for i = 1, #components do
        local componentId = components[i][1]
        for j = 1, #appliedComponents do
            local applied = appliedComponents[j]
            if applied.component_id == componentId then
                SetPedComponentVariation(cache.ped, componentId, applied.drawable, applied.texture, 2)
            end
        end
    end

    for i = 1, #props do
        local propId = props[i][1]
        for j = 1, #appliedProps do
            local applied = appliedProps[j]
            if applied.prop_id == propId then
                SetPedPropIndex(cache.ped, propId, applied.drawable, applied.texture, true)
            end
        end
    end

    TaskPlayAnim(cache.ped, animationsOn.dict, animationsOn.anim, 3.0, 3.0, animationsOn.duration, animationsOn.move, 0, false, false, false)
end
client.wearClothes = wearClothes

local function removeClothes(typeClothes)
    local dataClothes = constants.DATA_CLOTHES[typeClothes]
    local animationsOff = dataClothes.animations.off
    local components = dataClothes.components[client.getPedDecorationType()]
    local props = dataClothes.props[client.getPedDecorationType()]

    RequestAnimDict(animationsOff.dict)
    while not HasAnimDictLoaded(animationsOff.dict) do
        Wait(0)
    end

    for i = 1, #components do
        local component = components[i]
        SetPedComponentVariation(cache.ped, component[1], component[2], 0, 2)
    end

    for i = 1, #props do
        ClearPedProp(cache.ped, props[i][1])
    end

    TaskPlayAnim(cache.ped, animationsOff.dict, animationsOff.anim, 3.0, 3.0, animationsOff.duration, animationsOff.move, 0, false, false, false)
end
client.removeClothes = removeClothes

local playerHeading
function client.getHeading() return playerHeading end

local callback
-- Whether the editor is open: other resources follow it through the local events below (a scene light, a HUD to hide)
local customizing = false

function client.isPlayerCustomizing() return customizing end

---Puts the features the server imposes on a freemode ped (head overlays, eye colour)
function client.applyRequiredAppearance(ped)
    if not requiredAppearance or not client.isPedFreemodeModel(ped) then return end
    local appearance = client.getPedAppearance(ped)
    if RequiredAppearance.apply(appearance, requiredAppearance) == 0 then return end
    client.setPedHeadOverlays(ped, appearance.headOverlays)
    client.setPedEyeColor(ped, appearance.eyeColor)
end

---What the menu sends, held on the imposed features
function client.requiredHeadOverlays(headOverlays)
    RequiredAppearance.apply({ headOverlays = headOverlays }, requiredAppearance)
    return headOverlays
end

function client.requiredEyeColor(eyeColor)
    return requiredAppearance and requiredAppearance.eyeColor or eyeColor
end

---The features the server imposes on this character (nil: none, or no answer)
local function fetchRequiredAppearance()
    local ok, required = pcall(lib.callback.await, "illenium-appearance:server:getRequiredAppearance", false)
    return ok and RequiredAppearance.settings(required) or nil
end

---Creation editor limited to a server's simple pieces (conf.creationClothes, shared/creation_clothes.lua): the parts
---the lists leave out lose their section (they keep the starting clothes), a listed part worn outside its list takes
---its first allowed piece
local function startCreationClothes(conf)
    creationClothes = conf and conf.creationClothes or nil
    local ped = cache.ped
    local lists = creationClothes and client.isPedFreemodeModel(ped) and creationClothes[client.getPedDecorationType()]
    if not lists then return end
    for id, key in pairs(COMPONENT_CONFIG_KEYS) do
        if not lists.components[id] then conf.componentConfig[key] = false end
    end
    for id, key in pairs(PROP_CONFIG_KEYS) do
        if not lists.props[id] then conf.propConfig[key] = false end
    end
    for id in pairs(lists.components) do
        local drawable, texture = CreationClothes.replacement(lists, "components", id, GetPedDrawableVariation(ped, id))
        if drawable then client.setPedComponent(ped, { component_id = id, drawable = drawable, texture = texture }) end
    end
    for id in pairs(lists.props) do
        local drawable, texture = CreationClothes.replacement(lists, "props", id, GetPedPropIndex(ped, id))
        if drawable then client.setPedProp(ped, { prop_id = id, drawable = drawable, texture = texture }) end
    end
    local parts = 0
    for _ in pairs(lists.components) do parts += 1 end
    for _ in pairs(lists.props) do parts += 1 end
    HrpLog.business.info("creation clothes limited", { parts = parts })
end

function client.startPlayerCustomization(cb, conf)
    repeat Wait(0) until IsScreenFadedIn() and not IsPlayerTeleportActive() and not IsPlayerSwitchInProgress()

    startCreationClothes(conf)

    -- Before the entry snapshot: the menu starts from the imposed features
    requiredAppearance = fetchRequiredAppearance()
    if requiredAppearance then
        client.applyRequiredAppearance(cache.ped)
        HrpLog.business.info("required appearance held", { freemode = client.isPedFreemodeModel(cache.ped) })
    end
    playerAppearance = client.getPedAppearance(cache.ped)
    tattooBought = false
    playerCoords = GetEntityCoords(cache.ped, true)
    playerHeading = GetEntityHeading(cache.ped)

    BackupPlayerStats()

    callback = cb
    config = conf
    reverseCamera = false
    isCameraInterpolating = false

    setCamera("default")
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(false)
    RenderScriptCams(true, false, 0, true, true)
    SetEntityInvincible(cache.ped, Config.InvincibleDuringCustomization)
    TaskStandStill(cache.ped, -1)

    if Config.HideRadar then DisplayRadar(false) end

    SendNuiMessage(json.encode({
        type = "appearance_display",
        payload = {
            asynchronous = Config.AsynchronousLoading
        }
    }))

    customizing = true
    TriggerEvent("illenium-appearance:client:customizationStarted")
end

function client.exitPlayerCustomization(appearance)
    RenderScriptCams(false, false, 0, true, true)
    DestroyCam(cameraHandle, false)
    SetNuiFocus(false, false)

    if Config.HideRadar then DisplayRadar(true) end

    ClearPedTasksImmediately(cache.ped)
    SetEntityInvincible(cache.ped, false)

    SendNuiMessage(json.encode({
        type = "appearance_hide",
        payload = {}
    }))

    if not appearance then
        client.setPlayerAppearance(getAppearance())
        if tattooBought then
            TriggerServerEvent("illenium-appearance:server:saveAppearance", getAppearance())
        end
    else
        client.setPedTattoos(cache.ped, appearance.tattoos)
    end

    RestorePlayerStats()

    -- Before the callback: it may open the next step (a new character's spawn) or the editor again
    customizing = false
    TriggerEvent("illenium-appearance:client:customizationEnded", appearance ~= nil)

    if callback then
        callback(appearance)
    end

    callback = nil
    config = nil
    creationClothes = nil
    requiredAppearance = nil
    playerAppearance = nil
    tattooBought = false
    playerCoords = nil
    cameraHandle = nil
    currentCamera = nil
    reverseCamera = nil
    isCameraInterpolating = nil

end

AddEventHandler("onResourceStop", function(resource)
    if resource == GetCurrentResourceName() then
        SetNuiFocus(false, false)
        SetNuiFocusKeepInput(false)
    end
end)

exports("startPlayerCustomization", client.startPlayerCustomization)
exports("isPlayerCustomizing", client.isPlayerCustomizing)
