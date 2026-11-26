-- Initialize ShowLoots SavedVariables only when missing so cached DB persists across logins
if type(PfExtend_Database["ShowLoots"]) ~= "table" then
    PfExtend_Database["ShowLoots"] = {}
end
if type(PfExtend_Database["ShowLoots"]["LootData"]) ~= "table" then
    PfExtend_Database["ShowLoots"]["LootData"] = {}
end
if type(PfExtend_Database["ShowLoots"]["itemQualityData"]) ~= "table" then
    PfExtend_Database["ShowLoots"]["itemQualityData"] = {}
end
if PfExtend_Database["ShowLoots"]["updated"] == nil then
    PfExtend_Database["ShowLoots"]["updated"] = false
end

PFEXShowLoots = {
    LootListShown = {},
    focus_name = nil,
    isBrowse = false,
    closeTime = 0,
}

local isShown = true
local compat = pfExtendCompat

local function BuildLootListForUnitID(db, unitId)
    if not unitId or not db or not db["U"] or type(db["U"][unitId]) ~= "table" then
        return nil
    end
    local ret = {}
    local lootList = db["U"][unitId]
    local sortLootList = table.shallowCopy(lootList)
    for itemid, chance in pairs(sortLootList) do
        if pfBrowser_fav and pfBrowser_fav["items"] and pfBrowser_fav["items"][itemid] then
            sortLootList[itemid] = chance + 100
        end
    end

    for _, v in ipairs(PfExtend_Global.sortKeyValueTable(sortLootList, "value", true)) do
        local chanceVal = v.value
        if chanceVal > 100 then
            chanceVal = chanceVal - 100
        end
        local r, g, b = pfMap.tooltip:GetColor(tonumber(chanceVal) or 0, 100)
        table.insert(ret, { v.key, chanceVal, r, g, b })
    end
    return ret
end

PFEXShowLoots.UpdateDatabase = function()
    if pfDB == nil or not pfDB["items"] or pfDB["items"]["data"] == nil then
        DEFAULT_CHAT_FRAME:AddMessage("|cFFFF8080" .. pfExtend_Loc["Update_Error_Hint"])
        return false
    end
    local db = { U = {}, O = {} }
    local reflootData = pfDB["refloot"] and pfDB["refloot"]["data"]
    for itemId, itemData in pairs(pfDB["items"]["data"]) do
        if type(itemData) == "table" then
            for lootType, LootData in pairs(itemData) do
                if type(LootData) == "table" then
                    for from, probability in pairs(LootData) do
                        if type(probability) == "number" and probability > 0 then
                            if lootType == "U" or lootType == "O" then
                                if db[lootType] == nil then db[lootType] = {} end
                                if db[lootType][from] == nil then db[lootType][from] = {} end
                                db[lootType][from][itemId] = probability
                            elseif lootType == "R" and reflootData and type(reflootData[from]) == "table" then
                                for refLootType, refLootData in pairs(reflootData[from]) do
                                    if type(refLootData) == "table" then
                                        for refFrom in pairs(refLootData) do
                                            if db[refLootType] == nil then db[refLootType] = {} end
                                            if db[refLootType][refFrom] == nil then db[refLootType][refFrom] = {} end
                                            db[refLootType][refFrom][itemId] = probability
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    PfExtend_Database["ShowLoots"]["LootData"] = db
    PfExtend_Database["ShowLoots"]["updated"] = true
    DEFAULT_CHAT_FRAME:AddMessage("|cFFFF8080" .. pfExtend_Loc["Update_Success_Hint"])
    return true
end

