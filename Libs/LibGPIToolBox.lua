-- Enchanter subset of the bundled toolbox.
local TOCNAME, Addon = ...
local Tool = {}
Addon.Tool = Tool
local metadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
Addon.Metadata = {}
for _,key in ipairs({"Title","Version","Author","Notes"}) do
    Addon.Metadata[key] = metadata and metadata(TOCNAME,key) or ""
end

local frame = CreateFrame("Frame")
local handlers = {}
frame:SetScript("OnEvent", function(_,event,...)
    local callback = handlers[event]
    if callback then callback(...) end
end)
function Tool.RegisterEvent(event,fn)
    handlers[event] = fn
    if event == "UNIT_SPELLCAST_SUCCEEDED" and frame.RegisterUnitEvent then
        frame:RegisterUnitEvent(event,"player")
    else
        frame:RegisterEvent(event)
    end
end

function Tool.Combine(values,sep,first,last)
    return table.concat(values,sep or " ",first or 1,last or #values)
end
function Tool.Split(input,sep)
    local list,seen={},{}
    for word in input:gmatch("([^"..(sep or "%s").."]+)") do
        if not seen[word] then list[#list+1]=word; seen[word]=true end
    end
    return list
end

local slash,slashCmd
local function slashUnpack(t,sep)
	local ret=""
	if sep==nil then sep=", " end
	for i=1,#t do
		if i~=1 then ret=ret..sep end
		ret=ret.. t[i]
	end
	return ret
end

function Tool.PrintSlashCommand(prefix,subSlash,p)
	p=p or print
	prefix=prefix or ""
	subSlash=subSlash or slash
	
	local colCmd="|cFFFF9C00"
	
	for i,subcmd in ipairs(subSlash) do
		local words= (type(subcmd[1])=="table") and "|r("..colCmd..slashUnpack(subcmd[1],"|r/"..colCmd).."|r)"..colCmd or subcmd[1]
		if words=="%" then words="<value>" end
		
		if subcmd[2]~=nil and subcmd[2]~="" then 
			p(colCmd.. ((type(slashCmd)=="table" ) and slashCmd[1] or slashCmd).. " ".. prefix .. words .."|r: "..subcmd[2])
		end
		if type(subcmd[3])=="table" then
			
			Tool.PrintSlashCommand(prefix..words.." ",subcmd[3],p)
		end
		
	end
end
local function DoSlash(deep,msg,subSlash)
	for i,subcmd in ipairs(subSlash) do
		local ok=(type(subcmd[1])=="table") and tContains(subcmd[1],msg[deep]) or 
					(subcmd[1]==msg[deep] or (subcmd[1]=="" and msg[deep]==nil))
		if ok then
			if type(subcmd[3])=="function" then
				return subcmd[3](unpack(subcmd,4))
			elseif type(subcmd[3])=="table" then
				return DoSlash(deep+1,msg,subcmd[3])
			end
		end
	end
	Tool.PrintSlashCommand(Tool.Combine(msg," ",1,deep-1).." ",subSlash)
	return nil
end


local function mySlashs(msg)
	if msg=="help" then
		local colCmd="|cFFFF9C00"
		print(("|cFFFF1C1C %s %s by %s"):format(Addon.Metadata.Title, Addon.Metadata.Version, Addon.Metadata.Author))
		print(Addon.Metadata.Notes)
		if type(slashCmd)=="table" then
			print("SlashCommand:",colCmd,slashUnpack(slashCmd,"|r, "..colCmd),"|r")
		end
		
		Tool.PrintSlashCommand()

		
	else
		DoSlash(1,Tool.Split(msg," "),slash)
	end
end
	
function Tool.SlashCommand(cmds,subcommand)
	slash=subcommand
	slashCmd=cmds
	if type(cmds)=="table" then
		for i,cmd in ipairs(cmds) do
			_G["SLASH_"..TOCNAME..i]= cmd
		end
	else
		_G["SLASH_"..TOCNAME.."1"]= cmds
	end
	
	SlashCmdList[TOCNAME]=mySlashs
end

