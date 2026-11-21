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
    return info and HP.Text(info.name) or tostring(map)
end

function HP.Waypoint(spot, title)
    if not spot or not spot.map or not spot.x or not spot.y then return false end
    if TomTom and type(TomTom.AddWaypoint) == "function" then
        local uid = HP.Call(TomTom.AddWaypoint, TomTom, spot.map, spot.x, spot.y, {title=title})
        if uid then return true end
    end
    local point = HP.Call(UiMapPoint and UiMapPoint.CreateFromCoordinates, spot.map, spot.x, spot.y)
    if not (point and C_Map and C_Map.SetUserWaypoint) then return false end
    local ok = pcall(C_Map.SetUserWaypoint, point)
    if ok and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    end
    return ok
end

function HP.DisplayNumber(value)
    if value == nil then return "—" end
    return HP.Call(BreakUpLargeNumbers, math.floor(value)) or tostring(math.floor(value))
end

function HP.Money(value)
    if value == nil then return "—" end
    return HP.Call(GetCoinTextureString, value, 12) or tostring(value).."c"
end