-- Resolve loot list for any NPC unit token ("mouseover", "target", etc.)
PFEXShowLoots.GetLootForUnit = function(unit)
    local db = PfExtend_Database["ShowLoots"] and PfExtend_Database["ShowLoots"]["LootData"]
    if not db or not db["U"] then return {}, nil end

    local unitName = UnitName(unit)
    if not unitName then
        local ttLine = getglobal("GameTooltipTextLeft1")
        unitName = ttLine and ttLine:GetText()
    end
    if not unitName or unitName == "" then return {}, nil end
    unitName = string.gsub(unitName, "|c%x%x%x%x%x%x%x%x", "")
    unitName = string.gsub(unitName, "|r", "")

    -- Fast & exact path: creature NPC entry ID from Nampower/SuperWoW/ClassicAPI GUID
    -- Works inside dungeons/raids, with duplicate mob names, and without unit coords
    if pfExtendMods and pfExtendMods.GetUnitEntryID then
        local entryId = pfExtendMods.GetUnitEntryID(unit)
        if entryId then
            local exact = BuildLootListForUnitID(db, entryId)
            if exact then
                pfExtendMods.Trace("ShowLoots GUID hit: " .. unitName .. " (entry " .. entryId .. ", " .. table.getn(exact) .. " items)")
                return exact, unitName
            end
        end
    end

    -- Fallback path: match by localized unit name + current map zone (with instance/no-coords fallback)
    local focus_zone = pfMap:GetMapID(GetCurrentMapContinent(), GetCurrentMapZone())
    local matchedIds = pfDatabase:GetIDByName(unitName, "units")
    local fallbackId = nil

    if type(matchedIds) == "table" then
        for id in pairs(matchedIds) do
            if type(db["U"][id]) == "table" then
                if not fallbackId then fallbackId = id end
                local udata = pfDB["units"] and pfDB["units"]["data"] and pfDB["units"]["data"][id]
                if udata and type(udata["coords"]) == "table" then
                    for _, data in pairs(udata["coords"]) do
                        if type(data) == "table" and data[3] == focus_zone then
                            local list = BuildLootListForUnitID(db, id)
                            if list then
                                pfExtendMods.Trace("ShowLoots zone hit: " .. unitName .. " (id " .. id .. ")")
                                return list, unitName
                            end
                        end
                    end
                end
            end
        end
    end

    -- If in an instance (focus_zone == 0) or mob has no recorded coords, use first matching unit with loot
    if fallbackId then
        local list = BuildLootListForUnitID(db, fallbackId)
        if list then
            pfExtendMods.Trace("ShowLoots fallback hit: " .. unitName .. " (id " .. fallbackId .. ")")
            return list, unitName
        end
    end

    return {}, unitName
end

PFEXShowLoots.ModifyTooltip = function()
    local focus = GetMouseFocus()
    if focus and focus.title then return nil end
    if focus and focus.GetName and strsub((focus:GetName() or ""), 1, 10) == "QuestTimer" then return nil end

    local list, name = PFEXShowLoots.GetLootForUnit("mouseover")
    PFEXShowLoots.focus_name = name or "__NONE__"
    return list
end

-- Open the loot browser directly for a unit (used by /pfex loot)
PFEXShowLoots.ShowLootForUnit = function(unit)
    local list, name = PFEXShowLoots.GetLootForUnit(unit)
    PFEXShowLoots.focus_name = name or UNKNOWN
    PFEXShowLoots.LootListShown = list or {}
    if PFEXShowLoots.Browser then
        if PFEXShowLoots.Browser:IsShown() then
            PFEXShowLoots.Browser:RefreshFromCurrent()
        else
            PFEXShowLoots.Browser:Show()
        end
    end
end

-- Idle-detached Ctrl+Alt watcher (0 CPU when not hovering an NPC with loot)
local altKey = CreateFrame("Frame", "pfQuestShowLootsAltKey", UIParent)
local altKeyElapsed = 0

local function AltKey_OnUpdate()
    altKeyElapsed = altKeyElapsed + arg1
    if altKeyElapsed < 0.05 then return end
    altKeyElapsed = 0

    if not isShown or PFEXShowLoots.isBrowse or not GameTooltip:IsShown() then
        altKey.pressed = false
        this:SetScript("OnUpdate", nil)
        return
    end

    if GetTime() - PFEXShowLoots.closeTime > 0.2 and IsAltKeyDown() and IsControlKeyDown() then
        altKey.pressed = false
        this:SetScript("OnUpdate", nil)
        if PFEXShowLoots.Browser and table.getn(PFEXShowLoots.LootListShown) > 0 then
            PFEXShowLoots.Browser:Show()
        end
    end
end

local function ArmAltKeyWatcher()
    altKeyElapsed = 0
    altKey:SetScript("OnUpdate", AltKey_OnUpdate)
end

