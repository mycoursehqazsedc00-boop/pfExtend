local ItemQuality = {
    ["Poor"] = 0,
    ["Common"] = 1,
    ["Uncommon"] = 2,
    ["Rare"] = 3,
    ["Epic"] = 4,
    ["Legendary"] = 5,
    ["Artifact"] = 6,
    ["Heirloom"] = 7,
    ["WowToken"] = 8,
}
PfExtend_Global.ItemQuality = ItemQuality

PfExtend_Config["ShowLoots"] = {}
PfExtend_Config_Index["ShowLoots"] = { "enable", "showNum", "itemQualityFilter", "showIds", "updateData" }
PfExtend_Config_Template["ShowLoots"] = {
    ["enable"] = true,
    ["showNum"] = 5,
    ["showIds"] = true,
    ["itemQualityFilter"] = {
        ["selectTable"] = {
            ItemQuality.Poor,
            ItemQuality.Common,
            ItemQuality.Uncommon,
            ItemQuality.Rare,
            ItemQuality.Epic,
            ItemQuality.Legendary,
        },
        ["select"] = ItemQuality.Poor,
    },
    ["updateData"] = function()
        return {
            text = pfExtend_Loc["Btn_updateData"],
            func = function()
                if PFEXShowLoots.UpdateDatabase() then
                    PfExtend_Database["ShowLoots"]["version"] = pfExtendMods.GetDBVersionKey()
                    return pfExtend_Loc["Btn_updateSuccess"]
                else
                    return pfExtend_Loc["Btn_updateFailed"]
                end
            end,
        }
    end,
}
