--constants
BRMacro_Icon = 352;
BRMacro_Header = "/bloody toggle [btn:2]\n/stopmacro [btn:2]\n/cleartarget";
BRMacro_Target = "/target %s";
BRMacro_Footer = strjoin(' ', format("/stopmacro [noexists]\n/tell %s", UnitName("player")), "> %t <\n/script PlaySound(\"RaidWarning\")");
BRMacro_Footer_Empty = strjoin(' ', '/script print("', BRMacro_Empty, '")');

--variables
local lastZone = "";

function BloodyRare_OnLoad()
	SLASH_BLOODYRARE1 = "/bloodyrare";
	SLASH_BLOODYRARE2 = "/bloody"; -- A shortcut or alias
	SlashCmdList["BLOODYRARE"] = BloodyRare_OnSlash;
	
	BloodyRare_Active = false;
	BloodyRare_HideEmptyMsg = false;
	
	--convert all zone names to lower-case
	tmp_zoneTable = {};
	for zone,names in pairs(BloodyRare_ZoneRareTable) do
		if type(zone) == "string" then
			tmp_zoneTable[strlower(zone)] = names;
		end
	end;
	BloodyRare_ZoneRareTable = nil;
	BloodyRare_ZoneRareTable = tmp_zoneTable;
end

function BloodyRare_OnEvent(event)
	if BloodyRare_Active and not InCombatLockdown() then
		BloodyRare_UpdateMacro(false);
	end
end

function BloodyRare_UpdateMacro(forceUpdate)
	--zone info
	local rawZone = GetRealZoneText();
	if not rawZone or rawZone == "" then
		return;
	end
	local zoneText = strlower(rawZone);
	local zoneChanged = not (zoneText == lastZone);
	if zoneChanged then
		lastZone = zoneText;
	end
	
	if zoneChanged or forceUpdate then
		--the macro
		local macroi = GetMacroIndexByName(BRMacro_Name);
		if not (macroi > 0) then
			CreateMacro(BRMacro_Name, BRMacro_Icon, BRMacro_Empty);
			macroi = GetMacroIndexByName(BRMacro_Name);
			print(BRNew_Info);
		end

		--iterate creatures
		local zoneMobs = BloodyRare_ZoneRareTable[zoneText];
		local infoString = format(BRZone_Info, zoneText);
		if not ( zoneMobs == nil ) then
			local mbody = BRMacro_Header;
			for index,mob in pairs(zoneMobs) do
				mbody = strjoin("\n", mbody, format(BRMacro_Target, mob) );
				if (index > 1) then
					infoString = strjoin(", ", infoString, mob);
				else
					infoString = strjoin(" ", infoString, mob);
				end
			end
			mbody = strjoin("\n", mbody, BRMacro_Footer);
			EditMacro(macroi, BRMacro_Name, BRMacro_Icon, mbody);
		elseif BloodyRare_HideEmptyMsg then
			EditMacro(macroi, BRMacro_Name, BRMacro_Icon, '');
		else
			EditMacro(macroi, BRMacro_Name, BRMacro_Icon, BRMacro_Footer_Empty); -- Modified by Boukhis / SURAMAR
		end
		
		print(infoString);
	end
end

function BloodyRare_OnSlash(cmd)
	if (cmd == 'on') then
		BloodyRare_Active = true;
		print(BRSlash_Action_On);
		BloodyRare_UpdateMacro(true);
	elseif (cmd == 'off') then
		BloodyRare_Active = false;
		print(BRSlash_Action_Off);
	elseif (cmd == 'toggle') then
		if BloodyRare_Active then
			BloodyRare_OnSlash('off');
		else
			BloodyRare_OnSlash('on');
		end
	elseif (cmd == 'hideempty') then
		BloodyRare_HideEmptyMsg = not BloodyRare_HideEmptyMsg;
		print(BRSlash_Action_Hideempty .. tostring(BloodyRare_HideEmptyMsg));
		BloodyRare_UpdateMacro(true);
	elseif BloodyRare_Active then
		str_usage = BRSlash_Info_On ..'\n'.. BRSlash_Info_Usage;
		print(str_usage);
	else
		str_usage = BRSlash_Info_Off ..'\n'.. BRSlash_Info_Usage;
		print(str_usage);
	end
end
