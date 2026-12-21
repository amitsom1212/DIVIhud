-- Proximity cues for nearby objectives and items.
-- Game unit IDs and discovery approach cross-checked with Objective Tracker 0.8.2 (plataodomo).
local Places = {}
do
    Places.duration=3.10
    -- The catalog is self-contained. Family numbers follow Tracker's reference order.
    local tags,types={},{}
    Places.symbols={}
    local function add(kind,name,icon,tag,radius,ids)
        types[kind]={name=name,r2=radius*radius}
        Places.symbols[name]={icon,tag}
        for id in ids:gmatch('%x+') do tags[id]=kind end
    end
    add(1, '激光雷达站', 'mist_radar', 'LIDAR', 40, '62d2c45a8b9703cc ea014a7f47052935')
    add(2, '通信设施', 'mist_link', 'UPLINK', 40, '')
    add(3, '黑匣子上传', 'mist_data', 'UPLOAD', 40, '')
    add(4, '通信设施', 'mist_link', 'UPLINK', 40, '206ac4aff536b8ff')
    add(5, '炮兵阵地', 'mist_fort', 'ARTILLERY', 40, '4b33e6db50c42a20 9a61cd939a7e0256')
    add(6, '防空导弹站', 'mist_fort', 'SAM', 35, 'a1bdb3a13e3633dd e3e46678b5b441fa')
    add(7, '导弹发射井', 'mist_fort', 'ICBM', 60, '42786dc1dd1eacad')
    add(8, '逃生舱', 'mist_capsule', 'CAPSULE', 35, '19f988fa225dd1c')
    add(9, '泵站阀门', 'mist_power', 'VALVE', 150, '813d73b22b65eb2d')
    add(10, '管线接口', 'mist_power', 'HOSE', 60, '47de712d8c63c0c5')
    add(11, '坐标数据', 'mist_data', 'COORDS', 24, '8a25a08b7d4a2653')
    add(12, '情报包', 'mist_data', 'INTEL', 24, '2d3bc1683a54298d')
    add(13, '移动雷达', 'mist_radar', 'RADAR', 40, 'a2fe5fc1e19f8f1e')
    add(14, '交付点', 'mist_cargo', 'DROP', 30, '6ef13a2eaca2f67a e6d3a961347be4e3')
    add(15, '黑匣子', 'mist_data', 'RECORDER', 24, '3de2415ea33b6897')
    add(16, '数据硬盘', 'mist_data', 'SSSD', 24, '3e993c23a25e6b88 9e0e5e86a44c62a1 f41432892465c5fd')
    add(17, '发射代码', 'mist_data', 'CODES', 24, 'f48e9dec9cc20d8a')
    add(18, '发电机', 'mist_power', 'POWER', 60, 'a21f08920052c27e d0444f56a7d86e2b')
    add(19, '发电机组', 'mist_power', 'GRID', 40, 'e15bcc903a3cd973')
    add(20, '平民撤离点', 'mist_evac', 'EVAC', 80, 'c58fa5d32a28c016 d6c719e3fea7cdab')
    add(21, '防御炮台', 'mist_fort', 'DEFENSE', 60, '1581038809418dd ec78da1825e15a1d')
    add(22, '灭虫控制站', 'mist_power', 'TCS', 80, '9319f40e5bdc6155 e979fe35857c54d9')
    add(23, '破巢钻机', 'mist_probe', 'DRILL', 60, '3b3ffd0bda28fac8 df3c4f91e298bfa4 e64b41f88d319d90')
    add(24, '变异幼虫', 'mist_bio', 'LARVA', 24, '9ea89ceea6f8e766')
    add(25, '机器人防线', 'mist_fort', 'DEFENSE', 40, 'e1ad3fb42ecd1b80')
    add(26, '任务终端', 'mist_data', 'TERMINAL', 30, '8504aad5d6404d79')
    add(27, '铂金精炼厂', 'mist_power', 'REFINERY', 60, 'bded1d9037c9f0f9 dd6465ae1db62b7')
    add(28, '聚变电池', 'mist_power', 'CELL', 24, '4aff102712823c1e')
    add(29, '电池站', 'mist_power', 'BATTERY', 50, 'ee85d252f2b4b03d')
    add(30, '货运集装箱', 'mist_cargo', 'CARGO', 30, 'db59777f0abaf6af')
    add(31, '氢气管线', 'mist_power', 'PIPELINE', 150, '43b218610d5acef5 af1bbff0be7d35de fe8b306de9948f67')
    add(32, '有机等离子', 'mist_bio', 'PLASMA', 60, '4a4bb603a28f40ef')
    add(33, '污秽神殿', 'mist_spire', 'SHRINE', 40, '19fe882f5106dfc1 22e61566e4a2a4f1')
    add(34, '地震探测仪', 'mist_probe', 'SEISMIC', 35, '22c5179731f8e503 e176a69136bc9e6d')
    add(35, '勘探钻机', 'mist_probe', 'SURVEY', 35, '7d8498cc8b90135b')
    add(36, '升旗点', 'mist_evac', 'FLAG', 35, '9a1f728716da05b5')
    add(37, '摄像机', 'mist_data', 'CAMERA', 24, '372481e910c05a76')
    add(38, '取证点', 'mist_data', 'RECORD', 30, '9117bf8b035c9618 b6e76076e5c6fe44')
    add(39, '标本箱', 'mist_bio', 'SPECIMEN', 24, '90001feac563d6a1')
    add(40, '化学品背包', 'mist_cargo', 'CHEM', 24, '43ec60f66e7e046b')
    add(41, '震地器', 'mist_probe', 'THUMPER', 30, '1e1ff43e60d4bb9a')
    add(42, '天线', 'mist_link', 'ANTENNA', 40, 'dbeec18f32bd0f0d')
    add(43, '研究设施', 'mist_bio', 'RESEARCH', 35, '60302481eef86dd1')
    add(44, '探测塔', 'mist_radar', 'DETECTOR', 35, '2670e0047b2eb409')
    add(45, '战备干扰塔', 'mist_link', 'JAMMER', 35, 'cdb573e646581547')
    add(46, '认知干扰器', 'mist_link', 'DISRUPT', 60, '1445df29152c9be2 bdf743b3686eede4')
    add(47, '武装艇工厂', 'mist_fort', 'GUNSHIP', 60, 'a8ae6952b375ef6c')
    add(48, '非法广播站', 'mist_link', 'BROADCAST', 35, '1587771e4aa46b8 2f60e948e779045f 57db57121f3e7ed2 7d96c57604e61c3a c262f0f2c78729f4 c58b576bad92f4b1 d1717575f26cccf8 e405918464bcdb07')
    add(49, '尖啸虫巢', 'mist_nest', 'SHRIEKER', 40, '95686275a113614')
    add(50, '潜伏虫巢', 'mist_nest', 'STALKER', 40, '20c0a84619a68f1d 4776a1cf3f19a13b')
    add(51, '孢子喷涌虫', 'mist_nest', 'SPORES', 35, 'aa28caf964d05500 e02e6bd34b606a85')
    add(52, '孢子肺', 'mist_nest', 'LUNG', 60, 'dd2dac48bc52d2be')
    add(53, '孵化场', 'mist_nest', 'HATCHERY', 60, '6d3c4720e642fc1')
    add(54, '控制塔', 'mist_spire', 'CONTROL', 40, '5fbf41e3daedc606')
    add(55, '弹药储备库', 'mist_cargo', 'STOCKPILE', 60, 'b8fe3a0fe1a58465')
    add(56, '燃料储罐', 'mist_power', 'FUEL', 60, '415fb8f8013cc896')
    add(57, '指挥地堡', 'mist_fort', 'BUNKER', 50, '6e499c5c95b019fc')
    add(58, '冷却塔', 'mist_power', 'COOLING', 50, 'e432929e520fddfb')
    add(59, '组装设施', 'mist_fort', 'ASSEMBLY', 80, '48d71ca5d261c852')
    add(60, '轨道炮', 'mist_fort', 'ORBITAL', 60, '6838d8c197cc9c78')
    add(61, '迫击炮阵地', 'mist_fort', 'MORTAR', 60, '6293d7ab6e681855')
    add(62, '巨石碑', 'mist_spire', 'MONOLITH', 40, '691d6c666bfaccf5')
    add(63, '凝视尖塔', 'mist_spire', 'GAZER', 40, '1448d494665d01a0')
    add(64, '母舰', 'mist_spire', 'OVERSHIP', 100, 'baf9dbd86b22270a')
    add(65, '入侵舰', 'mist_spire', 'INVASION', 24, '8fda04d2d85e87ae')
    add(66, '收割者', 'mist_spire', 'HARVESTER', 40, 'bb2984b9b83ebfd1')
    add(67, '异星尖塔', 'mist_spire', 'EXOSPIRE', 80, '31fb6b52446d42ec 71beb419b209c173 f17b9bdbf91862d')
    add(68, '传送门电池', 'mist_power', 'PORTAL', 40, '590ef15c6070de0d')
    add(69, '变异虫卵', 'mist_bio', 'EGG', 24, '2b5d3186ee3a4a84 5739aa8d258c246f 95b713eb09407c94 a06aa7a55d9c9c1d cb2c2675d00a8608')
    add(70, '机器人头部', 'mist_cargo', 'SALVAGE', 24, '567f29553e3a72f8 c4fcd990ab066a51 c71c0c7b2e688b9b d8abeaa96c92b9e4 ecc14d6254922009')
    add(71, '虫巢', 'mist_nest', 'NEST', 40, '2e454bd4d24eb04a 3b3327050e8c2c23 4caa534edab20521 a83587cbff25c79e d6a27adb179ad4ff')
    add(72, '机器人前哨', 'mist_fort', 'OUTPOST', 60, 'a57ae2a703c02899')
    add(73, '机器人前哨', 'mist_fort', 'OUTPOST', 60, 'a2a86454f67fbc47')
    add(74, '跃迁舰', 'mist_spire', 'WARP', 40, 'f5f3207ca1b3a5d6')
    add(75, '备用撤离点', 'mist_evac', 'EXTRACT', 40, '7a3f213c2f58b5fa f6dbfef0b94f41b2')
    add(76, '防空阵地', 'mist_fort', 'ANTI AIR', 60, '791cd696c88317d9 a6e4f1bad23a8f36 ddac869536264ef7')
    Places.en_names={
        [1]='LIDAR STATION',[2]='COMM UPLINK',[3]='BLACK BOX UPLOAD',[4]='COMM UPLINK',
        [5]='SEAF ARTILLERY',[6]='SEAF SAM SITE',[7]='ICBM SILO',[8]='ESCAPE POD',
        [9]='PUMP VALVES',[10]='HOSE CONNECTION',[11]='COORDINATES',[12]='INTEL PACKAGE',
        [13]='MOBILE RADAR',[14]='DROP-OFF POINT',[15]='BLACK BOX',[16]='SSSD DRIVE',
        [17]='LAUNCH CODES',[18]='POWER GENERATOR',[19]='GENERATOR GRID',[20]='CIVILIAN EVAC',
        [21]='DEFENSE CANNON',[22]='TCS STATION',[23]='HIVE BREAKER DRILL',[24]='MUTANT LARVA',
        [25]='BOT DEFENSES',[26]='OBJECTIVE TERMINAL',[27]='PLATINUM REFINERY',[28]='FUSION BATTERY',
        [29]='BATTERY STATION',[30]='CARGO CONTAINER',[31]='HYDROGEN PIPELINE',[32]='ORGANIC PLASMA',
        [33]='FOUL SHRINE',[34]='SEISMIC PROBE',[35]='PROSPECTING DRILL',[36]='FLAG RAISE',
        [37]='VIDEO CAMERA',[38]='EVIDENCE SITE',[39]='SPECIMEN CASE',[40]='CHEM BACKPACK',
        [41]='THUMPER',[42]='ANTENNA',[43]='RESEARCH FACILITY',[44]='DETECTOR TOWER',
        [45]='STRATAGEM JAMMER',[46]='COGNITIVE DISRUPTOR',[47]='GUNSHIP FABRICATOR',[48]='ILLEGAL BROADCAST',
        [49]='SHRIEKER NEST',[50]='STALKER LAIR',[51]='SPORE SPEWER',[52]='SPORE LUNG',
        [53]='HATCHERY',[54]='CONTROL TOWER',[55]='AMMO STOCKPILE',[56]='FUEL SILO',
        [57]='COMMAND BUNKER',[58]='COOLING TOWER',[59]='ASSEMBLY UNIT',[60]='ORBITAL CANNON',
        [61]='MORTAR EMPLACEMENT',[62]='MONOLITH',[63]='GAZER SPIRE',[64]='OVERSHIP',
        [65]='INVASION SHIP',[66]='HARVESTER',[67]='EXOSPIRE',[68]='PORTAL BATTERIES',
        [69]='MUTATED EGG',[70]='AUTOMATON HEAD',[71]='BUG NEST',[72]='BOT OUTPOST',
        [73]='BOT OUTPOST',[74]='WARP SHIP',[75]='BACKUP EXTRACTION',[76]='ANTI-AIR EMPLACEMENT',
    }
    local function near(a,b)
        return (a.x-b.x)^2 + (a.y-b.y)^2 + (a.z-b.z)^2
    end
    local function valid(x)
        return type(x)=='number' and math.abs(x)<100000
    end
    -- Support units validate a facility. They never emit their own card.
    local anchors={['e3e46678b5b441fa']=6,['dd6465ae1db62b7']=27}
    local function site(q,id,kind,x,y,z,unit)
        if not (valid(x) and valid(y) and valid(z)) or (x==0 and y==0 and z==0) then return end
        local pt={kind=kind,x=x,y=y,z=z,unit=unit}
        if anchors[id] then
            q.anchors[#q.anchors+1]=pt
            return
        end
        if kind==1 then
            pt.console=id=='62d2c45a8b9703cc'
            pt.dish=not pt.console
        end
        local group=q.groups[kind]
        if not group then group={}; q.groups[kind]=group end
        for _,old in ipairs(group) do
            if near(old,pt)<=types[kind].r2 then
                if kind==1 then
                    old.console=old.console or pt.console
                    old.dish=old.dish or pt.dish
                end
                if not old.unit and unit then old.unit=unit end
                return
            end
        end
        group[#group+1]=pt
        q.found[#q.found+1]=pt
    end

    local function beside(pt,list,kind,r)
        if list then
            for _,other in ipairs(list) do
                if other.kind==kind and near(pt,other)<=r*r then return true end
            end
        end
        return false
    end
    local function resolve(q,pt)
        local k=pt.kind
        local groups=q.groups
        if k==6 and not beside(pt,q.anchors,6,35) then return end
        if k==27 and not beside(pt,q.anchors,27,60) then return end
        if k==1 and pt.console then
            if pt.dish and beside(pt,groups[14],14,40) then return 3 end
            if not pt.dish and beside(pt,groups[14],14,10) then return 2 end
        end
        -- Prefer a specific site over a part of that same site.
        if k==14 then
            for _,station in ipairs(groups[1] or {}) do
                if station.console and near(pt,station)<=(station.dish and 1600 or 100) then return end
            end
        end
        if k==19 and beside(pt,groups[46],46,50) then return end
        if k==28 and beside(pt,groups[29],29,60) then return end
        if k==43 and beside(pt,groups[1],1,30) then return end
        if k==14 and beside(pt,groups[43],43,45) then return end
        if k==71 and beside(pt,groups[50],50,35) then return end
        if k==73 and beside(pt,groups[72],72,60) then return end
        return k
    end
    local function dist2_2d(a,b)
        return (a.x-b.x)^2 + (a.y-b.y)^2
    end
    local function finish(q,now)
        local sites,jammers,cognitives={},{},{}
        for _,pt in ipairs(q.found) do
            local k=resolve(q,pt)
            if k then
                pt.kind=k
                pt.name=types[k].name
                sites[#sites+1]=pt
                if k==45 then
                    jammers[#jammers+1]={kind=45,x=pt.x,y=pt.y,z=pt.z,unit=pt.unit}
                elseif k==46 then
                    cognitives[#cognitives+1]={kind=46,x=pt.x,y=pt.y,z=pt.z,unit=pt.unit}
                end
            end
        end
        q.sites,q.jammers,q.cognitives=sites,jammers,cognitives
        q.scanned=true
        q.scan_gen=(q.scan_gen or 0)+1
        q.units,q.found,q.groups,q.anchors=nil,nil,nil,nil
        q.next_scan=now+18
    end
    local function scan(q,sr,now)
        if now < q.next_scan then return end
        local U,V,W = sr.Unit,sr.Vector3,sr.World
        if not (U and V and W and W.units and U.alive and U.debug_name and U.world_position and V.to_elements) then
            q.next_scan=now+10
            return
        end
        if not q.units then
            local ok,units = pcall(W.units,q.world)
            if not ok or type(units)~='table' then q.next_scan=now+10; return end
            q.units, q.index, q.found = units, 1, {}
            q.groups,q.anchors={},{}
        end
        local last = math.min(#q.units, q.index+63)
        for i=q.index,last do
            local u=q.units[i]
            local ok,live=pcall(U.alive,u)
            if ok and live==true then
                local named,n=pcall(U.debug_name,u)
                local id=named and type(n)=='string' and n:match('#ID%[(%x+)%]')
                if id then id=id:lower():gsub('^0+','') end
                local kind=id and tags[id]
                if kind then
                    local got,v=pcall(U.world_position,u,1)
                    if got and v then
                        local good,x,y,z=pcall(V.to_elements,v)
                        if good then site(q,id,kind,x,y,z,u) end
                    end
                end
            end
        end
        q.index=last+1
        if last>=#q.units then
            finish(q,now)
        end
    end

    function Places.reset()
        Places.cache=nil
    end

    function Places.pause()
        local q=Places.cache
        if q then
            q.units,q.found,q.active,q.pending,q.groups,q.anchors=nil,nil,nil,nil,nil,nil
            q.next_scan=math.max(q.next_scan,q.t+1)
        end
    end

    function Places.tick(world,sr,state)
        local need_landmarks=CFG.landmarks~=false
        local need_zones=(CFG.voice_mode~='off')
            and (((tonumber(CFG.voice_volume) or 0)>0) or ((tonumber(CFG.cue_volume) or 0)>0))
            and (CFG.jammer_alert~=false)
        if (not need_landmarks and not need_zones) or not sr or not world then Places.pause(); return end
        local now,p=state.now,state.position
        if not (p and valid(p.x) and valid(p.y) and valid(p.z)) then Places.pause(); return end
        local q=Places.cache
        if not q or q.world~=world or now<q.t then
            q={world=world,t=now,next_scan=now+1,sites={},jammers={},cognitives={},
                scanned=false,scan_gen=0,seen={},next_check=now,next_cue=0}
            Places.cache=q
        end
        if now-q.t>0.5 or state.avatar~=q.avatar then Places.pause() end
        q.t,q.avatar=now,state.avatar
        scan(q,sr,now)
        if not need_landmarks then
            q.active,q.pending=nil,nil
            return
        end
        local blocked=state.valid_hp==false or Motion.band(state.health)>0
            or state.aiming or (state.heat and state.heat.locked)
        if blocked then q.active,q.pending=nil,nil; return end
        if q.active then
            if now-q.active.start<Places.duration and near(p,q.active)<62*62 then return q.active end
            q.active=nil
        end
        if now<q.next_check or now<q.next_cue then return end
        q.next_check=now+0.10
        local range=math.max(15, math.min(60,CFG.landmark_range or 38))
        local best,distance=nil,range*range
        for _,pt in ipairs(q.sites) do
            local d=near(p,pt)
            if d<=distance then
                local seen=false
                for _,old in ipairs(q.seen) do
                    if pt.name==old.name and near(pt,old)<30*30 then seen=true; break end
                end
                if not seen then best,distance=pt,d end
            end
        end
        if best~=q.pending then q.pending,q.since=best,now end
        if best and now-q.since>=0.32 then
            best.start=now
            q.active,q.pending,q.next_cue=best,nil,now+10
            q.seen[#q.seen+1]=best
            return best
        end
    end

    -- Large-radius zone monitoring with hysteresis:
    --   kind=45 (Strategem Jammer): 150m enter / 165m exit / unit destroyed -> exit_destroyed
    --   kind=46 (Cognitive Disruptor): 60m enter (deduped within 30m)
    local JAM_IN2,JAM_OUT2,JAM_MATCH2=150*150,165*165,20*20
    local COG_IN2,COG_DUP2=60*60,30*30
    local function find_jammer_near(list,pos,r2,skip_unit)
        local best,best_d=nil,r2
        for _,pt in ipairs(list or {}) do
            if not (skip_unit and pt.unit==skip_unit) then
                local d=dist2_2d(pos,pt)
                if d<=best_d then best,best_d=pt,d end
            end
        end
        return best
    end

    function Places.zones(player_pos,now,sr)
        local q=Places.cache
        if not q or not q.scanned or not (player_pos and valid(player_pos.x) and valid(player_pos.y)) then
            return nil,false
        end
        local z=q.zone
        if not z then
            z={jammer=nil,jammer_gen=0,alive_t=0,cog_seen={}}
            q.zone=z
        end
        now=tonumber(now) or q.t or 0
        local events={}
        local jammers=q.jammers or {}

        if not z.jammer then
            local hit=find_jammer_near(jammers,player_pos,JAM_IN2)
            if hit then
                z.jammer=hit
                z.jammer_gen=q.scan_gen or 0
                z.alive_t=now+0.5
                events[#events+1]={event='jammer_enter',kind=45,site=hit}
            end
        else
            local cur=z.jammer
            local destroyed=false
            local exited=false
            -- Fast path: check live unit status every 0.5s when sr is supplied
            if sr and sr.Unit and type(sr.Unit.alive)=='function' and cur.unit~=nil and now>=(z.alive_t or 0) then
                z.alive_t=now+0.5
                local ok,live=pcall(sr.Unit.alive,cur.unit)
                if ok and live==false then
                    local near_same=find_jammer_near(jammers,cur,JAM_MATCH2,cur.unit)
                    if near_same then
                        local ok2,live2=pcall(sr.Unit.alive,near_same.unit)
                        if ok2 and live2==true then
                            z.jammer=near_same
                            cur=near_same
                        else
                            destroyed=true
                        end
                    else
                        destroyed=true
                    end
                end
            end
            -- Scan sync path: verify the tracked jammer still exists after a full rescan
            if not destroyed and (q.scan_gen or 0)~=(z.jammer_gen or 0) then
                z.jammer_gen=q.scan_gen or 0
                local matched=find_jammer_near(jammers,cur,JAM_MATCH2)
                if matched then
                    z.jammer=matched
                    cur=matched
                else
                    destroyed=true
                end
            end
            if destroyed then
                local other=find_jammer_near(jammers,player_pos,JAM_IN2,cur.unit)
                if other and dist2_2d(other,cur)>JAM_MATCH2 then
                    z.jammer=other
                    z.jammer_gen=q.scan_gen or 0
                    z.alive_t=now+0.5
                else
                    z.jammer=nil
                    events[#events+1]={event='jammer_exit_destroyed',kind=45,site=cur}
                end
            else
                -- Distance exit hysteresis: only leave when outside 165m of every jammer
                local still=find_jammer_near(jammers,player_pos,JAM_OUT2)
                if not still then
                    z.jammer=nil
                    exited=true
                    events[#events+1]={event='jammer_exit',kind=45,site=cur}
                end
            end
            local _=exited
        end

        local in_cog=false
        for _,pt in ipairs(q.cognitives or {}) do
            if dist2_2d(player_pos,pt)<=COG_IN2 then
                in_cog=true
                local seen=false
                for _,old in ipairs(z.cog_seen) do
                    if dist2_2d(pt,old)<=COG_DUP2 then seen=true; break end
                end
                if not seen then
                    z.cog_seen[#z.cog_seen+1]={x=pt.x,y=pt.y,z=pt.z}
                    events[#events+1]={event='cog_enter',kind=46,site=pt}
                end
            end
        end

        return (#events>0 and events or nil),(z.jammer~=nil),in_cog
    end

    -- Return up to `count` nearest resolved sites (2D horizontal distance, deduped within 10m).
    -- When `now` is passed (live HUD path), throttle to 0.35s and apply 8m sorting hysteresis
    -- so equidistant sites never swap rows frame-to-frame (root cause of mid-column ghosting).
    function Places.nearest(player_pos,count,now)
        local q=Places.cache
        if not q or not q.sites or not (player_pos and valid(player_pos.x) and valid(player_pos.y)) then
            return {}
        end
        count=math.max(1,tonumber(count) or 3)
        local use_cache=type(now)=='number'
        local nc=q.near_cache
        if use_cache and nc and nc.gen==(q.scan_gen or 0) and nc.count==count
            and now>=nc.t and (now-nc.t)<0.35 then
            return nc.items
        end
        local cands={}
        for _,pt in ipairs(q.sites) do
            if valid(pt.x) and valid(pt.y) then
                local d2=dist2_2d(player_pos,pt)
                local d=math.sqrt(d2)
                local sym=Places.symbols[pt.name] or {'mist_link','POI'}
                cands[#cands+1]={kind=pt.kind,name=pt.name,icon=sym[1],tag=sym[2],
                    x=pt.x,y=pt.y,d2=d2,dist=math.floor(d+0.5),d=d}
            end
        end
        table.sort(cands,function(a,b)
            if a.d2==b.d2 then return (a.kind or 0)<(b.kind or 0) end
            return a.d2<b.d2
        end)
        local dedup={}
        for _,c in ipairs(cands) do
            local dup=false
            for _,old in ipairs(dedup) do
                if dist2_2d(c,old)<100 then dup=true; break end
            end
            if not dup then
                dedup[#dedup+1]=c
            end
        end
        local out={}
        if use_cache and nc and nc.gen==(q.scan_gen or 0) and nc.items and #nc.items>0 then
            -- Match previous slot order with 8m hysteresis against rank swaps.
            local prev_slots={}
            for _,old in ipairs(nc.items) do
                local matched=nil
                for _,c in ipairs(dedup) do
                    if c.name==old.name and dist2_2d(c,old)<100 then
                        matched=c
                        break
                    end
                end
                if matched then prev_slots[#prev_slots+1]=matched end
            end
            local used={}
            for i=1,math.min(count,#dedup) do
                local chosen=nil
                for _,c in ipairs(dedup) do
                    if not used[c] then chosen=c; break end
                end
                local prev=prev_slots[i]
                if prev and not used[prev] and chosen and (prev.d - chosen.d) < 8.0 then
                    chosen=prev
                end
                if chosen then
                    used[chosen]=true
                    out[#out+1]={kind=chosen.kind,name=chosen.name,icon=chosen.icon,tag=chosen.tag,
                        x=chosen.x,y=chosen.y,dist=chosen.dist}
                end
            end
        else
            for i=1,math.min(count,#dedup) do
                local c=dedup[i]
                out[i]={kind=c.kind,name=c.name,icon=c.icon,tag=c.tag,
                    x=c.x,y=c.y,dist=c.dist}
            end
        end
        if use_cache then
            q.near_cache={gen=(q.scan_gen or 0),count=count,t=now,items=out}
        end
        return out
    end
end
