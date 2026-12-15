local TOCNAME,EC=...

--Options
-------------------------------------------------------------------------------------
-- Minimal legacy shim: provide `EC.Options.DoOk/DoCancel/DoDefault` so
-- existing calls that expect an `Options` table don't fail while using
-- the newer `OptionsBuilder` implementation.
if not EC.Options then
	EC.Options = {}
	function EC.Options.DoOk()
		EC.OptionsUpdate()
	end
	function EC.Options.DoCancel()
		EC.OptionsUpdate()
	end
    function EC.Options.DoDefault()
        EC.Default()
    end
end

local function SplitAliases(value)
	local result, seen = {}, {}
	for part in tostring(value or ""):gmatch("[^,]+") do
		local trimmed = part:match("^%s*(.-)%s*$")
		local key = trimmed:lower()
		if trimmed ~= "" and not seen[key] then
			seen[key] = true
			table.insert(result, trimmed)
		end
	end
	return result, seen
end

-- Merge newly shipped aliases into SavedVariables without replacing anything the
-- player has added themselves. This runs on every load, making alias improvements
-- upgrade-safe across addon versions.
-- Remove numeric aliases that were shipped incorrectly in earlier 1.6.8 development builds.
-- This migration is intentionally narrow: it removes only aliases known to be bad,
-- preserving every other user-created alias.
local BadShippedAliases = {
	["Enchant Weapon - Mighty Spirit"] = {
		["9 spirit weapon"] = true, ["+9 spirit weapon"] = true,
		["9 spirit wep"] = true, ["+9 spirit wep"] = true,
	},
	["Enchant Weapon - Mighty Intellect"] = {
		["9 intellect weapon"] = true, ["+9 intellect weapon"] = true,
		["9 int weapon"] = true, ["+9 int weapon"] = true,
		["9 intellect wep"] = true, ["+9 intellect wep"] = true,
		["9 int wep"] = true, ["+9 int wep"] = true,
	},
	["Enchant 2H Weapon - Agility"] = {
		["9 agi 2h"] = true, ["+9 agi 2h"] = true,
		["9 agility 2h"] = true, ["+9 agility 2h"] = true,
		["9 agi two hand"] = true, ["+9 agi two hand"] = true,
		["9 agility two hand"] = true, ["+9 agility two hand"] = true,
	},
}

local function RemoveBadShippedAliases(recipeName, aliases)
	local bad = BadShippedAliases[recipeName]
    if EC.IsForever and recipeName == "Enchant Boots - Minor Speed" then
        bad = {["speed to boots"]=true, ["speed to feet"]=true}
    end
	if not bad then return aliases end
	local cleaned = {}
	for _, alias in ipairs(aliases) do
		if not bad[alias:lower()] then table.insert(cleaned, alias) end
	end
	return cleaned
end

function EC.MergeDefaultCustomTags(missingOnly)
	EC.RecipeTags = EC.DefaultRecipeTags
	for recipeName, defaults in pairs(EC.RecipeTags["enGB"] or {}) do
		if not missingOnly or not EC.DB.Custom[recipeName] then
        local existing = SplitAliases(EC.DB.Custom[recipeName])
		existing = RemoveBadShippedAliases(recipeName, existing)
		local seen = {}
		for _, alias in ipairs(existing) do seen[alias:lower()] = true end
		for _, alias in ipairs(defaults) do
			local trimmed = tostring(alias):match("^%s*(.-)%s*$")
			local key = trimmed:lower()
			if trimmed ~= "" and not seen[key] then
				seen[key] = true
				table.insert(existing, trimmed)
			end
		end
		EC.DB.Custom[recipeName] = table.concat(existing, ",")
        end
	end
end

function EC.DefaultCustomTags()
	EC.RecipeTags = EC.DefaultRecipeTags
	for k,v in pairs(EC.RecipeTags["enGB"]) do
		EC.DB.Custom[k] = EC.Tool.Combine(v,",")
	end
end

function EC.Default()
    EC.DefaultCustomTags()
    EC.OptionsBuilder.DefaultRegisteredVariables()
    EC.OptionsUpdate()
end

