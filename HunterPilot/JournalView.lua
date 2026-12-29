local _, HP = ...
local L, Call, Number = HP.L, HP.Call, HP.Number
local accent={.54,.84,.72}
local dim={.64,.70,.73}
local listRows,rowHeight=9,36

local function color(label,rgb)
    label:SetTextColor(rgb[1],rgb[2],rgb[3])
end

local function familyName(name)
    return L(name or "Unknown family")
end

local function beastLevel(beast)
    local level=beast.level
    if not level or level<1 then return L("Level unknown") end
    if beast.minLevel and beast.minLevel<level then
        return L("Level %d–%d"):format(beast.minLevel,level)
    end
    return L("Level %d"):format(level)
end

local function rankTitle(rank)
    return rank.name.." · "..L("Rank %d"):format(rank.rank)
end

local function petLabel(rank,pet)
    if not pet then return L("No active pet") end
    local status,previous=HP.WildRankFit(rank,pet)
    local labels={higher="Pet already knows rank %d",known="Pet knows this rank",family="Pet family cannot learn it",
        later="Matches at pet level %d",missing="Matches your pet · rank missing",lower="Upgrade · pet knows rank %d",
        unknown=pet.stabled and "No saved spellbook. Call this pet once." or "Pet compatibility unconfirmed"}
    return pet.name.." · "..L(labels[status]):format(status=="later" and rank.level or previous),status
end

local function rankAction(view,rank,id,candidates)
    if #candidates==0 then return end
    local function select(pet)
        if HP.SavePetGoal(pet,rank.spell,id) then HP.Open("training") end
    end
    return {label=L("Goal"),run=function(button)
        if #candidates==1 or not (MenuUtil and MenuUtil.CreateContextMenu) then select(candidates[1]);return end
        MenuUtil.CreateContextMenu(button,function(_,root)
            for _,pet in ipairs(candidates) do root:CreateButton(pet.name,function() select(pet) end) end
        end)
    end}
end

local function addDetail(view,title,body,icon,spell,action)
    local ui,parent=view.ui,view.details
    view.used=view.used+1
    local item=view.detailRows[view.used]
    if not item then
        item=ui.surface("Frame",parent)
        item:SetWidth(view.rightWidth-24)
        item.icon=item:CreateTexture(nil,"ARTWORK")
        item.icon:SetSize(22,22)
        item.icon:SetPoint("TOPLEFT",item,"TOPLEFT",8,-7)
        item.title=ui.font(item,"GameFontHighlightSmall",0,6,view.rightWidth-50)
        item.body=ui.font(item,"GameFontDisableSmall",0,23,view.rightWidth-50)
        item.body:SetWordWrap(true)
        item.action=ui.button(item,66,21,"",function(self) if item.onClick then item.onClick(self) end end)
        item.action:SetPoint("TOPRIGHT",item,"TOPRIGHT",-5,-4)
        local hit=CreateFrame("Frame",nil,item)
        hit:SetAllPoints(item.icon)
        hit:EnableMouse(true)
        hit:SetScript("OnEnter",function(self)
            if item.spell then ui.tooltip(self,{spell=item.spell}) end
        end)
        hit:SetScript("OnLeave",ui.hideTooltip)
        view.detailRows[view.used]=item
    end
    item.spell,item.onClick=spell,action and action.run
    item.icon:SetShown(icon~=nil)
    item.icon:SetTexture(icon)
    local inset=icon and 36 or 8
    item.title:ClearAllPoints()
    item.title:SetPoint("TOPLEFT",item,"TOPLEFT",inset,-7)
    item.title:SetWidth(view.rightWidth-24-inset-(action and 76 or 8))
    item.title:SetWordWrap(false)
    item.title:SetText(title)
    item.body:ClearAllPoints()
    item.body:SetPoint("TOPLEFT",item,"TOPLEFT",inset,-24)
    item.body:SetWidth(view.rightWidth-32-inset)
    item.body:SetText(body or "")
    item.action:SetShown(action~=nil)
    if action then item.action:SetText(action.label) end
    item:ClearAllPoints()
    item:SetPoint("TOPLEFT",parent,"TOPLEFT",0,-view.y)
    local height=body and 30+math.max(12,item.body:GetStringHeight() or 0) or 30
    item:SetHeight(height)
    item:Show()
    view.y=view.y+height+5
end

