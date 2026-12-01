local client = client
local reloadSkinTimer = GetGameTimer()

local function LoadPlayerUniform(reset)
    if reset then
        TriggerServerEvent("illenium-appearance:server:syncUniform", nil)
        return
    end
    lib.callback("illenium-appearance:server:getUniform", false, function(uniformData)
        if not uniformData then
            return
        end
        if Config.BossManagedOutfits then
            local result = lib.callback.await("illenium-appearance:server:getManagementOutfits", false, uniformData.type, Framework.GetGender())
            local uniform = nil
            for i = 1, #result, 1 do
                if result[i].name == uniformData.name then
                    uniform = {
                        type = uniformData.type,
                        name = result[i].name,
                        model = result[i].model,
                        components = result[i].components,
                        props = result[i].props,
                        disableSave = true,
                    }
                    break
                end
            end

            if not uniform then
                TriggerServerEvent("illenium-appearance:server:syncUniform", nil) -- Uniform doesn't exist anymore
                return
            end

            TriggerEvent("illenium-appearance:client:changeOutfit", uniform)
        else
            local outfits = Config.Outfits[uniformData.jobName][uniformData.gender]
            local uniform = nil
            for i = 1, #outfits, 1 do
                if outfits[i].name == uniformData.label then
                    uniform = outfits[i]
                    break
                end
            end

            if not uniform then
                TriggerServerEvent("illenium-appearance:server:syncUniform", nil) -- Uniform doesn't exist anymore
                return
            end

            uniform.jobName = uniformData.jobName
            uniform.gender = uniformData.gender

            TriggerEvent("illenium-appearance:client:loadJobOutfit", uniform)
        end
    end)
end

