local _, HP = ...
local Call, Number = HP.Call, HP.Number

local function canEat(id)
    return Call(C_PetInfo and C_PetInfo.CanPetEatItem,id)==true
end

function HP.PetFoods()
    local foods, seen = {}, {}
    local containers=C_Container or {}
    if Call(InCombatLockdown)==true or Call(UnitExists,"pet")~=true then return foods end
    for bag=0,(NUM_BAG_SLOTS or 4) do
        local slots=Number(Call(containers.GetContainerNumSlots,bag)) or 0
        for slot=1,slots do
            local id=Number(Call(containers.GetContainerItemID,bag,slot))
            if id and id>0 and not seen[id] then
                seen[id]=true
                local name=canEat(id) and HP.ItemName(id)
                if name then foods[#foods+1]={id=id,name=name} end
            end
        end
    end
    table.sort(foods,function(a,b) return a.name<b.name end)
    return foods
end

function HP.NewPetCare(parent)
    local btn=CreateFrame("Button",nil,parent,"SecureActionButtonTemplate,SecureHandlerStateTemplate")
    btn:RegisterForClicks("LeftButtonUp","RightButtonUp")
    btn:SetAttribute("useOnKeyDown",false)
    btn:SetAttribute("spell1",6991)
    btn:SetAttribute("_onstate-feeding",[[
        local food = newstate == "ready" and self:GetAttribute("selected-food")
        self:SetAttribute("target-item1", food or nil)
        self:SetAttribute("type1", food and "spell" or nil)
    ]])
    if RegisterStateDriver then
        RegisterStateDriver(btn,"feeding","[@pet,exists,nodead,nocombat] ready; off")
    end
    return btn
end

function HP.UpdatePetCare(button, pet)
    if Call(InCombatLockdown)==true then return end
    local id=Number(HP.db.petFood)
    local food
    if pet and not pet.dead and id and id>0 and (Number(Call(C_Item and C_Item.GetItemCount,id)) or 0)>0 and canEat(id) then
        food=HP.ItemName(id)
    end
    local item=food and ("item:"..id)
    local feed=button:GetAttribute("state-feeding")=="ready" and item or nil
    if button:GetAttribute("selected-food")~=item then button:SetAttribute("selected-food",item) end
    if button:GetAttribute("target-item1")~=feed then
        button:SetAttribute("target-item1",feed)
        button:SetAttribute("type1",feed and "spell" or nil)
    end
    local heal=HP.SpellName(136)
    if heal and button.heal~=heal then
        button:SetAttribute("type2","macro")
        button:SetAttribute("macrotext2","/cast [@pet,exists,nodead] "..heal)
        button.heal=heal
    end
    button.food=food or nil
end