local function addPath(view,path)
    for i,step in ipairs(path.steps) do
        local title=step.item and HP.ItemName(step.item,step.name) or L(step.title)
        local body,action=L(step.text),nil
        local spots=HP.PathSpots(path,step)
        if spots[1] then
            local where=("%.1f / %.1f"):format(spots[1].x*100,spots[1].y*100)
            if #spots>1 then where=(L(spots[1].here and "%d places, nearest %s" or "%d places, one of them %s")):format(#spots,where) end
            body=body.."\n"..HP.MapName(path.map).." · "..where
            action={label=L("Map"),run=function() HP.ShowMap(spots[1],title) end}
        end
        addDetail(view,L("Step %d"):format(i).." · "..title,body,nil,nil,action)
    end
    addDetail(view,L("Mind other hunters"),L(path.warning))
end

local function showDetail(view,entry)
    view.used,view.y=0,0
    local changed=view.modelID~=(entry and entry.id)
    view.hero:SetShown(entry~=nil)
    if entry then
        local beast=entry.beast
        if changed then
            view.modelID,view.facing=entry.id,.32
            Call(view.model.ClearModel,view.model)
            local rendered=type(view.model.SetCreature)=="function" and pcall(view.model.SetCreature,view.model,entry.id)
            view.model:SetShown(rendered)
            if rendered then
                Call(view.model.SetPortraitZoom,view.model,0)
                Call(view.model.SetRotation or view.model.SetFacing,view.model,view.facing,false)
            end
            view.turnLeft:SetShown(rendered)
            view.turnRight:SetShown(rendered)
        end
        local ranks=HP.TamingRanks(entry.id)
        table.sort(ranks,function(a,b)
            if a.spell==entry.matchSpell then return b.spell~=entry.matchSpell end
            if b.spell==entry.matchSpell then return false end
            if a.name~=b.name then return a.name<b.name end
            return a.rank<b.rank
        end)
        view.name:SetText(entry.name)
        view.meta:SetText(familyName(beast.family).." · "..beastLevel(beast)
            ..(beast.class and (" · "..L(beast.class)) or ""))
        local speed,source=HP.JournalAttackSpeed(beast,entry.id)
        view.speed:SetText(speed and L("Attack speed after taming · %s"):format(HP.AttackSpeedText(speed,source))
            or L("Attack speed unconfirmed"))
        view.status:SetText(HP.JournalTamingStatus(entry.id,ranks))
        color(view.status, #ranks>0 and accent or dim)
        view.wish:SetShown(HP.WishCandidate(entry.id)~=nil)
        local path=HP.BeastPath(entry.id)
        if path then addPath(view,path) end
        local forecast=HP.XPBeforeTame(beast,Number(Call(UnitLevel,"player")))
        if forecast and forecast.maxGap>0 then
            local gap=forecast.minGap==forecast.maxGap and tostring(forecast.maxGap)
                or ("%d–%d"):format(forecast.minGap,forecast.maxGap)
            local detail=L("Levels behind you · %s"):format(gap).."\n"
            if forecast.low then
                detail=detail..L("First level · ~%d–%d min from %d comparable runs"):format(forecast.low,forecast.high,forecast.count)
                if forecast.totalLow then
                    detail=detail.."\n"..L("Until your level · ~%d–%d min"):format(forecast.totalLow,forecast.totalHigh)
                end
                if forecast.best and forecast.best.map then detail=detail.."\n"..HP.MapName(forecast.best.map) end
            else detail=detail..L("No comparable XP runs yet") end
            addDetail(view,L("Catch-up before taming"),detail,nil,nil,{label=L("XP"),run=function() HP.Open("catchup") end})
        end
        local pet,others=HP.JournalPets(view.pet)
        for _,rank in ipairs(ranks) do
            local text={L(rank.hunterKnown and "Hunter knows this rank" or "Hunter knowledge not confirmed")}
            local line,status=petLabel(rank,pet)
            text[#text+1]=line
            local candidates={}
            if pet and (pet.petNumber or pet.guid) and status~="family" and status~="known" and status~="higher"
                and HP.GoalRank(rank.spell,pet) then candidates[#candidates+1]=pet end
            for _,other in ipairs(others) do
                local line,status=petLabel(rank,other)
                if status~="family" and status~="known" and status~="higher" then
                    text[#text+1]=(other.stabled and L("Stable") or L("Saved")).." · "..line
                    if (other.petNumber or other.guid) and HP.GoalRank(rank.spell,other) then candidates[#candidates+1]=other end
                end
            end
            addDetail(view,rankTitle(rank),table.concat(text,"\n"),
                Call(C_Spell and C_Spell.GetSpellTexture,rank.spell) or view.ui.icon,rank.spell,
                rankAction(view,rank,entry.id,candidates))
        end
        for _,disputed in ipairs(HP.Reference.disputed[entry.id] or {}) do
            addDetail(view,HP.SpellName(disputed.spell,disputed.name),L("Rank disputed"),nil,disputed.spell)
        end
        -- one row per map: how many places, the nearest first; the map shows all of them
        local spots=HP.JournalLocations(entry.id)
        if #spots==0 then addDetail(view,L("No confirmed location in the reference")) end
        local groups,order={},{}
        for _,spot in ipairs(spots) do
            local group=groups[spot.map]
            if not group then group={};groups[spot.map]=group;order[#order+1]=group end
            group[#group+1]=spot
        end
        for _,group in ipairs(order) do
            local spot=group[1]
            spot.others=group
            local where=("%.1f / %.1f"):format(spot.x*100,spot.y*100)
            if #group>1 then where=(L("%d places, nearest %s")):format(#group,where) end
            addDetail(view,HP.MapName(spot.map),where..(spot.here and (" · "..L("Current zone")) or ""),nil,nil,
                {label=L("Map"),run=function() HP.ShowMap(spot,entry.name) end})
        end
    else
        view.modelID=nil
    end
    for i=view.used+1,#view.detailRows do view.detailRows[i]:Hide() end
    view.details:SetHeight(math.max(1,view.y))
    if changed then view.detailScroll:SetVerticalScroll(0) end
end

local function drawList(view)
    for i,button in ipairs(view.list) do
        local entry=view.results[view.offset+i]
        button.entry=entry
        button:SetShown(entry~=nil)
        if entry then
            button.name:SetText(entry.name)
            local speed=HP.AttackSpeed(entry.id,entry.beast)
            button.meta:SetText(familyName(entry.beast.family).." · "..beastLevel(entry.beast)
                ..(entry.beast.class and (" · "..L(entry.beast.class)) or "")
                ..(speed and (" · "..HP.AttackSpeedText(speed)) or ""))
            -- rare beasts in the silver of their portrait dragon
            if entry.beast.class then button.name:SetTextColor(.78,.85,1) else button.name:SetTextColor(1,1,1) end
            button.selected:SetShown(view.selection==entry.id)
            view.ui.highlight(button,view.selection==entry.id)
        end
    end
    local count=#view.results
    view.range:SetText(count>0 and ("%d–%d / %d"):format(view.offset+1,math.min(view.offset+listRows,count),count) or "0")
    view.previous:SetEnabled(view.offset>0)
    view.next:SetEnabled(view.offset+listRows<count)
    view.empty:SetShown(count==0)
end

local function move(view,delta)
    local last=math.max(0,#view.results-listRows)
    view.offset=math.max(0,math.min(last,view.offset+delta))
    drawList(view)
end

function HP.RenderJournal(view,pet)
    view.pet=pet
    local map=HP.MapPosition()
    local level=Number(Call(UnitLevel,"player"))
    local f=view.filters
    local key=table.concat({map or 0,level or 0,f.family or "",f.zone and 1 or 0,f.level and 1 or 0,
        f.newRank and 1 or 0,f.fast and 1 or 0,f.rare and 1 or 0,HP.JournalDataRevision(),f.query or ""},"\31")
    if key~=view.searchKey then
        view.results=HP.JournalFind(f,map,level)
        view.searchKey=key
    end
    local selected,position
    for i,entry in ipairs(view.results) do
        if entry.id==view.selection then selected,position=entry,i;break end
    end
    selected,position=selected or view.results[1],position or 1
    view.selection=selected and selected.id
    view.offset=math.min(view.offset,math.max(0,#view.results-listRows))
    if view.reveal then
        view.offset=math.max(0,math.min(position-1,#view.results-listRows))
        view.reveal=nil
    end
    drawList(view)
    showDetail(view,selected)
end

local function appendFilters(view,family,ui)
    local filters={
        {"zone","In my zone",92}, {"level","At my level",90}, {"newRank","Unconfirmed hunter ranks",140},
        {"fast","Fastest",70}, {"rare","Rare only",64},
    }
    local x=0
    for _,definition in ipairs(filters) do
        local key,title,width=definition[1],definition[2],definition[3]
        local option=ui.button(view,width,24,L(title),function(self)
            view.filters[key]=not view.filters[key]
            view.offset,view.selection=0,nil
            ui.highlight(self,view.filters[key])
            HP.RenderJournal(view,view.pet)
        end)
        option:SetPoint("TOPLEFT",view,"TOPLEFT",x,-34)
        view.filterButtons[key]=option
        x=x+width+6
    end
end

function HP.CreateJournalView(parent,width,ui)
    local view=CreateFrame("Frame","HunterPilotJournal",parent)
    view:SetPoint("TOPLEFT")
    view:SetSize(width,447)
    view.ui,view.rightWidth=ui,width-217
    view.filters,view.list,view.detailRows,view.filterButtons,view.offset={},{},{},{},0
    local searchBox=ui.surface("Frame",view)
    searchBox:SetPoint("TOPLEFT")
    -- the family choice sits up here, the row below is full of filter buttons
    searchBox:SetSize(width-298,29)
    local search=CreateFrame("EditBox",nil,searchBox)
    view.search=search
    search:SetPoint("TOPLEFT",searchBox,"TOPLEFT",8,-2)
    search:SetPoint("BOTTOMRIGHT",searchBox,"BOTTOMRIGHT",-8,2)
    search:SetAutoFocus(false)
    search:SetFontObject(ChatFontNormal or GameFontHighlightSmall)
    search:SetMaxLetters(80)
    local placeholder=ui.font(searchBox,"GameFontDisableSmall",9,7,width-305)
    placeholder:SetText(L("Search beasts, zones or ranks"))
    search:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    search:SetScript("OnEditFocusGained",function() placeholder:Hide() end)
    search:SetScript("OnEditFocusLost",function(self) placeholder:SetShown(self:GetText()=="") end)
    search:SetScript("OnTextChanged",function(self,byPlayer)
        view.filters.query=self:GetText()
        placeholder:SetShown(self:GetText()=="" and not self:HasFocus())
        -- the client may tell about a text set by the addon a moment later
        if not view.changingQuery and byPlayer~=false then
            view.offset,view.selection=0,nil
            HP.RenderJournal(view,view.pet)
        end
    end)
    local target=ui.button(view,150,29,L("Open target"),function()
        local creature=HP.CreatureID(Call(UnitGUID,"target"))
        if creature and (HP.Reference.wildlife[creature] or HP.db.observedTames[creature]) then
            HP.SelectJournalBeast(view,creature)
        else
            ui.tooltip(view,{title=L("Target not in the journal")})
        end
    end)
    target:SetPoint("TOPRIGHT")
    target:HookScript("OnLeave",ui.hideTooltip)
    local families,seen={},{}
    for _,beast in pairs(HP.Reference.wildlife) do
        if beast.family and not seen[beast.family] then
            families[#families+1]=beast.family
            seen[beast.family]=true
        end
    end
    table.sort(families,function(a,b) return familyName(a)<familyName(b) end)
    local function chooseFamily(value)
        view.filters.family,view.offset,view.selection=value,0,nil
        HP.RenderJournal(view,view.pet)
    end
    local family
    if MenuUtil then
        family=CreateFrame("DropdownButton",nil,view,"WowStyle1DropdownTemplate")
        family:SetSize(130,26)
        family:SetDefaultText(L("All families"))
        family:SetupMenu(function(_,root)
            root:CreateRadio(L("All families"),function() return view.filters.family==nil end,function() chooseFamily(nil) end)
            for _,value in ipairs(families) do
                root:CreateRadio(familyName(value),function() return view.filters.family==value end,function() chooseFamily(value) end)
            end
        end)
    else
        local index=0
        family=ui.button(view,130,26,L("All families"),function(self)
            index=(index+1)%(#families+1)
            chooseFamily(families[index])
            self:SetText(index==0 and L("All families") or familyName(families[index]))
        end)
    end
    view.family=family
    family:SetPoint("TOPLEFT",searchBox,"TOPRIGHT",6,-1)
    appendFilters(view,family,ui)
    local list=ui.surface("Frame",view)
    list:SetSize(207,378)
    list:SetPoint("TOPLEFT",view,"TOPLEFT",0,-65)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel",function(_,delta) move(view,-delta*3) end)
    for i=1,listRows do
        local button=ui.button(list,195,rowHeight-2,"",function(self)
            view.selection=self.entry.id
            drawList(view)
            showDetail(view,self.entry)
        end)
        -- list entries stay plain panels, also in the Blizzard layout
        button.plain=true
        if button.red then HP.RedButton(button,false) end
        button:SetPoint("TOPLEFT",list,"TOPLEFT",6,-6-(i-1)*rowHeight)
        button.name=ui.font(button,"GameFontHighlightSmall",8,5,179)
        button.name:SetWordWrap(false)
        button.meta=ui.font(button,"GameFontDisableSmall",8,19,179)
        button.meta:SetWordWrap(false)
        button.selected=button:CreateTexture(nil,"OVERLAY")
        button.selected:SetPoint("TOPLEFT",2,-3)
        button.selected:SetSize(2,27)
        button.selected:SetColorTexture(accent[1],accent[2],accent[3],1)
        button:EnableMouseWheel(true)
        button:SetScript("OnMouseWheel",function(_,delta) move(view,-delta*3) end)
        view.list[i]=button
    end
    view.previous=ui.button(list,28,23,"‹",function() move(view,-listRows) end)
    view.previous:SetPoint("BOTTOMLEFT",7,8)
    view.next=ui.button(list,28,23,"›",function() move(view,listRows) end)
    view.next:SetPoint("BOTTOMRIGHT",-7,8)
    view.range=ui.font(list,"GameFontDisableSmall",36,350,135)
    view.range:SetJustifyH("CENTER")
    view.empty=ui.font(list,"GameFontHighlightSmall",12,22,182)
    view.empty:SetText(L("No beasts match these filters"))

    local hero=ui.surface("Frame",view)
    view.hero=hero
    hero:SetSize(view.rightWidth,135)
    hero:SetPoint("TOPRIGHT",view,"TOPRIGHT",0,-65)
    local art=hero:CreateTexture(nil,"BACKGROUND")
    art:SetSize(96,96)
    art:SetPoint("LEFT",hero,"LEFT",16,1)
    art:SetTexture(ui.icon)
    art:SetAlpha(.27)
    view.model=CreateFrame("PlayerModel",nil,hero)
    view.model:SetSize(137,131)
    view.model:SetPoint("TOPLEFT",hero,"TOPLEFT",1,-1)
    Call(view.model.SetKeepModelOnHide,view.model,true)
    local function turn(amount)
        view.facing=view.facing+amount
        Call(view.model.SetRotation or view.model.SetFacing,view.model,view.facing,false)
    end
    view.turnLeft=ui.button(hero,23,19,"‹",function() turn(-.6) end)
    view.turnLeft:SetPoint("BOTTOMLEFT",hero,"BOTTOMLEFT",7,6)
    view.turnRight=ui.button(hero,23,19,"›",function() turn(.6) end)
    view.turnRight:SetPoint("BOTTOMLEFT",hero,"BOTTOMLEFT",106,6)
    view.name=ui.font(hero,"GameFontNormalLarge",143,9,view.rightWidth-152)
    view.name:SetWordWrap(false)
    color(view.name,accent)
    view.meta=ui.font(hero,"GameFontHighlightSmall",143,32,view.rightWidth-153)
    view.speed=ui.font(hero,"GameFontHighlightSmall",143,49,view.rightWidth-153)
    view.status=ui.font(hero,"GameFontDisableSmall",143,72,view.rightWidth-153)
    view.wish=ui.button(hero,view.rightWidth-153,22,L("Save as dream pet"),function()
        local candidate=HP.WishCandidate(view.selection)
        if candidate then HP.SaveWish(candidate);HP.Open("wish") end
    end)
    view.wish:SetPoint("BOTTOMRIGHT",hero,"BOTTOMRIGHT",-8,8)
    view.detailScroll=CreateFrame("ScrollFrame",nil,view,"UIPanelScrollFrameTemplate")
    view.detailScroll:SetPoint("TOPLEFT",hero,"BOTTOMLEFT",0,-8)
    view.detailScroll:SetPoint("BOTTOMRIGHT",view,"BOTTOMRIGHT",-24,4)
    view.details=CreateFrame("Frame",nil,view.detailScroll)
    view.details:SetSize(view.rightWidth-24,1)
    view.detailScroll:SetScrollChild(view.details)
    return view
end

function HP.SelectJournalBeast(view,id,query)
    view.filters={}
    for _,button in pairs(view.filterButtons) do view.ui.highlight(button,false) end
    if MenuUtil then
        view.family:SetDefaultText(L("All families"))
        Call(view.family.GenerateMenu,view.family)
    else
        view.family:SetText(L("All families"))
    end
    view.selection,view.offset,view.reveal=id,0,true
    view.changingQuery=true
    view.search:SetText(query or "")
    view.filters.query=query
    view.changingQuery=nil
    HP.RenderJournal(view,view.pet)
end
