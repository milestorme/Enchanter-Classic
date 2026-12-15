-- English equipment patterns for 1.60.1. Only the character scan grants
-- eligibility to answer requests. These tables never write to RecipeList.
-- Catalogue: wowforeverclasses.com/articles/enchants-by-slot-wow-forever
-- Slot aliases: eternadex.com/en/verzauberungen/
local _, EC = ...
if not EC.IsForever then return end

local recipes = EC.DefaultRecipeTags.enGB
-- Classic health and mana names were replaced by stamina and intellect.
-- Keep saved custom aliases intact. Scanning never modifies the pattern list.
for _, name in ipairs({
    "Enchant Bracer - Minor Health",
    "Enchant Chest - Greater Health",
    "Enchant Chest - Greater Mana",
    "Enchant Chest - Health",
    "Enchant Chest - Lesser Health",
    "Enchant Chest - Major Health",
    "Enchant Chest - Major Mana",
    "Enchant Chest - Mana",
    "Enchant Chest - Minor Health",
    "Enchant Chest - Minor Mana",
    "Enchant Chest - Superior Health",
    "Enchant Chest - Superior Mana",
}) do recipes[name] = nil end

-- Forever has two distinct speed ranks. Classic's generic phrases now
-- belong to Speed, while the lower rank requires the word "minor".
recipes["Enchant Boots - Minor Speed"] = EC.Tool.Split(
    "enchant boots - minor speed,minor speed,minor speed boots,boots minor speed,minor speed boot,boot minor speed,minor speed feet", ",")
