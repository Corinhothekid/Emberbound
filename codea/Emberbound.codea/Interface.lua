EB = EB or {}
local UI = {}
EB.UI = UI

local function ink()
    fill(241, 229, 206)
end

function UI.begin()
    UI.buttons = {}
    UI.margin = WIDTH / HEIGHT > 1.82 and 44 or 16
    UI.size = HEIGHT < 450 and 14 or 17
    rectMode(CORNER)
    textMode(CORNER)
    textWrapWidth(0)
    font("HelveticaNeue")
    fontSize(UI.size)
end

function UI.panel(x,y,w,h)
    stroke(99,82,67,240)
    strokeWidth(1)
    fill(24,24,32,245)
    rect(x,y,w,h)
    noStroke()
end

function UI.text(value,x,y,wrap,size,muted)
    if muted then fill(196,184,169) else ink() end
    fontSize(size or UI.size)
    textWrapWidth(wrap or 0)
    text(tostring(value),x,y)
    textWrapWidth(0)
end

function UI.button(label,x,y,w,h,action,selected)
    noStroke()
    if selected then fill(111,72,40,250)
    elseif action then fill(58,52,59,250)
    else fill(44,41,47,245) end
    rect(x,y,w,h)
    if action then ink() else fill(156,145,142) end
    fontSize(UI.size)
    local tw,th = textSize(label)
    if tw > w-10 then
        fontSize(math.max(10, UI.size * (w-10)/tw))
        tw,th = textSize(label)
    end
    text(label,x+(w-tw)/2,y+(h-th)/2)
    -- Disabled controls still consume taps, including when over the map.
    UI.buttons[#UI.buttons+1] = {x=x,y=y,w=w,h=h,action=action}
end

function UI.tap(x,y)
    for i=#UI.buttons,1,-1 do
        local b = UI.buttons[i]
        if x>=b.x and x<=b.x+b.w and y>=b.y and y<=b.y+b.h then
            if b.action then b.action() end
            return true
        end
    end
    return false
end

function UI.modal(title,subtitle,entries,close,page,setPage)
    local w = math.min(660, WIDTH-UI.margin*2)
    local x = (WIDTH-w)/2
    local y, h = 12, HEIGHT-24
    local row = HEIGHT < 450 and 43 or 54
    local rows = math.max(1, math.floor((h-143)/row))
    local pages = math.max(1,math.ceil(#entries/rows))
    page = math.max(1,math.min(page or 1,pages))
    UI.panel(x,y,w,h)
    UI.text(title,x+16,y+h-36,w-130,UI.size+8)
    if close then UI.button("Close",x+w-88,y+h-45,72,36,close) end
    if subtitle then UI.text(subtitle,x+16,y+h-85,w-32,UI.size,true) end
    for i=1,rows do
        local entry = entries[(page-1)*rows+i]
        if entry then
            local yy=y+h-94-i*row
            local buttons=entry.buttons or {}
            local bw=math.min(142,(w-36)/math.max(3,#buttons+1))
            local labelWidth=w-32-#buttons*(bw+6)
            UI.text(entry.label,x+16,yy+row-(entry.detail and 23 or 30),labelWidth,nil,false)
            if entry.detail then UI.text(entry.detail,x+16,yy+3,labelWidth,UI.size-2,true) end
            for j,b in ipairs(buttons) do
                UI.button(b[1],x+w-16-(#buttons-j+1)*(bw+6)+6,yy+3,bw,row-8,b[2],b[3])
            end
        end
    end
    if pages>1 then
        UI.button("Previous",x+16,y+9,94,34,page>1 and function() setPage(page-1) end or nil)
        UI.text(page.." / "..pages,x+122,y+17,nil,nil,true)
        UI.button("Next",x+w-110,y+9,94,34,page<pages and function() setPage(page+1) end or nil)
    end
end
