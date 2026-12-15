local TOCNAME,EC=...
Enchanter_Addon=EC

-- Detect the running client independently of the manifest selected at startup.
local version, build, buildDate, interface
if GetBuildInfo then version, build, buildDate, interface = GetBuildInfo() end
interface = tonumber(interface) or 0
EC.IsForever = (interface >= 16000 and interface < 16100)
    or (type(version) == "string" and version:match("^1%.60%.") ~= nil)
EC.Client = EC.IsForever and "WoW Forever" or "Classic Era"


EC.Initialized = false
EC.PlayerList = {}
EC.LfRecipeList = {}
EC.PendingLfWhispers = {}
EC.ManualRejectCooldowns = {}
EC.ManualRejectPhrasesCompiled = {}
EC.SessionGold = 0
EC.SessionTrades = 0
local trade
local function Secret(value)
    return issecretvalue and issecretvalue(value)
end
local PLAYER_RESPONSE_COOLDOWN = 60

-- Persistent earnings use aggregate totals plus a fixed-size session history.
-- Journal and session rows are capped independently.
local MAX_EARNINGS_SESSIONS = 100
local MAX_ENCHANT_TRADES = 1000

local function FormatMoney(copper)
	copper = math.max(0, math.floor(copper or 0))
	local gold = math.floor(copper / 10000)
	local silver = math.floor((copper % 10000) / 100)
	local copperOnly = copper % 100
	return string.format("|cFFFFD700%dg|r |cFFC0C0C0%ds|r |cFFB87333%dc|r", gold, silver, copperOnly)
end

local function EnsureEarningsDB()
	if type(EC.DBChar.Earnings) ~= "table" then EC.DBChar.Earnings = {} end
	local db = EC.DBChar.Earnings
	if type(db.TotalGold) ~= "number" then db.TotalGold = 0 end
	if type(db.TotalTrades) ~= "number" then db.TotalTrades = 0 end
	if type(db.Sessions) ~= "table" then db.Sessions = {} end
	if type(db.TradeHistory) ~= "table" then db.TradeHistory = {} end
	while #db.TradeHistory > MAX_ENCHANT_TRADES do table.remove(db.TradeHistory) end
    while #db.Sessions > MAX_EARNINGS_SESSIONS do table.remove(db.Sessions) end
    if type(db.Current) ~= "table" then db.Current = {Gold = 0, Trades = 0, Started = time()} end
	if type(db.Current.Gold) ~= "number" then db.Current.Gold = 0 end
	if type(db.Current.Trades) ~= "number" then db.Current.Trades = 0 end
	if type(db.Current.Started) ~= "number" then db.Current.Started = time() end
	return db
end

local function CommitCurrentSession()
	if not EC.DBChar then return end
	local db = EnsureEarningsDB()
	local current = db.Current
	if (current.Gold or 0) <= 0 and (current.Trades or 0) <= 0 then
		db.Current = {Gold = 0, Trades = 0, Started = time()}
		EC.SessionGold, EC.SessionTrades = 0, 0
		return
	end
	table.insert(db.Sessions, 1, {
		Started = current.Started or time(),
		Ended = time(),
		Gold = current.Gold or 0,
		Trades = current.Trades or 0,
	})
	while #db.Sessions > MAX_EARNINGS_SESSIONS do table.remove(db.Sessions) end
	db.Current = {Gold = 0, Trades = 0, Started = time()}
	EC.SessionGold, EC.SessionTrades = 0, 0
end

local function RecordEarnings(delta, playerName, enchantName, playerClass)
	delta = math.max(0, tonumber(delta) or 0)
	local db = EnsureEarningsDB()
	db.TotalGold = db.TotalGold + delta
	db.TotalTrades = db.TotalTrades + 1
	db.Current.Gold = db.Current.Gold + delta
	db.Current.Trades = db.Current.Trades + 1
	EC.SessionGold = db.Current.Gold
	EC.SessionTrades = db.Current.Trades
	table.insert(db.TradeHistory, 1, {Time=time(), Gold=delta, Player=playerName or "Unknown", Class=playerClass, Enchant=enchantName or "Unknown enchant"})
	while #db.TradeHistory > MAX_ENCHANT_TRADES do table.remove(db.TradeHistory) end
	if EC.RefreshJournal then EC.RefreshJournal() end
end

