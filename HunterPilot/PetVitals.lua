local _, HP = ...
local Number=HP.Number
local red={.86,.25,.25}
local yellow={.88,.67,.21}
local green={.35,.67,.41}

local function secret(value)
    return issecretvalue and issecretvalue(value)
end

local function displayValue(fn,...)
    if type(fn)~="function" then return end
    local ok,value=pcall(fn,...)
    if ok and (secret(value) or Number(value)~=nil) then return value end
end

local healthCurve
local function colorHealth(track,current,maximum)
    if not secret(current) and not secret(maximum) then
        local percent=current/maximum
        local color=percent<=.2 and red or percent<=.5 and yellow or green
        track:SetStatusBarColor(color[1],color[2],color[3])
        return
    end
    local step=Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step
    if not (C_CurveUtil and C_CurveUtil.CreateColorCurve and step and CreateColor and UnitHealthPercent) then
        track:SetStatusBarColor(green[1],green[2],green[3]);return
    end
    -- The client evaluates the hidden percentage for display. Lua never compares or formats the value.
    local ok=pcall(function()
        if not healthCurve then
            local curve=C_CurveUtil.CreateColorCurve()
            curve:SetType(step)
            curve:AddPoint(0,CreateColor(red[1],red[2],red[3],1))
            curve:AddPoint(.200001,CreateColor(yellow[1],yellow[2],yellow[3],1))
            curve:AddPoint(.500001,CreateColor(green[1],green[2],green[3],1))
            healthCurve=curve
        end
        local color=UnitHealthPercent("pet",true,healthCurve)
        track:SetStatusBarColor(color:GetRGBA())
    end)
    if not ok then track:SetStatusBarColor(green[1],green[2],green[3]) end
end

function HP.PaintPetVital(track,pet,label,health)
    if pet then
        local current,maximum
        if health then
            current,maximum=displayValue(UnitHealth,"pet"),displayValue(UnitHealthMax,"pet")
        else
            current=displayValue(UnitPower,"pet",pet.powerType)
            maximum=displayValue(UnitPowerMax,"pet",pet.powerType)
        end
        if (secret(current) or current~=nil) and (secret(maximum) or (maximum and maximum>0)) then
            track:SetMinMaxValues(0,maximum)
            track:SetValue(current)
            track.label:SetFormattedText("%s %d / %d",label,current,maximum)
            if health then colorHealth(track,current,maximum) end
            return
        end
    end
    track:SetMinMaxValues(0,1)
    track:SetValue(0)
    track.label:SetText(label.." —")
    if health then track:SetStatusBarColor(green[1],green[2],green[3]) end
end
