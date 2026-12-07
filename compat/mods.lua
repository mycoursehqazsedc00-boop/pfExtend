-- Client mod feature detection and safe wrappers for pfExtend (strict Lua 5.0)
-- Supports optional ClassicAPI, Nampower, and SuperWoW with clean vanilla fallbacks.

pfExtendMods = {
    HAS_CAPI = false,
    HAS_NP = false,
    HAS_SWOW = false,
    trace = false,
    _iconCache = {},
    _itemCallbacks = {},
    _scanTooltip = nil,
}

function pfExtendMods.Trace(msg)
    if not pfExtendMods.trace then return end
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ffcc[pfExtend]|r " .. tostring(msg))
end

function pfExtendMods.Wipe(t)
    if type(t) ~= "table" then return end
    for k in pairs(t) do
        t[k] = nil
    end
end

function pfExtendMods.Detect()
    pfExtendMods.HAS_CAPI = (CLASSIC_API_VERSION ~= nil)
    pfExtendMods.HAS_NP = (type(GetNampowerVersion) == "function")
    pfExtendMods.HAS_SWOW = (SUPERWOW_VERSION ~= nil)
    pfExtendMods.Trace("Mods detected: ClassicAPI=" .. tostring(pfExtendMods.HAS_CAPI) ..
        " Nampower=" .. tostring(pfExtendMods.HAS_NP) ..
        " SuperWoW=" .. tostring(pfExtendMods.HAS_SWOW))
end

-- Get unit GUID string via Nampower, SuperWoW, or ClassicAPI
function pfExtendMods.GetUnitGUID(unit)
    if not unit then return nil end
    if pfExtendMods.HAS_NP and type(GetUnitGUID) == "function" then
        local ok, guid = pcall(GetUnitGUID, unit)
        if ok and type(guid) == "string" and guid ~= "" then
            return guid
        end
    end
    if pfExtendMods.HAS_SWOW then
        local exists, guid = UnitExists(unit)
        if exists and type(guid) == "string" and guid ~= "" then
            return guid
        end
    end
    if pfExtendMods.HAS_CAPI and type(UnitGUID) == "function" then
        local ok, guid = pcall(UnitGUID, unit)
        if ok and type(guid) == "string" and guid ~= "" then
            return guid
        end
    end
    return nil
end

-- Extract creature NPC entry ID from a unit token (works in dungeons/raids without coords)
function pfExtendMods.GetUnitEntryID(unit)
    local guid = pfExtendMods.GetUnitGUID(unit)
    if not guid then return nil end

    -- MaNGOS / VMaNGOS / Turtle WoW 64-bit hex GUID: "0xF130001234000056" or "0xF530..."
    if string.len(guid) == 18 and string.sub(guid, 1, 2) == "0x" then
        local high = string.upper(string.sub(guid, 3, 6))
        -- Creature GUID high bytes start with F and have '3' at char 3 (F130, F530, etc.)
        if string.sub(high, 1, 1) == "F" and string.sub(high, 3, 3) == "3" then
            local entryHex = string.sub(guid, 7, 12)
            local entryId = tonumber(entryHex, 16)
            if entryId and entryId > 0 then
                return entryId
            end
        end
        return nil
    end

    -- Retail/ClassicAPI format: "Creature-0-0-0-0-<npcId>-<spawnUID>"
    local _, _, _, _, _, _, _, npcId = string.find(guid, "^Creature%-(%d+)%-(%d+)%-(%d+)%-(%d+)%-(%d+)%-")
    if npcId then
        local id = tonumber(npcId)
        if id and id > 0 then return id end
    end

    return nil
end