-- Each entry is a fixed list of editable auto-invite phrases, independent of scan data.
local patterns = {
    ["Enchant 2H Weapon - Grand Arcanist"] = "enchant 2h weapon - grand arcanist,grand arcanist 2h,2h grand arcanist,grand arcanist 2h weapon,2h weapon grand arcanist,grand arcanist 2h wep,2h wep grand arcanist,grand arcanist two hand,two hand grand arcanist,grand arcanist two handed,two handed grand arcanist,grand arcanist,2h arcanist",
    ["Enchant 2H Weapon - Grand Inquisitor"] = "enchant 2h weapon - grand inquisitor,grand inquisitor 2h,2h grand inquisitor,grand inquisitor 2h weapon,2h weapon grand inquisitor,grand inquisitor 2h wep,2h wep grand inquisitor,grand inquisitor two hand,two hand grand inquisitor,grand inquisitor two handed,two handed grand inquisitor,grand inquisitor,2h inquisitor",
    ["Enchant 2H Weapon - Lesser Agility"] = "enchant 2h weapon - lesser agility,lesser agility 2h,2h lesser agility,lesser agility 2h weapon,2h weapon lesser agility,lesser agility 2h wep,2h wep lesser agility,lesser agility two hand,two hand lesser agility,lesser agility two handed,two handed lesser agility,lesser agi 2h,2h lesser agi,lesser agi 2h weapon,2h weapon lesser agi,lesser agi 2h wep,2h wep lesser agi,lesser agi two hand,two hand lesser agi,lesser agi two handed,two handed lesser agi,lesser agi 2 hander",
    ["Enchant 2H Weapon - Lesser Strength"] = "enchant 2h weapon - lesser strength,lesser strength 2h,2h lesser strength,lesser strength 2h weapon,2h weapon lesser strength,lesser strength 2h wep,2h wep lesser strength,lesser strength two hand,two hand lesser strength,lesser strength two handed,two handed lesser strength,lesser str 2h,2h lesser str,lesser str 2h weapon,2h weapon lesser str,lesser str 2h wep,2h wep lesser str,lesser str two hand,two hand lesser str,lesser str two handed,two handed lesser str,lesser str 2 hander",
    ["Enchant 2H Weapon - Mighty Healing Power"] = "enchant 2h weapon - mighty healing power,mighty healing power 2h,2h mighty healing power,mighty healing power 2h weapon,2h weapon mighty healing power,mighty healing power 2h wep,2h wep mighty healing power,mighty healing power two hand,two hand mighty healing power,mighty healing power two handed,two handed mighty healing power,mighty healing power,100 healing 2h,mighty healing 2h,100 heal 2h,2h 100 healing,100 healing",
    ["Enchant 2H Weapon - Mighty Spell Power"] = "enchant 2h weapon - mighty spell power,mighty spell power 2h,2h mighty spell power,mighty spell power 2h weapon,2h weapon mighty spell power,mighty spell power 2h wep,2h wep mighty spell power,mighty spell power two hand,two hand mighty spell power,mighty spell power two handed,two handed mighty spell power,mighty spell power,mighty spellpower,55 sp 2h,55 spell power 2h,mighty sp 2h,55 spellpower,55 sp,2h 55 sp",
    ["Enchant 2H Weapon - Spellblasting"] = "enchant 2h weapon - spellblasting,spellblasting 2h,2h spellblasting,spellblasting 2h weapon,2h weapon spellblasting,spellblasting 2h wep,2h wep spellblasting,spellblasting two hand,two hand spellblasting,spellblasting two handed,two handed spellblasting,spellblasting,spell blasting,65 sp,65 spellpower,65 spell power,65 sp 2h,2h 65 sp,65 spell power 2h",
    ["Enchant 2H Weapon - Strength"] = "enchant 2h weapon - strength,strength 2h,2h strength,strength 2h weapon,2h weapon strength,strength 2h wep,2h wep strength,strength two hand,two hand strength,strength two handed,two handed strength,str 2h,2h str,str 2h weapon,2h weapon str,str 2h wep,2h wep str,str two hand,two hand str,str two handed,two handed str,25 str 2h,25 strength 2h,25 str two hand,2h 25 str",
    ["Enchant Boots - Speed"] = "enchant boots - speed,speed boots,boots speed,speed boot,boot speed,speed feet,run speed boots,boots run speed",
    ["Enchant Bracer - Agility"] = "enchant bracer - agility,agility bracer,bracer agility,agility bracers,bracers agility,agility wrist,wrist agility,agi bracer,bracer agi,agi bracers,bracers agi,agi wrist,wrist agi",
    ["Enchant Bracer - Greater Agility"] = "enchant bracer - greater agility,greater agility bracer,bracer greater agility,greater agility bracers,bracers greater agility,greater agility wrist,wrist greater agility,greater agi bracer,bracer greater agi,greater agi bracers,bracers greater agi,greater agi wrist,wrist greater agi",
    ["Enchant Bracer - Greater Spellpower"] = "enchant bracer - greater spellpower,greater spellpower bracer,bracer greater spellpower,greater spellpower bracers,bracers greater spellpower,greater spellpower wrist,wrist greater spellpower,greater spell power bracer,bracer greater spell power,greater sp bracer,16 sp bracer,16 spell power bracer,16 spellpower bracer,16 sp wrist,bracer 16 sp",
    ["Enchant Bracer - Inferior Stamina"] = "enchant bracer - inferior stamina,inferior stamina bracer,bracer inferior stamina,inferior stamina bracers,bracers inferior stamina,inferior stamina wrist,wrist inferior stamina,inferior stam bracer,bracer inferior stam,inferior stam bracers,bracers inferior stam,inferior stam wrist,wrist inferior stam",
    ["Enchant Bracer - Lesser Agility"] = "enchant bracer - lesser agility,lesser agility bracer,bracer lesser agility,lesser agility bracers,bracers lesser agility,lesser agility wrist,wrist lesser agility,lesser agi bracer,bracer lesser agi,lesser agi bracers,bracers lesser agi,lesser agi wrist,wrist lesser agi,4 agi bracer,4 agility bracer,4 agi wrist,bracer 4 agi",
    ["Enchant Bracer - Lesser Healing Power"] = "enchant bracer - lesser healing power,lesser healing power bracer,bracer lesser healing power,lesser healing power bracers,bracers lesser healing power,lesser healing power wrist,wrist lesser healing power,lesser healing bracer,16 healing bracer,16 heal bracer,16 healing wrist",
    ["Enchant Bracer - Minor Healing Power"] = "enchant bracer - minor healing power,minor healing power bracer,bracer minor healing power,minor healing power bracers,bracers minor healing power,minor healing power wrist,wrist minor healing power,minor healing bracer,8 healing bracer,8 heal bracer,8 healing wrist",
    ["Enchant Bracer - Minor Intellect"] = "enchant bracer - minor intellect,minor intellect bracer,bracer minor intellect,minor intellect bracers,bracers minor intellect,minor intellect wrist,wrist minor intellect,minor int bracer,bracer minor int,minor int bracers,bracers minor int,minor int wrist,wrist minor int",
    ["Enchant Bracer - Spell Power"] = "enchant bracer - spell power,spell power bracer,bracer spell power,spell power bracers,bracers spell power,spell power wrist,wrist spell power,sp bracer,bracer sp,spellpower bracer,12 sp bracer,12 sp wrist,12 spell power bracer,12 spellpower bracer,bracer 12 sp",
    ["Enchant Bracer - Superior Agility"] = "enchant bracer - superior agility,superior agility bracer,bracer superior agility,superior agility bracers,bracers superior agility,superior agility wrist,wrist superior agility,superior agi bracer,bracer superior agi,superior agi bracers,bracers superior agi,superior agi wrist,wrist superior agi,9 agi bracer,9 agility bracer,9 agi wrist,bracer 9 agi",
    ["Enchant Bracer - Superior Deflection"] = "enchant bracer - superior deflection,superior deflection bracer,bracer superior deflection,superior deflection bracers,bracers superior deflection,superior deflection wrist,wrist superior deflection,superior defense bracer,9 defense bracer,9 def bracer,9 defence bracer",
    ["Enchant Bracer - Superior Intellect"] = "enchant bracer - superior intellect,superior intellect bracer,bracer superior intellect,superior intellect bracers,bracers superior intellect,superior intellect wrist,wrist superior intellect,superior int bracer,bracer superior int,superior int bracers,bracers superior int,superior int wrist,wrist superior int,sup int bracer",
    ["Enchant Chest - Absorption"] = "enchant chest - absorption,absorption chest,chest absorption,absorb chest,chest absorb",
    ["Enchant Chest - Greater Intellect"] = "enchant chest - greater intellect,greater intellect chest,chest greater intellect,greater int chest,chest greater int,greater int tunic",
    ["Enchant Chest - Greater Stamina"] = "enchant chest - greater stamina,greater stamina chest,chest greater stamina,greater stam chest,chest greater stam,greater stam tunic",
    ["Enchant Chest - Inferior Stamina"] = "enchant chest - inferior stamina,inferior stamina chest,chest inferior stamina,inferior stam chest,chest inferior stam",
    ["Enchant Chest - Intellect"] = "enchant chest - intellect,intellect chest,chest intellect,int chest,chest int,intellect tunic",
    ["Enchant Chest - Lesser Intellect"] = "enchant chest - lesser intellect,lesser intellect chest,chest lesser intellect,lesser int chest,chest lesser int",
    ["Enchant Chest - Lesser Stamina"] = "enchant chest - lesser stamina,lesser stamina chest,chest lesser stamina,lesser stam chest,chest lesser stam",
    ["Enchant Chest - Major Intellect"] = "enchant chest - major intellect,major intellect chest,chest major intellect,major int chest,chest major int",
    ["Enchant Chest - Major Stamina"] = "enchant chest - major stamina,major stamina chest,chest major stamina,major stam chest,chest major stam,10 stam chest,10 stamina chest,chest 10 stam",
    ["Enchant Chest - Minor Intellect"] = "enchant chest - minor intellect,minor intellect chest,chest minor intellect,minor int chest,chest minor int",
    ["Enchant Chest - Retricutioner"] = "enchant chest - retricutioner,retricutioner chest,chest retricutioner,retricutioner",
    ["Enchant Chest - Stamina"] = "enchant chest - stamina,stamina chest,chest stamina,stam chest,chest stam,stamina tunic",
    ["Enchant Chest - Superior Intellect"] = "enchant chest - superior intellect,superior intellect chest,chest superior intellect,superior int chest,chest superior int,sup int chest,chest sup int",
    ["Enchant Chest - Superior Stamina"] = "enchant chest - superior stamina,superior stamina chest,chest superior stamina,superior stam chest,chest superior stam,sup stam chest,chest sup stam",
    ["Enchant Cloak - Agility"] = "enchant cloak - agility,agility cloak,cloak agility,agility cape,cape agility,agi cloak,cloak agi,agi cape,cape agi,5 agi cloak,5 agility cloak,5 agi cape,5 agi back,cloak 5 agi,agi back",
    ["Enchant Gloves - Advanced Skinning"] = "enchant gloves - advanced skinning,advanced skinning gloves,gloves advanced skinning,advanced skinning glove,glove advanced skinning,advanced skinning,adv skinning gloves,gloves adv skinning",
    ["Enchant Gloves - Arcane Power"] = "enchant gloves - arcane power,arcane power gloves,gloves arcane power,arcane power glove,glove arcane power,arcane gloves,arcane damage gloves,arcane dmg gloves,gloves arcane",
    ["Enchant Gloves - Holy Power"] = "enchant gloves - holy power,holy power gloves,gloves holy power,holy power glove,glove holy power,holy gloves,holy damage gloves,holy dmg gloves,gloves holy",
    ["Enchant Gloves - Lotus Claw"] = "enchant gloves - lotus claw,lotus claw gloves,gloves lotus claw,lotus claw glove,glove lotus claw,lotus claw,lotus gloves,gloves lotus",
    ["Enchant Gloves - Natural Power"] = "enchant gloves - natural power,natural power gloves,gloves natural power,natural power glove,glove natural power,nature power gloves,nature gloves,nature damage gloves,nature dmg gloves,gloves nature",
    ["Enchant Gloves - Superior Strength"] = "enchant gloves - superior strength,superior strength gloves,gloves superior strength,superior strength glove,glove superior strength,superior str gloves,gloves superior str,superior str glove,glove superior str,sup str gloves,gloves sup str",
    ["Enchant Necklace - Agility"] = "enchant necklace - agility,agility neck,neck agility,agility necklace,necklace agility,agi neck,neck agi,agi necklace,necklace agi,agility amulet",
    ["Enchant Necklace - Deflection"] = "enchant necklace - deflection,deflection neck,neck deflection,deflection necklace,necklace deflection,deflect neck,neck deflect,deflection amulet",
    ["Enchant Necklace - Healing Power"] = "enchant necklace - healing power,healing power neck,neck healing power,healing power necklace,necklace healing power,healing neck,neck healing,11 healing neck,11 heal neck,11 healing necklace,neck 11 healing",
    ["Enchant Necklace - Spell Power"] = "enchant necklace - spell power,spell power neck,neck spell power,spell power necklace,necklace spell power,sp neck,neck sp,spellpower neck,6 sp neck,6 spell power neck,6 spellpower neck,6 sp necklace,neck 6 sp",
    ["Enchant Necklace - Strength"] = "enchant necklace - strength,strength neck,neck strength,strength necklace,necklace strength,str neck,neck str,str necklace,necklace str,strength amulet",
    ["Enchant Off-Hand - Excellent Spirit"] = "enchant off-hand - excellent spirit,excellent spirit off hand,off hand excellent spirit,excellent spirit offhand,offhand excellent spirit,excellent spirit oh,oh excellent spirit,12 spirit oh,12 spirit offhand,excellent spi oh,12 spirit off hand,12 spi oh,oh 12 spirit",
    ["Enchant Off-Hand - Superior Intellect"] = "enchant off-hand - superior intellect,superior intellect off hand,off hand superior intellect,superior intellect offhand,offhand superior intellect,superior intellect oh,oh superior intellect,superior int off hand,off hand superior int,superior int offhand,offhand superior int,superior int oh,oh superior int,9 int oh,9 int offhand,9 int off hand,9 intellect offhand,oh 9 int,offhand 9 int,sup int oh",
    ["Enchant Off-Hand - Wisdom"] = "enchant off-hand - wisdom,wisdom off hand,off hand wisdom,wisdom offhand,offhand wisdom,wisdom oh,oh wisdom,6 int 5 spirit oh,6 int 5 spi offhand",
    ["Enchant Shield - Critical Strike"] = "enchant shield - critical strike,critical strike shield,shield critical strike,crit shield,shield crit",
    ["Enchant Shield - Excellent Stamina"] = "enchant shield - excellent stamina,excellent stamina shield,shield excellent stamina,excellent stam shield,shield excellent stam,12 stam shield,12 stamina shield,shield 12 stam",
    ["Enchant Shield - Law of Nature"] = "enchant shield - law of nature,law of nature shield,shield law of nature,law of nature,nature shield",
    ["Enchant Weapon - Dismantle"] = "enchant weapon - dismantle,dismantle weapon,weapon dismantle,dismantle wep,wep dismantle",
    ["Enchant Weapon - Grand Crusader"] = "enchant weapon - grand crusader,grand crusader weapon,weapon grand crusader,grand crusader wep,wep grand crusader,grand crusader",
    ["Enchant Weapon - Grand Sorcerer"] = "enchant weapon - grand sorcerer,grand sorcerer weapon,weapon grand sorcerer,grand sorcerer wep,wep grand sorcerer,grand sorcerer",
    ["Enchant Weapon - Insight"] = "enchant weapon - insight,insight weapon,weapon insight,insight wep,wep insight,insight enchant",
    ["Enchant Weapon - Recovery"] = "enchant weapon - recovery,recovery weapon,weapon recovery,recovery wep,wep recovery,recovery enchant",
    ["Enchant Weapon - Revelation"] = "enchant weapon - revelation,revelation weapon,weapon revelation,revelation wep,wep revelation,revelation enchant",
}
for name, phrases in pairs(patterns) do
    recipes[name] = EC.Tool.Split(phrases, ",")
end
