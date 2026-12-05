-- Heads of the head blend (PRODUCTION-SERVER#1035): the sliders reach the heads a clothing DLC adds after the game's 46
-- (zombie heads of a peds pack), and never go below the game's 45.
-- Run: tests/run.sh (from the resource folder).

local H = dofile("tests/lua/harness.lua")
local check = H.check

local c = H.newClient(H.newWorld())
local client = c.env.client

local function withHeads(count)
    rawset(c.env, "GetNumberOfPedDrawableVariations", function(_, component) return component == 0 and count or 0 end)
    return client.getHeadBlendSettings(101)
end

local function allParents(settings, max)
    for _, key in ipairs({ "shapeFirst", "shapeSecond", "shapeThird", "skinFirst", "skinSecond", "skinThird" }) do
        local p = settings[key]
        if not (p and p.min == 0 and p.max == max) then return false end
    end
    return true
end

check("the game's heads only: up to 45", allParents(withHeads(46), 45))
check("4 heads of a DLC after them: up to 49", allParents(withHeads(50), 49))
check("never below the game's 45 (ped not loaded yet)", allParents(withHeads(0), 45))
local mixes = withHeads(50)
check("mixes unchanged", mixes.shapeMix.max == 1 and mixes.skinMix.factor == 0.1 and mixes.thirdMix.min == 0)

H.done()
