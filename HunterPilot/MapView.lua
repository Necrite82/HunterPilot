local _, HP = ...
local Call, Number=HP.Call,HP.Number

local function texture(canvas,pool,index,layer)
    if not pool[index] then pool[index]=canvas:CreateTexture(nil,layer) end
    return pool[index]
end

local function place(canvas,tile,file,x,y,width,height,scale,textureWidth,textureHeight)
    tile:SetTexture(file)
    tile:ClearAllPoints()
    tile:SetPoint("TOPLEFT",canvas,"TOPLEFT",x*scale,-y*scale)
    tile:SetSize(width*scale,height*scale)
    tile:SetTexCoord(0,width/textureWidth,0,height/textureHeight)
    tile:Show()
end

local function textureSize(pixels)
    local size=16
    while size<pixels do size=size*2 end
    return size
end

local function drawExplored(canvas,map,scale)
    local api=C_MapExplorationInfo
    local pieces=Call(api and api.GetExploredMapTextures,map)
    if type(pieces)~="table" then return end
    local used=0
    for _,piece in ipairs(pieces) do
        local width,height=Number(piece.textureWidth),Number(piece.textureHeight)
        local x,y=Number(piece.offsetX),Number(piece.offsetY)
        local files=HP.Read(piece.fileDataIDs)
        if width and height and width>0 and height>0 and x and y and type(files)=="table" and not piece.isShownByMouseOver then
            local columns=math.ceil(width/256)
            for i,file in ipairs(files) do
                local col,row=(i-1)%columns,math.floor((i-1)/columns)
                local w,h=math.min(256,width-col*256),math.min(256,height-row*256)
                if Number(file) and file>0 and w>0 and h>0 then
                    used=used+1
                    place(canvas,texture(canvas,canvas.overlays,used,"BORDER"),file,x+col*256,y+row*256,w,h,scale,
                        textureSize(w),textureSize(h))
                end
            end
        end
    end
end

-- Draw a fitted zone map using the native art and explored detail tiles.
function HP.DrawZoneMap(canvas,map,maxWidth,maxHeight)
    canvas.tiles=canvas.tiles or {}
    canvas.overlays=canvas.overlays or {}
    for _, tile in ipairs(canvas.tiles) do tile:Hide() end
    for _, tile in ipairs(canvas.overlays) do tile:Hide() end
    local layers=Call(C_Map and C_Map.GetMapArtLayers,map)
    local layer=type(layers)=="table" and layers[1]
    if type(layer)~="table" then return end
    local w,h=Number(layer.layerWidth),Number(layer.layerHeight)
    local tw,th=Number(layer.tileWidth),Number(layer.tileHeight)
    if not (w and h and tw and th and w>0 and h>0 and tw>0 and th>0) then return end
    local files=Call(C_Map.GetMapArtLayerTextures,map,1)
    if type(files)~="table" or #files==0 then return end
    local scale=math.min(maxWidth/w,maxHeight/h)
    local columns=math.ceil(w/tw)
    local drawn=false
    for i,file in ipairs(files) do
        local col,row=(i-1)%columns,math.floor((i-1)/columns)
        local x,y=col*tw,row*th
        if Number(file) and file>0 and x<w and y<h then
            place(canvas,texture(canvas,canvas.tiles,i,"BACKGROUND"),file,x,y,math.min(tw,w-x),math.min(th,h-y),scale,tw,th)
            drawn=true
        end
    end
    if not drawn then return end
    drawExplored(canvas,map,scale)
    canvas:SetSize(w*scale,h*scale)
    return w*scale,h*scale
end