local function AppendLootTooltipLines()
    if not PfExtend_Global.ReadSetting("ShowLoots", "enable") then return end
    if isShown then return end
    if not UnitExists("mouseover") or UnitPlayerControlled("mouseover") then
        isShown = true
        return
    end

    local num = table.getn(PFEXShowLoots.LootListShown)
    local i = 0
    local j = 0
    local miniq = tonumber(PfExtend_Global.ReadSetting("ShowLoots", "itemQualityFilter")) or 0
    local showNum = tonumber(PfExtend_Global.ReadSetting("ShowLoots", "showNum")) or 5
    local showlines = {}

    for _, l in ipairs(PFEXShowLoots.LootListShown) do
        local id, chance, r, g, b = unpack(l)
        local itemName, itemQuality = pfExtendMods.GetItemMeta(id)
        local itemLink = nil
        if type(itemQuality) == "number" then
            itemLink = pfExtendMods.BuildItemLink(id, itemName)
        end

        if type(itemQuality) ~= "number" or itemQuality >= miniq then
            if i < showNum then
                itemLink = itemLink or ("[" .. (itemName or ("item:" .. tostring(id))) .. "]")
                table.insert(showlines, {
                    ["itemLink"] = itemLink,
                    ["chance"] = chance,
                    ["r"] = r,
                    ["g"] = g,
                    ["b"] = b,
                })
                i = i + 1
            end
            j = j + 1
        end
    end

    if num == 0 then
        GameTooltip:AddLine(pfExtend_Loc["No loots"], 0.55, 0.55, 0.55)
    elseif miniq > 0 and i == 0 then
        GameTooltip:AddLine(
            string.format(pfExtend_Loc["No %s or better loots"],
                (pfExtend_Loc["Config_ShowLoots_itemQualityFilter_" .. miniq] or "") .. "|r"), 0.55, 0.55, 0.55)
    elseif miniq > 0 and i > 0 then
        GameTooltip:AddLine(
            string.format(pfExtend_Loc["%d %s or better loots(of %d)"], j,
                (pfExtend_Loc["Config_ShowLoots_itemQualityFilter_" .. miniq] or "") .. "|r", num), 0.55, 0.55, 0.55)
    elseif miniq == 0 then
        GameTooltip:AddLine(string.format(pfExtend_Loc["All %d loots"], num), 0.55, 0.55, 0.55)
    end

    for _, line in ipairs(showlines) do
        GameTooltip:AddLine(
            line.itemLink .. " |cff555555[|r" .. string.format("%.2f", line.chance) .. "%|cff555555]",
            line.r, line.g, line.b)
    end

    if num - i > 0 then
        GameTooltip:AddLine(string.format(pfExtend_Loc["... %d loots hidden ..."], num - i), 0.55, 0.55, 0.55)
    end
    if num > 0 then
        GameTooltip:AddLine(pfExtend_Loc["Press <Alt> for details"], 0.55, 0.55, 0.55)
    end

    GameTooltip:Show()
    isShown = true

    if num > 0 and not PFEXShowLoots.isBrowse then
        ArmAltKeyWatcher()
    end
end

-- Hook pfMap.tooltip OnUpdate without clobbering any existing handler, and keep it near-zero cost
local prevTooltipOnUpdate = pfMap.tooltip:GetScript("OnUpdate")
pfMap.tooltip:SetScript("OnUpdate", function()
    if prevTooltipOnUpdate then prevTooltipOnUpdate() end
    if not isShown then
        AppendLootTooltipLines()
    end
end)

function PFEXShowLoots.OnConfigChanged()
    if PFEXShowLoots.Browser and PFEXShowLoots.Browser.ApplyLayoutSettings then
        PFEXShowLoots.Browser:ApplyLayoutSettings()
    end
end

function PFEXShowLoots.OnLoad()
end

function PFEXShowLoots.OnEvent(event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9)
    if not PfExtend_Global.ReadSetting("ShowLoots", "enable") then return end
    if event == "PLAYER_ENTERING_WORLD" then
        local version = pfExtendMods.GetDBVersionKey()
        if not PfExtend_Database["ShowLoots"]["updated"] or PfExtend_Database["ShowLoots"]["version"] ~= version then
            if PFEXShowLoots.UpdateDatabase() then
                PfExtend_Database["ShowLoots"]["version"] = version
            end
        end
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        if PFEXShowLoots.isBrowse then return end
        if not UnitExists("mouseover") then return end

        if UnitPlayerControlled("mouseover") then
            -- Never stamp "No loots" onto player or pet tooltips
            PFEXShowLoots.LootListShown = {}
            isShown = true
            return
        end

        local list = PFEXShowLoots.ModifyTooltip()
        if list == nil then
            PFEXShowLoots.LootListShown = {}
            isShown = true
        else
            PFEXShowLoots.LootListShown = list
            isShown = false
        end
    end
end
