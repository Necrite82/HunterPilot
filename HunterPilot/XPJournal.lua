local _, HP = ...
local Call, Number, Text = HP.Call, HP.Number, HP.Text
local run

local function context()
    local map,x,y=HP.MapPosition()
    local inInstance,kind=Call(IsInInstance)
    local mode=inInstance and (Text(kind) or "instance") or (Call(IsInGroup)==true and "group" or "solo")
    local _,build=Call(GetBuildInfo)
    return map,mode,x,y,Text(build)
end

function HP.XPRun()
    return run
end

function HP.StartXPRun(pet,now)
    if run or not (pet and pet.guid and pet.level and pet.ownerLevel and pet.level<pet.ownerLevel
        and not pet.dead and pet.xp and pet.goal and pet.goal>0 and pet.xp>=0 and pet.xp<=pet.goal) then return false end
    local map,mode,x,y,build=context()
    run={guid=pet.guid,name=pet.name,level=pet.level,ownerLevel=pet.ownerLevel,goal=pet.goal,
        map=map,mode=mode,x=x,y=y,build=build,started=now,last=now,total=0}
    run.session=HP.ObserveXP(nil,pet,now)
    return true
end

function HP.SaveXPRun(now)
    local record=run
    run=nil
    if not record or record.total<=0 then return end
    record.seconds=math.max(1,now-record.started)
    record.guid,record.started,record.last,record.session=nil,nil,nil,nil
    record.date=Number(Call(time))
    local log=HP.db.xpJournal
    table.insert(log,1,record)
    if #log>30 then table.remove(log) end
    return record
end

function HP.SampleXPRun(pet,now)
    if not run then return end
    local map,mode=context()
    if not pet or pet.guid~=run.guid or map~=run.map or mode~=run.mode then
        HP.SaveXPRun(run.last)
        return
    end
    if not run.session then
        run.session=HP.ObserveXP(nil,pet,now)
    else
        local before=run.session.total
        run.session=HP.ObserveXP(run.session,pet,now)
        if run.session then run.total=run.total+math.max(0,run.session.total-before) end
    end
    run.last=now
    if pet.level and pet.ownerLevel and pet.level>=pet.ownerLevel then HP.SaveXPRun(now) end
end

local function samplesFor(level,owner,mode,build,map)
    local low,high,count,best
    for _,sample in ipairs(HP.db.xpJournal) do
        if sample.level==level and math.abs(sample.ownerLevel-owner)<=2
            and sample.mode==mode and sample.build==build and sample.seconds>=60 and sample.total>0 then
            local minutes=sample.goal*sample.seconds/(sample.total*60)
            low=math.min(low or minutes,minutes)
            high=math.max(high or minutes,minutes)
            count=(count or 0)+1
            local rate=sample.total/sample.seconds
            if not best or (sample.map==map and best.map~=map)
                or ((sample.map==map)==(best.map==map) and rate>best.total/best.seconds) then best=sample end
        end
    end
    if count and count>=2 then return low,high,count,best end
end

function HP.XPBeforeTame(beast,hunterLevel)
    local upper,lower=beast.level,beast.minLevel or beast.level
    if not (hunterLevel and lower and upper and lower>0 and lower<=hunterLevel) then return end
    local forecast={minGap=math.max(0,hunterLevel-upper),maxGap=hunterLevel-lower}
    if lower==hunterLevel then return forecast end
    local map,mode,_,_,build=context()
    if not build then return forecast end
    local latest=math.min(upper,hunterLevel-1)
    local low,high,count,best=samplesFor(lower,hunterLevel,mode,build,map)
    if not low then return forecast end
    local totalLow,totalHigh=lower>=upper and low or 0,high
    local firstLow,firstHigh,firstCount=low,high,count
    for level=lower+1,hunterLevel-1 do
        low,high,count=samplesFor(level,hunterLevel,mode,build,map)
        if not low then
            if level<=latest then return forecast end
            totalHigh=nil
            break
        end
        if level<=latest then
            firstLow,firstHigh,firstCount=math.min(firstLow,low),math.max(firstHigh,high),firstCount+count
        end
        if level>=upper then totalLow=totalLow+low end
        totalHigh=totalHigh+high
    end
    forecast.low,forecast.high,forecast.count,forecast.best=math.max(1,math.floor(firstLow)),math.max(1,math.ceil(firstHigh)),firstCount,best
    if totalHigh and forecast.maxGap>1 then
        forecast.totalLow,forecast.totalHigh=math.floor(totalLow),math.ceil(totalHigh)
    end
    return forecast
end
