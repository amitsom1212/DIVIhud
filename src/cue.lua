-- Six-namespace ping-pong audio queue & SHD Joint Tactical Channel theater engine (DIVIhud 2.7.0, 177 clips).
local Cue={}
do
    local NS_SFX='mods/local/division_hud/sfx'
    local NS_VO='mods/local/division_hud/vo'
    local NS_MANNY='mods/local/division_hud/manny'
    local NS_VO_EXT='mods/local/division_hud/vo_ext'
    local NS_RADIO_EXT='mods/local/division_hud/radio_ext'
    local NS_EASTER='mods/local/division_hud/easter'

    local sfx_data=(function()
        -- @voice_sfx
    end)()
    local vo_data=(function()
        -- @voice_td2
    end)()
    local manny_data=(function()
        -- @voice_manny
    end)()
    local vo_ext_data=(function()
        -- @voice_vo_ext
    end)()
    local radio_ext_data=(function()
        -- @voice_radio_ext
    end)()
    local easter_data=(function()
        -- @voice_easter
    end)()
    local DUR=(function()
        -- @voice_dur
    end)()
    local SUBS=(function()
        -- @voice_subs
    end)()

    local owner=nil
    local ready_map={sfx=false,vo=false,manny=false,vo_ext=false,radio_ext=false,easter=false}
    local after_map={sfx=0,vo=0,manny=0,vo_ext=0,radio_ext=0,easter=0}
    local cur,pending=nil,nil
    local rng_fn=math.random
    local clock=0
    local caption_state=nil
    local jam_denied_until=-1e9

    local NS_BY_LAYER={
        sfx=NS_SFX,
        vo=NS_VO,
        manny=NS_MANNY,
        vo_ext=NS_VO_EXT,
        radio_ext=NS_RADIO_EXT,
        easter=NS_EASTER,
    }
    local POOL_BY_LAYER={
        sfx={sfx=4},
        vo={vo=2},
        manny={manny=1},
        vo_ext={vo=2},
        radio_ext={radio=1},
        easter={easter=1},
    }
    local ROLE_BY_LAYER={
        sfx='sfx',
        vo='vo',
        manny='manny',
        vo_ext='vo',
        radio_ext='radio',
        easter='easter',
    }
    local DATA_BY_LAYER={
        sfx=sfx_data,
        vo=vo_data,
        manny=manny_data,
        vo_ext=vo_ext_data,
        radio_ext=radio_ext_data,
        easter=easter_data,
    }
    local LAYER_ORDER={'sfx','vo','manny','vo_ext','radio_ext','easter'}

    -- 2.8.10 flat async upload queue (bounded per frame) + mission-aware prewarm gate.
    local UPLOAD_PER_FRAME=2
    local UPLOAD_BUDGET_MS=2.0
    local RETRY_BASE=2.0
    local RETRY_MAX=60.0
    local LAYER_RETRY_BASE=2.0
    local LAYER_RETRY_MAX=60.0
    local VOICE_PREWARM_DELAY=10.0
    local UPLOAD_PRIORITY={'sfx','vo','vo_ext','radio_ext','manny','easter'}
    local upload_q={}
    local uploading={}
    local uploaded_map={}
    local layer_state={}
    for i=1,#LAYER_ORDER do
        layer_state[LAYER_ORDER[i]]={
            configured=false,
            enqueued=false,
            retry_at=0,
            backoff=LAYER_RETRY_BASE,
            total=0,
            done=0,
            fail_n=0,
            last_why=nil,
        }
    end
    local upload_queued_n=0
    local upload_uploaded_n=0
    local upload_failed_n=0
    local upload_frame_now=nil
    local upload_frame_n=0
    local upload_frame_t0=nil
    local mission_mode_explicit=false
    local mission_active=false
    local mission_landed=false
    local land_time=nil
    local land_pending=false
    local in_mission_live=nil

    local function fresh_mission()
        return {
            need_auth=false,
            auth_done=false,
            mission_t0=nil,
            last_place_start=nil,
            seen_places={},
            cd_place=0,
            cd_jam=0,
            cd_cog=0,
            cd_jam_call=0,
            cd_trauma=0,
            cd_crit=0,
            cd_supply=0,
            cd_strat_quip=0,
            cd_clear=0,
            cd_weak=0,
            cd_mark=0,
            cd_manny=0,
            cd_tk=0,
            cd_scratch=0,
            cd_heat=0,
            cd_swap=0,
            cd_idle_s1=0,
            cd_idle_s2=0,
            hp_avatar=nil,
            prev_hp=nil,
            trauma_armed=true,
            crit_armed=true,
            is_critical=false,
            was_critical_at=nil,
            prev_heat_locked=false,
            last_weapon=nil,
            weapon_avatar=nil,
            peers={},
            peers_ready=false,
            peer_cd={},
            disconnected_peers={},
            host_is_local=nil,
            seen_marks={},
            bags={},
            bag_last={},
            idle_since=nil,
            idle_pos=nil,
            idle_stage=0,
            idle_avatar=nil,
            idle_rounds=nil,
            idle_heat=nil,
            idle_weapon=nil,
            taco_seen=nil,
            ended_playing_until=nil,
            cd_pulse=0,
            cd_hit_sfx=0,
            sfx_refused=0,
        }
    end
    local MSTATE=fresh_mission()

    local function want_sfx()
        return CFG.voice_mode~='off' and (tonumber(CFG.cue_volume) or 0)>0
    end

    local function want_vo()
        return CFG.voice_mode=='td2' and (tonumber(CFG.voice_volume) or 0)>0
    end

    local function want_layer(layer)
        if layer=='sfx' then return want_sfx() end
        if layer=='vo' or layer=='vo_ext' then return want_vo() end
        if layer=='manny' then return want_vo() and CFG.manny_easter~=false end
        if layer=='radio_ext' then return want_vo() and CFG.radio_ext~=false end
        if layer=='easter' then return want_vo() and CFG.easter_banter~=false end
        return false
    end

    local function layer_for_key(key)
        if key:sub(1,4)=='sfx_' then return 'sfx'
        elseif key:sub(1,2)=='m_' then return 'manny'
        elseif key:sub(1,3)=='vx_' then return 'vo_ext'
        elseif key:sub(1,3)=='rx_' then return 'radio_ext'
        elseif key:sub(1,3)=='ex_' then return 'easter'
        end
        return 'vo'
    end

    local function key_wanted(key)
        return type(key)=='string' and want_layer(layer_for_key(key))
    end

    local function chatter_chance(base_p)
        local mode=CFG.manny_chatter or 'normal'
        if mode=='low' then return base_p*0.45 end
        if mode=='high' then return math.min(0.85,base_p*1.85) end
        return base_p
    end

    local function easter_chance(base_p)
        local mode=CFG.easter_freq or 'low'
        if mode=='medium' then return math.min(0.90,base_p*1.5) end
        if mode=='high' then return math.min(0.90,base_p*2.2) end
        return math.min(0.90,base_p)
    end

    local function vol_for(role,scale)
        local base=role=='sfx' and (tonumber(CFG.cue_volume) or 0) or (tonumber(CFG.voice_volume) or 0)
        local v=math.floor(base*(scale or 1)+0.5)
        if v<0 then v=0 elseif v>100 then v=100 end
        return v
    end

    local function step_item(key,gap,vol_scale)
        local layer=layer_for_key(key)
        return {
            layer=layer,
            ns=NS_BY_LAYER[layer],
            role=ROLE_BY_LAYER[layer],
            key=key,
            dur=DUR[key] or 1.4,
            gap=gap or 0.10,
            vol_scale=vol_scale or 1,
        }
    end

    local function record_taco(key)
        if key=='ex_k_taco' then
            MSTATE.taco_seen=(MSTATE.taco_seen=='keener') and 'both' or 'kelso'
        elseif key=='ex_kn_taco' then
            MSTATE.taco_seen=(MSTATE.taco_seen=='kelso') and 'both' or 'keener'
        end
    end

    -- Without-replacement Shuffle Bag with cross-cycle duplicate guard & layer filtering.
    local function shuffle_pick(bag_id,list)
        if type(list)~='table' or #list==0 then return nil end
        local avail,allowed={},{}
        for i=1,#list do
            local k=list[i]
            if key_wanted(k) and not allowed[k] then
                allowed[k]=true
                avail[#avail+1]=k
            end
        end
        local n=#avail
        if n==0 then return nil end
        if n==1 then
            MSTATE.bag_last[bag_id]=avail[1]
            return avail[1]
        end

        local bag=MSTATE.bags[bag_id]
        if bag then
            local pruned={}
            for i=1,#bag do
                if allowed[bag[i]] then pruned[#pruned+1]=bag[i] end
            end
            bag=pruned
            MSTATE.bags[bag_id]=bag
        end

        if not bag or #bag==0 then
            bag={}
            for i=1,n do bag[i]=avail[i] end
            for i=n,2,-1 do
                local j=math.floor(rng_fn()*i)+1
                if j<1 then j=1 elseif j>i then j=i end
                bag[i],bag[j]=bag[j],bag[i]
            end
            local last=MSTATE.bag_last[bag_id]
            if last and bag[#bag]==last then
                bag[#bag],bag[1]=bag[1],bag[#bag]
            end
            MSTATE.bags[bag_id]=bag
        end

        local picked=bag[#bag]
        bag[#bag]=nil
        MSTATE.bag_last[bag_id]=picked
        return picked
    end

    local function stop_active(api)
        if not cur then return end
        if cur.active and api then
            if (tonumber(api.api) or 0)>=2 and type(cur.handle)=='number' and type(api.halt)=='function' then
                pcall(api.halt,cur.handle)
            elseif type(api.stop)=='function' then
                pcall(api.stop,cur.ns,cur.role)
            end
        end
        cur=nil
    end

    local function reset_layer_state(layer)
        local ls=layer_state[layer]
        if not ls then return end
        ls.configured=false
        ls.enqueued=false
        ls.retry_at=0
        ls.backoff=LAYER_RETRY_BASE
        ls.total=0
        ls.done=0
        ls.fail_n=0
        ls.last_why=nil
    end

    local function clear_layer_queue(ns,layer)
        local q=upload_q
        local w=0
        for i=1,#q do
            local e=q[i]
            if e.ns==ns or (layer~=nil and e.layer==layer) then
                uploading[e.ns .. ':' .. e.key]=nil
            else
                w=w+1
                q[w]=e
            end
        end
        for i=w+1,#q do q[i]=nil end
    end

    local function clear_ns_upload_state(ns)
        if not ns then return end
        local prefix=ns .. ':'
        local plen=#prefix
        local dead=nil
        for id in pairs(uploaded_map) do
            if id:sub(1,plen)==prefix then
                if not dead then dead={} end
                dead[#dead+1]=id
            end
        end
        if dead then
            for i=1,#dead do uploaded_map[dead[i]]=nil end
        end
        local dead2=nil
        for id in pairs(uploading) do
            if id:sub(1,plen)==prefix then
                if not dead2 then dead2={} end
                dead2[#dead2+1]=id
            end
        end
        if dead2 then
            for i=1,#dead2 do uploading[dead2[i]]=nil end
        end
    end

    local function release_layer(layer)
        local ns=NS_BY_LAYER[layer]
        if owner and ns then pcall(owner.release,ns) end
        ready_map[layer]=false
        after_map[layer]=0
        clear_layer_queue(ns,layer)
        clear_ns_upload_state(ns)
        reset_layer_state(layer)
        if cur and cur.ns==ns then cur=nil end
    end

    local function reconcile_layers()
        for i=1,#LAYER_ORDER do
            local layer=LAYER_ORDER[i]
            local ls=layer_state[layer]
            if not want_layer(layer) and (ready_map[layer] or (ls and ls.configured)) then
                release_layer(layer)
            end
        end
    end

    local function any_wanted()
        for i=1,#LAYER_ORDER do
            if want_layer(LAYER_ORDER[i]) then return true end
        end
        return false
    end

    local function mark_uploaded(layer,ns,key)
        local id=ns .. ':' .. key
        uploading[id]=nil
        if uploaded_map[id] then return end
        uploaded_map[id]=true
        upload_uploaded_n=upload_uploaded_n+1
        local ls=layer_state[layer]
        if ls then
            ls.done=(ls.done or 0)+1
            if (ls.total or 0)>0 and ls.done>=ls.total then
                ready_map[layer]=true
            end
        end
    end

    local function enqueue_clip(layer,ns,key)
        local id=ns .. ':' .. key
        if uploaded_map[id] or uploading[id] then return false end
        uploading[id]=true
        upload_queued_n=upload_queued_n+1
        local q=upload_q
        q[#q+1]={ns=ns,layer=layer,key=key,retry_at=0,tries=0}
        return true
    end

    -- Move a demanded clip to the queue head (or enqueue it there once) without duplicating.
    local function prioritize_clip(layer,ns,key)
        local id=ns .. ':' .. key
        if uploaded_map[id] then return false end
        local q=upload_q
        local found=nil
        for i=1,#q do
            local e=q[i]
            if e.ns==ns and e.key==key then found=i; break end
        end
        if found then
            local e=table.remove(q,found)
            e.retry_at=0
            table.insert(q,1,e)
            uploading[id]=true
            return true
        end
        uploading[id]=nil
        uploading[id]=true
        table.insert(q,1,{ns=ns,layer=layer,key=key,retry_at=0,tries=0})
        upload_queued_n=upload_queued_n+1
        return true
    end

    local function configure_layer(api,layer)
        local ls=layer_state[layer]
        local ns=NS_BY_LAYER[layer]
        local data=DATA_BY_LAYER[layer]
        if not data or type(data.sounds)~='table' then return false,'no_data' end
        if not (api.define_format and api.pool and api.upload) then return false,'api_missing' end
        local ok_f,rf=pcall(api.define_format,ns,data.format)
        if not ok_f or not rf then
            return false,'define_format:'..tostring(rf)
        end
        local ok_p,rp=pcall(api.pool,ns,POOL_BY_LAYER[layer])
        if not ok_p or not rp then
            if type(api.release)=='function' then pcall(api.release,ns) end
            return false,'pool:'..tostring(rp)
        end
        ls.configured=true
        ls.retry_at=0
        ls.backoff=LAYER_RETRY_BASE
        ls.last_why=nil
        return true
    end

    local function enqueue_layer_clips(layer)
        local ls=layer_state[layer]
        local ns=NS_BY_LAYER[layer]
        local data=DATA_BY_LAYER[layer]
        local sounds=data and data.sounds
        if type(sounds)~='table' then return end
        local total,done=0,0
        local missing={}
        for key in pairs(sounds) do
            total=total+1
            local id=ns .. ':' .. key
            if uploaded_map[id] then
                done=done+1
            else
                missing[#missing+1]=key
            end
        end
        table.sort(missing)
        ls.total=total
        ls.done=done
        for i=1,#missing do
            enqueue_clip(layer,ns,missing[i])
        end
        ls.enqueued=true
        if total==0 or done>=total then
            ready_map[layer]=true
        end
    end

    local function uploads_allowed_for(layer,now,allow_override)
        if allow_override==true then return true end
        if allow_override==false then return false end
        if not mission_mode_explicit then return true end
        if not (mission_active and mission_landed) then return false end
        if layer=='sfx' then return true end
        if not land_time then return false end
        return now>=land_time+VOICE_PREWARM_DELAY
    end

    local function settle_land_pending(now)
        if land_pending then
            land_time=now
            land_pending=false
        end
    end

    local function cpu_clock()
        if type(os)=='table' and type(os.clock)=='function' then return os.clock() end
        return nil
    end

    local function pump_uploads(api,now,allow_override)
        local q=upload_q
        if #q==0 then return end
        if upload_frame_now~=now then
            upload_frame_now=now
            upload_frame_n=0
            upload_frame_t0=cpu_clock()
        end
        if upload_frame_n>=UPLOAD_PER_FRAME then return end
        while upload_frame_n<UPLOAD_PER_FRAME and #q>0 do
            local pick=nil
            for i=1,#q do
                local e=q[i]
                if (e.retry_at or 0)<=now and uploads_allowed_for(e.layer,now,allow_override) then
                    pick=i
                    break
                end
            end
            if not pick then break end
            if upload_frame_n>0 and upload_frame_t0 then
                local t_now=cpu_clock()
                if t_now and (t_now-upload_frame_t0)*1000>=UPLOAD_BUDGET_MS then break end
            end
            local e=table.remove(q,pick)
            local data=DATA_BY_LAYER[e.layer]
            local src=data and data.sounds and data.sounds[e.key]
            local ok_u,ru
            if src~=nil then
                ok_u,ru=pcall(api.upload,e.ns,e.key,src)
            else
                ok_u,ru=false,'missing_src'
            end
            upload_frame_n=upload_frame_n+1
            if ok_u and ru then
                mark_uploaded(e.layer,e.ns,e.key)
            else
                upload_failed_n=upload_failed_n+1
                e.tries=(e.tries or 0)+1
                local delay=RETRY_BASE*(2^(e.tries-1))
                if delay>RETRY_MAX then delay=RETRY_MAX end
                e.retry_at=now+delay
                e.last_why=tostring(ru)
                -- Single-clip failure: independent exponential backoff & move to tail (no layer release).
                q[#q+1]=e
            end
        end
    end

    local function ensure_audio(now,allow_upload)
        now=tonumber(now) or clock
        settle_land_pending(now)
        reconcile_layers()
        if not any_wanted() then
            cur,pending=nil,nil
            return nil
        end
        local m=rawget(_G,'MDL3')
        local api=m and m.audio
        local gated=(allow_upload~=true) and (allow_upload==false or (mission_mode_explicit and not (mission_active and mission_landed)))
        if owner and owner~=api then
            Cue.release()
        end
        if type(api)~='table' or (tonumber(api.api) or 0)<1 then return nil end
        if not owner then owner=api end
        if gated then return api end

        -- Configure layers in upload priority order; clips are enqueued (not uploaded) here.
        for i=1,#UPLOAD_PRIORITY do
            local layer=UPLOAD_PRIORITY[i]
            if want_layer(layer) and not ready_map[layer] and uploads_allowed_for(layer,now,allow_upload) then
                local ls=layer_state[layer]
                if not ls.configured then
                    if now>=ls.retry_at then
                        local okc,why=configure_layer(api,layer)
                        if not okc then
                            ls.last_why=why
                            ls.fail_n=(ls.fail_n or 0)+1
                            ls.retry_at=now+ls.backoff
                            local nb=ls.backoff*2
                            if nb>LAYER_RETRY_MAX then nb=LAYER_RETRY_MAX end
                            ls.backoff=nb
                        end
                    end
                end
                if ls.configured and not ls.enqueued then
                    enqueue_layer_clips(layer)
                end
            end
        end
        pump_uploads(api,now,allow_upload)
        return api
    end

    local function filter_steps(steps)
        local out={}
        for i=1,#steps do
            local it=steps[i]
            if it and it.key and want_layer(it.layer) then
                out[#out+1]=it
            end
        end
        return out
    end

    local function start_sequence(prio,steps,now)
        cur={
            prio=prio,
            steps=steps,
            idx=1,
            active=false,
            handle=nil,
            ns=steps[1].ns,
            role=steps[1].role,
            layer=steps[1].layer,
            gap_until=now,
            retry_until=now+0.25,
            min_at=0,
            end_at=0,
        }
    end

    -- 4-level priority: P0 preempts all; P1/P2 preempt P3 easter; P3 never interrupts tactical cues.
    local function enqueue(prio,raw_steps,now)
        now=tonumber(now) or clock
        if prio>=2 and MSTATE.is_critical then return false end
        local steps=filter_steps(raw_steps)
        if #steps==0 then return false end
        local api=ensure_audio(now)
        if not api then return false end

        if prio==0 then
            pending=nil
            stop_active(api)
            start_sequence(0,steps,now)
            Cue.tick_queue(now)
            return true
        end

        if not cur then
            start_sequence(prio,steps,now)
            Cue.tick_queue(now)
            return true
        end

        if prio==1 then
            if cur.prio==3 then
                pending=nil
                stop_active(api)
                start_sequence(1,steps,now)
                Cue.tick_queue(now)
                return true
            end
            if not pending or pending.prio>1 then
                pending={prio=1,steps=steps,expire=now+3.5}
                return true
            end
            return false
        end

        if prio==2 then
            if cur.prio==3 then
                pending=nil
                stop_active(api)
                start_sequence(2,steps,now)
                Cue.tick_queue(now)
                return true
            end
            if cur.prio==2 and not pending then
                pending={prio=2,steps=steps,expire=now+2.0}
                return true
            end
            return false
        end

        -- prio == 3 (easter / idle banter / weapon swap): only play when completely quiet.
        return false
    end

    local function reset_idle(now,pos)
        MSTATE.idle_since=now
        MSTATE.idle_stage=0
        MSTATE.idle_pos=pos and {x=pos.x,y=pos.y,z=pos.z} or MSTATE.idle_pos
    end

    local function dist_moved(a,b)
        if not a or not b then return 0 end
        local dx=(a.x or 0)-(b.x or 0)
        local dy=(a.y or 0)-(b.y or 0)
        local dz=(a.z or 0)-(b.z or 0)
        return math.sqrt(dx*dx+dy*dy+dz*dz)
    end

    function Cue.set_rng(fn)
        rng_fn=type(fn)=='function' and fn or math.random
    end

    Cue.shuffle_pick=shuffle_pick

    function Cue.release()
        if owner then
            for i=1,#LAYER_ORDER do
                pcall(owner.release,NS_BY_LAYER[LAYER_ORDER[i]])
            end
        end
        owner=nil
        for i=1,#LAYER_ORDER do
            local layer=LAYER_ORDER[i]
            ready_map[layer]=false
            after_map[layer]=0
            reset_layer_state(layer)
        end
        upload_q={}
        uploading={}
        uploaded_map={}
        upload_queued_n=0
        upload_uploaded_n=0
        upload_failed_n=0
        upload_frame_now=nil
        upload_frame_n=0
        upload_frame_t0=nil
        mission_mode_explicit=false
        mission_active=false
        mission_landed=false
        land_time=nil
        land_pending=false
        if MSTATE then MSTATE.sfx_refused=0 end
        cur,pending=nil,nil
        caption_state=nil
        jam_denied_until=-1e9
    end

    function Cue.reset_mission(preserve_ending)
        local keep_outro=preserve_ending and MSTATE.ended_playing_until and clock<MSTATE.ended_playing_until and cur~=nil
        if not keep_outro then
            if owner then stop_active(owner) end
            cur,pending=nil,nil
            caption_state=nil
        end
        jam_denied_until=-1e9
        -- Cancel unfinished queue entries; preserve uploaded_map/ready_map so the next
        -- mission does not re-upload clips already owned by the live namespace.
        for i=1,#upload_q do
            local e=upload_q[i]
            uploading[e.ns .. ':' .. e.key]=nil
        end
        upload_q={}
        upload_frame_now=nil
        upload_frame_n=0
        upload_frame_t0=nil
        for i=1,#LAYER_ORDER do
            local ls=layer_state[LAYER_ORDER[i]]
            if ls then
                ls.enqueued=false
                ls.retry_at=0
                ls.backoff=LAYER_RETRY_BASE
                ls.last_why=nil
            end
        end
        local old_end=keep_outro and MSTATE.ended_playing_until or nil
        MSTATE=fresh_mission()
        if old_end then MSTATE.ended_playing_until=old_end end
    end

    function Cue.sync_config()
        reconcile_layers()
        if not any_wanted() then
            Cue.release()
            return
        end
        if cur and not want_layer(cur.layer) then
            stop_active(owner)
        end
        if pending then
            local f=filter_steps(pending.steps)
            if #f==0 then pending=nil else pending.steps=f end
        end
    end

    function Cue.tick_queue(now,allow_upload)
        now=tonumber(now) or clock
        clock=now
        local api=ensure_audio(now,allow_upload)
        if not api then return end

        if pending and now>pending.expire then pending=nil end

        if not cur then
            if pending then
                local p=pending
                pending=nil
                start_sequence(p.prio,p.steps,now)
            else
                return
            end
        end

        local step=cur.steps[cur.idx]
        if not step then
            cur=nil
            if pending then
                local p=pending
                pending=nil
                start_sequence(p.prio,p.steps,now)
            end
            return
        end

        if not cur.active then
            if now<cur.gap_until then return end
            local ls=layer_state[step.layer]
            if not want_layer(step.layer) or not (ready_map[step.layer] or (ls and ls.configured)) then
                cur.idx=cur.idx+1
                cur.gap_until=now
                cur.retry_until=now+0.25
                return
            end
            local ok,ready,why=pcall(api.ready,step.ns,step.key)
            if ok and not ready then
                local id=step.ns .. ':' .. step.key
                if uploaded_map[id] and type(why)=='string'
                    and (why:find('restart',1,true) or why:find('upload',1,true)) then
                    -- Native host restarted and dropped the buffer: allow one re-upload.
                    uploaded_map[id]=nil
                    if ls and (ls.done or 0)>0 then ls.done=ls.done-1 end
                    ready_map[step.layer]=false
                end
                if not uploaded_map[id] then
                    prioritize_clip(step.layer,step.ns,step.key)
                end
                if now<cur.retry_until then return end
                cur.idx=cur.idx+1
                cur.gap_until=now
                cur.retry_until=now+0.25
                return
            end
            local okp,h=pcall(api.play,step.ns,step.key,{role=step.role,volume=vol_for(step.role,step.vol_scale)})
            if okp and h then
                cur.active=true
                cur.handle=type(h)=='number' and h or nil
                cur.ns=step.ns
                cur.role=step.role
                cur.layer=step.layer
                cur.min_at=now+0.05
                cur.end_at=now+step.dur+0.08
                record_taco(step.key)
                if step.role~='sfx' and SUBS[step.key] then
                    local sub=SUBS[step.key]
                    caption_state={
                        key=step.key,
                        speaker=sub.s or 'ISAC',
                        en=sub.en or '',
                        zh=sub.zh or '',
                        start_t=now,
                        active=true,
                        end_t=nil,
                    }
                end
                return
            end
            if now<cur.retry_until then return end
            cur.idx=cur.idx+1
            cur.gap_until=now
            cur.retry_until=now+0.25
            return
        end

        local ended=false
        if (tonumber(api.api) or 0)>=2 and type(cur.handle)=='number'
            and type(api.info)=='function' and now>=cur.min_at then
            local oki,info=pcall(api.info,cur.handle)
            if oki and type(info)=='table' and info.state=='ended' then
                ended=true
            end
        end
        if not ended and now>=cur.end_at then
            ended=true
        end
        if ended then
            if step.role~='sfx' and caption_state and caption_state.key==step.key then
                caption_state.active=false
                caption_state.end_t=now
            end
            cur.active=false
            cur.handle=nil
            cur.idx=cur.idx+1
            cur.gap_until=now+(step.gap or 0.10)
            cur.retry_until=cur.gap_until+0.25
            if not cur.steps[cur.idx] then
                cur=nil
                if pending then
                    local p=pending
                    pending=nil
                    start_sequence(p.prio,p.steps,now)
                end
            end
        end
    end

    local function push_opt_step(steps,key,gap)
        if key then steps[#steps+1]=step_item(key,gap or 0.0) end
    end

    local function build_place_steps(kind)
        if kind==45 or kind==46 then return nil end
        local steps={}
        if kind==7 then
            push_opt_step(steps,'sfx_scan_start',0.10)
            push_opt_step(steps,shuffle_pick('icbm',{'vx_launch_init','vx_launch_go','vx_lnch_con'}),0.0)
            return 1,12,steps
        elseif kind==6 then
            push_opt_step(steps,'sfx_scan_start',0.10)
            push_opt_step(steps,shuffle_pick('sam',{'vo_sam','vx_sam_inact','vx_sam_access'}),0.0)
            return 2,10,steps
        elseif kind==11 or kind==12 or kind==15 or kind==16 or kind==17 or kind==37 then
            push_opt_step(steps,'sfx_tx_start',0.10)
            push_opt_step(steps,shuffle_pick('intel',{'vo_ped','vx_intel_lap','rx_m_maptech'}),0.10)
            push_opt_step(steps,'sfx_tx_end',0.0)
            return 2,10,steps
        elseif kind==3 or kind==8 or kind==26 then
            push_opt_step(steps,'sfx_scan_start',0.10)
            push_opt_step(steps,shuffle_pick('panel',{'vo_panel','vo_term_on','vo_workstation'}),0.0)
            return 2,10,steps
        elseif kind==36 then
            push_opt_step(steps,'sfx_scan_start',0.10)
            push_opt_step(steps,shuffle_pick('flag',{'vo_echo_1','rx_m_sec_reinf','rx_m_place'}),0.0)
            return 2,10,steps
        elseif kind==49 or kind==50 or kind==71 or kind==72 or kind==73 then
            push_opt_step(steps,'sfx_scan_start',0.10)
            push_opt_step(steps,shuffle_pick('cp',{'vo_cp_1','vo_cp_2','vo_cp_3','rx_m_cp_back','rx_m_cp_cap','rx_d_cpnear'}),0.0)
            return 2,10,steps
        elseif kind==47 or kind==57 or kind==59 or kind==60 then
            push_opt_step(steps,'sfx_scan_start',0.10)
            push_opt_step(steps,shuffle_pick('guarded',{'vo_guarded_1','vo_guarded_2','rx_m_retal_1','rx_m_retal_2','rx_m_ks_in1','rx_m_ks_in2','rx_m_ks_in3'}),0.0)
            return 1,12,steps
        elseif kind==21 then
            push_opt_step(steps,'sfx_scan_start',0.10)
            push_opt_step(steps,'vo_turret_def',0.0)
            return 2,10,steps
        elseif kind==5 or kind==61 or kind==76 then
            push_opt_step(steps,'sfx_scan_start',0.10)
            push_opt_step(steps,shuffle_pick('launcher',{'vo_launcher','vx_heavy_mun'}),0.0)
            return 2,10,steps
        elseif kind==2 or kind==4 or kind==42 or kind==44 or kind==48 then
            push_opt_step(steps,'sfx_tx_start',0.10)
            push_opt_step(steps,shuffle_pick('bcast',{'vo_bcast_1','vo_bcast_2'}),0.0)
            return 2,10,steps
        elseif kind==14 or kind==30 or kind==55 or kind==56 then
            push_opt_step(steps,'sfx_scan_start',0.10)
            push_opt_step(steps,'vo_stockpile',0.0)
            return 2,12,steps
        elseif kind==9 or kind==31 then
            push_opt_step(steps,'sfx_scan_start',0.10)
            push_opt_step(steps,'vo_valve',0.0)
            return 2,12,steps
        elseif kind==18 or kind==19 or kind==28 or kind==29 or kind==58 then
            push_opt_step(steps,'sfx_scan_start',0.10)
            push_opt_step(steps,shuffle_pick('power',{'vo_power_relay','vo_power_over','vx_relay_hos'}),0.0)
            return 2,12,steps
        elseif kind==51 or kind==52 or kind==53 then
            push_opt_step(steps,'sfx_scan_start',0.10)
            push_opt_step(steps,shuffle_pick('toxic',{'vo_toxic','vo_contam_in','vx_haz_gas','vx_haz_chem'}),0.0)
            if want_layer('easter') and rng_fn()<easter_chance(0.15) then
                steps[#steps].gap=0.18
                push_opt_step(steps,'ex_k_blind',0.0)
            end
            return 2,15,steps
        elseif kind==33 or kind==62 or kind==63 or kind==67 then
            push_opt_step(steps,'sfx_scan_start',0.10)
            push_opt_step(steps,'vo_echo_corrupt',0.0)
            return 2,15,steps
        elseif kind==20 then
            push_opt_step(steps,'sfx_scan_start',0.10)
            push_opt_step(steps,shuffle_pick('civ',{'vo_survivors','rx_m_civsafe','vx_prio_obj'}),0.0)
            return 1,15,steps
        elseif kind==75 then
            push_opt_step(steps,shuffle_pick('extract',{'vo_safe_in','rx_p_ready','rx_p_inb'}),0.0)
            return 2,30,steps
        end
        push_opt_step(steps,'sfx_scan_start',0.10)
        push_opt_step(steps,'vo_obj_poi',0.0)
        return 2,12,steps
    end

    local function place_seen(pt)
        local key=tostring(pt.kind or pt.name or '?')
        local list=MSTATE.seen_places[key]
        if list then
            for _,old in ipairs(list) do
                if (pt.x and old.x and ((pt.x-old.x)^2+(pt.y-old.y)^2+(pt.z-old.z)^2)<30*30)
                    or (pt.start and old.start and pt.start==old.start) then
                    return true
                end
            end
        end
        return false
    end

    local function mark_place_seen(pt)
        local key=tostring(pt.kind or pt.name or '?')
        local list=MSTATE.seen_places[key]
        if not list then list={}; MSTATE.seen_places[key]=list end
        list[#list+1]={x=pt.x,y=pt.y,z=pt.z,start=pt.start}
    end

    local CORE_NEAR_KINDS={
        [5]=true,[6]=true,[7]=true,[20]=true,[47]=true,[49]=true,[50]=true,
        [57]=true,[59]=true,[60]=true,[61]=true,[71]=true,[72]=true,[73]=true,[76]=true,
    }

    local function handle_zone_events(events,now)
        if not events or CFG.jammer_alert==false then return end
        for _,ev in ipairs(events) do
            if ev.event=='jammer_enter' and now>=MSTATE.cd_jam then
                MSTATE.cd_jam=now+30
                local steps={step_item('sfx_glitch',0.12)}
                push_opt_step(steps,shuffle_pick('jam_enter',{'vo_disrupt_1','vo_disrupt_2','vx_jam_prox','vx_lockdown'}),0.10)
                if rng_fn()<0.50 then
                    push_opt_step(steps,'vo_uplink_lost',0.30)
                end
                if (want_layer('manny') or want_layer('easter')) and rng_fn()<chatter_chance(0.25) then
                    local quip=shuffle_pick('jam_quips',{'vo_manny_watch','m_alert_01','ex_kn_truth'})
                    if quip then
                        MSTATE.cd_manny=now+22
                        steps[#steps].gap=0.22
                        push_opt_step(steps,'sfx_hangup',0.08)
                        push_opt_step(steps,quip,0.0)
                    end
                end
                steps[#steps].gap=0.0
                enqueue(0,steps,now)
            elseif ev.event=='jammer_exit' or ev.event=='jammer_exit_destroyed' then
                local steps={step_item('sfx_jam_off',0.12)}
                push_opt_step(steps,shuffle_pick('restore',{'vo_restore_1','vo_restore_2'}),0.10)
                if rng_fn()<0.50 then
                    push_opt_step(steps,'vo_uplink_ok',0.25)
                end
                if ev.event=='jammer_exit_destroyed' and now>=MSTATE.cd_manny and rng_fn()<chatter_chance(0.30) then
                    local done=shuffle_pick('jam_done',{'vo_manny_worked','rx_k_good1','m_clear_01','m_clear_02','m_clear_zone_01'})
                    if done then
                        MSTATE.cd_manny=now+22
                        push_opt_step(steps,done,0.0)
                    end
                elseif ev.event=='jammer_exit' and now>=MSTATE.cd_manny and rng_fn()<chatter_chance(0.35) then
                    local mk=shuffle_pick('m_clear_z',{'m_clear_zone_01','m_clear_zone_02'})
                    if mk then
                        MSTATE.cd_manny=now+(mk=='m_clear_zone_02' and 35 or 22)
                        push_opt_step(steps,mk,0.0)
                    end
                end
                steps[#steps].gap=0.0
                enqueue(1,steps,now)
            elseif ev.event=='cog_enter' and now>=MSTATE.cd_cog then
                MSTATE.cd_cog=now+25
                enqueue(0,{step_item('sfx_glitch',0.12),step_item('vo_uplink_bad',0.0)},now)
            end
        end
    end

    local function handle_health(st,now)
        if st.avatar~=MSTATE.hp_avatar then
            MSTATE.hp_avatar=st.avatar
            MSTATE.prev_hp=nil
            MSTATE.trauma_armed=true
            MSTATE.crit_armed=true
            MSTATE.is_critical=false
            MSTATE.was_critical_at=nil
            MSTATE.prev_heat_locked=false
        end
        if st.valid_hp==false or type(st.health)~='number' or st.health<=0 then
            MSTATE.is_critical=false
            return
        end
        local hp=st.health
        MSTATE.is_critical=(hp<=0.30)
        if hp>0.75 then MSTATE.trauma_armed=true end
        if hp>0.50 then MSTATE.crit_armed=true end

        -- Recovery banter after surviving critical HP (e.g. stimmed out of <=30% back above 65%)
        if MSTATE.was_critical_at and hp>0.65 then
            local dt_rec=now-MSTATE.was_critical_at
            MSTATE.was_critical_at=nil
            if dt_rec>=0 and dt_rec<=12.0 and want_layer('easter') and now>=MSTATE.cd_scratch
                and rng_fn()<easter_chance(0.25) then
                MSTATE.cd_scratch=now+45
                enqueue(3,{step_item('ex_k_scratch',0.0)},now)
            end
        end

        -- Overheat rising edge (thermal hazard quip)
        local locked=(type(st.heat)=='table' and st.heat.locked==true) or false
        if locked and not MSTATE.prev_heat_locked and now>=MSTATE.cd_heat and rng_fn()<easter_chance(0.30) then
            MSTATE.cd_heat=now+45
            enqueue(2,{step_item('vx_haz_fire',0.0)},now)
        end
        MSTATE.prev_heat_locked=locked

        local prev=MSTATE.prev_hp
        MSTATE.prev_hp=hp
        if not prev then return end

        if hp<=0.30 and prev>0.30 and MSTATE.crit_armed and now>=MSTATE.cd_crit then
            MSTATE.crit_armed=false
            MSTATE.trauma_armed=false
            MSTATE.cd_crit=now+25
            MSTATE.was_critical_at=now
            local line
            if st.stims==0 then
                line=shuffle_pick('no_heal',{'vo_med_aid','vx_no_heal'}) or 'vo_med_aid'
            else
                line='vo_critical'
            end
            local steps={step_item('sfx_glitch',0.10),step_item(line,0.0)}
            if want_layer('radio_ext') and rng_fn()<0.20 then
                steps[2].gap=0.18
                push_opt_step(steps,'rx_m_pullback',0.0)
            end
            enqueue(0,steps,now)
        elseif hp<=0.60 and prev>0.60 and MSTATE.trauma_armed and now>=MSTATE.cd_trauma then
            MSTATE.trauma_armed=false
            MSTATE.cd_trauma=now+45
            enqueue(1,{step_item('vo_trauma',0.0)},now)
        end
    end

    local function handle_squad(st,now)
        if not MSTATE.mission_t0 then MSTATE.mission_t0=now end
        local silent=(now-MSTATE.mission_t0)<5.0
        local list=st.voice_players
        if type(list)=='table' and #list>0 then
            local seen_now={}
            for _,p in ipairs(list) do
                if type(p)=='table' and not p.is_local then
                    local key=tostring(p.peer or p.slot or '')
                    if key~='' then
                        seen_now[key]=true
                        local life=p.life
                        if not life then life=(p.alive==false) and 'dead' or 'alive' end
                        local old=MSTATE.peers[key]
                        if not old then
                            MSTATE.peers[key]={life=life,last_seen=now}
                            if not silent and MSTATE.peers_ready then
                                local was_disc=MSTATE.disconnected_peers[key]~=nil
                                MSTATE.disconnected_peers[key]=nil
                                local jk=was_disc
                                    and (want_layer('vo_ext') and 'vx_ag_recon' or 'vo_team_join')
                                    or 'vo_team_join'
                                enqueue(2,{step_item(jk,0.0)},now)
                            end
                        else
                            if not silent and life~=old.life and now>=(MSTATE.peer_cd[key] or 0) then
                                if life=='downed' and old.life~='dead' then
                                    MSTATE.peer_cd[key]=now+12
                                    enqueue(0,{step_item('vo_agent_down',0.0)},now)
                                elseif life=='dead' and old.life~='dead' then
                                    MSTATE.peer_cd[key]=now+12
                                    enqueue(0,{step_item('vo_agent_dead',0.0)},now)
                                end
                            end
                            old.life=life
                            old.last_seen=now
                        end
                    end
                end
            end
            for key,old in pairs(MSTATE.peers) do
                if not seen_now[key] and (now-(old.last_seen or now))>=1.5 then
                    MSTATE.peers[key]=nil
                    MSTATE.disconnected_peers[key]=now
                    if not silent and MSTATE.peers_ready then
                        local lk=shuffle_pick('team_left',{'vo_team_left','vx_ag_disc'}) or 'vo_team_left'
                        enqueue(2,{step_item(lk,0.0)},now)
                    end
                end
            end
            if not silent then MSTATE.peers_ready=true end
        end

        if type(st.voice_host_is_local)=='boolean' then
            local prev_host=MSTATE.host_is_local
            MSTATE.host_is_local=st.voice_host_is_local
            if not silent and prev_host==false and st.voice_host_is_local==true then
                enqueue(1,{step_item('vo_leader',0.0)},now)
            end
        end
    end

    local function handle_marks(st,now)
        local marks=st.voice_marks
        if type(marks)~='table' or now<MSTATE.cd_mark then return end
        for _,m in ipairs(marks) do
            if type(m)=='table' and m.enemy~=false then
                local id=tostring(m.entity or m.id or (m.name or ''))
                if id~='' and not MSTATE.seen_marks[id] then
                    if type(m.age)=='number' and m.age>3.0 then
                        MSTATE.seen_marks[id]=true
                    else
                        local label=tostring(m.name or m.semantic_id or m.display_name or ''):lower()
                        local vo=nil
                        if label:find('tank',1,true) then
                            vo=shuffle_pick('mark_tank',{'vo_tank','vx_adapt_arm'})
                        elseif label:find('titan',1,true) or label:find('strider',1,true)
                            or label:find('impaler',1,true) or label:find('hulk',1,true)
                            or label:find('charger',1,true) or label:find('harvester',1,true)
                            or label:find('factory',1,true) or label:find('leviathan',1,true) then
                            vo=shuffle_pick('mark_hrt',{'vx_nemesis','vx_prio_tgt','vo_hrt','rx_k_tgt'})
                        end
                        if vo then
                            MSTATE.seen_marks[id]=true
                            MSTATE.cd_mark=now+20
                            local steps={step_item(vo,0.0)}
                            if (want_layer('manny') or want_layer('radio_ext')) and now>=MSTATE.cd_manny and rng_fn()<chatter_chance(0.35) then
                                MSTATE.cd_manny=now+20
                                local mk=shuffle_pick('m_spot',{'m_spot_01','m_spot_02','m_spot_03'})
                                if mk then
                                    steps[1].gap=0.20
                                    push_opt_step(steps,mk,mk=='m_spot_03' and 0.08 or 0.0)
                                    if mk=='m_spot_03' then push_opt_step(steps,'sfx_tx_end',0.0) end
                                end
                            end
                            enqueue(2,steps,now)
                            return
                        end
                    end
                end
            end
        end
    end

    local function handle_weapon_swap(st,now)
        if st.avatar~=MSTATE.weapon_avatar then
            MSTATE.weapon_avatar=st.avatar
            MSTATE.last_weapon=st.weapon
            return
        end
        local w=st.weapon
        if w==nil then return end
        local prev=MSTATE.last_weapon
        MSTATE.last_weapon=w
        if prev==nil or w==prev then return end
        reset_idle(now,st.position)
        local silent=(not MSTATE.mission_t0) or (now-MSTATE.mission_t0)<5.0
        if silent or st.aiming or (type(st.health)=='number' and st.health<=0.60) then return end
        if want_layer('easter') and now>=MSTATE.cd_swap and rng_fn()<easter_chance(0.05) then
            local key=shuffle_pick('wswap',{'ex_r_swap1','ex_r_swap2','ex_r_rifle','ex_q_xbow','ex_r_eye'})
            if key then
                MSTATE.cd_swap=now+90
                enqueue(3,{step_item(key,0.0)},now)
            end
        end
    end

    local IDLE_STAGE_1={
        'ex_q_exterm','ex_q_coffee','ex_q_beer','ex_q_work','ex_m_busy',
        'ex_m_mess','ex_k_nap','ex_k_scrap','ex_kn_bed','ex_kn_hot',
    }
    local IDLE_STAGE_2={
        'ex_kn_lights','ex_dz_shining','ex_q_mice','ex_m_steam','ex_npc_odd',
        'ex_k_taco','ex_kn_taco',
    }

    local function pick_idle_line(stage)
        -- Fish tacos cross-character continuity (80% follow-up when Kelso or Keener mentioned tacos)
        if want_layer('easter') then
            if MSTATE.taco_seen=='kelso' and rng_fn()<0.80 then
                return 'ex_kn_taco'
            elseif MSTATE.taco_seen=='keener' and rng_fn()<0.80 then
                return 'ex_k_taco'
            end
        end
        if stage==1 then
            return shuffle_pick('idle_s1',IDLE_STAGE_1)
        end
        return shuffle_pick('idle_s2',IDLE_STAGE_2)
    end

    local function handle_idle(st,now)
        if st.avatar~=MSTATE.idle_avatar then
            MSTATE.idle_avatar=st.avatar
            MSTATE.idle_rounds=st.rounds
            MSTATE.idle_heat=(type(st.heat)=='table') and st.heat.frac or nil
            MSTATE.idle_weapon=st.weapon
            reset_idle(now,st.position)
            return
        end
        if not MSTATE.idle_since then
            reset_idle(now,st.position)
        end
        local pos=st.position
        local fired=false
        if st.weapon==MSTATE.idle_weapon then
            if type(st.rounds)=='number' and type(MSTATE.idle_rounds)=='number' and st.rounds<MSTATE.idle_rounds then
                fired=true
            end
            local hf=(type(st.heat)=='table') and st.heat.frac or nil
            if type(hf)=='number' and type(MSTATE.idle_heat)=='number' and hf>MSTATE.idle_heat+0.015 then
                fired=true
            end
        end
        MSTATE.idle_weapon=st.weapon
        MSTATE.idle_rounds=st.rounds
        MSTATE.idle_heat=(type(st.heat)=='table') and st.heat.frac or nil

        local low_hp=(type(st.health)=='number' and st.health<=0.60) or false
        if st.aiming or fired or low_hp or st.in_jammer or st.in_cog
            or (pos and MSTATE.idle_pos and dist_moved(pos,MSTATE.idle_pos)>0.35) then
            reset_idle(now,pos)
            return
        end
        if pos and not MSTATE.idle_pos then
            MSTATE.idle_pos={x=pos.x,y=pos.y,z=pos.z}
        end
        if not want_layer('easter') or cur or pending then return end

        local idle_dur=now-MSTATE.idle_since
        if idle_dur>=120 and MSTATE.idle_stage<2 and now>=MSTATE.cd_idle_s2 then
            local key=pick_idle_line(2)
            if key then
                MSTATE.idle_stage=2
                MSTATE.cd_idle_s2=now+150
                enqueue(3,{step_item(key,0.0)},now)
            end
        elseif idle_dur>=60 and MSTATE.idle_stage<1 and now>=MSTATE.cd_idle_s1 then
            local key=pick_idle_line(1)
            if key then
                MSTATE.idle_stage=1
                MSTATE.cd_idle_s1=now+150
                enqueue(3,{step_item(key,0.0)},now)
            end
        end
    end

    function Cue.on_mission_started()
        MSTATE.need_auth=true
    end

    function Cue.on_mission_ended(e,now)
        now=tonumber(now) or clock
        clock=now
        local failed=type(e)=='table' and (e.failed==true or e.result=='failed' or e.outcome=='loss')
        local pool=failed and {'rx_m_overrun','rx_m_anothday'} or {'rx_p_done','rx_m_anothday'}
        local key=shuffle_pick('mission_end',pool)
        if key then
            MSTATE.ended_playing_until=now+4.5
            enqueue(1,{step_item(key,0.0)},now)
        end
    end

    function Cue.on_jammed_call(now)
        now=tonumber(now) or clock
        jam_denied_until=now+2.2
        if CFG.jammer_alert==false or now<MSTATE.cd_jam_call then return end
        MSTATE.cd_jam_call=now+8
        enqueue(0,{step_item('sfx_denied',0.10),step_item('vo_access_denied',0.0)},now)
    end

    function Cue.play_hit_sfx(kind,now)
        if not want_sfx() then return false end
        now=tonumber(now) or clock
        if mission_mode_explicit and not (mission_active and mission_landed) then return false end
        local min_gap
        if kind=='hit' then min_gap=0.14
        elseif kind=='weakspot' then min_gap=0.12
        elseif kind=='head' then min_gap=0.10
        elseif kind=='kill' then min_gap=0.12
        else return false end
        if now<(MSTATE.cd_hit_sfx or 0) then return false end
        local key,scale
        if kind=='kill' then key,scale='sfx_kill_confirm',0.85
        elseif kind=='head' then key,scale='sfx_headshot',0.75
        elseif kind=='weakspot' then key,scale='sfx_weakspot',0.60
        else key,scale='sfx_tick',0.38 end
        local api=ensure_audio(now)
        if not api then return false end
        local ls=layer_state.sfx
        if not (ready_map.sfx or (ls and ls.configured)) then return false end
        local src=DATA_BY_LAYER.sfx and DATA_BY_LAYER.sfx.sounds and DATA_BY_LAYER.sfx.sounds[key]
        if not src then return false end
        local id=NS_SFX .. ':' .. key
        local okr,rdy,why=pcall(api.ready,NS_SFX,key)
        if okr and not rdy then
            if uploaded_map[id] and type(why)=='string'
                and (why:find('restart',1,true) or why:find('upload',1,true)) then
                uploaded_map[id]=nil
                if ls and (ls.done or 0)>0 then ls.done=ls.done-1 end
                ready_map.sfx=false
            end
            if not uploaded_map[id] then
                prioritize_clip('sfx',NS_SFX,key)
            end
            return false
        end
        local okp,res,why2=pcall(api.play,NS_SFX,key,{role='sfx',volume=vol_for('sfx',scale)})
        if okp and res then
            MSTATE.cd_hit_sfx=now+min_gap
            return true
        end
        -- Play failure (pcall error / false / no_free_voice): longer backoff, quiet counter.
        MSTATE.cd_hit_sfx=now+0.22
        MSTATE.sfx_refused=(MSTATE.sfx_refused or 0)+1
        return false
    end

    function Cue.on_pulse_scan(hostile_count,now)
        now=tonumber(now) or clock
        if now<(MSTATE.cd_pulse or 0) then return false end
        MSTATE.cd_pulse=now+25
        local steps={step_item('sfx_pulse_scan',0.12)}
        if (tonumber(hostile_count) or 0)>0 then
            steps[#steps+1]=step_item('vx_hostiles',0.0)
        else
            steps[#steps+1]=step_item('vx_scan',0.0)
        end
        return enqueue(2,steps,now)
    end

    function Cue.on_friendly_fire(_,now)
        -- HOTFIX 2.8.0 (Bug 2): Disabled due to false positives in upstream kill_attributed
        -- (outer check not restricted to local_killer and victim.peer is absent, so same_peer is always false).
        -- Voice clips and subtitles are kept intact. Re-enable only after Hub provides reliable
        -- victim.peer / local team-kill attribution verified in live multiplayer.
        do return end
        now=tonumber(now) or clock
        if now<MSTATE.cd_tk then return end
        MSTATE.cd_tk=now+12
        local tk=shuffle_pick('tk',{'vx_tk_kill','vx_tk_rogue'}) or 'vx_tk_kill'
        enqueue(0,{step_item('sfx_glitch',0.10),step_item(tk,0.0)},now)
    end

    function Cue.on_zone_damaged(e,now)
        now=tonumber(now) or clock
        if type(e)~='table' or now<MSTATE.cd_weak then return end
        if rng_fn()>=easter_chance(0.20) then return end
        local destroyed=false
        if type(e.zones)=='table' then
            for i=1,#e.zones do
                local z=e.zones[i]
                if type(z)=='table' and z.destroyed==true then destroyed=true; break end
            end
        end
        local key=destroyed and 'vx_weak_dst' or shuffle_pick('weak_hit',{'vx_weak_det','vx_armor_vuln'})
        if key then
            MSTATE.cd_weak=now+35
            enqueue(2,{step_item(key,0.0)},now)
        end
    end

    function Cue.on_stratagem_called(e,catalog,now,in_jammer)
        if type(e)~='table' or not e.local_player then return end
        now=tonumber(now) or clock
        reset_idle(now,MSTATE.idle_pos)
        if in_jammer then
            Cue.on_jammed_call(now)
            return
        end
        local nm_raw=tostring(e.name or '')
        local t=tonumber(e.stratagem)
        local entry=type(catalog)=='table' and ((t and catalog[t]) or (t and catalog[tostring(t)])) or nil
        if nm_raw=='' and type(entry)=='table' then nm_raw=tostring(entry.name or '') end
        local nm=nm_raw:lower():gsub('[^a-z0-9]','')

        local is_supply=nm:find('resupply',1,true) or nm:find('ammorack',1,true)
        if not is_supply and type(entry)=='table' and type(entry.code)=='table' then
            local seq={}
            for i=1,#entry.code do
                seq[i]=tostring(entry.code[i]):sub(1,1):lower()
            end
            if table.concat(seq)=='sswd' then
                is_supply=true
            elseif #entry.code==4
                and entry.code[1]=='down' and entry.code[2]=='down'
                and entry.code[3]=='up' and entry.code[4]=='right' then
                is_supply=true
            end
        end
        if is_supply then
            if now<MSTATE.cd_supply then return end
            MSTATE.cd_supply=now+15
            local sk=shuffle_pick('supply',{'vo_supply_in','vx_sup_stat'}) or 'vo_supply_in'
            enqueue(2,{step_item(sk,0.0)},now)
            return
        end

        if now<MSTATE.cd_strat_quip then return end
        local quip=nil
        if nm:find('hellbomb',1,true) or nm:find('nuke',1,true) then
            if rng_fn()<easter_chance(0.35) then quip='vx_self_destr' end
        elseif nm:find('napalm',1,true) or nm:find('flame',1,true) or nm:find('incendiary',1,true) then
            if rng_fn()<easter_chance(0.30) then quip=shuffle_pick('fire_strat',{'ex_q_burn','ex_r_burn','vx_napalm'}) end
        elseif nm:find('ems',1,true) or nm:find('emp',1,true) or nm:find('tesla',1,true) or nm:find('arc',1,true) then
            if rng_fn()<easter_chance(0.25) then quip=shuffle_pick('elec_strat',{'vx_haz_emp','vx_haz_elec'}) end
        elseif nm:find('500kg',1,true) or nm:find('380mm',1,true) or nm:find('120mm',1,true)
            or nm:find('laser',1,true) or nm:find('railcannon',1,true) or nm:find('barrage',1,true)
            or nm:find('airburst',1,true) or nm:find('airstrike',1,true) or nm:find('cluster',1,true) then
            if rng_fn()<easter_chance(0.30) then quip=shuffle_pick('heavy_strat',{'ex_q_overkill','vx_heavy_mun'}) end
        elseif nm:find('grenade',1,true) or nm:find('autocannon',1,true) or nm:find('rocket',1,true)
            or nm:find('recoilless',1,true) or nm:find('spear',1,true) or nm:find('quasar',1,true)
            or nm:find('commando',1,true) or nm:find('launcher',1,true) or nm:find('eat17',1,true) then
            if rng_fn()<easter_chance(0.28) then quip=shuffle_pick('support_strat',{'ex_r_gl','ex_q_2hands','ex_r_proto'}) end
        end
        if quip then
            MSTATE.cd_strat_quip=now+25
            enqueue(2,{step_item(quip,0.0)},now)
        end
    end

    local CLEAR_POOL={
        'rx_d_clear1','rx_d_clear2','rx_d_cpok','rx_k_down1','rx_k_down2',
        'rx_k_good1','rx_k_good2','rx_m_ks_ok1','rx_m_ks_ok2','rx_m_stab_1',
        'rx_m_stab_2','ex_k_good','vo_manny_worked','m_kill_01','m_kill_02',
        'm_kill_03','m_clear_01','vx_launch_done','vx_lnch_off',
    }

    function Cue.on_bughole_destroyed(_,now)
        now=tonumber(now) or clock
        if now<MSTATE.cd_clear then return end
        if rng_fn()<chatter_chance(0.30) then
            local key=shuffle_pick('clear_pool',CLEAR_POOL)
            if key then
                MSTATE.cd_clear=now+25
                MSTATE.cd_manny=now+20
                enqueue(2,{step_item(key,0.0)},now)
            end
        end
    end

    function Cue.on_heavy_kill(_,now)
        now=tonumber(now) or clock
        if now<MSTATE.cd_clear then return end
        if rng_fn()<chatter_chance(0.35) then
            local key=shuffle_pick('clear_pool',CLEAR_POOL)
            if key then
                MSTATE.cd_clear=now+25
                MSTATE.cd_manny=now+20
                enqueue(2,{step_item(key,0.0)},now)
            end
        end
    end

    function Cue.update(st)
        if type(st)~='table' then return end
        local now=tonumber(st.now) or clock
        clock=now
        in_mission_live=(st.in_mission==true and st.landed==true)
        if not any_wanted() then
            if owner then Cue.release() end
            return
        end

        Cue.tick_queue(now)

        if st.in_mission and st.landed and st.avatar then
            if not MSTATE.mission_t0 then MSTATE.mission_t0=now end
            if not MSTATE.auth_done then
                MSTATE.auth_done=true
                MSTATE.need_auth=false
                local auth_steps={step_item('sfx_tx_start',0.10),step_item('vo_auth',0.10),step_item('sfx_tx_end',0.0)}
                if (want_layer('manny') or want_layer('radio_ext')) and rng_fn()<chatter_chance(0.18) then
                    local mk=shuffle_pick('m_open',{'m_thanks_01','vo_manny_thanks'})
                    if mk then
                        MSTATE.cd_manny=now+5
                        auth_steps[#auth_steps].gap=0.22
                        push_opt_step(auth_steps,mk,0.0)
                    end
                end
                enqueue(1,auth_steps,now)
            end
            handle_zone_events(st.zone_events,now)
            handle_health(st,now)
            handle_squad(st,now)
            handle_marks(st,now)
            handle_weapon_swap(st,now)
            handle_idle(st,now)
        end

        local pt=st.place
        if pt and CFG.immersive and CFG.landmarks and pt.start~=MSTATE.last_place_start then
            local age=now-pt.start
            if age>=0.09 then
                MSTATE.last_place_start=pt.start
                if age<=0.35 and now>=MSTATE.cd_place and not place_seen(pt) then
                    local prio,cd,steps=build_place_steps(pt.kind)
                    if steps then
                        if CORE_NEAR_KINDS[pt.kind] and now>=MSTATE.cd_manny and rng_fn()<chatter_chance(0.28) then
                            local mk=shuffle_pick('m_near',{'m_near_01','m_near_02','m_near_03','rx_k_near','rx_m_pos','rx_m_hurry_1','rx_m_hurry_2'})
                            if mk then
                                MSTATE.cd_manny=now+24
                                steps[#steps].gap=0.20
                                push_opt_step(steps,mk,0.0)
                            end
                        end
                        mark_place_seen(pt)
                        MSTATE.cd_place=now+cd
                        enqueue(prio,steps,now)
                    end
                end
            end
        end
    end

    function Cue.caption(now)
        if CFG.comms_subtitles==false or not caption_state then return nil end
        now=tonumber(now) or clock
        local alpha=1
        if caption_state.active then
            local age=math.max(0,now-(caption_state.start_t or now))
            alpha=math.min(1,age/0.09)
        else
            local fade_age=now-(caption_state.end_t or now)
            if fade_age>=0.25 then
                caption_state=nil
                return nil
            end
            alpha=math.max(0,1-fade_age/0.25)
        end
        return {
            key=caption_state.key,
            speaker=caption_state.speaker,
            en=caption_state.en,
            zh=caption_state.zh,
            active=caption_state.active,
            alpha=alpha,
            t=now-(caption_state.start_t or now),
        }
    end

    function Cue.jam_denied_active(now)
        now=tonumber(now) or clock
        return now<jam_denied_until
    end

    -- Main module hook: explicit mission-phase control for upload/prewarm gating.
    -- active=false stops new config/enqueue/upload without releasing live buffers.
    -- active=true,landed=true starts sfx immediately and voice layers after 10s.
    function Cue.set_mission_active(active,landed,now)
        local act=active and true or false
        local lnd=act and landed and true or false
        local was_explicit=mission_mode_explicit
        local prev_active,prev_landed=mission_active,mission_landed
        mission_mode_explicit=true
        mission_active=act
        mission_landed=lnd
        if not act then
            mission_landed=false
            land_time=nil
            land_pending=false
            return true
        end
        if lnd and not (was_explicit and prev_active and prev_landed) then
            local t=tonumber(now)
            if t then
                land_time=t
                land_pending=false
            else
                land_time=nil
                land_pending=true
            end
        elseif not lnd then
            land_time=nil
            land_pending=false
        end
        return true
    end

    function Cue.upload_stats()
        return {
            queued=upload_queued_n,
            uploaded=upload_uploaded_n,
            failed=upload_failed_n,
            sfx_refused=MSTATE.sfx_refused or 0,
            pending=#upload_q,
        }
    end

    function Cue.debug_state()
        return {
            owner=owner~=nil,
            sfx_ready=ready_map.sfx,
            vo_ready=ready_map.vo,
            manny_ready=ready_map.manny,
            vo_ext_ready=ready_map.vo_ext,
            radio_ext_ready=ready_map.radio_ext,
            easter_ready=ready_map.easter,
            cur=cur,
            pending=pending,
            mission=MSTATE,
            bags=MSTATE.bags,
            ns_sfx=NS_SFX,
            ns_vo=NS_VO,
            ns_manny=NS_MANNY,
            ns_vo_ext=NS_VO_EXT,
            ns_radio_ext=NS_RADIO_EXT,
            ns_easter=NS_EASTER,
            in_mission_live=in_mission_live,
            mission_active=mission_active,
            mission_landed=mission_landed,
            mission_mode_explicit=mission_mode_explicit,
            land_time=land_time,
            upload_pending=#upload_q,
            upload_stats=Cue.upload_stats(),
        }
    end
end
