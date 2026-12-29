local _, HP = ...

function HP.Read(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

function HP.Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d, e, f, g, h, i = pcall(fn, ...)
    if ok then return HP.Read(a), HP.Read(b), HP.Read(c), HP.Read(d), HP.Read(e), HP.Read(f), HP.Read(g), HP.Read(h), HP.Read(i) end
end

function HP.Number(value)
    value = HP.Read(value)
    if type(value) == "number" and value == value and math.abs(value) < math.huge then return value end
end

function HP.Text(value)
    value = HP.Read(value)
    if type(value) == "string" and value ~= "" then return value end
end

function HP.CreatureID(guid)
    guid=HP.Text(guid)
    return guid and tonumber(guid:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-"))
end

function HP.Fold(text)
    text = HP.Text(text) or ""
    return text:gsub("Ä","ae"):gsub("Ö","oe"):gsub("Ü","ue"):gsub("ä","ae"):gsub("ö","oe"):gsub("ü","ue"):gsub("ß","ss"):lower()
end

function HP.SpellName(id, fallback)
    return HP.Text(HP.Call(C_Spell and C_Spell.GetSpellName, id)) or HP.Text(HP.Call(GetSpellInfo, id)) or fallback
end

function HP.ItemName(id, fallback)
    return id and (HP.Text(HP.Call(C_Item and C_Item.GetItemNameByID, id)) or HP.Text(HP.Call(GetItemInfo, id))) or fallback
end

function HP.MapPosition()
    local map = HP.Number(HP.Call(C_Map and C_Map.GetBestMapForUnit, "player"))
    if not map then return end
    local position = HP.Call(C_Map.GetPlayerMapPosition, map, "player")
    local x, y
    if position and position.GetXY then x, y = HP.Call(position.GetXY, position) end
    if HP.Number(x) and HP.Number(y) and x>=0 and x<=1 and y>=0 and y<=1 and (x>0 or y>0) then
        return map, x, y
    end
    return map
end

function HP.MapName(map)
    local info = HP.Call(C_Map and C_Map.GetMapInfo, map)
    return type(info)=="table" and HP.Text(info.name) or tostring(map)
end

function HP.HasLocation(spot)
    if type(spot)~="table" then return false end
    local map,x,y=HP.Number(spot.map),HP.Number(spot.x),HP.Number(spot.y)
    return map~=nil and map>0 and x~=nil and x>=0 and x<=1 and y~=nil and y>=0 and y<=1
end

function HP.Waypoint(spot, title)
    if not HP.HasLocation(spot) then return false end
    title=title or spot.name or "HunterPilot"
    local tomtom=TomTom
    if tomtom and type(tomtom.AddWaypoint)=="function" then
        local uid=HP.Call(tomtom.AddWaypoint,tomtom,spot.map,spot.x,spot.y,
            {title=title,crazy=true,persistent=false,minimap=true,world=true})
        if uid then
            local profile=tomtom.profile or (tomtom.db and tomtom.db.profile)
            local arrow=type(profile)=="table" and profile.arrow
            local arrival=type(arrow)=="table" and HP.Number(arrow.arrival) or 15
            local pointed=true
            if type(tomtom.SetCrazyArrow)=="function" then
                pointed=pcall(tomtom.SetCrazyArrow,tomtom,uid,arrival,title)
            end
            return true,(not pointed or (type(arrow)=="table" and arrow.enable==false)) and "tomtomPin" or "tomtom"
        end
    end
    local point = HP.Call(UiMapPoint and UiMapPoint.CreateFromCoordinates, spot.map, spot.x, spot.y)
    if not (point and C_Map and C_Map.SetUserWaypoint) then return false end
    local ok, result = pcall(C_Map.SetUserWaypoint, point)
    ok=ok and result~=false
    if ok and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    end
    return ok,ok and "native" or nil
end

function HP.DisplayNumber(value)
    if value == nil then return "—" end
    return HP.Call(BreakUpLargeNumbers, math.floor(value)) or tostring(math.floor(value))
end

function HP.Money(value)
    if not HP.Number(value) then return "—" end
    local positive=math.floor(math.abs(value)*100+.5)/100
    local gold=math.floor(positive/10000)
    local silver=math.floor((positive%10000)/100)
    local copper=positive%100
    local amounts={}
    local function add(number, coin)
        local name=string.format("%.2f",number):gsub("0+$",""):gsub("[.,]$","")
        amounts[#amounts+1]=name.."|TInterface\\MoneyFrame\\UI-"..coin.."Icon:12:12:1:0|t"
    end
    if gold>0 then add(gold,"Gold") end
    if silver>0 then add(silver,"Silver") end
    if copper>0 or #amounts==0 then add(copper,"Copper") end
    return (value<0 and "-" or "")..table.concat(amounts," ")
end

function HP.InCombat()
    return HP.Call(InCombatLockdown) == true
end

function HP.SpellIcon(id)
    return HP.Call(C_Spell and C_Spell.GetSpellTexture, id) or HP.Call(GetSpellTexture, id)
end

function HP.SpellRankText(id)
    return HP.Text(HP.Call(C_Spell and C_Spell.GetSpellSubtext, id)) or ""
end

function HP.Knows(id)
    if not id then return false end
    return HP.Call(C_SpellBook and C_SpellBook.IsSpellKnown, id) == true or HP.Call(IsPlayerSpell, id) == true
        or HP.Call(IsSpellKnown, id) == true
end

function HP.DecimalComma()
    local locale = GetLocale and GetLocale()
    return locale == "deDE" or locale == "esES"
end

-- 12345 as 12.345 or 12,345
function HP.Big(value)
    local mark = HP.DecimalComma() and "." or ","
    local text = tostring(math.floor((value or 0) + .5)):reverse():gsub("(%d%d%d)", "%1" .. mark):reverse()
    return (text:gsub("^%" .. mark, ""))
end

function HP.Print(text)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffefd08aHunterPilot|r " .. text) end
end