-- Resolve item name, quality, and icon texture using stock API + Nampower fast-path
function pfExtendMods.GetItemMeta(itemId)
    if not itemId then return nil, nil, nil end
    local name, _, quality, _, _, _, _, _, texture = GetItemInfo(itemId)

    if pfExtendMods.HAS_NP and type(GetItemStatsField) == "function" then
        if quality == nil then
            local ok, q = pcall(GetItemStatsField, itemId, "quality")
            if ok and type(q) == "number" then
                quality = q
            end
        end
        if not name then
            local ok, n = pcall(GetItemStatsField, itemId, "displayName")
            if ok and type(n) == "string" and n ~= "" then
                name = n
            end
        end
        if not texture and type(GetItemIconTexture) == "function" then
            local cachedTex = pfExtendMods._iconCache[itemId]
            if cachedTex ~= nil then
                if cachedTex ~= false then texture = cachedTex end
            else
                local ok, displayId = pcall(GetItemStatsField, itemId, "displayInfoID")
                if ok and type(displayId) == "number" and displayId > 0 then
                    local okTex, tex = pcall(GetItemIconTexture, displayId)
                    if okTex and type(tex) == "string" and tex ~= "" then
                        if not string.find(tex, "\\", 1, true) then
                            tex = "Interface\\Icons\\" .. tex
                        end
                        texture = tex
                        pfExtendMods._iconCache[itemId] = tex
                    else
                        pfExtendMods._iconCache[itemId] = false
                    end
                end
            end
        end
    end

    if type(quality) == "number" and PfExtend_Database and PfExtend_Database["ShowLoots"] and
        PfExtend_Database["ShowLoots"]["itemQualityData"] then
        PfExtend_Database["ShowLoots"]["itemQualityData"][itemId] = quality
    elseif quality == nil and PfExtend_Database and PfExtend_Database["ShowLoots"] and
        PfExtend_Database["ShowLoots"]["itemQualityData"] then
        quality = PfExtend_Database["ShowLoots"]["itemQualityData"][itemId]
    end

    if not name and pfDB and pfDB.items and pfDB.items.loc then
        name = pfDB.items.loc[itemId]
    end

    return name, quality, texture
end

-- Build a real clickable WoW 1.12 item hyperlink with safe quality color fallback
function pfExtendMods.BuildItemLink(itemId, fallbackName)
    local name, quality = pfExtendMods.GetItemMeta(itemId)
    name = name or fallbackName or ("item:" .. tostring(itemId))
    local suffix = (pfExtendCompat and pfExtendCompat.itemsuffix) or ":0:0:0"
    local c = (type(quality) == "number") and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    if c then
        local color = string.format("|cff%02x%02x%02x",
            math.floor(c.r * 255 + 0.5),
            math.floor(c.g * 255 + 0.5),
            math.floor(c.b * 255 + 0.5))
        return color .. "|Hitem:" .. itemId .. suffix .. "|h[" .. name .. "]|h|r", color
    end
    return "|cffffffff|Hitem:" .. itemId .. suffix .. "|h[" .. name .. "]|h|r", nil
end

-- Request uncached item data without touching or flickering the visible GameTooltip
function pfExtendMods.RequestItemData(itemId)
    if not itemId then return end
    if GetItemInfo(itemId) then return end

    if pfExtendMods.HAS_CAPI and C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
        pcall(C_Item.RequestLoadItemDataByID, itemId)
        return
    end

    -- Fallback: private hidden tooltip so GameTooltip is never disturbed
    if not pfExtendMods._scanTooltip then
        local tt = CreateFrame("GameTooltip", "pfExtendScanTooltip", nil, "GameTooltipTemplate")
        tt:SetOwner(WorldFrame, "ANCHOR_NONE")
        pfExtendMods._scanTooltip = tt
    end
    local suffix = (pfExtendCompat and pfExtendCompat.itemsuffix) or ":0:0:0"
    pfExtendMods._scanTooltip:ClearLines()
    pcall(pfExtendMods._scanTooltip.SetHyperlink, pfExtendMods._scanTooltip, "item:" .. itemId .. suffix)
end

function pfExtendMods.RegisterItemLoadCallback(fn)
    if type(fn) == "function" then
        table.insert(pfExtendMods._itemCallbacks, fn)
    end
end

-- Listen for ClassicAPI async item data load events
local itemEventFrame = CreateFrame("Frame")
itemEventFrame:RegisterEvent("PLAYER_LOGIN")
itemEventFrame:SetScript("OnEvent", function()
    if event == "PLAYER_LOGIN" then
        pfExtendMods.Detect()
        if pfExtendMods.HAS_CAPI then
            this:RegisterEvent("ITEM_DATA_LOAD_RESULT")
            this:RegisterEvent("GET_ITEM_INFO_RECEIVED")
        end
        return
    end

    if event == "ITEM_DATA_LOAD_RESULT" or event == "GET_ITEM_INFO_RECEIVED" then
        local itemId = tonumber(arg1)
        local success = arg2
        if itemId and success ~= false then
            for _, cb in ipairs(pfExtendMods._itemCallbacks) do
                cb(itemId)
            end
        end
    end
end)

