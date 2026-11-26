local function Trim(s)
    if not s then return "" end
    return string.gsub(s, "^%s*(.-)%s*$", "%1")
end

local function PrintHelp()
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpfExtend|r commands:")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffff00/pfex|r - Open configuration window")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffff00/pfex loot|r - Show loot browser for current target or mouseover NPC")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffff00/pfex status|r - Show client mod detection and database stats")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffff00/pfex update|r - Rebuild ShowLoots and QuestHelper databases")
    DEFAULT_CHAT_FRAME:AddMessage("  |cffffff00/pfex trace|r - Toggle debug trace logging")
end

local function pfExtend_ChatCommandHandler(msg)
    local cmd = string.lower(Trim(msg))
    if cmd == "" or cmd == "config" then
        pfExtendConfig:Show()
    elseif cmd == "loot" then
        if PFEXShowLoots and PFEXShowLoots.ShowLootForUnit then
            if UnitExists("target") and not UnitPlayerControlled("target") then
                PFEXShowLoots.ShowLootForUnit("target")
            elseif UnitExists("mouseover") and not UnitPlayerControlled("mouseover") then
                PFEXShowLoots.ShowLootForUnit("mouseover")
            else
                DEFAULT_CHAT_FRAME:AddMessage("|cffff8080pfExtend:|r " .. pfExtend_Loc["Loot_NoTarget"])
            end
        end
    elseif cmd == "status" then
        if pfExtendMods and pfExtendMods.PrintStatus then
            pfExtendMods.PrintStatus()
        end
    elseif cmd == "update" then
        if PFEXShowLoots and PFEXShowLoots.UpdateDatabase then
            PFEXShowLoots.UpdateDatabase()
            PfExtend_Database["ShowLoots"]["version"] = pfExtendMods.GetDBVersionKey()
        end
        if PFEXQuestHelper and PFEXQuestHelper.UpdateDatabase then
            PFEXQuestHelper.UpdateDatabase()
            PfExtend_Database["QuestHelper"]["version"] = pfExtendMods.GetDBVersionKey()
        end
    elseif cmd == "trace" then
        if pfExtendMods then
            pfExtendMods.trace = not pfExtendMods.trace
            DEFAULT_CHAT_FRAME:AddMessage("|cff33ffccpfExtend:|r Trace " ..
                (pfExtendMods.trace and "|cff33ff33ON|r" or "|cff999999OFF|r"))
        end
    else
        PrintHelp()
    end
end

function pfExtend_OnLoad()
    this:RegisterEvent("PLAYER_LOGIN")
    this:RegisterEvent("PLAYER_ENTERING_WORLD")
    this:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
    this:RegisterEvent("WORLD_MAP_UPDATE")
    this:RegisterEvent("SKILL_LINES_CHANGED")
    this:RegisterEvent("CHAT_MSG_SKILL")

    SLASH_pfExtendCmd1 = "/pfex"
    SlashCmdList["pfExtendCmd"] = function(msg)
        pfExtend_ChatCommandHandler(msg)
    end

    PFEXShowLoots.OnLoad()
    PFEXQuestHelper.OnLoad()
end

function pfExtend_OnEvent(event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9)
    if event == "PLAYER_LOGIN" then
        if pfExtendMods and pfExtendMods.Detect then
            pfExtendMods.Detect()
        end
    end
    PFEXShowLoots.OnEvent(event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9)
    PFEXQuestHelper.OnEvent(event, arg1, arg2, arg3, arg4, arg5, arg6, arg7, arg8, arg9)
end