-- Puts back the appearance saved on the server. The clothing shop calls it directly (PRODUCTION-SERVER#327): through
-- /reloadskin's checks (cooldown, vehicle, fall, death, handcuffs) the bought outfit could stay on the ped as well as in
-- the clothing items received.
local function ApplySavedAppearance(resetUniform)
    reloadSkinTimer = GetGameTimer()
    BackupPlayerStats()

    lib.callback("illenium-appearance:server:getAppearance", false, function(appearance)
        if not appearance then
            return
        end
        client.setPlayerAppearance(appearance)
        if Config.PersistUniforms then
            LoadPlayerUniform(resetUniform)
        end
        RestorePlayerStats()
    end)
end

function InitAppearance()
    Framework.UpdatePlayerData()
    lib.callback("illenium-appearance:server:getAppearance", false, function(appearance)
        if not appearance then
            return
        end

        client.setPlayerAppearance(appearance)
        if Config.PersistUniforms then
            LoadPlayerUniform()
        end
    end)
    ResetBlips()
    if Config.BossManagedOutfits then
        Management.AddItems()
    end
    RestorePlayerStats()
end

AddEventHandler("onResourceStart", function(resource)
    if resource == GetCurrentResourceName() then
        InitAppearance()
    end
end)

local function getNewCharacterConfig()
    local config = GetDefaultConfig()
    config.enableExit   = false

    -- Staff who can use /pedmenu keep the ped list (animals, NPC models) at creation
    config.ped          = Config.NewCharacterSections.Ped or lib.callback.await("illenium-appearance:server:canUsePedMenu", false)
    config.headBlend    = Config.NewCharacterSections.HeadBlend
    config.faceFeatures = Config.NewCharacterSections.FaceFeatures
    config.headOverlays = Config.NewCharacterSections.HeadOverlays
    config.components   = Config.NewCharacterSections.Components
    config.props        = Config.NewCharacterSections.Props
    config.tattoos      = not Config.RCoreTattoosCompatibility and Config.NewCharacterSections.Tattoos
    -- Only the simple pieces a server allows, when it declares them (shared/creation_clothes.lua)
    config.creationClothes = CreationClothes.current()

    return config
end

function SetInitialClothes(initial)
    client.setPlayerModel(initial.Model)
    -- Fix for tattoo's appearing when creating a new character
    local ped = cache.ped
    client.setPedTattoos(ped, {})
    client.setPedComponents(ped, initial.Components)
    client.setPedProps(ped, initial.Props)
    client.setPedHair(ped, initial.Hair, {})
    ClearPedDecorations(ped)
end

-- Clothing lists for character creation
local ClotheListPropsStart = {
    ["hat"] = {-99, -99},
    ["glasses"] = {-99, -99},
    ["earrings"] = {-99, -99},
    ["watch"] = {-99, -99},
    ["bracelet"] = {-99, -99},
}

local ClotheListComponentsStart = {
    ["mask"] = {-99, -99},
    ["chain"] = {-99, -99},
    ["undershirt"] = {-99, -99},
    ["jacket"] = {-99, -99},
    ["bodyarmor"] = {-99, -99},
    ["bag"] = {-99, -99},
    ["pants"] = {-99, -99},
    ["shoes"] = {-99, -99},
    ["gloves"] = {-99, -99}, 
}

local function AddToListComponentStart(clothing)
    if clothing.component_id == 1 then
        ClotheListComponentsStart["mask"] = {clothing.drawable, clothing.texture}
    elseif clothing.component_id == 7 then
        ClotheListComponentsStart["chain"] = {clothing.drawable, clothing.texture}
    elseif clothing.component_id == 8 then
        ClotheListComponentsStart["undershirt"] = {clothing.drawable, clothing.texture}
    elseif clothing.component_id == 11 then
        ClotheListComponentsStart["jacket"] = {clothing.drawable, clothing.texture}
    elseif clothing.component_id == 9 then
        ClotheListComponentsStart["bodyarmor"] = {clothing.drawable, clothing.texture}
    elseif clothing.component_id == 5 then
        ClotheListComponentsStart["bag"] = {clothing.drawable, clothing.texture}
    elseif clothing.component_id == 4 then
        ClotheListComponentsStart["pants"] = {clothing.drawable, clothing.texture}
    elseif clothing.component_id == 6 then
        ClotheListComponentsStart["shoes"] = {clothing.drawable, clothing.texture}
    elseif clothing.component_id == 3 then
        ClotheListComponentsStart["gloves"] = {clothing.drawable, clothing.texture}
    end
end

local function AddToListPropsStart(clothing)
    if clothing.prop_id == 0 then
        ClotheListPropsStart["hat"] = {clothing.drawable, clothing.texture}
    elseif clothing.prop_id == 1 then
        ClotheListPropsStart["glasses"] = {clothing.drawable, clothing.texture}
    elseif clothing.prop_id == 2 then
        ClotheListPropsStart["earrings"] = {clothing.drawable, clothing.texture}
    elseif clothing.prop_id == 6 then
        ClotheListPropsStart["watch"] = {clothing.drawable, clothing.texture}
    elseif clothing.prop_id == 7 then
        ClotheListPropsStart["bracelet"] = {clothing.drawable, clothing.texture}
    end
end

-- Callbacks for hrp-item-clothes
lib.callback.register('hrp-item-clothes:GetClothingListProp', function()
    return ClotheListPropsStart
end)

lib.callback.register('hrp-item-clothes:GetClothingListComp', function()
    return ClotheListComponentsStart
end)

-- Names of the starting clothing items (hrp-item-clothes) by component and prop id
local START_COMPONENT_NAMES = { [1] = "mask", [7] = "chain", [8] = "undershirt", [11] = "jacket", [9] = "bodyarmor",
    [5] = "bag", [4] = "pants", [6] = "shoes", [3] = "gloves" }
local START_PROP_NAMES = { [0] = "hat", [1] = "glasses", [2] = "earrings", [6] = "watch", [7] = "bracelet" }

---The starting clothing lists of a new character's appearance: `{ [name] = { drawable, texture } }` of each piece worn
---(drawable ~= -1)
---@param appearance table
---@return table props, table components
local function startingClothes(appearance)
    local props, components = {}, {}
    for _, prop in pairs(type(appearance.props) == "table" and appearance.props or {}) do
        local name = START_PROP_NAMES[prop.prop_id]
        if name and prop.drawable ~= -1 then props[name] = { prop.drawable, prop.texture } end
    end
    for _, comp in pairs(type(appearance.components) == "table" and appearance.components or {}) do
        local name = START_COMPONENT_NAMES[comp.component_id]
        if name and comp.drawable ~= -1 then components[name] = { comp.drawable, comp.texture } end
    end
    return props, components
end

---Saves a new character's appearance and asks for its starting clothing items (the creation editor's submit, and
---finishCreation)
---@param appearance table
---@param modelJustChanged boolean? the ped model was set right before (finishCreation)
local function saveNewCharacter(appearance, modelJustChanged)
    ClotheListPropsStart, ClotheListComponentsStart = startingClothes(appearance)
    -- The character keeps what was picked: save it, and the server equips the matching clothing items in their clothing
    -- slots (PRODUCTION-SERVER#104 — clearSkin() here left every new character naked)
    TriggerServerEvent("illenium-appearance:server:saveAppearance", appearance)
    -- The server reads the sex of the starting clothes from the ped model it sees, which syncs after the model change:
    -- give it time to see the new ped, or it checks the items against the other sex's creation clothes
    if modelJustChanged then Wait(1000) end
    TriggerServerEvent("clothes:GiveFirstClothing", ClotheListPropsStart, ClotheListComponentsStart)
end

-- Character creation held by another resource (PRODUCTION-SERVER#931, #933): a resource that runs the whole creation
-- itself (identity, face, clothes, tattoos on a local ped) calls takeOverCreation; while it is started, a new character
-- gets no editor here and waits for that resource's finishCreation, saved through the same path as the editor.
local creationOwner = nil
---The new character waiting for its appearance: { gender, onSubmit, onCancel }
local pendingCreation = nil

---The resource holding the creation, when it is started
local function heldCreationBy()
    if creationOwner and GetResourceState(creationOwner) == "started" then return creationOwner end
    return nil
end

---The editor of a new character: starting clothes, its own routing bucket, the customization menu
local function openNewCharacterEditor(gender, onSubmit, onCancel)
    SetInitialClothes(Config.InitialPlayerClothes[gender])
    local config = getNewCharacterConfig()
    TriggerServerEvent("illenium-appearance:server:ChangeRoutingBucket")
    client.startPlayerCustomization(function(appearance)
        if (appearance) then
            saveNewCharacter(appearance)
            if onSubmit then
                onSubmit()
            end
        elseif onCancel then
            onCancel()
        end
        Framework.CachePed()
        TriggerServerEvent("illenium-appearance:server:ResetRoutingBucket")
    end, config)
end

function InitializeCharacter(gender, onSubmit, onCancel)
    local owner = heldCreationBy()
    if owner then
        pendingCreation = { gender = gender, onSubmit = onSubmit, onCancel = onCancel }
        HrpLog.business.info("new character: creation held by another resource", { resource = owner })
        return
    end
    pendingCreation = nil
    openNewCharacterEditor(gender, onSubmit, onCancel)
end

-- The resource holding the creation stopped with a new character still waiting: the editor here, as before
AddEventHandler("onClientResourceStop", function(resource)
    if resource ~= creationOwner or not pendingCreation then return end
    local pending = pendingCreation
    pendingCreation = nil
    HrpLog.business.warn("creation owner stopped: new character back to the editor", { resource = resource })
    openNewCharacterEditor(pending.gender, pending.onSubmit, pending.onCancel)
end)

---The owner and the framework both hear that the new character is active, in no set order: the owner's call may come
---first, so it waits for the new character a little (PENDING_WAIT_TRIES × PENDING_WAIT_MS)
local PENDING_WAIT_TRIES, PENDING_WAIT_MS = 100, 50
local function waitPendingCreation()
    for _ = 1, PENDING_WAIT_TRIES do
        if pendingCreation then return pendingCreation end
        Wait(PENDING_WAIT_MS)
    end
    return pendingCreation
end

---Refuses a call that does not come from the resource holding the creation
local function fromCreationOwner(what)
    local resource = GetInvokingResource()
    if not resource or resource ~= creationOwner then
        HrpLog.api.warn(what .. " refused: not the creation owner", { resource = resource, owner = creationOwner })
        return nil
    end
    return resource
end

---Takes over the creation of new characters for the calling resource: while it is started, InitializeCharacter opens no
---editor (no starting clothes, no routing bucket) and the new character waits for finishCreation. A call from another
---resource replaces the owner.
---@return boolean true, false when not called from another resource
local function takeOverCreation()
    local resource = GetInvokingResource()
    if not resource then
        HrpLog.api.warn("takeOverCreation: no calling resource")
        return false
    end
    if creationOwner and creationOwner ~= resource then
        HrpLog.business.warn("creation owner replaced", { previous = creationOwner, resource = resource })
    else
        HrpLog.business.info("creation taken over", { resource = resource })
    end
    creationOwner = resource
    return true
end

---The clothes a new character of one sex may wear, when the server declares creation clothes
---(hrp_appearance_creation_clothes, Config.CreationClothes; shared/creation_clothes.lua)
---@param sex "male"|"female"
---@return table? `{ components = { ["<component id>"] = { drawable, … } }, props = { ["<prop id>"] = { drawable, … } } }`:
---the drawables allowed per part, ids as strings, drawables sorted ascending (any texture; a prop may always be taken off,
---so drawable -1 is not listed; a part absent keeps the starting clothes of Config.InitialPlayerClothes; an empty part
---list may arrive as an empty array); nil when no creation clothes are declared (any piece allowed) or `sex` is invalid
local function getCreationClothes(sex)
    if sex ~= "male" and sex ~= "female" then
        HrpLog.api.warn("getCreationClothes: invalid sex", { sex = tostring(sex), resource = GetInvokingResource() })
        return nil
    end
    local settings = CreationClothes.current()
    if not settings then return nil end
    local result = { components = {}, props = {} }
    for kind, parts in pairs(settings[sex]) do
        for id, allowed in pairs(parts) do
            local list = {}
            for drawable in pairs(allowed) do list[#list + 1] = drawable end
            table.sort(list)
            result[kind][tostring(id)] = list
        end
    end
    return result
end

local TATTOO_FIELDS = { "name", "label", "zone", "collection", "hashMale", "hashFemale" }

---Tattoos of Config.Tattoos by name (hair fades, ZONE_HAIR, left out)
---@param names string[]
---@return table `{ [name] = { name, label, zone, collection, hashMale, hashFemale } }`, the names found only
local function getTattoosByName(names)
    local wanted, result = {}, {}
    for _, name in pairs(type(names) == "table" and names or {}) do
        if type(name) == "string" then wanted[name] = true end
    end
    for zone, tattoos in pairs(Config.Tattoos) do
        if zone ~= "ZONE_HAIR" then
            for _, tattoo in ipairs(tattoos) do
                if wanted[tattoo.name] and not result[tattoo.name] then
                    local copy = {}
                    for _, field in ipairs(TATTOO_FIELDS) do copy[field] = tattoo[field] end
                    result[tattoo.name] = copy
                end
            end
        end
    end
    return result
end

---Ends the creation of the new character waiting for its appearance (only the resource that took the creation over):
---puts the appearance on the player's ped (model and tattoos included), saves it as the creation save and gives the
---starting clothing items, like the editor's submit. Waits for the model to load and the server to see the new
---ped (1 s): await it from another runtime.
---@param appearance table an appearance (getPedAppearance's shape, `model` a model name)
---@return boolean false when called by another resource, no new character waits or `appearance` is not one
local function finishCreation(appearance)
    local resource = fromCreationOwner("finishCreation")
    if not resource then return false end
    if type(appearance) ~= "table" or type(appearance.model) ~= "string" then
        HrpLog.api.warn("finishCreation refused: invalid appearance", { resource = resource })
        return false
    end
    if not waitPendingCreation() then
        HrpLog.api.warn("finishCreation refused: no new character waiting", { resource = resource })
        return false
    end
    local pending = pendingCreation
    pendingCreation = nil
    client.setPlayerAppearance(appearance)
    saveNewCharacter(appearance, true)
    if pending.onSubmit then pending.onSubmit() end
    Framework.CachePed()
    HrpLog.business.info("creation finished by another resource", { resource = resource })
    return true
end

---Gives the new character waiting for its appearance back to the editor here (only the resource that took the creation
---over): when that resource made no look for it (no scene for its origin) or its finishCreation failed. Waits for the
---new character like finishCreation: await it from another runtime.
---@return boolean true when the editor opened, false when called by another resource or no new character waits
local function releaseCreation()
    local resource = fromCreationOwner("releaseCreation")
    if not resource then return false end
    if not waitPendingCreation() then
        HrpLog.api.warn("releaseCreation: no new character waiting", { resource = resource })
        return false
    end
    local pending = pendingCreation
    pendingCreation = nil
    HrpLog.business.info("creation released: new character back to the editor", { resource = resource })
    openNewCharacterEditor(pending.gender, pending.onSubmit, pending.onCancel)
    return true
end

exports("takeOverCreation", takeOverCreation)
exports("getCreationClothes", getCreationClothes)
exports("getTattoosByName", getTattoosByName)
exports("finishCreation", finishCreation)
exports("releaseCreation", releaseCreation)

function OpenShop(config, isPedMenu, shopType)
    config.chargeTattoos = not isPedMenu -- Config.ChargePerTattoo: each tattoo is paid when applied (game/nui.lua)
    lib.callback("illenium-appearance:server:hasMoney", false, function(hasMoney, money)
        if not hasMoney and not isPedMenu then
            lib.notify({
                title = "Cannot Enter Shop",
                description = "Not enough cash. Need $" .. money,
                type = "error",
                position = Config.NotifyOptions.position
            })
            return
        end

        -- Capture current clothing BEFORE entering shop
        local oldProps = {}
        local oldComponents = {}
        
        if shopType == 'clothing' then
            local currentAppearance = client.getPedAppearance(cache.ped)
            if currentAppearance then
                if currentAppearance.props then
                    for _, prop in pairs(currentAppearance.props) do
                        if prop.prop_id == 0 then
                            oldProps["hat"] = {prop.drawable, prop.texture}
                        elseif prop.prop_id == 1 then
                            oldProps["glasses"] = {prop.drawable, prop.texture}
                        elseif prop.prop_id == 2 then
                            oldProps["earrings"] = {prop.drawable, prop.texture}
                        elseif prop.prop_id == 6 then
                            oldProps["watch"] = {prop.drawable, prop.texture}
                        elseif prop.prop_id == 7 then
                            oldProps["bracelet"] = {prop.drawable, prop.texture}
                        end
                    end
                end
                if currentAppearance.components then
                    for _, comp in pairs(currentAppearance.components) do
                        if comp.component_id == 1 then
                            oldComponents["mask"] = {comp.drawable, comp.texture}
                        elseif comp.component_id == 7 then
                            oldComponents["chain"] = {comp.drawable, comp.texture}
                        elseif comp.component_id == 8 then
                            oldComponents["undershirt"] = {comp.drawable, comp.texture}
                        elseif comp.component_id == 11 then
                            oldComponents["jacket"] = {comp.drawable, comp.texture}
                        elseif comp.component_id == 9 then
                            oldComponents["bodyarmor"] = {comp.drawable, comp.texture}
                        elseif comp.component_id == 5 then
                            oldComponents["bag"] = {comp.drawable, comp.texture}
                        elseif comp.component_id == 4 then
                            oldComponents["pants"] = {comp.drawable, comp.texture}
                        elseif comp.component_id == 6 then
                            oldComponents["shoes"] = {comp.drawable, comp.texture}
                        elseif comp.component_id == 3 then
                            oldComponents["gloves"] = {comp.drawable, comp.texture}
                        end
                    end
                end
            end
        end

        client.startPlayerCustomization(function(appearance)
            if appearance then
                if not isPedMenu then
                    -- For clothing shops, capture and give only CHANGED clothing items
                    if shopType == 'clothing' then
                        -- Reset clothing lists for changed items only
                        local changedProps = {}
                        local changedComponents = {}
                        
                        -- Capture new clothing from appearance
                        local newProps = {}
                        local newComponents = {}
                        
                        for k, v in pairs(appearance) do
                            if k == 'props' then
                                for _, prop in pairs(v) do
                                    if prop.prop_id == 0 then
                                        newProps["hat"] = {prop.drawable, prop.texture}
                                    elseif prop.prop_id == 1 then
                                        newProps["glasses"] = {prop.drawable, prop.texture}
                                    elseif prop.prop_id == 2 then
                                        newProps["earrings"] = {prop.drawable, prop.texture}
                                    elseif prop.prop_id == 6 then
                                        newProps["watch"] = {prop.drawable, prop.texture}
                                    elseif prop.prop_id == 7 then
                                        newProps["bracelet"] = {prop.drawable, prop.texture}
                                    end
                                end
                            elseif k == 'components' then
                                for _, comp in pairs(v) do
                                    if comp.component_id == 1 then
                                        newComponents["mask"] = {comp.drawable, comp.texture}
                                    elseif comp.component_id == 7 then
                                        newComponents["chain"] = {comp.drawable, comp.texture}
                                    elseif comp.component_id == 8 then
                                        newComponents["undershirt"] = {comp.drawable, comp.texture}
                                    elseif comp.component_id == 11 then
                                        newComponents["jacket"] = {comp.drawable, comp.texture}
                                    elseif comp.component_id == 9 then
                                        newComponents["bodyarmor"] = {comp.drawable, comp.texture}
                                    elseif comp.component_id == 5 then
                                        newComponents["bag"] = {comp.drawable, comp.texture}
                                    elseif comp.component_id == 4 then
                                        newComponents["pants"] = {comp.drawable, comp.texture}
                                    elseif comp.component_id == 6 then
                                        newComponents["shoes"] = {comp.drawable, comp.texture}
                                    elseif comp.component_id == 3 then
                                        newComponents["gloves"] = {comp.drawable, comp.texture}
                                    end
                                end
                            end
                        end
                        
                        -- Compare and only add changed props (skip if drawable is -1)
                        for name, newVal in pairs(newProps) do
                            local oldVal = oldProps[name]
                            if newVal[1] ~= -1 and (not oldVal or oldVal[1] ~= newVal[1] or oldVal[2] ~= newVal[2]) then
                                changedProps[name] = newVal
                            end
                        end
                        
                        -- Compare and only add changed components (skip if drawable is -1)
                        for name, newVal in pairs(newComponents) do
                            local oldVal = oldComponents[name]
                            if newVal[1] ~= -1 and (not oldVal or oldVal[1] ~= newVal[1] or oldVal[2] ~= newVal[2]) then
                                changedComponents[name] = newVal
                            end
                        end
                        
                        -- Update the global lists with only changed items
                        ClotheListPropsStart = changedProps
                        ClotheListComponentsStart = changedComponents
                    end
                    
                    TriggerServerEvent("illenium-appearance:server:chargeCustomer", shopType)
                    if shopType == 'clothing' then
                        -- The bought pieces come as clothing items: the ped goes back to the saved outfit
                        ApplySavedAppearance()
                    else
                        TriggerServerEvent("illenium-appearance:server:saveAppearance", appearance)
                    end
                else
                    TriggerServerEvent("illenium-appearance:server:saveAppearance", appearance)
                end
            else
                lib.notify({
                    title = _L("cancelled.title"),
                    description = _L("cancelled.description"),
                    type = "inform",
                    position = Config.NotifyOptions.position
                })
            end
            Framework.CachePed()
        end, config)
    end, shopType)
end

local function OpenClothingShop(isPedMenu)
    local config = GetDefaultConfig()
    config.components = true
    config.props = true

    if isPedMenu then
        config.ped = true
        config.headBlend = true
        config.faceFeatures = true
        config.headOverlays = true
        config.tattoos = not Config.RCoreTattoosCompatibility and true
    end
    OpenShop(config, isPedMenu, "clothing")
end

RegisterNetEvent("illenium-appearance:client:openClothingShop", OpenClothingShop)

RegisterNetEvent("illenium-appearance:client:importOutfitCode", function()
    local response = lib.inputDialog(_L("outfits.import.title"), {
        {
            type = "input",
            label = _L("outfits.import.name.label"),
            placeholder = _L("outfits.import.name.placeholder"),
            default = _L("outfits.import.name.default"),
            required = true
        },
        {
            type = "input",
            label = _L("outfits.import.code.label"),
            placeholder = "XXXXXXXXXXXX",
            required = true
        }
    })

    if not response then
        return
    end

    local outfitName = response[1]
    local outfitCode = response[2]
    if outfitCode ~= nil then
        Wait(500)
        lib.callback("illenium-appearance:server:importOutfitCode", false, function(success)
            if success then
                lib.notify({
                    title = _L("outfits.import.success.title"),
                    description = _L("outfits.import.success.description"),
                    type = "success",
                    position = Config.NotifyOptions.position
                })
            else
                lib.notify({
                    title = _L("outfits.import.failure.title"),
                    description = _L("outfits.import.failure.description"),
                    type = "error",
                    position = Config.NotifyOptions.position
                })
            end
        end, outfitName, outfitCode)
    end
end)

RegisterNetEvent("illenium-appearance:client:generateOutfitCode", function(id)
    lib.callback("illenium-appearance:server:generateOutfitCode", false, function(code)
        if not code then
            lib.notify({
                title = _L("outfits.generate.failure.title"),
                description = _L("outfits.generate.failure.description"),
                type = "error",
                position = Config.NotifyOptions.position
            })
            return
        end
        lib.setClipboard(code)
        lib.inputDialog(_L("outfits.generate.success.title"), {
            {
                type = "input",
                label = _L("outfits.generate.success.description"),
                default = code,
                disabled = true
            }
        })
    end, id)
end)

RegisterNetEvent("illenium-appearance:client:saveOutfit", function()
    local response = lib.inputDialog(_L("outfits.save.title"), {
        {
            type = "input",
            label = _L("outfits.save.name.label"),
            placeholder = _L("outfits.save.name.placeholder"),
            required = true
        }
    })

    if not response then
        return
    end

    local outfitName = response[1]
    if outfitName then
        Wait(500)
        lib.callback("illenium-appearance:server:getOutfits", false, function(outfits)
            local outfitExists = false
            for i = 1, #outfits, 1 do
                if outfits[i].name:lower() == outfitName:lower() then
                    outfitExists = true
                    break
                end
            end

            if outfitExists then
                lib.notify({
                    title = _L("outfits.save.failure.title"),
                    description = _L("outfits.save.failure.description"),
                    type = "error",
                    position = Config.NotifyOptions.position
                })
                return
            end

            local pedModel = client.getPedModel(cache.ped)
            local pedComponents = client.getPedComponents(cache.ped)
            local pedProps = client.getPedProps(cache.ped)

            TriggerServerEvent("illenium-appearance:server:saveOutfit", outfitName, pedModel, pedComponents, pedProps)
        end)
    end
end)

RegisterNetEvent('illenium-appearance:client:updateOutfit', function(outfitID)
    if not outfitID then return end

    lib.callback("illenium-appearance:server:getOutfits", false, function(outfits)
        local outfitExists = false
        for i = 1, #outfits, 1 do
            if outfits[i].id == outfitID then
                outfitExists = true
                break
            end
        end

        if not outfitExists then
            lib.notify({
                title = _L("outfits.update.failure.title"),
                description = _L("outfits.update.failure.description"),
                type = "error",
                position = Config.NotifyOptions.position
            })
            return
        end

        local pedModel = client.getPedModel(cache.ped)
        local pedComponents = client.getPedComponents(cache.ped)
        local pedProps = client.getPedProps(cache.ped)

        TriggerServerEvent("illenium-appearance:server:updateOutfit", outfitID, pedModel, pedComponents, pedProps)
    end)
end)

local function RegisterChangeOutfitMenu(id, parent, outfits, mType)
    local changeOutfitMenu = {
        id = id,
        title = _L("outfits.change.title"),
        menu = parent,
        options = {}
    }
    for i = 1, #outfits, 1 do
        changeOutfitMenu.options[#changeOutfitMenu.options + 1] = {
            title = outfits[i].name,
            description = outfits[i].model,
            event = "illenium-appearance:client:changeOutfit",
            args = {
                type = mType,
                name = outfits[i].name,
                model = outfits[i].model,
                components = outfits[i].components,
                props = outfits[i].props,
                disableSave = mType and true or false
            }
        }
    end

    table.sort(changeOutfitMenu.options, function(a, b)
        return a.title < b.title
    end)

    lib.registerContext(changeOutfitMenu)
end

local function RegisterUpdateOutfitMenu(id, parent, outfits)
    local updateOutfitMenu = {
        id = id,
        title = _L("outfits.update.title"),
        menu = parent,
        options = {}
    }
    for i = 1, #outfits, 1 do
        updateOutfitMenu.options[#updateOutfitMenu.options + 1] = {
            title = outfits[i].name,
            description = outfits[i].model,
            event = "illenium-appearance:client:updateOutfit",
            args = outfits[i].id
        }
    end

    table.sort(updateOutfitMenu.options, function(a, b)
        return a.title < b.title
    end)

    lib.registerContext(updateOutfitMenu)
end

local function RegisterGenerateOutfitCodeMenu(id, parent, outfits)
    local generateOutfitCodeMenu = {
        id = id,
        title = _L("outfits.generate.title"),
        menu = parent,
        options = {}
    }
    for i = 1, #outfits, 1 do
        generateOutfitCodeMenu.options[#generateOutfitCodeMenu.options + 1] = {
            title = outfits[i].name,
            description = outfits[i].model,
            event = "illenium-appearance:client:generateOutfitCode",
            args = outfits[i].id
        }
    end

    lib.registerContext(generateOutfitCodeMenu)
end

local function RegisterDeleteOutfitMenu(id, parent, outfits, deleteEvent)
    local deleteOutfitMenu = {
        id = id,
        title = _L("outfits.delete.title"),
        menu = parent,
        options = {}
    }

    table.sort(outfits, function(a, b)
        return a.name < b.name
    end)

    for i = 1, #outfits, 1 do
        deleteOutfitMenu.options[#deleteOutfitMenu.options + 1] = {
            title = string.format(_L("outfits.delete.item.title"), outfits[i].name),
            description = string.format(_L("outfits.delete.item.description"), outfits[i].model, (outfits[i].gender and (" - Gender: " .. outfits[i].gender) or "")),
            event = deleteEvent,
            args = outfits[i].id
        }
    end

    lib.registerContext(deleteOutfitMenu)
end

RegisterNetEvent("illenium-appearance:client:OutfitManagementMenu", function(args)
    local outfits = lib.callback.await("illenium-appearance:server:getManagementOutfits", false, args.type, Framework.GetGender())
    local managementMenuID = "illenium_appearance_outfit_management_menu"
    local changeManagementOutfitMenuID = "illenium_appearance_change_management_outfit_menu"
    local deleteManagementOutfitMenuID = "illenium_appearance_delete_management_outfit_menu"

    RegisterChangeOutfitMenu(changeManagementOutfitMenuID, managementMenuID, outfits, args.type)
    RegisterDeleteOutfitMenu(deleteManagementOutfitMenuID, managementMenuID, outfits, "illenium-appearance:client:DeleteManagementOutfit")
    local managementMenu = {
        id = managementMenuID,
        title = string.format(_L("outfits.manage.title"), args.type),
        options = {
            {
                title = _L("outfits.change.title"),
                description = string.format(_L("outfits.change.description"), args.type),
                menu = changeManagementOutfitMenuID,
            },
            {
                title = _L("outfits.save.menuTitle"),
                description = string.format(_L("outfits.save.menuDescription"), args.type),
                event = "illenium-appearance:client:SaveManagementOutfit",
                args = args.type
            },
            {
                title = _L("outfits.delete.title"),
                description = string.format(_L("outfits.delete.description"), args.type),
                menu = deleteManagementOutfitMenuID,
            }
        }
    }

    Management.AddBackMenuItem(managementMenu, args)

    lib.registerContext(managementMenu)
    lib.showContext(managementMenuID)
end)

RegisterNetEvent("illenium-appearance:client:SaveManagementOutfit", function(mType)
    local outfitData = {
        Type = mType,
        Model = client.getPedModel(cache.ped),
        Components = client.getPedComponents(cache.ped),
        Props = client.getPedProps(cache.ped)
    }

    local rankValues

    if mType == "Job" then
        outfitData.JobName = client.job.name
        rankValues = Framework.GetRankInputValues("job")

    else
        outfitData.JobName = client.gang.name
        rankValues = Framework.GetRankInputValues("gang")
    end

    local dialogResponse = lib.inputDialog(_L("outfits.save.managementTitle"), {
            {
                label = _L("outfits.save.name.label"),
                type = "input",
                required = true
            },
            {
                label = _L("outfits.save.gender.label"),
                type = "select",
                options = {
                    {
                        label = _L("outfits.save.gender.male"), value = "male"
                    },
                    {
                        label = _L("outfits.save.gender.female"), value = "female"
                    }
                },
                default = "male",
            },
            {
                label = _L("outfits.save.rank.label"),
                type = "select",
                options = rankValues,
                default = "0"
            }
        })

    if not dialogResponse then
        return
    end


    outfitData.Name = dialogResponse[1]
    outfitData.Gender = dialogResponse[2]
    outfitData.MinRank = tonumber(dialogResponse[3])

    TriggerServerEvent("illenium-appearance:server:saveManagementOutfit", outfitData)

end)

local function RegisterWorkOutfitsListMenu(id, parent, menuData)
    local menu = {
        id = id,
        menu = parent,
        title = _L("jobOutfits.title"),
        options = {}
    }
    local event = "illenium-appearance:client:loadJobOutfit"
    if Config.BossManagedOutfits then
        event = "illenium-appearance:client:changeOutfit"
    end
    if menuData then
        for _, v in pairs(menuData) do
            menu.options[#menu.options + 1] = {
                title = v.name,
                event = event,
                args = v
            }
        end
    end
    lib.registerContext(menu)
end

function OpenMenu(isPedMenu, menuType, menuData)
    local mainMenuID = "illenium_appearance_main_menu"
    local mainMenu = {
        id = mainMenuID
    }
    local menuItems = {}

    local outfits = lib.callback.await("illenium-appearance:server:getOutfits", false)
    local changeOutfitMenuID = "illenium_appearance_change_outfit_menu"
    local updateOutfitMenuID = "illenium_appearance_update_outfit_menu"
    local deleteOutfitMenuID = "illenium_appearance_delete_outfit_menu"
    local generateOutfitCodeMenuID = "illenium_appearance_generate_outfit_code_menu"

    RegisterChangeOutfitMenu(changeOutfitMenuID, mainMenuID, outfits)
    RegisterUpdateOutfitMenu(updateOutfitMenuID, mainMenuID, outfits)
    RegisterDeleteOutfitMenu(deleteOutfitMenuID, mainMenuID, outfits, "illenium-appearance:client:deleteOutfit")
    RegisterGenerateOutfitCodeMenu(generateOutfitCodeMenuID, mainMenuID, outfits)
    local outfitMenuItems = {
        {
            title = _L("outfits.change.title"),
            description = _L("outfits.change.pDescription"),
            menu = changeOutfitMenuID
        },
        {
            title = _L("outfits.update.title"),
            description = _L("outfits.update.description"),
            menu = updateOutfitMenuID
        },
        {
            title = _L("outfits.save.menuTitle"),
            description = _L("outfits.save.description"),
            event = "illenium-appearance:client:saveOutfit"
        },
        {
            title = _L("outfits.generate.title"),
            description = _L("outfits.generate.description"),
            menu = generateOutfitCodeMenuID
        },
        {
            title = _L("outfits.delete.title"),
            description = _L("outfits.delete.mDescription"),
            menu = deleteOutfitMenuID
        },
        {
            title = _L("outfits.import.menuTitle"),
            description = _L("outfits.import.description"),
            event = "illenium-appearance:client:importOutfitCode"
        }
    }
    if menuType == "default" then
        local header = string.format(_L("clothing.title"), Config.ClothingCost)
        if isPedMenu then
            header = _L("clothing.titleNoPrice")
        end
        mainMenu.title = _L("clothing.options.title")
        menuItems[#menuItems + 1] = {
            title = header,
            description = _L("clothing.options.description"),
            event = "illenium-appearance:client:openClothingShop",
            args = isPedMenu
        }
        for i = 0, #outfitMenuItems, 1 do
            menuItems[#menuItems + 1] = outfitMenuItems[i]
        end
    elseif menuType == "outfit" then
        mainMenu.title = _L("clothing.outfits.title")
        for i = 0, #outfitMenuItems, 1 do
            menuItems[#menuItems + 1] = outfitMenuItems[i]
        end
    elseif menuType == "job-outfit" then
        mainMenu.title = _L("clothing.outfits.title")
        menuItems[#menuItems + 1] = {
            title = _L("clothing.outfits.civilian.title"),
            description = _L("clothing.outfits.civilian.description"),
            event = "illenium-appearance:client:reloadSkin",
            args = true
        }

        local workOutfitsMenuID = "illenium_appearance_work_outfits_menu"
        RegisterWorkOutfitsListMenu(workOutfitsMenuID, mainMenuID, menuData)

        menuItems[#menuItems + 1] = {
            title = _L("jobOutfits.title"),
            description = _L("jobOutfits.description"),
            menu = workOutfitsMenuID
        }
    end
    mainMenu.options = menuItems

    lib.registerContext(mainMenu)
    lib.showContext(mainMenuID)
end

RegisterNetEvent("illenium-appearance:client:openClothingShopMenu", function(isPedMenu)
    if type(isPedMenu) == "table" then
        isPedMenu = false
    end
    OpenMenu(isPedMenu, "default")
end)

RegisterNetEvent("illenium-appearance:client:OpenBarberShop", OpenBarberShop)

RegisterNetEvent("illenium-appearance:client:OpenTattooShop", OpenTattooShop)

RegisterNetEvent("illenium-appearance:client:OpenSurgeonShop", OpenSurgeonShop)

RegisterNetEvent("illenium-appearance:client:changeOutfit", function(data)
    local pedModel = client.getPedModel(cache.ped)
    local appearanceDB
    if pedModel ~= data.model then
        local p = promise.new()
        lib.callback("illenium-appearance:server:getAppearance", false, function(appearance)
            BackupPlayerStats()
            if appearance then
                client.setPlayerAppearance(appearance)
                RestorePlayerStats()
            else
                lib.notify({
                    title = _L("outfits.change.failure.title"),
                    description = _L("outfits.change.failure.description"),
                    type = "error",
                    position = Config.NotifyOptions.position
                })
            end
            p:resolve(appearance)
        end, data.model)
        appearanceDB = Citizen.Await(p)
    else
        appearanceDB = client.getPedAppearance(cache.ped)
    end
    if appearanceDB then
        client.setPedComponents(cache.ped, data.components)
        client.setPedProps(cache.ped, data.props)
        client.setPedHair(cache.ped, appearanceDB.hair, appearanceDB.tattoos)

        if data.disableSave then
            TriggerServerEvent("illenium-appearance:server:syncUniform", {
                type = data.type,
                name = data.name
            }) -- Is a uniform
        else
            local appearance = client.getPedAppearance(cache.ped)
            TriggerServerEvent("illenium-appearance:server:saveAppearance", appearance)
        end
        Framework.CachePed()
    end
end)

RegisterNetEvent("illenium-appearance:client:DeleteManagementOutfit", function(id)
    TriggerServerEvent("illenium-appearance:server:deleteManagementOutfit", id)
    lib.notify({
        title = _L("outfits.delete.management.success.title"),
        description = _L("outfits.delete.management.success.description"),
        type = "success",
        position = Config.NotifyOptions.position
    })
end)

RegisterNetEvent("illenium-appearance:client:deleteOutfit", function(id)
    TriggerServerEvent("illenium-appearance:server:deleteOutfit", id)
    lib.notify({
        title = _L("outfits.delete.success.title"),
        description = _L("outfits.delete.success.description"),
        type = "success",
        position = Config.NotifyOptions.position
    })
end)

RegisterNetEvent("illenium-appearance:client:openJobOutfitsMenu", function(outfitsToShow)
    OpenMenu(nil, "job-outfit", outfitsToShow)
end)

local function InCooldown()
    return (GetGameTimer() - reloadSkinTimer) < Config.ReloadSkinCooldown
end

RegisterNetEvent("illenium-appearance:client:reloadSkin", function(bypassChecks)
    if not bypassChecks and InCooldown() or Framework.CheckPlayerMeta() or cache.vehicle or IsPedFalling(cache.ped) then
        lib.notify({
            title = _L("commands.reloadskin.failure.title"),
            description = _L("commands.reloadskin.failure.description"),
            type = "error",
            position = Config.NotifyOptions.position
        })
        return
    end

    ApplySavedAppearance(bypassChecks)
end)

RegisterNetEvent("illenium-appearance:client:ClearStuckProps", function()
    if InCooldown() or Framework.CheckPlayerMeta() then
        lib.notify({
            title = _L("commands.clearstuckprops.failure.title"),
            description = _L("commands.clearstuckprops.failure.description"),
            type = "error",
            position = Config.NotifyOptions.position
        })
        return
    end

    reloadSkinTimer = GetGameTimer()

    for _, v in pairs(GetGamePool("CObject")) do
      if IsEntityAttachedToEntity(cache.ped, v) then
        SetEntityAsMissionEntity(v, true, true)
        DeleteObject(v)
        DeleteEntity(v)
      end
    end
end)