-- Exact Quest ID lookup for a quest log index (SuperWoW -> Nampower -> pfQuest fallback)
function pfExtendMods.GetQuestIDForLogIndex(qlogid)
    if not qlogid then return nil end

    if pfExtendMods.HAS_SWOW and type(GetQuestIDForLogIndex) == "function" then
        local ok, qid = pcall(GetQuestIDForLogIndex, qlogid)
        if ok and type(qid) == "number" and qid > 0 then
            return qid
        end
    end

    if pfExtendMods.HAS_NP and type(GetQuestLogQuestIds) == "function" then
        local ok, qids = pcall(GetQuestLogQuestIds)
        if ok and type(qids) == "table" then
            -- GetQuestLogQuestIds returns 1..N skipping headers; map qlogid to non-header index
            local nonHeaderIdx = 0
            local numEntries = GetNumQuestLogEntries()
            if qlogid >= 1 and qlogid <= numEntries then
                for i = 1, qlogid do
                    local title, _, _, header = pfExtendCompat.GetQuestLogTitle(i)
                    if title and not header then
                        nonHeaderIdx = nonHeaderIdx + 1
                    end
                end
                local qid = qids[nonHeaderIdx]
                if type(qid) == "number" and qid > 0 then
                    return qid
                end
            end
        end
    end

    if pfDatabase and pfDatabase.GetQuestIDs then
        local ids = pfDatabase:GetQuestIDs(qlogid)
        if ids and ids[1] then
            return tonumber(ids[1])
        end
    end
    return nil
end

-- Build a composite version key covering pfExtend + pfQuest + Turtle/Octo DB packs
function pfExtendMods.GetDBVersionKey()
    local ver = "1.1.2"
    if PfExtend_Config_Template and PfExtend_Config_Template["About"] and
        PfExtend_Config_Template["About"].Version then
        ver = PfExtend_Config_Template["About"].Version().text or ver
    end
    local pfqVer = (GetAddOnMetadata and GetAddOnMetadata("pfQuest", "Version")) or "0"
    local turtleVer = (GetAddOnMetadata and GetAddOnMetadata("pfQuest-turtle", "Version")) or "0"
    local octoVer = (GetAddOnMetadata and GetAddOnMetadata("pfQuest-octo", "Version")) or "0"
    return ver .. "|" .. tostring(pfqVer) .. "|" .. tostring(turtleVer) .. "|" .. tostring(octoVer)
end

-- Print diagnostic status via /pfex status
function pfExtendMods.PrintStatus()
    pfExtendMods.Detect()
    local uCount, oCount, qCount = 0, 0, 0
    if PfExtend_Database and PfExtend_Database["ShowLoots"] and PfExtend_Database["ShowLoots"]["LootData"] then
        local ld = PfExtend_Database["ShowLoots"]["LootData"]
        if ld["U"] then uCount = table.countNum(ld["U"]) end
        if ld["O"] then oCount = table.countNum(ld["O"]) end
    end
    if PfExtend_Database and PfExtend_Database["QuestHelper"] and PfExtend_Database["QuestHelper"]["QuestZoneData"] then
        qCount = table.countNum(PfExtend_Database["QuestHelper"]["QuestZoneData"])
    end

    local capiStr = pfExtendMods.HAS_CAPI and ("|cff33ff33Yes|r (" .. tostring(CLASSIC_API_VERSION) .. ")") or "|cff999999No|r"
    local npStr = "|cff999999No|r"
    if pfExtendMods.HAS_NP then
        local maj, min, pat = GetNampowerVersion()
        npStr = "|cff33ff33Yes|r (" .. tostring(maj) .. "." .. tostring(min) .. "." .. tostring(pat) .. ")"
    end
    local swStr = pfExtendMods.HAS_SWOW and ("|cff33ff33Yes|r (" .. tostring(SUPERWOW_VERSION) .. ")") or "|cff999999No|r"

    DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpfExtend Status|r (DB key: " .. pfExtendMods.GetDBVersionKey() .. ")")
    DEFAULT_CHAT_FRAME:AddMessage("  Mods: ClassicAPI=" .. capiStr .. "  Nampower=" .. npStr .. "  SuperWoW=" .. swStr)
    DEFAULT_CHAT_FRAME:AddMessage("  Indexed: " .. uCount .. " units, " .. oCount .. " objects, " .. qCount .. " quests")
    DEFAULT_CHAT_FRAME:AddMessage("  Trace: " .. (pfExtendMods.trace and "|cff33ff33ON|r" or "|cff999999OFF|r"))
end
