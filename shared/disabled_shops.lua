-- Shops of this menu a server turns off because another resource runs its own (PRODUCTION-SERVER#934): the replicated
-- convar `hrp_appearance_disabled_shops` lists store types (`clothing`, `barber`, `tattoo`, `surgeon`) separated by
-- commas. Their zones, targets, peds and blips are not created. Empty (the default): every store, the upstream behaviour.

local DISABLED_SHOPS_CONVAR = "hrp_appearance_disabled_shops"

---@param value string|nil the convar's value
---@return table<string, true> the store types turned off
function DisabledShopTypes(value)
    local types = {}
    for name in string.gmatch(value or "", "[^,%s]+") do
        types[string.lower(name)] = true
    end
    return types
end

---@param stores table[] Config.Stores
---@param disabled table<string, true>
---@return table[] the stores of the types still on, in their order
function KeepEnabledStores(stores, disabled)
    local kept = {}
    for i = 1, #stores do
        if not disabled[stores[i].type] then kept[#kept + 1] = stores[i] end
    end
    return kept
end

Config.Stores = KeepEnabledStores(Config.Stores or {}, DisabledShopTypes(GetConvar(DISABLED_SHOPS_CONVAR, "")))