function EC.OptionsUpdate()
	EC.BlackList = EC.Tool.Split(tostring(EC.DB.Custom.BlackList or ""):lower(), ",")
	EC.PrefixTags = EC.Tool.Split(tostring(EC.DB.Custom.SearchPrefix or ""):lower(), ",")
	EC.EnchanterTags = EC.Tool.Split(tostring(EC.DB.Custom.GenericPrefix or ""):lower(), ",")
	EC.ManualRejectPhrases = EC.Tool.Split(tostring(EC.DB.Custom.ManualRejectPhrases or "sorry i dont have that"):lower(), ",")
	if EC.Initialized and EC.InitPatterns then EC.InitPatterns() end
end

function EC.OptionsInit ()
	-- Upgrade aliases before building the edit boxes so users immediately see new
	-- defaults alongside all of their existing custom aliases.
	-- Install this catalogue once. Later logins respect edited and cleared fields.
    local installed = EC.IsForever and EC.DB.ForeverPatternsRevision == 1
    EC.MergeDefaultCustomTags(installed)
    if EC.IsForever then EC.DB.ForeverPatternsRevision = 1 end
    EC.OptionsBuilder.Init(
		function() -- ok button
			EC.Options.DoOk()
		end,
		function() -- Chancel/init button
			EC.Options.DoCancel() 
		end, 
		function() -- default button
			EC.Options.DoDefault()
		end
		)
	
	EC.OptionsBuilder.SetScale(0.85)

	-- helper for quickly creating editboxes that write their contents back
	-- whenever the player leaves the field.  The default OptionsBuilder
	-- implementation only reads the saved value once, so text edits weren't
	-- being persisted until the panel was reopened.  We also trigger a full
	-- OptionsUpdate() so that Enchanter's cached tag lists stay in sync.
	local function MakeEditBoxSaved(db, key, default, label, width, height, numeric)
		local eb = EC.OptionsBuilder.AddEditBoxToCurrentPanel(db, key, default, label, width, height, numeric)
        -- Enter causes focus loss. Use one commit path for both.
        eb:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
        eb:SetScript("OnEditFocusLost", function(self)
            local value = self:GetText()
            if key ~= "MsgPrefix" then value = value:match("^%s*(.-)%s*$") end
            if numeric then value = math.max(0, tonumber(value) or default) end
            if value ~= self:GetSavedValue() then
                self:SetSavedValue(value)
                if db == EC.DB.Custom then EC.OptionsUpdate() end
            end
            self:SetText(self:GetSavedValue())
            self:SetCursorPosition(0)
        end)
		return eb
	end

	-- Tags Tab
	EC.OptionsBuilder.AddNewCategoryPanel("Enchanter",false,true)
	
	EC.OptionsBuilder.AddHeaderToCurrentPanel("General Options")
	EC.OptionsBuilder.Indent(10)
	EC.OptionsBuilder.InLine()
	EC.OptionsBuilder.AddCheckBoxToCurrentPanel(EC.DB, "AutoInvite", true, "Auto Invite")
	EC.OptionsBuilder.AddCheckBoxToCurrentPanel(EC.DB, "WhisperLfRequests", false, "Reply to LF Enchanter requests")
	EC.OptionsBuilder.EndInLine()
	EC.OptionsBuilder.Indent(-10)
	EC.OptionsBuilder.AddSpacerToPanel()

	-- Delay timers for auto behavior
	MakeEditBoxSaved(EC.DB, "WhisperTimeDelay", 0, "WhisperTimeDelay", 50, nil, true)
	MakeEditBoxSaved(EC.DB, "InviteTimeDelay", 0, "InviteTimeDelay", 50, nil, true)

	EC.OptionsBuilder.AddHeaderToCurrentPanel("Search Patterns")
	EC.OptionsBuilder.Indent(10)
	EC.OptionsBuilder.AddTextToCurrentPanel('Enter your own unique search patterns here. You must use "," (comma) as the separator with no space after it', 450+200)
	EC.OptionsBuilder.AddSpacerToPanel()

	-- Message String
	MakeEditBoxSaved(EC.DB, "MsgPrefix", "I can do ", "Message Prefix", 445, 200, false)

	-- LF Enchanter Msg String
	MakeEditBoxSaved(EC.DB, "LfWhisperMsg", "What you looking for?", "Generic request whisper message", 445, 200, false)
	MakeEditBoxSaved(EC.DB.Custom, "ManualRejectPhrases", "sorry i dont have that", "Manual no-enchant phrases (comma separated)", 445, 200, false)
	MakeEditBoxSaved(EC.DB, "ManualRejectCooldownMinutes", 5, "Manual rejection cooldown (minutes)", 70, nil, true)
	EC.OptionsBuilder.AddTextToCurrentPanel("When you whisper one of these phrases, that player will not receive another automatic LF Enchanter response until this cooldown expires.", 645)
	EC.OptionsBuilder.AddSpacerToPanel()

	local prefixTags = EC.Tool.Combine(EC.PrefixTags, ",")
	MakeEditBoxSaved(EC.DB.Custom, "SearchPrefix", prefixTags, "Prefix to search for", 445, 200, false)

	local genericSearchWords = EC.Tool.Combine(EC.EnchanterTags, ",")
	MakeEditBoxSaved(EC.DB.Custom, "GenericPrefix", genericSearchWords, "Generic request match phrases", 445, 200, false)

	-- Blacklist
	MakeEditBoxSaved(EC.DB.Custom, "BlackList", "", "Blacklisted player names", 445, 200, false)
	EC.OptionsBuilder.AddSpacerToPanel()

	-- Recipe Tags - grouped by equipment slot and alphabetized within each group.
	-- Lua pairs() has no defined order, which made this section appear random.
	local fields = {}
    local panel = EC.OptionsBuilder.CategoryPanels[1]
    local built = false
    function EC.BuildRecipeFields()
    if not panel:IsShown() or built then return end
    built = true
    local slotOrder = {"Boots", "Bracer", "Chest", "Cloak", "Gloves", "Neck", "Off-Hand", "Shield", "Weapon", "2H Weapon", "Other"}
	local groupedRecipes = {}
	for _, slot in ipairs(slotOrder) do groupedRecipes[slot] = {} end

	local function GetRecipeSlot(recipeName)
        if recipeName:find("^Enchant Neck") then return "Neck" end
        if recipeName:find("^Enchant Off[ %-]?[Hh]and") then return "Off-Hand" end
		if recipeName:find("^Enchant Boots %- ") then return "Boots" end
		if recipeName:find("^Enchant Bracer %- ") then return "Bracer" end
		if recipeName:find("^Enchant Chest %- ") then return "Chest" end
		if recipeName:find("^Enchant Cloak %- ") then return "Cloak" end
		if recipeName:find("^Enchant Gloves %- ") then return "Gloves" end
		if recipeName:find("^Enchant Shield %- ") then return "Shield" end
		if recipeName:find("^Enchant 2H Weapon %- ") then return "2H Weapon" end
		if recipeName:find("^Enchant Weapon %- ") then return "Weapon" end
		return "Other"
	end

	for recipeName in pairs(EC.RecipeTags["enGB"]) do
		if not fields[recipeName] then table.insert(groupedRecipes[GetRecipeSlot(recipeName)], recipeName) end
	end

	for _, slot in ipairs(slotOrder) do
		local recipes = groupedRecipes[slot]
		table.sort(recipes, function(a, b) return a:lower() < b:lower() end)
		if #recipes > 0 then
			EC.OptionsBuilder.AddSpacerToPanel()
			EC.OptionsBuilder.AddHeaderToCurrentPanel(slot .. " Enchants")
			for _, recipeName in ipairs(recipes) do
				local txt = EC.Tool.Combine(EC.RecipeTags["enGB"][recipeName], ",")
				fields[recipeName] = MakeEditBoxSaved(EC.DB.Custom, recipeName, txt, recipeName, 345, 300, false)
			end
		end
	end

    EC.OptionsBuilder.CurrentPanel.UpdateScrollLayout()
    end
    panel:HookScript("OnShow",EC.BuildRecipeFields)
    EC.OptionsUpdate()
end
