-- The same clock and event stream drive all three variants.
local hud,created,mode=...
local R,C=hud.renderer,hud.cfg
C.immersive=true
C.reduce_motion=mode==3
C.waist_motion=true
C.follow.k=0
C.scale=0.744
C.ammo.big_size=38
C.hud_off_x,C.hud_off_y=0,0
C.boosters.enabled,C.squad.enabled,C.latency.enabled=false,false,false
local slots={
    {type=69,ready=true},
    {type=124,cooldown_base=30},
    {type=86,cooldown_base=41},
    {type=17,cooldown_base=75}
}
local state={avatar=2,weapon=17,valid_hp=true,capacity=32,mode='mag',mags=6,
    grenades=3,health_max=100,stratagems=slots,position={x=40,y=100,z=1},forward={x=1,y=0,z=0},
    incoming={},cross_x=960,cross_y=540}
local point={start=0.1,name='移动雷达'}
local w={}
return function(t)
    state.now=t
    state.position.y=100+math.min(t,0.88)*4
    state.health=t<2 and 1 or t<3 and 0.60 or t<4.3 and 0.30 or t<5.1 and 0.48 or t<5.8 and 0.21 or 0.86
    state.health_hp=math.floor(state.health*100+0.5)
    state.stims=t<4.2 and 2 or t<5.7 and 1 or 0
    state.rounds=t<2 and 26 or t<5 and 5 or 32
    state.place=t>=0.1 and t<2 and point or nil
    state.incoming[86]=t>=1 and t<4.1 and 4.1 or nil
    slots[2].ready=t>=2.1
    slots[2].cooldown_left=math.max(2.1-t,0)
    slots[3].ready=t<1
    slots[3].cooldown_left=t<1 and 0 or 42-t
    slots[4].ready=t>=6.2
    slots[4].cooldown_left=math.max(6.2-t,0)
    if t>=7 and t<7.5 then
        R.clear()
        return {{},{},{},{}},0,false,0
    end
    if t>=7.5 then
        state.avatar,state.health,state.health_hp=3,1,100
    end
    assert(R.begin(w))
    R.hud(state)
    R.finish()
    assert(not R.failed)
    local fx=R.effects
    return {R.canvas.draws,R.canvas_waist.draws,R.canvas_target.draws,R.canvas_top.draws},
        fx and fx.interference or 0,fx and fx.slots[4].join or false,fx and fx.band or 0
end