local function PrintEarningsSummary()
	local db = EnsureEarningsDB()
	local current = db.Current
	print("|cFFFF1C1CEnchanter|r Earnings Summary")
	print("  Session:  " .. FormatMoney(current.Gold) .. " | " .. current.Trades .. " trade(s)")
	print("  Lifetime: " .. FormatMoney(db.TotalGold) .. " | " .. db.TotalTrades .. " trade(s)")
	print("  History:  " .. #db.Sessions .. " saved session(s), retaining the latest " .. MAX_EARNINGS_SESSIONS)
end

EC.EnchanterTags = EC.DefaultEnchanterTags
EC.PrefixTags = EC.DefaultPrefixTags
EC.RecipeTags = EC.DefaultRecipeTags
EC.PrefixTagsCompiled = {}
EC.BlacklistCompiled = {}
local recipeIndex, spellIndex = {}, {}
EC.EnchanterTagsCompiled = {}
-- Scans the users known recipes and stores them
-- Additionally it also stores the recipes clickable link, that will be used when messaging the user (for those people asks what are the mats?)
-- NOTE: GetCraftRecipeLink() can return nil for a recipe if the client hasn't
-- finished loading that recipe's link data yet - but for a small number of
-- recipes (older/superseded formulas) it can also just never return a link
-- at all, no matter how long you wait. When that happens we fall back to a
-- plain-text materials list built from the reagent API (see below), which
-- doesn't depend on the same caching quirk, so mats still get whispered
-- correctly even without a clickable formula link.
local function GetReagentData(api,index, reagentIndex)
	if type(api.reagentLink) ~= "function" then
		return nil, nil
	end

	local ok, itemLink = pcall(api.reagentLink, index, reagentIndex)
	if not ok or type(itemLink) ~= "string" or itemLink == "" then
		return nil, nil
	end

	local itemID = tonumber(itemLink:match("|Hitem:(%d+)") or "")
	local itemName

	if itemID and C_Item and type(C_Item.GetItemNameByID) == "function" then
		itemName = C_Item.GetItemNameByID(itemID)
	end

	if (not itemName or itemName == "") and itemID and type(GetItemInfo) == "function" then
		itemName = GetItemInfo(itemID)
	end

	if not itemName or itemName == "" then
		itemName = itemLink:match("%[(.-)%]")
	end

	if not itemName or itemName == "" then
		return nil, nil
	end

	return itemName, itemLink
end

local function BuildReagentText(api,index)
	if type(api.reagents) ~= "function" or type(api.reagent) ~= "function" then
		return nil, nil, false
	end

	local ok, numReagents = pcall(api.reagents, index)
	if not ok or not numReagents or numReagents == 0 then
		return nil, nil, false
	end

	local plainParts = {}
	local linkedParts = {}
	local pending = false

	for reagentIndex = 1, numReagents do
		-- api.reagent supplies the reagent name/count even when the
		-- clickable item link is not cached yet. Never make the mats list
		-- depend on api.reagentLink succeeding.
		local okReagent, apiName, _, numRequired = pcall(api.reagent, index, reagentIndex)
		if okReagent and type(apiName) == "string" and apiName ~= "" then
			local linkedName, reagentLink = GetReagentData(api,index, reagentIndex)
			local reagentName = linkedName or apiName
			local amount = tonumber(numRequired) or 0
			local plainPart = amount > 0 and (amount .. "x " .. reagentName) or reagentName
			local displayReagent = reagentLink or reagentName
			local linkedPart = amount > 0 and (amount .. "x " .. displayReagent) or displayReagent

			table.insert(plainParts, plainPart)
			table.insert(linkedParts, linkedPart)

			-- A later scan can upgrade this reagent from plain text to a clickable
			-- item link, but the current scan is already safe to use for whispers.
			if not reagentLink then
				pending = true
			end
		else
			pending = true
		end
	end

	-- Only withhold the list when the reagent API itself failed to identify a
	-- reagent. Missing item links are harmless because linkedParts falls back
	-- to the reagent name for that individual slot.
	if #plainParts ~= numReagents or #linkedParts ~= numReagents then
		return nil, nil, true
	end

	return table.concat(plainParts, ", "), table.concat(linkedParts, ", "), pending
end

local function IsClickableEnchantLink(link)
	-- A real clickable enchant/formula link contains an enchant hyperlink payload, e.g.
	-- |cffffffff|Henchant:20024|h[Enchant Boots - Spirit]|h|r
	return type(link) == "string" and (link:find("|Henchant:%d+") or link:find("|Hspell:%d+")) and link:find("|h", 1, true) ~= nil
end

-- Resolve APIs at scan time since profession UI modules load on demand.
local function Read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e = pcall(fn, ...)
    if ok then return a, b, c, d, e end
end

local function Profession(trade)
    local prefix = trade and "TradeSkill" or "Craft"
    local function api(suffix) return _G["Get"..prefix..suffix] end
    local count = Read(_G["GetNum"..prefix.."s"])
    if type(count) ~= "number" or count < 1 then return end
    if trade and (Read(IsTradeSkillLinked) or Read(IsTradeSkillGuild)) then return end
    local line = Read(api(trade and "Line" or "DisplaySkillLine"))
    if type(line) == "string" and line ~= "" and not line:lower():find("enchanting",1,true) then return end
    return {
        count=count, trade=trade, info=api("Info"), link=api("RecipeLink"),
        item=api("ItemLink"), description=api("Description"), reagents=api("NumReagents"),
        reagent=api("ReagentInfo"), reagentLink=api("ReagentItemLink"),
    }
end

local function ReadRecipes(api,cache)
    if not api then return end
    local data = {RecipeList={}, RecipeLinks={}, RecipeMats={}, RecipeMatsLinks={}, NumericTags={}}
    local missing, pending, n = {}, false, 0
    for i=1,api.count do
        local name, second, third, fourth, fifth = Read(api.info,i)
        if type(name) ~= "string" or name == "" then return end
        local kind = api.trade and second or third
        if kind == "header" or kind == "subheader" then
            if (api.trade and fourth == false) or (not api.trade and fifth == false) then return end
        elseif type(name) == "string" and name:match("^Enchant .- %- .+") then
            n = n + 1
            data.RecipeList[name] = true
            local row = cache[name]
            if not row then row = {}; cache[name] = row end
            local link = row.link or Read(api.link,i)
            if not IsClickableEnchantLink(link) then link = Read(api.item,i) end
            if IsClickableEnchantLink(link) then row.link = link; data.RecipeLinks[name] = link
            else table.insert(missing,name) end
            if not row.ready then
                local plain, linked, retry = BuildReagentText(api,i)
                if plain then row.plain, row.linked = plain, linked end
                row.ready = plain and not retry
            end
            data.RecipeMats[name], data.RecipeMatsLinks[name] = row.plain, row.linked
            pending = pending or not row.ready
            if row.numeric == nil then
                local desc = Read(api.description,i)
                if type(desc) == "string" and desc ~= "" then
                    row.numeric = EC.NumericAliases(name,desc) or false
                end
            end
            data.NumericTags[name] = row.numeric
        end
    end
    if n > 0 then return data, missing, pending or #missing > 0, n end
end

local function FinishScan(data,linkless)
    EC.ScanPending = false
    EC.PreScanRecipeList = EC.DBChar.RecipeList
    local discovered = 0
    for name in pairs(data.RecipeList) do
        if EC.RegisterEnchant(name) then discovered = discovered + 1 end
        data.RecipeList[name] = true
        if not data.RecipeMats[name] and EC.DBChar.RecipeMats then
            data.RecipeMats[name] = EC.DBChar.RecipeMats[name]
            data.RecipeMatsLinks[name] = EC.DBChar.RecipeMatsLinks[name]
        end
        if data.NumericTags[name] == nil then
            data.NumericTags[name] = (EC.DBChar.NumericTags or {})[name]
        elseif data.NumericTags[name] == false then data.NumericTags[name] = nil end
    end
    if discovered > 0 then EC.MergeDefaultCustomTags(true) end
    for field, value in pairs(data) do EC.DBChar[field] = value end
    if discovered > 0 then
        if EC.RefreshRecipeFields then EC.RefreshRecipeFields() end
    end

	-- Summarise the scan instead of dumping every recipe/linkless recipe into chat.
	local totalCount, newCount, removedCount = 0, 0, 0
	for recipe in pairs(EC.DBChar.RecipeList) do
		totalCount = totalCount + 1
		if not EC.PreScanRecipeList or not EC.PreScanRecipeList[recipe] then
			newCount = newCount + 1
		end
	end
	if EC.PreScanRecipeList then
		for recipe in pairs(EC.PreScanRecipeList) do
			if not EC.DBChar.RecipeList[recipe] then
				removedCount = removedCount + 1
			end
		end
	end

	-- Make newly learned enchants available to chat matching immediately.
	if EC.Initialized and EC.InitPatterns then
		EC.InitPatterns()
	end

	local summary = string.format("|cFFFFD100Enchanter:|r Scan complete - %d enchant(s) found, %d new", totalCount, newCount)
	if removedCount > 0 then
		summary = summary .. string.format(", %d removed", removedCount)
	end
	EC.LastLinklessRecipes = linkless or {}
	if #EC.LastLinklessRecipes > 0 then
		summary = summary .. string.format(", %d without clickable recipe link(s)", #EC.LastLinklessRecipes)
	end
	print(summary .. ".")

	-- Keep the normal scan compact. If only a few truly lack a link, show them
	-- immediately; for a larger list /ec links can be used on demand.
	if #EC.LastLinklessRecipes > 0 and #EC.LastLinklessRecipes <= 8 then
		print("|cFFFFD100Enchanter:|r No clickable recipe link: " .. table.concat(EC.LastLinklessRecipes, ", "))
	elseif #EC.LastLinklessRecipes > 8 then
		print("|cFFFFD100Enchanter:|r Use /ec links to list the affected enchants.")
	end

	EC.PreScanRecipeList = nil
	EC.PreScanRecipeData = nil
end

function EC.GetItems()
    if EC.ScanPending then return end
    EC.ScanPending = true
    if not Profession(false) and not Profession(true) and type(CastSpellByName) == "function"
        and not (InCombatLockdown and InCombatLockdown()) then
        pcall(CastSpellByName,"Enchanting")
    end
    local attempts, previous, cache = 0, nil, {}
    local poll
    local function scanStep()
        attempts = attempts + 1
        local data, missing, retry, count = ReadRecipes(Profession(false),cache)
        if not data then data, missing, retry, count = ReadRecipes(Profession(true),cache) end
        local stable = data and previous and previous.count == count
        if stable then
            for name in pairs(data.RecipeList) do
                if not previous.list[name] then stable = false; break end
            end
        end
        if stable and (not retry or attempts >= 9) then
            FinishScan(data,missing)
        elseif attempts < 16 then
            previous = data and {count=count,list=data.RecipeList}
            C_Timer.After(0.4,poll)
        else
            EC.ScanPending = false
            print("|cFFFFD100Enchanter:|r No stable enchant list. Previous scan preserved. Open Enchanting, clear filters, expand categories and run /ec scan.")
        end
    end
    function poll()
        local ok,reason = pcall(scanStep)
        if not ok then
            EC.ScanPending = false
            print("Enchanter scan stopped: "..tostring(reason))
        end
    end
    poll()
end

function EC.StartListening(showMessage)
	EC.DBChar.Stop = false
	if showMessage ~= false then print("|cFFFFD100Enchanter:|r Started - listening for enchant requests.") end
end

local function CancelResponses()
    wipe(EC.PlayerList)
    wipe(EC.PendingLfWhispers)
    wipe(EC.LfRecipeList)
end

function EC.StopListening(showMessage)
    CancelResponses()
	EC.DBChar.Stop = true
	if showMessage ~= false then print("|cFFFFD100Enchanter:|r Paused - automatic request matching stopped.") end
end

function EC.IsListening()
	return EC.DBChar and EC.DBChar.Stop ~= true
end

function EC.Init()

	-- Initalize options
	if type(EnchanterDB) ~= "table" then EnchanterDB = {} end -- fresh DB
	if type(EnchanterDBChar) ~= "table" then EnchanterDBChar = {} end -- fresh DB
	
	EC.DB=EnchanterDB
	EC.DBChar=EnchanterDBChar

	-- Initialize DB Variables if not set
	if type(EC.DBChar.RecipeList) ~= "table" then EC.DBChar.RecipeList = {} end
	if type(EC.DBChar.RecipeLinks) ~= "table" then EC.DBChar.RecipeLinks = {} end
	if type(EC.DBChar.RecipeMats) ~= "table" then EC.DBChar.RecipeMats = {} end
	if type(EC.DBChar.RecipeMatsLinks) ~= "table" then EC.DBChar.RecipeMatsLinks = {} end
	if type(EC.DB.Custom) ~= "table" then EC.DB.Custom={} end
	for _,field in ipairs({"RecipeLinks","RecipeMats","RecipeMatsLinks"}) do
        for key,value in pairs(EC.DBChar[field]) do
            if type(value) ~= "string" then EC.DBChar[field][key] = nil end
        end
    end
    if type(EC.DBChar.NumericTags) ~= "table" then EC.DBChar.NumericTags = {} end
    EC.DBChar.Stop = EC.DBChar.Stop == true
	if not EC.DBChar.Debug then EC.DBChar.Debug = false end
	EnsureEarningsDB()
	EC.SessionGold = EC.DBChar.Earnings.Current.Gold or 0
	EC.SessionTrades = EC.DBChar.Earnings.Current.Trades or 0

	EC.Tool.SlashCommand({"/ec", "/enchanter", "/e"},{
		{"test","Preview recipe matches locally with /ec test <request>",function() print("/ec test <request>") end},
        {"recipes","Show scanned recipes",function()
            local names = {}
            for name in pairs(EC.DBChar.RecipeList) do table.insert(names,name) end
            table.sort(names)
            print("Enchanter - "..#names.." recipes")
            for _,name in ipairs(names) do print(EC.DBChar.RecipeLinks[name] or name) end
        end},
        {"scan","MUST BE RAN PRIOR TO /ec start. Scans and stores your enchanting recipes for request matching. NOTE: You need to rerun this when you learn new recipes",function()
			EC.GetItems()
			end},
		{{"stop", "pause"},"Pauses addon",function() EC.StopListening(true) end},
		{"start","Starts the addon. It will begin parsing chat looking for requests",function() EC.StartListening(true) end},
		{{"default", "reset"},"Resets everything to default values",function()
			EC.Default()
			
			print("Reset complete")
		end},
		{{"config","setup","options"},"Settings",function()
			if EC.OptionsBuilder and EC.OptionsBuilder.OpenCategoryPanel then
				EC.OptionsBuilder.OpenCategoryPanel(1)
			end
		end,1},
		{"debug","Enables/Disabled debug messages",function()
            CancelResponses()
			if EC.DBChar.Debug== true then
				EC.DBChar.Debug = false
				print("Debug mode is now off")
			else 
				EC.DBChar.Debug = true
				print("Debug mode is now on")
			end
		end},
		{"summary","Shows current session and lifetime earnings",function()
			PrintEarningsSummary()
		end},
		{"history","Opens the Enchanter trade journal",function()
			if EC.OpenJournal then EC.OpenJournal() else print("|cFFFF1C1CEnchanter:|r Journal is unavailable.") end
		end},
		{"links","Lists enchants from the last scan that do not have a real clickable recipe link",function()
			local missing = EC.LastLinklessRecipes or {}
			if #missing == 0 then
				print("|cFFFFD100Enchanter:|r Last scan found no enchants missing a clickable recipe link.")
			else
				print(string.format("|cFFFFD100Enchanter:|r %d enchant(s) without a clickable recipe link:", #missing))
				for i = 1, #missing do
					print("  - " .. missing[i])
				end
			end
		end},
		{{"about", "usage"},"You need to first run /ec scan this will store your known recipes and will be parsing chat for them (only need to do it 1 time or if you learned new recipes) after run /e start to start looking for requests"},
	})

    -- Preserve repeated words in multi-recipe requests (Tool.Split de-duplicates).
    local dispatch = SlashCmdList[TOCNAME]
    SlashCmdList[TOCNAME] = function(msg,...)
        local query = msg:match("^test%s+(.+)$")
        if query then return EC.Preview(query) end
        return dispatch(msg,...)
    end
    for name in pairs(EC.DBChar.RecipeList) do
        if type(name) == "string" then EC.RegisterEnchant(name); EC.DBChar.RecipeList[name]=true
        else EC.DBChar.RecipeList[name]=nil end
    end
    EC.OptionsInit()
	EC.InitPatterns()
	if EC.InitMinimap then EC.InitMinimap() end
	EC.Initialized = true

	local function safeMeta(key)
		if EC and EC.Metadata and EC.Metadata[key] then return EC.Metadata[key] end
		if C_AddOns and C_AddOns.GetAddOnMetadata then return C_AddOns.GetAddOnMetadata(TOCNAME, key) end
		if GetAddOnMetadata then return GetAddOnMetadata(TOCNAME, key) end
		return ""
	end

	print("|cFFFF1C1C Loaded: " .. (safeMeta("Title") or TOCNAME) .. " " .. (safeMeta("Version") or "") .. " (" .. EC.Client .. ") by " .. (safeMeta("Author") or ""))
end

local function TrimText(value)
	if type(value) ~= "string" then return nil end
	value = value:match("^%s*(.-)%s*$")
	if not value or value == "" then return nil end
	return value
end

local function NormalizeManualRejectText(value)
	if type(value) ~= "string" then return "" end
	value = value:lower():gsub("[^%w]+", " ")
	return value:match("^%s*(.-)%s*$") or ""
end

local RECIPE_MATCH_IGNORED_WORDS = {
	["to"] = true,
	["on"] = true,
}

local RECIPE_MATCH_WORD_ALIASES = {
	["bracers"] = "bracer",
	["chests"] = "chest",
	["cloaks"] = "cloak",
	["shields"] = "shield",
	["weapons"] = "weapon",
}

local function NormalizeRecipeMatchText(value)
	if type(value) ~= "string" then return "" end

	-- Players commonly run numbers and stat abbreviations together (100hp,
	-- 9stam, 7agi, etc.). Split digit/letter boundaries before normalising so
	-- those forms match aliases such as "100 hp chest" and "9 stam bracer".
	local normalized = value:lower()
	normalized = normalized:gsub("(%d)(%a)", "%1 %2")
	normalized = normalized:gsub("(%a)(%d)", "%1 %2")
	normalized = normalized:gsub("[^%w]+", " ")
	local words = {}

	for word in normalized:gmatch("%S+") do
		if not RECIPE_MATCH_IGNORED_WORDS[word] then
			table.insert(words, RECIPE_MATCH_WORD_ALIASES[word] or word)
		end
	end

	return table.concat(words, " ")
end

function EC.InitPatterns()
	-- Rebuild from scratch. Store normalized *literal* strings rather than Lua
	-- patterns so custom text containing %, [, -, etc. can never break matching.
	wipe(EC.PrefixTagsCompiled)
	wipe(EC.BlacklistCompiled)
	recipeIndex, spellIndex = {}, {}
	wipe(EC.EnchanterTagsCompiled)
	wipe(EC.ManualRejectPhrasesCompiled)

	for _, v in pairs(EC.PrefixTags or {}) do
		v = TrimText(v)
		if v then table.insert(EC.PrefixTagsCompiled, v:lower()) end
	end

	for _, v in pairs(EC.EnchanterTags or {}) do
		v = TrimText(v)
		if v then table.insert(EC.EnchanterTagsCompiled, v:lower()) end
	end

	for _, v in pairs(EC.BlackList or {}) do
		v = TrimText(v)
		if v then table.insert(EC.BlacklistCompiled, v:lower()) end
	end

	local manualRejectPhrases = EC.ManualRejectPhrases
	if not manualRejectPhrases then
		manualRejectPhrases = EC.Tool.Split(tostring(EC.DB.Custom.ManualRejectPhrases or "sorry i dont have that"):lower(), ",")
		EC.ManualRejectPhrases = manualRejectPhrases
	end
	for _, v in pairs(manualRejectPhrases) do
		v = TrimText(v)
		if v then
			local normalized = NormalizeManualRejectText(v)
			if normalized ~= "" then table.insert(EC.ManualRejectPhrasesCompiled, normalized) end
		end
	end

    -- A word trie includes unknown enchants so a more specific request
    -- cannot fall through to an available lower rank or a generic prompt.
    local function index(recipe, alias, known)
        local normalized = NormalizeRecipeMatchText(alias)
        if normalized == "" then return end
        local node = recipeIndex
        for word in normalized:gmatch("%S+") do
            if not node[word] then node[word] = {} end
            node = node[word]
        end
        node[1] = normalized
        if known then
            node[2] = node[2] or {}
            node[2][recipe] = true
        end
    end
    for recipe, defaults in pairs(EC.DefaultRecipeTags.enGB) do
        local known = EC.DBChar.RecipeList[recipe]
        local aliases = EC.DB.Custom[recipe]
        local extra = known and (EC.DBChar.NumericTags or {})[recipe]
        local amount = type(extra) == "table" and type(extra[1]) == "string" and extra[1]:match("^(%d+)")
        local function configured(tag)
            -- Keep custom aliases, but suppress shipped Classic amounts that
            -- conflict with the stat value read from this character's recipe.
            local numeric = amount and tag:match("^%s*%+?(%d+)%s")
            if numeric and numeric ~= amount then
                for _,base in ipairs(defaults) do
                    if base == tag:lower() then index(recipe,tag,false); return end
                end
            end
            index(recipe,tag,known)
        end
        if type(aliases) == "string" and aliases:find("%S") then
            for tag in aliases:gmatch("[^,]+") do configured(tag) end
        else
            for _, tag in ipairs(defaults) do configured(tag) end
        end
        if known then
            if type(extra) == "table" then
                for _,tag in ipairs(extra) do index(recipe,tag,true) end
            end
            local link = (EC.DBChar.RecipeLinks or {})[recipe]
            if type(link) == "string" then
                local id = link:match("|Henchant:(%d+)") or link:match("|Hspell:(%d+)")
                if id then spellIndex[tonumber(id)] = recipe end
            end
        end
    end
end

local function IsWordChar(ch)
	return ch ~= nil and ch ~= "" and ch:match("[%w_]") ~= nil
end

local function ContainsLiteralTag(text, tag)
	if type(text) ~= "string" or type(tag) ~= "string" or tag == "" then return false end
	local from = 1
	while true do
		local first, last = text:find(tag, from, true)
		if not first then return false end

		local leftOK = true
		local rightOK = true
		if IsWordChar(tag:sub(1, 1)) and first > 1 then
			leftOK = not IsWordChar(text:sub(first - 1, first - 1))
		end
		if IsWordChar(tag:sub(-1)) and last < #text then
			rightOK = not IsWordChar(text:sub(last + 1, last + 1))
		end

		if leftOK and rightOK then return true end
		from = first + 1
	end
end

-- Recipe aliases without a numeric value must not match inside a request that
-- explicitly qualifies that same phrase with a number. Example: a character
-- who knows "Strength bracer" must NOT treat "+9 strength to bracer" as
-- that lower enchant. The +9 request belongs to Superior Strength and should
-- only match its explicit numeric alias if the character actually knows it.
local ranks = {minor=true,lesser=true,greater=true,major=true,superior=true,
    excellent=true,mighty=true,powerful=true,exceptional=true}
local function InviteCustomer(name)
    if EC.DBChar.Debug or EC.DBChar.Stop then return end
    local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    if invite and not pcall(invite,name) then print("Enchanter invite failed.") end
end

local function SendWhisper(message, playerName)
    if EC.DBChar.Debug or EC.DBChar.Stop then return false end
	if type(message) ~= "string" or message == "" then return end
	if type(playerName) ~= "string" or playerName == "" then return end

    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if not send or #message > 255 or message:find("[\r\n]") then
        print("|cFFFFD100Enchanter:|r Cannot send whisper. Check the message length and chat API.")
        return false
    end
    local ok = pcall(send,message,"WHISPER",nil,playerName)
    if not ok then print("|cFFFFD100Enchanter:|r Whisper failed.") end
    return ok
end

local function NormalizePlayerName(name)
	if type(name) ~= "string" then return "" end
	return name:lower()
end

local function IsBlacklistedPlayer(name)
	local normalizedName = NormalizePlayerName(name)
	if normalizedName == "" then return false end

	
	local baseName = not EC.IsForever and normalizedName:match("^([^%-]+)%-")
    for _, blockedName in ipairs(EC.BlacklistCompiled) do
		if normalizedName == blockedName or baseName == blockedName then
			return true
		end
	end
	return false
end

local function HasRecentResponse(name)
	local key = NormalizePlayerName(name)
	local rejectUntil = EC.ManualRejectCooldowns[key]
	if type(rejectUntil) == "number" then
		if GetTime() < rejectUntil then return true end
		EC.ManualRejectCooldowns[key] = nil
	end

	local lastResponse = EC.PlayerList[name]
	if type(lastResponse) ~= "number" then return false end

	if GetTime() - lastResponse >= PLAYER_RESPONSE_COOLDOWN then
		EC.PlayerList[name] = nil
		return false
	end
	return true
end

local function MarkPlayerResponded(name)
	EC.PlayerList[name] = GetTime()
end

local function IsManualRejectPhrase(message)
	local normalized = NormalizeManualRejectText(message)
	if normalized == "" then return false end
	for _, phrase in ipairs(EC.ManualRejectPhrasesCompiled or {}) do
		if normalized == phrase then return true end
	end
	return false
end

local function ApplyManualRejectCooldown(name)
	local key = NormalizePlayerName(name)
	if key == "" then return end
	local minutes = tonumber(EC.DB.ManualRejectCooldownMinutes) or 5
	minutes = math.max(0, minutes)
	if minutes <= 0 then return end
	EC.PlayerList[name] = nil
    EC.ManualRejectCooldowns[key] = GetTime() + (minutes * 60)
	-- The pending follow-up is finished once the enchanter manually declines it.
	EC.PendingLfWhispers[key] = nil
	if EC.DBChar.Debug == true then
		print(string.format("Manual rejection cooldown: %s for %.1f minute(s)", name, minutes))
	end
end

local function IsGenericEnchantRequest(message)
	if type(message) ~= "string" then return false end
	local normalized = message:lower()
	for _, phrase in ipairs(EC.EnchanterTagsCompiled or {}) do
		if ContainsLiteralTag(normalized, phrase) then return true end
	end
	return false
end

local LF_WHISPER_REPLY_TIMEOUT = 180

local function PendingWhisperKey(name)
	local normalizedName = NormalizePlayerName(name)
	if normalizedName == "" then return "" end
	return normalizedName
end

local function MarkPendingLfWhisper(name)
	local key = PendingWhisperKey(name)
	if key == "" then return end
	EC.PendingLfWhispers[key] = {
		Name = name,
		AskedAt = GetTime(),
	}
end

local function TakePendingLfWhisper(name)
	local key = PendingWhisperKey(name)
	if key == "" then return nil end

	local pending = EC.PendingLfWhispers[key]
	if not pending then return nil end

	if type(pending.AskedAt) ~= "number" or GetTime() - pending.AskedAt > LF_WHISPER_REPLY_TIMEOUT then
		EC.PendingLfWhispers[key] = nil
		return nil
	end

	-- A pending prompt is single-use: the next whisper is treated as their
	-- answer to "what do you need?" and cannot repeatedly trigger invites.
	EC.PendingLfWhispers[key] = nil
	return pending
end

local function FindKnownRecipeMatches(message)
    local matches, count, specific = {}, 0, false
    local words = {}
    for word in NormalizeRecipeMatchText(message):gmatch("%S+") do words[#words+1] = word end
    local i = 1
    while i <= #words do
        local node, best, last = recipeIndex, nil, i
        for j = i, #words do
            node = node[words[j]]
            if not node then break end
            if node[1] then best, last = node, j end
        end
        if best then
            specific = true
            local prev = words[i-1]
            if best[2] and not ranks[prev] and
                (not prev or not prev:match("^%d+$") or best[1]:find("%d")) then
                for recipe in pairs(best[2]) do
                    if not matches[recipe] then
                        matches[recipe] = best[1]
                        count = count + 1
                    end
                end
            end
        end
        i = last + 1
    end
    return matches, count, specific
end

function EC.Preview(query)
    local matches, count = FindKnownRecipeMatches(query)
    print("|cFFFFD100Enchanter preview|r - "..count.." known enchant(s)")
    for name in pairs(matches) do
        print((EC.DBChar.RecipeLinks[name] or name).." - "..(EC.DBChar.RecipeMats[name] or "Materials unavailable"))
    end
    return count
end

local function SendRecipeResponse(name, recipeName)
	local recipeDisplay = EC.DBChar.RecipeLinks[recipeName] or recipeName
	local linkedMats = EC.DBChar.RecipeMatsLinks and EC.DBChar.RecipeMatsLinks[recipeName]
	local plainMats = EC.DBChar.RecipeMats and EC.DBChar.RecipeMats[recipeName]

	if linkedMats and linkedMats ~= "" and #linkedMats <= 234 then
		local combinedMessage = EC.DB.MsgPrefix .. recipeDisplay .. " - Mats: " .. linkedMats

		-- Hyperlinks are much longer internally than their visible text.
		if #combinedMessage <= 240 then
			SendWhisper(combinedMessage, name)
		else
			SendWhisper(EC.DB.MsgPrefix .. recipeDisplay, name)
			SendWhisper("Mats: " .. linkedMats, name)
		end
		return
	end

	if plainMats and plainMats ~= "" then
		local intro = EC.DB.MsgPrefix .. recipeDisplay
        if #intro + #plainMats + 9 <= 240 then
            SendWhisper(intro .. " - Mats: " .. plainMats, name)
        else
            SendWhisper(intro,name)
            SendWhisper("Mats: "..plainMats,name)
        end
		return
	end

	SendWhisper(EC.DB.MsgPrefix .. recipeDisplay .. " - Mats unavailable; please ask me to rescan.", name)
end

-- Sends a msg with the enchanting links that enchanter is capable of doing
function EC.SendMsg(name)
	if EC.LfRecipeList[name] == nil then
		return
	end

	for recipeName in pairs(EC.LfRecipeList[name]) do
		if EC.DBChar.Debug == true then
			local linkedMats = EC.DBChar.RecipeMatsLinks and EC.DBChar.RecipeMatsLinks[recipeName]
			local plainMats = EC.DBChar.RecipeMats and EC.DBChar.RecipeMats[recipeName]
			print("Debug mode: would whisper to " .. name .. ": " .. recipeName
				.. " | Mats: " .. tostring(linkedMats or plainMats))
		else
			SendRecipeResponse(name, recipeName)
		end
	end

	EC.LfRecipeList[name] = nil
end

-- For a message it will attempt to filter the request based on any of the words in EC.PrefixTags
-- If the message contains any of those words it will then attempt to check if any of the users recipes(tags) are contained in the message
-- If their is, it will then invite and message the user with a link to all desired recipes that the enchanter is capable of doing
function EC.ParseMessage(msg, name)
	if EC.Initialized==false or name==nil or name=="" or msg==nil or msg=="" or string.len(msg)<4 or EC.DBChar.Stop == true then
		return
	end
	local msgParse = msg:lower()
	local isGenericEnchantRequest = IsGenericEnchantRequest(msgParse)
	local isRequestValid = isGenericEnchantRequest
	if not isRequestValid then
		for _, v in ipairs(EC.PrefixTagsCompiled) do
			if ContainsLiteralTag(msgParse, v) then -- prevents LF matching LFW, etc.
				isRequestValid = true
				break
			end
		end
	end

	if IsBlacklistedPlayer(name) then
		if EC.DBChar.Debug == true then
			print("Ignoring blacklisted player: " .. name)
		end
		return
	end

	if isRequestValid == false then return end
	local matches, count, hasSpecificEnchant = FindKnownRecipeMatches(msgParse)
    if count > 0 then
        EC.LfRecipeList[name] = matches
        if EC.DBChar.Debug then
            for recipe,tag in pairs(matches) do print("Matched "..tag.." -> "..recipe) end
        end
        -- This check is in case there is a bug and it wrongly matches we don't continue spamming invite to the same user every time they post
		if not HasRecentResponse(name) then 
			if EC.DBChar.Debug == true then
				print("Request from " .. name .. ": " .. msg)
			end

			MarkPlayerResponded(name)
			local responseStamp = EC.PlayerList[name]

			if EC.DBChar.Debug ~= true then
				-- Whisper first so grouped players still receive the response.
				EC.SendMsg(name)
				if EC.DB.AutoInvite then
					local delay = math.max(0, tonumber(EC.DB.InviteTimeDelay) or 0)
					C_Timer.After(delay, function()
						if EC.Initialized
							and not EC.DBChar.Stop
							and EC.DB.AutoInvite
							and not EC.DBChar.Debug and not IsBlacklistedPlayer(name)
                    and EC.PlayerList[name] == responseStamp then
							InviteCustomer(name)
						end
					end)
				end
			else
				EC.LfRecipeList[name] = nil
                print("Debug mode: suppressed Invite and Whisper to " .. name)
			end
		else
			-- Due to the laziness of keeping the whole recipe storage thing, this is an optimization to clear it for users that have already been invited
			EC.LfRecipeList[name] = nil
		end
	elseif isGenericEnchantRequest and EC.DB.WhisperLfRequests and not EC.DBChar.Debug and not HasRecentResponse(name) then
		-- A message can contain both a generic phrase ("LF enchanter") and a
		-- specific enchant alias. If the specific enchant is not known, do not
		-- fall back to the generic "what do you need?" whisper.
		
		if hasSpecificEnchant then
			if EC.DBChar.Debug == true then
				print("Ignoring specific enchant request for an unknown recipe from " .. name .. ": " .. msg)
			end
			return
		end

		if isGenericEnchantRequest then
			MarkPlayerResponded(name)
			local responseStamp = EC.PlayerList[name]
			local delay = math.max(0, tonumber(EC.DB.WhisperTimeDelay) or 0)
			C_Timer.After(delay, function()
				if EC.Initialized
					and not EC.DBChar.Stop
					and EC.DB.WhisperLfRequests
					and not EC.DBChar.Debug and not IsBlacklistedPlayer(name)
                    and EC.PlayerList[name] == responseStamp then
					if SendWhisper(EC.DB.LfWhisperMsg, name) then MarkPendingLfWhisper(name) end
				end
			end)
		end
	end
end

local function HandleLfWhisperReply(msg, name)
	if not EC.Initialized or EC.DBChar.Stop == true then return end
	if type(msg) ~= "string" or msg == "" or type(name) ~= "string" or name == "" then return end
	if IsBlacklistedPlayer(name) then return end

	local pending = TakePendingLfWhisper(name)
	if not pending then return end

	local matches, matchCount = FindKnownRecipeMatches(msg)
	if matchCount == 0 then
		-- Do not auto-reply when the player's wording does not match a known recipe.
		-- Enchant names are often abbreviated or misspelled, so leave unmatched
		-- replies for the enchanter to answer manually instead of falsely saying
		-- the enchant is unavailable.
		if EC.DBChar.Debug == true then
			print("Whisper reply from " .. name .. " did not match a known enchant; leaving for manual response: " .. msg)
		end
		return
	end

	EC.LfRecipeList[name] = matches

	if EC.DBChar.Debug == true then
		print("Whisper reply from " .. name .. " matched " .. matchCount .. " known enchant(s): " .. msg)
		EC.LfRecipeList[name] = nil
		return
	end

	-- The normal recipe response starts with the configured "I can do" prefix
	-- and includes the recipe link/materials where available.
	EC.SendMsg(name)
    MarkPlayerResponded(name)
    local ticket = EC.PlayerList[name]

	if EC.DB.AutoInvite then
		local delay = math.max(0, tonumber(EC.DB.InviteTimeDelay) or 0)
		C_Timer.After(delay, function()
			if EC.Initialized and not EC.DBChar.Stop and EC.DB.AutoInvite and not IsBlacklistedPlayer(name) and EC.PlayerList[name] == ticket then
				InviteCustomer(name)
			end
		end)
	end
end

-- Only the customer's non-traded slot describes an enchant in progress.
-- An existing item-link enchant is not proof of work done in this trade.
local function CaptureTradeEnchant(changedSlot)
    if not trade or trade.closed then return end
    local slot = TRADE_ENCHANT_SLOT or 7
    if Secret(changedSlot) or (changedSlot and changedSlot ~= slot) then return end
    if type(GetTradeTargetItemInfo) ~= "function" then return end
    local ok,item,_,_,_,_,enchant = pcall(GetTradeTargetItemInfo,slot)
    if not ok or Secret(item) or Secret(enchant) then return end
    if type(enchant) == "string" and enchant ~= "" then
        trade.enchant = enchant
    elseif changedSlot == slot or trade.item ~= item then
        trade.enchant = nil
    end
    trade.item = item
end

local function Event_UNIT_SPELLCAST_SUCCEEDED(unit, _, id)
    if not trade or trade.closed or Secret(unit) or Secret(id) or unit ~= "player" then return end
    local name = spellIndex[tonumber(id)]
    if name and (trade.item or not GetTradeTargetItemInfo) then trade.enchant = name end
end

local function CaptureTargetTradeMoney()
    if not trade or trade.closed then return end
    local gold = Read(GetTargetTradeMoney)
    if not Secret(gold) and type(gold) == "number" then trade.gold = gold end
end

local function Event_TRADE_SHOW()
    local name, realm = Read(UnitName,"NPC")
    local _,token = Read(UnitClass,"NPC")
    trade = {before=GetMoney()}
    if not Secret(name) and type(name) == "string" then
        if not EC.IsForever and not Secret(realm) and type(realm) == "string"
            and realm ~= "" and not name:find("-",1,true) then
            name = name .. "-" .. realm
        end
        trade.player = name
    end
    if not Secret(token) then trade.class = token end
    CaptureTargetTradeMoney()
    CaptureTradeEnchant()
end

local function Event_TRADE_ACCEPT_UPDATE()
    CaptureTargetTradeMoney()
    CaptureTradeEnchant()
end

local function Event_TRADE_CLOSED()
    if not trade or trade.closed then return end
    local closed = trade
    closed.closed = true
    -- Completion can arrive on either side of TRADE_CLOSED. A close or
    -- acceptance alone may also mean cancellation.
    C_Timer.After(5,function() if trade == closed then trade = nil end end)
end

local function Event_UI_INFO_MESSAGE(_, message)
    if not trade or Secret(message) or not ERR_TRADE_COMPLETE or message ~= ERR_TRADE_COMPLETE then return end
    local completed = trade
    trade = nil
    if not completed.enchant then return end
    local function save(gold)
        RecordEarnings(gold, completed.player, completed.enchant, completed.class)
    end
    if completed.gold ~= nil then
        save(completed.gold)
    else
        -- Wallet fallback is restricted to confirmed trades with no offer API.
        save(math.max(0,GetMoney()-completed.before))
    end
end

-- Parse chat from ChatFrame message filters, NOT from the raw CHAT_MSG_*
-- events.  Raw events are delivered even for messages Blizzard later hides
-- (spam/filtering), which caused invisible messages to trigger whispers and
-- party invites.  A ChatFrame filter only sees messages as they pass through
-- the normal chat display pipeline.
local SeenChatLineIDs = {}
local LastSeenCleanup = 0

local function WasChatLineHandled(lineID)
	if not lineID or lineID == 0 then return false end
	if SeenChatLineIDs[lineID] then return true end
	SeenChatLineIDs[lineID] = GetTime()

	local now = GetTime()
	if now - LastSeenCleanup > 60 then
		LastSeenCleanup = now
        for player, stamp in pairs(EC.PlayerList) do
            if now-stamp > math.max(PLAYER_RESPONSE_COOLDOWN,tonumber(EC.DB.InviteTimeDelay) or 0,tonumber(EC.DB.WhisperTimeDelay) or 0)+5 then EC.PlayerList[player]=nil end
        end
        for key, record in pairs(EC.PendingLfWhispers) do
            if now-record.AskedAt > LF_WHISPER_REPLY_TIMEOUT then EC.PendingLfWhispers[key]=nil end
        end
        for key, untilTime in pairs(EC.ManualRejectCooldowns) do
            if now>=untilTime then EC.ManualRejectCooldowns[key]=nil end
        end
		for id, stamp in pairs(SeenChatLineIDs) do
			if now - stamp > 120 then SeenChatLineIDs[id] = nil end
		end
	end
	return false
end

local function EnchanterChatFilter(self, event, msg, name, languageName, channelName,
	playerName2, specialFlags, zoneChannelID, channelIndex, channelBaseName,
	unused, lineID, guid, ...)
	if issecretvalue and (issecretvalue(msg) or issecretvalue(name) or issecretvalue(zoneChannelID) or issecretvalue(lineID)) then return false end
    if not EC.Initialized or EC.DBChar.Stop == true or type(msg) ~= "string" or type(name) ~= "string" then return false end

	-- For numbered channels keep the original scope: General/Trade/local
	-- channel IDs plus custom channels (0). Say/Yell do not use zoneChannelID.
	if event == "CHAT_MSG_CHANNEL" and zoneChannelID ~= 0 and zoneChannelID ~= 1 and zoneChannelID ~= 2 then
		return false
	end

	-- The same line can be routed to more than one chat frame. Parse it once.
	if WasChatLineHandled(lineID) then return false end
    if not Secret(guid) and guid and UnitGUID and guid == UnitGUID("player") then return false end

	EC.ParseMessage(msg, name)
	return false -- never hide or alter the player's chat message
end


local function EnchanterWhisperFilter(self, event, msg, name, ...)
    if issecretvalue and (issecretvalue(msg) or issecretvalue(name)) then return false end
	-- Unlike public chat parsing, whisper handling is gated by a short-lived
	-- prompt record, so only someone we just asked "what do you need?" can
	-- enter this follow-up flow. The whisper is never hidden or modified.
	HandleLfWhisperReply(msg, name)
	return false
end

local function EnchanterOutgoingWhisperFilter(self, event, msg, name, ...)
    if issecretvalue and (issecretvalue(msg) or issecretvalue(name)) then return false end
	-- If the enchanter manually sends one of their configured decline phrases,
	-- suppress further LF auto-responses to that recipient for the configured time.
	if EC.Initialized and EC.DBChar.Stop ~= true and IsManualRejectPhrase(msg) then
		ApplyManualRejectCooldown(name)
	end
	return false
end

local function Event_ADDON_LOADED(arg1)
	if arg1 == TOCNAME then
		EC.Init()
	end
end

local function Event_PLAYER_LOGOUT()
	CommitCurrentSession()
end

local loginStatusShown = false
local function Event_PLAYER_ENTERING_WORLD(isInitialLogin, isReloadingUi)
	-- PLAYER_ENTERING_WORLD distinguishes a real login from /reload on Classic.
	-- Only announce once on an actual login, and only while listening is enabled.
	if loginStatusShown or not isInitialLogin or isReloadingUi then return end
	loginStatusShown = true
	if EC.Initialized and EC.IsListening and EC.IsListening() then
		print("|cFFFFD100Enchanter:|r Enabled and listening for enchanting requests.")
	end
end



function EC.OnLoad()
    EC.Tool.RegisterEvent("ADDON_LOADED",Event_ADDON_LOADED)
	-- Do not register raw CHAT_MSG_* events here. See EnchanterChatFilter above.
	local ChatFrame_AddMessageEventFilter = _G.ChatFrame_AddMessageEventFilter or (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter)
    if ChatFrame_AddMessageEventFilter then
		ChatFrame_AddMessageEventFilter("CHAT_MSG_CHANNEL", EnchanterChatFilter)
		ChatFrame_AddMessageEventFilter("CHAT_MSG_SAY", EnchanterChatFilter)
		ChatFrame_AddMessageEventFilter("CHAT_MSG_YELL", EnchanterChatFilter)
		ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER", EnchanterWhisperFilter)
		ChatFrame_AddMessageEventFilter("CHAT_MSG_WHISPER_INFORM", EnchanterOutgoingWhisperFilter)
	else
		print("|cFFFF1C1CEnchanter:|r Chat filtering API unavailable; automatic chat matching disabled for safety.")
	end
	EC.Tool.RegisterEvent("TRADE_SHOW",Event_TRADE_SHOW)
	EC.Tool.RegisterEvent("TRADE_ACCEPT_UPDATE",Event_TRADE_ACCEPT_UPDATE)
	EC.Tool.RegisterEvent("TRADE_MONEY_CHANGED",CaptureTargetTradeMoney)
	EC.Tool.RegisterEvent("TRADE_TARGET_ITEM_CHANGED",CaptureTradeEnchant)
	EC.Tool.RegisterEvent("UNIT_SPELLCAST_SUCCEEDED",Event_UNIT_SPELLCAST_SUCCEEDED)
	EC.Tool.RegisterEvent("TRADE_CLOSED",Event_TRADE_CLOSED)
	EC.Tool.RegisterEvent("UI_INFO_MESSAGE",Event_UI_INFO_MESSAGE)
	EC.Tool.RegisterEvent("PLAYER_LOGOUT",Event_PLAYER_LOGOUT)
	EC.Tool.RegisterEvent("PLAYER_ENTERING_WORLD",Event_PLAYER_ENTERING_WORLD)
end
