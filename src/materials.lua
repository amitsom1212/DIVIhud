-- Texture overlays all use existing canvases. One fixed UV extent per image.
local Materials = {}
do
    local root='mods/local/division_hud/img/'
    local warm={255,118,48}
    local danger={223,35,24}
    local cold={172,223,239}

    function Materials.paint(name,x,y,w,h,tint,a)
        if not M3.canvas or type(name)~='string' or type(tint)~='table' then return end
        x,y,w,h,a=tonumber(x),tonumber(y),tonumber(w),tonumber(h),tonumber(a)
        if not (x and y and w and h and a) then return end
        if x~=x or y~=y or w~=w or h~=h or a~=a then return end
        if w<=0 or h<=0 or a<=0 then return end
        M3.canvas:image(root..name,x,y,w,h,{color=col(tint,math.max(0,math.min(255,a)))})
        M3.ri,M3.pri=M3.ri+1,M3.pri+1
    end

    -- No full-screen draw while healthy. The mask centre has strict zero alpha.
    function Materials.rim(fx)
        if not fx or CFG.edge_strength<=0 or fx.edge<=0 then return end
        Materials.paint('mist_edge',0,0,M3.sw,M3.sh,fx.red_edge and danger or warm,
            fx.edge*CFG.edge_strength)
    end

    function Materials.soft(name,x,y,w,h,tint,a)
        Materials.paint(name,x,y,w,h,tint or cold,a)
    end
end
