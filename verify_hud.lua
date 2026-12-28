local load_hud, image_known, font_profile = ...
font_profile = font_profile or 'borda'
local screen = { w = 1920, h = 1080, pixel_w = 1920, pixel_h = 1080 }
local created, fail_layer = {}
MDL3 = { gui = { api = 1 } }

local function item(cv, kind, x, y, width, height, color, name, opts)
    assert(cv.pending, 'drawing outside begin/finish')
    assert(x == x and y == y and math.abs(x) < 12000 and math.abs(y) < 12000, kind)
    if width then assert(width > 0 and height > 0 and width < 12000 and height < 12000, kind) end
    if type(color) == 'table' then
        for i = 1, #color do assert(color[i] >= 0 and color[i] <= 255, kind .. ': bad color') end
    end
    cv.pending[#cv.pending + 1] = { kind = kind, x = x, y = y, w = width, h = height,
        color = color, name = name, opts = opts }
end

function MDL3.gui.canvas(opts)
    assert(opts.units == 'reference')
    if opts.layer == fail_layer then error('canvas unavailable') end
    local c = { layer = opts.layer, commits = 0, draws = {} }
    function c:screen() return screen end
    function c:begin() assert(not self.dead and not self.pending); self.pending = {} end
    function c:finish()
        assert(self.pending and #self.pending <= 4000)
        self.draws, self.pending = self.pending, nil
        self.commits = self.commits + 1
    end
    function c:clear() self.draws = {} end
    function c:destroy() self.dead, self.draws, self.pending = true, {}, nil end
    function c:status() return { font = true, missing_image = {} } end
    function c:measure(value, size) return #value * size * 0.54 end
    function c:rect(x, y, width, height, color) item(self, 'rect', x, y, width, height, color) end
    function c:frame(x, y, width, height, thickness, color)
        assert(thickness > 0)
        item(self, 'frame', x, y, width, height, color, nil, thickness)
    end
    function c:line(x, y, x2, y2, thickness, color)
        assert(x2 == x2 and y2 == y2 and thickness > 0)
        item(self, 'line', x, y, nil, nil, color, nil, { x2, y2, thickness })
    end
    function c:circle(x, y, radius, color, options)
        item(self, 'circle', x, y, radius, radius, color, nil, options)
    end
    function c:triangle(x, y, x2, y2, x3, y3, color)
        item(self, 'triangle', x, y, nil, nil, color, nil, { x2, y2, x3, y3 })
    end
    function c:image(name, x, y, width, height, options)
        assert(image_known(name), 'missing_image ' .. tostring(name))
        item(self, 'image', x, y, width, height, options and options.color, name)
    end
    function c:text(value, x, y, options)
        item(self, 'text', x, y, nil, nil, options and options.color, value, options)
    end
    created[#created + 1] = c
    return c
end

local persisted = { 'version=1', 'offset_x=12', 'ret=2', 'ammo_size=42' }
local log_opens, log_writes = 0, 0
os.getenv = function(key) if key == 'APPDATA' or key == 'PROGRAMDATA' then return 'mock' end end
io.open = function(path, mode)
    if path == 'mock\\MDL\\Helldivers2\\Logs\\division_hud.log' then
        assert(mode == 'a')
        log_opens = log_opens + 1
        return {write = function(_, line) assert(type(line) == 'string'); log_writes = log_writes + 1 end,
            close = function() end}
    end
    assert(path == 'mock\\Arrowhead\\Helldivers2\\DivisionHUD_settings.txt')
    if mode == 'r' then
        return { lines = function()
            local i = 0
            return function() i = i + 1; return persisted[i] end
        end, close = function() end }
    end
    assert(mode == 'w')
    persisted = {}
    return { write = function(_, line)
        persisted[#persisted + 1] = line:gsub('\n$', '')
    end, close = function() end }
end

local specs, values, callbacks
local function options()
    specs, values, callbacks = {}, {}, {}
    ModOptionsMenu = {
        register_option = function(id, spec)
            assert(not specs[id] and spec.label)
            specs[id] = spec
            values[id] = spec.default
            return true
        end,
        get = function(id) return values[id] end,
        set = function(id, value) values[id] = value end,
        on_change = function(id, callback) assert(specs[id]); callbacks[id] = callback end,
    }
end

options()
local hud = load_hud()
assert(hud.mod.version == '2.8.10' and hud.mod.name == 'DIVIhud')
assert(hud.register())
local C, R = hud.cfg, hud.renderer
assert(C.ui_lang == (font_profile == 'ofl' and 'en' or 'bi'), 'unexpected default ui_lang: ' .. tostring(C.ui_lang))
if font_profile == 'ofl' then
    for sid, sp in pairs(specs) do
        local function check_ascii(txt, what)
            if type(txt) == 'string' then
                assert(not txt:find('[\228-\233][\128-\191][\128-\191]'), 'CJK leaked in public option ' .. sid .. ' ' .. what .. ': ' .. txt)
            end
        end
        check_ascii(sp.label, 'label')
        check_ascii(sp.description, 'description')
        if type(sp.choices) == 'table' then
            for _, ch in ipairs(sp.choices) do check_ascii(ch, 'choice') end
        end
    end
end
callbacks['division_hud.ui_lang'](2) -- run baseline regression suite in 'bi' mode
assert(C.hud_off_x == 12 and C.ret.enabled == false and C.ammo.big_size == 42)
assert(C.waist_motion and C.waist_strength == 1.0)
assert(specs['division_hud.waist_motion'].type == 'choice')
assert(specs['division_hud.waist_strength'].type == 'slider')
assert(C.immersive and C.landmarks and C.signal_loss and not C.reduce_motion)
assert(C.voice_mode == 'td2' and C.voice_volume == 40 and C.cue_volume == 30)
assert(C.manny_easter and C.manny_chatter == 'normal' and C.jammer_alert)
assert(C.comms_subtitles and C.hitmarker and C.warn_badge)
assert(specs['division_hud.comms_subtitles'].type == 'choice')
assert(specs['division_hud.hitmarker'].type == 'choice')
assert(specs['division_hud.warn_badge'].type == 'choice')
assert(not specs['division_hud.holo_glass'])
assert(specs['division_hud.voice_mode'].type == 'choice')
assert(specs['division_hud.voice_volume'].type == 'slider')
assert(specs['division_hud.manny_easter'].type == 'choice')
assert(specs['division_hud.manny_chatter'].type == 'choice')
assert(specs['division_hud.jammer_alert'].type == 'choice')
callbacks['division_hud.comms_subtitles'](2)
callbacks['division_hud.hitmarker'](2)
callbacks['division_hud.warn_badge'](2)
callbacks['division_hud.voice_mode'](2)
callbacks['division_hud.voice_volume'](55)
callbacks['division_hud.cue_volume'](25)
callbacks['division_hud.manny_easter'](2)
callbacks['division_hud.manny_chatter'](3)
callbacks['division_hud.jammer_alert'](2)
callbacks['division_hud.landmark_range'](31)
callbacks['division_hud.reduce_motion'](1)
callbacks['division_hud.waist_motion'](2)
callbacks['division_hud.waist_strength'](1.1)
callbacks['division_hud.offset_x'](-31)
callbacks['division_hud.ret'](1)
local saved = table.concat(persisted, '\n')
assert(saved:find('waist_motion=2', 1, true) and saved:find('waist_strength=1.1', 1, true))
assert(saved:find('offset_x=-31', 1, true) and saved:find('ret=1', 1, true))
assert(saved:find('ammo_size=42', 1, true))

options()
hud = load_hud()
assert(hud.register())
C, R = hud.cfg, hud.renderer
assert(C.hud_off_x == -31 and C.ret.enabled and C.ammo.big_size == 42)
assert(not C.waist_motion and C.waist_strength == 1.1)
assert(C.landmark_range==31 and C.reduce_motion)
assert(C.voice_mode == 'sfx' and C.voice_volume == 55 and C.cue_volume == 25)
assert(not C.manny_easter and C.manny_chatter == 'high' and not C.jammer_alert)
assert(not C.comms_subtitles and not C.hitmarker and not C.warn_badge)
callbacks['division_hud.comms_subtitles'](1)
callbacks['division_hud.hitmarker'](1)
callbacks['division_hud.warn_badge'](1)
callbacks['division_hud.voice_mode'](3)
callbacks['division_hud.voice_volume'](40)
callbacks['division_hud.cue_volume'](30)
callbacks['division_hud.manny_easter'](1)
callbacks['division_hud.manny_chatter'](2)
callbacks['division_hud.jammer_alert'](1)
callbacks['division_hud.reduce_motion'](2)
callbacks['division_hud.landmark_range'](38)
assert(tonumber(values['division_hud.waist_strength']) == 1.1)
local find_icon = hud.lookup
local function code(keys)
    local dirs = { w = 'up', a = 'left', s = 'down', d = 'right' }
    local steps = {}
    for direction in keys:gmatch('.') do steps[#steps + 1] = dirs[direction] end
    return steps
end
local s69, s124 = 's69', 's124'
assert(find_icon({type = 401, name = 'TurretMachinegun'}) == s69)
assert(find_icon({type = 401, name = 'TurretMachinegunGPMG'}) == s124)
assert(find_icon({type = 69}) == s69 and find_icon({type = 124}) == s124)
assert(find_icon({type = 50}) == 's36') -- the old s50 tile is transparent
assert(find_icon({type = 401, name = 'FafMissileLauncherHelghast'}) == 's100')
assert(find_icon({type = 401, name = 'orbital_precision_strike'}) == 's86')
assert(find_icon({type = 151}) == 's15') -- EAT falls back to the EAT artwork
assert(find_icon({type = 401, name = 'LATOneshot'}, {[401] = {code = code('sswad')}}) == 's151')
assert(find_icon({type = 401, name = 'OrbitalShot'}) == 'sg_orbital_airburst_strike')
assert(find_icon({type = 401, name = 'OrbitalShell'}, {[401] = {code = code('dswwass')}}) == 's128')
assert(find_icon({type = 401, name = 'OrbitalShell', id = 91},
    {[401] = {id = 92, code = code('dswwass')}}) == 's86')
assert(find_icon({type = 69, name = 'NewUnmappedStratagem'}) == nil)
local fallback_count = 0
for i = 1, 153 do
    local ref = find_icon({type = i})
    if ref then
        assert(image_known('mods/local/division_hud/img/' .. ref))
        fallback_count = fallback_count + 1
    end
end
assert(fallback_count == 150)
for _, retired in ipairs({87, 98, 111}) do assert(find_icon({type = retired}) == nil) end

local calls = 0
local local_rows = {
    {type = 160, name = 'ReinforcementBeacon', uses = 15, loadout = false},
    {type = 161, name = 'SOSBeacon', loadout = false},
    {type = 162, name = 'UploadDiscovery', loadout = false},
    {type = 127, name = 'TurretMachinegunGPMG', loadout = true, call_in_base = 3.5},
    {type = 149, name = 'TurretMachinegun', loadout = true},
    {type = 131, name = 'FafMissileLauncherHelghast', loadout = true},
    {type = 170, name = 'FutureCurrentName', loadout = true, cooldown_left = 286},
}
HD2Data = {
    stratagem_catalog = function()
        calls = calls + 1
        if calls < 2 then return nil end
        return {
            [127] = {code = code('swddw')},
            [149] = {code = code('swda')},
            [131] = {code = code('sswsd')},
            ['170'] = {name = 'FutureCurrentName', code = code('ddd')},
        }
    end,
    stratagems = function() return {
        {is_local = true, stratagems = local_rows},
        {is_local = false, peer = 'buddy', slot = 1, stratagems = {local_rows[4]}},
    } end,
}
local S = hud.state
S.now, S.incoming = 3, {}
hud.refresh_stratagems()
assert(calls == 1 and #S.stratagems == 4 and S.reinforce == 15)
assert(S.stratagems[1].icon == s124 and S.stratagems[2].icon == s69)
assert(S.stratagems[3].icon == 's100')
assert(S.stratagems[4].icon == false and S.stratagems[4].cooldown_left == 286)
assert(S.squad_strats.buddy[1].icon == s124 and S.squad_strats.buddy[1].type == 127)
-- Bug 1 regression (2.8.0): CarryableBombSting (Stone Burner) must NOT map to portable hellbomb (s123)
assert(hud.lookup({ name = 'carryablebombsting' }) ~= 's123', 'stone_burner must be separated from s123')
assert(hud.lookup({ name = 'CarryableBombSting' }) == 's14', 'stone_burner temp fallback expected s14')
assert(hud.lookup({ name = 'hellbombbackpack' }) == 's123', 'portable hellbomb must remain s123')
assert(hud.lookup({ name = 'piercer_rifle_sting' }) == 's144', 'piercer_rifle_sting baseline pending live dump for shield breaker')
S.now = 3.5
hud.refresh_stratagems()
assert(calls == 1)
S.now = 4.1
hud.refresh_stratagems()
assert(calls == 2 and S.stratagems[3].icon == 's100')
assert(S.stratagems[4].icon == 'sg_orbital_airburst_strike' and S.stratagems[4].type == 170)
hud.stratagem_called({stratagem = 127, local_player = true})
assert(math.abs(S.incoming[127] - 7.6) < 0.001) -- HUD still keys call-in time by the live type.
HD2Data = nil
do
    assert(not C.debug_log and not C.probe_turrets)
    local before, before_w = log_opens, log_writes
    for i = 1, 200 do
        hud.log('dbg aim: sample')
        hud.tp_damage({ attacker_name = 'turret', damage = i, name = 'target' })
    end
    assert(log_opens == before, 'debug output opened the log with default settings')
    hud.log('critical test', true)
    assert(log_opens == before + 1 and log_writes == before_w + 1)
    C.debug_log = true
    hud.log('debug test')
    assert(log_opens == before + 2 and log_writes == before_w + 2)
    C.debug_log = false

    local S, M = hud.state, hud.mod
    S.in_mission, S.landed = true, false
    C.squad.enabled, C.boosters.enabled, C.latency.enabled = true, true, true
    local session, host, in_session = 'current', 'me', true
    local peers, owned, owners = {'me', 'one'}, {me = 11, one = 12}, {[11] = 'me', [12] = 'one'}
    local native_reads, bad_reads, pings, player_calls = 0, 0, {}, 0
    local fail_players, fail_owner, fail_peers, fail_ping = false, false, false, false
    local hub = {
        players = function(detail)
            assert(detail)
            player_calls = player_calls + 1
            if fail_players then error('players unavailable') end
            return {false, {peer='me', is_local=true, slot=0}, {peer='one', slot=1, health=90},
                {peer='two', slot=2, health=100}, {peer='stale', slot=3, health=90}}
        end,
    }
    local function guard(value)
        if value ~= session or not in_session then bad_reads = bad_reads + 1; error('old session') end
    end
    stingray = {
        Network = {
            game_session = function() return session end,
            peer_id = function() return 'me' end,
            ping = function(key)
                pings[#pings + 1] = key
                if key ~= host and host ~= 'me' then bad_reads = bad_reads + 1 end
                if fail_ping then error('ping unavailable') end
                return 0.043
            end,
        },
        GameSession = {
            in_session = function(value) return value == session and in_session end,
            peers = function(value) guard(value); if fail_peers then error('peers unavailable') end; return peers end,
            game_session_host = function(value) guard(value); return host end,
            objects_owned_by = function(value, key)
                guard(value)
                local id = owned[key]
                return id and {id} or {}
            end,
            game_object_exists = function(value, id) guard(value); return owners[id] ~= nil end,
            game_object_is_type = function(value, id, kind)
                guard(value)
                if not owners[id] then bad_reads = bad_reads + 1 end
                return owners[id] ~= nil and kind == 'un6y1d'
            end,
            game_object_owner = function(value, id)
                guard(value)
                if not owners[id] then bad_reads = bad_reads + 1 end
                if fail_owner then error('owner unavailable') end
                return owners[id]
            end,
            game_object_field = function(value, id, field)
                guard(value)
                native_reads = native_reads + 1
                if fail_owner or not owners[id] then bad_reads = bad_reads + 1 end
                return field == 'booster' and 4 or 1
            end,
        },
    }

    local function refresh(t)
        S.now = t
        M.refresh_multiplayer(hub)
        assert(bad_reads == 0)
    end

    refresh(20)
    assert(player_calls == 0 and not S.latency and not S.boosters)
    S.landed = true
    refresh(20.1)
    assert(player_calls == 0 and not S.latency and native_reads == 0)
    refresh(20.7)
    assert(#S.players == 2 and #S.boosters == 1 and S.latency.local_host)
    assert(S.latency.rows[1].ms == 43 and pings[#pings] == 'one')
    refresh(21.3)
    assert(#S.boosters == 2)
    fail_players = true
    refresh(21.65)
    assert(S.players == nil)
    fail_players = false
    refresh(22.00)
    assert(#S.players == 2)

    -- Same handle, new host and membership. Old native objects are invalid now.
    host, peers, owned, owners = 'two', {'me', 'two'}, {me = 21, two = 22}, {[21] = 'me', [22] = 'two'}
    local reads, requests = native_reads, #pings
    refresh(22.6)
    assert(S.players == nil and S.boosters == nil and S.latency == nil)
    assert(native_reads == reads and #pings == requests)
    refresh(23.2)
    assert(#S.players == 2 and S.players[2].peer == 'two')
    assert(not S.latency.local_host and #S.latency.rows == 1 and pings[#pings] == 'two')
    fail_owner = true
    reads = native_reads
    refresh(23.8)
    assert(#S.boosters == 0 and native_reads == reads)
    fail_owner = false
    fail_peers = true
    refresh(24.4)
    assert(S.players == nil and S.latency == nil and S.boosters == nil)
    fail_peers, in_session = false, false
    refresh(25.0)
    assert(S.team_scope == nil and native_reads == reads)
    in_session = true
    session = 'new'
    refresh(25.6)
    assert(S.team_ready == false)
    refresh(26.2)
    assert(S.team_ready and S.team_scope.session == 'new')
    host = 'me'
    reads, requests = native_reads, #pings
    refresh(26.8)
    assert(not S.latency and not S.boosters and native_reads == reads and #pings == requests)
    fail_ping = true
    refresh(27.4)
    assert(S.latency.local_host and #S.latency.rows == 1 and S.latency.rows[1].ms == nil)
    S.landed = false
    refresh(27.5)
    assert(S.players == nil and S.boosters == nil and S.latency == nil)
    stingray = nil
    S.landed = true
    refresh(27.4)
    assert(type(S.players) == 'table' and not S.latency and not S.boosters)
    M.reset_multiplayer()
    S.in_mission, S.landed = false, false
end

C.scale = 0.744
C.hud_off_x = 0
C.follow.k = 0
C.ammo.big_size = 38
C.latency.enabled = false
C.squad.enabled = false
C.boosters.enabled = false

local state = {
    now = 8, avatar = 1, weapon = 12,
    rounds = 31, capacity = 32, mags = 6, mags_max = 8, mode = 'mag',
    health = 1, health_hp = 100, health_max = 100, grenades = 3, stims = 2,
    cross_x = 960, cross_y = 540, ret_kind = 'amr', ret_on = true, ret_x = 960, ret_y = 540,
    stratagems = {
        { type = 69, ready = true },
        { type = 124, ready = false, cooldown_left = 23.7, cooldown_base = 60 },
        { type = 86, ready = true },
        { type = 17, ready = false, cooldown_left = 73, cooldown_base = 120 },
    },
    incoming = { [86] = 12.3 },
    enemies = { { key = 2, name = '测试敌人', sx = 1030, sy = 557, hp = 760, max = 1100, frac = 760 / 1100 } },
    damage = { { t = '144', x = 993, y = 535, c = { 255, 150, 90 }, a = 230 } },
    position = { x = 100, y = 120, z = 12 }, forward = { x = 1, y = 0, z = 0 },
}
local function render(now)
    state.now = now
    assert(R.begin({}) == screen.w)
    R.hud(state)
    R.finish()
    assert(not R.failed, 'renderer failed')
    return R.canvas, R.canvas_waist, R.canvas_target, R.canvas_top
end

local function find(cv, kind, name)
    for _, d in ipairs(cv.draws) do
        if d.kind == kind and (not name or (d.name and d.name:sub(-#name) == name)) then return d end
    end
end

local function red_orange(draw)
    local c = draw and draw.color
    return c and c[1] >= 210 and c[2] < 140 and c[3] < 85
end

local base, labels, target, top = render(8)
render(8.20)
assert(base.layer == 96 and labels.layer == 97 and target.layer == 98 and top.layer == 99)
assert(find(base, 'rect') and find(base, 'image', '/icon_grenade') and find(base, 'image', '/icon_stim'))
assert(find(base, 'image', '/s69') and find(base, 'image', '/s124'))
assert(not find(base, 'text') and not find(base, 'image', '/glyph_051'))
assert(find(labels, 'image', '/glyph_051') and find(labels, 'image', '/glyph_120'))
assert(find(target, 'rect') and not find(target, 'text') and not find(target, 'image'))
assert(find(top, 'text', '测试敌人') and find(top, 'image', '/glyph_055'))
local commits = base.commits
local start_x = R.LAY.x
state.rounds = 30
render(8.215)
assert(base.commits == commits and find(labels, 'image', '/glyph_048'))

state.rounds, state.health, state.health_hp = 2, 0.24, 24
render(8.25)
assert(R.waist_health.trail > 0.95)
local white_trail = false
local orange_tile = false
for _, d in ipairs(base.draws) do
    local c = d.color
    if d.kind == 'rect' and d.w > 4 and d.y == R.LAY.health_y and c and c[1] == 255 and c[2] == 255 and c[3] == 255 and c[4] >= 220 then
        white_trail = true
    end
    if d.kind == 'rect' and d.w >= R.LAY.ammo_w - 6 and c and c[1] == 242 and c[2] == 142 and c[3] == 23 then
        orange_tile = true
    end
end
assert(white_trail, 'white damage trail missing')
assert(orange_tile, 'low ammo solid TD2 orange tile missing')
render(8.70)
assert(R.waist_health.trail < 0.95 and R.waist_health.trail >= state.health)
state.health = 0.88
render(9.00)
assert(R.waist_health.trail >= state.health)

state.ammo_type = 'heat'
state.heat = { frac = 0.73, sinks = 3, locked = false }
state.wm_mode, state.wm_ammo, state.wm_zero = '连发', '穿甲', '50m'
render(9.06)
assert(find(labels, 'image', '/glyph_176') and find(labels, 'text', '连发'))
state.heat.locked = true
render(9.12)
assert(find(labels, 'image', '/glyph_076') and not find(labels, 'image', '/glyph_176'))
C.wm_card = false
render(9.14)
assert(not find(labels, 'text', '连发'))

state.ammo_type, state.ammo_fed_kind = 'rounds', 'pack'
state.backpack_ammo, state.backpack_max = 118, 180
state.backpack = { count = 118, max = 180 }
render(9.20)
assert(find(labels, 'image', '/glyph_056') and R.LAY.pack)
state.ammo_fed_kind = 'spare'
render(9.26)
assert(find(labels, 'image', '/glyph_047'))
state.ammo_fed_kind = 'belt'
render(9.32)
assert(find(labels, 'image', '/glyph_049') and find(labels, 'image', '/glyph_056'))

C.swap_health_strat = true
render(9.38)
assert(R.LAY.strat_y < R.LAY.body_y)
C.strat.enabled = false
render(9.40)
assert(R.strat_shown == 0 and not find(base, 'image', '/s69'))
assert(find(base, 'image', '/icon_stim'))
C.strat.enabled, C.swap_health_strat = true, false
state.backpack = nil

C.waist_motion, C.waist_strength = true, 1.5
state.ammo_type, state.ammo_fed_kind = 'magazine', nil
for i = 1, 8 do
    state.rounds = 20 - i
    state.forward.x, state.forward.y = math.cos(i / 8), math.sin(i / 8)
    state.position.y = state.position.y - 0.25
    render(9.45 + i * 0.045)
end
assert(R.LAY.x ~= start_x or R.waist_motion.sample_y ~= 0, 'motion never moved')
assert(math.abs(R.LAY.x - start_x) <= 46)
C.waist_motion = false
render(9.84)
assert(R.LAY.x == start_x and R.waist_motion.sample_y == 0)
state.forward = nil
state.position = nil
state.avatar = 2
render(9.88)
assert(R.waist_health.avatar == 2)

screen = { w = 1440, h = 1080, pixel_w = 2880, pixel_h = 2160 }
C.hud_off_x, C.hud_off_y = 400, 400
render(9.92)
assert(R.LAY.x + R.LAY.total_w <= screen.w - 4 and R.LAY.bottom < screen.h)
R.clear()
for _, c in ipairs({ base, labels, target, top }) do assert(#c.draws == 0) end
R.reset()
for _, c in ipairs({ base, labels, target, top }) do assert(c.dead) end
fail_layer = 98
assert(R.begin({}) == nil and R.failed)
assert(created[#created].dead and created[#created - 1].dead)
fail_layer = nil
R.reset()

-- New presentation and world integration.
do
    screen={w=1920,h=1080,pixel_w=1920,pixel_h=1080}
    local world={}
    local objects,reads,visited={},0,0
    for i=1,129 do objects[i]={} end
    objects[1].id='019F988FA225DD1C'
    objects[2].id='19f988fa225dd1c'
    objects[129].id='206ac4aff536b8ff'
    local sr={
        Application={main_world=function() return world end},
        World={units=function(w) assert(w==world); reads=reads+1; return objects end},
        Unit={alive=function(u) visited=visited+1; return true end,
            debug_name=function(u) if u==objects[4] then error('gone') end
                return '#ID['..(u.id or '0')..']' end,
            world_position=function(u) return {x=u==objects[129] and 301 or 111,y=10,z=2} end},
        Vector3={to_elements=function(v) return v.x,v.y,v.z end},
    }
    local P=hud.places
    local p={position={x=101,y=10,z=2},health=0.72,avatar=3}
    local function step(t)
        p.now=t
        return P.tick(world,sr,p)
    end
    C.landmarks=false
    C.jammer_alert=false
    assert(not step(0) and reads==0)
    C.landmarks=true
    C.jammer_alert=true
    step(0); step(0.4); step(0.8); step(1.01)
    assert(visited==64)
    step(1.04); step(1.09)
    assert(visited==129 and #P.cache.sites==2)
    assert(not step(1.22) and not step(1.42))
    local cue=step(1.62)
    assert(cue and cue.name=='逃生舱')
    local old=state
    state={avatar=3,valid_hp=true,health=0.72,stims=2,rounds=21,capacity=30,place=cue,
        stratagems={{type=69,ready=false,uses=1,cooldown_left=1,cooldown_base=10}}}
    local _,_,_,layer=render(1.96)
    assert(find(layer,'text','逃生舱') and find(layer,'image','/mist_capsule'))
    assert(R.effects.trace and not R.effects.trace.exit)
    p.health=0.60
    assert(not step(1.97))
    p.health=1
    assert(not step(12) and not step(12.4))
    state.place,state.health=nil,0.60
    render(2)
    assert(R.effects.interference>0 and R.effects.band==1 and not R.effects.critical)
    assert(R.effects.trace.exit==2 and not find(R.canvas_top,'text','逃生舱'))
    assert(find(R.canvas,'image','/etch_break'))
    local rim=find(R.canvas,'image','/mist_edge')
    assert(rim and rim.w==screen.w and rim.h==screen.h and rim.color[4]>0)
    state.stratagems[1].ready=true
    render(2.05)
    assert(R.effects.slots[1].join==2.05, '2.6.1 ready flash fires independently even while low HP')
    state.health=0.30
    render(2.1)
    assert(R.effects.critical and R.effects.interference==1 and R.effects.band==2)
    assert(not R.effects.trace)
    assert(find(R.canvas,'image','/mist_edge').color[4]>rim.color[4])
    state.health=0.54
    render(2.2)
    assert(R.effects.heal and R.waist_health.trail==0.54)
    assert(R.effects.settle==2.2 and R.effects.edge>58)
    state.health=0.31
    render(2.26)
    assert(not R.effects.heal and R.waist_health.trail==0.54)
    assert(R.effects.low and not R.effects.critical)
    local b=render(2.27)
    C.reduce_motion=true
    render(2.28)
    assert(R.effects.interference==0 and #b.draws>0)
    local steady=R.effects.edge
    render(2.31)
    assert(steady==R.effects.edge)
    C.reduce_motion=false
    state.health=0.9
    local slot=state.stratagems[1]
    slot.uses=0
    render(2.32)
    assert(not R.effects.slots[1].ready and not R.effects.slots[1].join)
    slot.uses=1
    render(2.37)
    assert(R.effects.slots[1].join==2.37)
    slot.valid_ready=false
    render(2.43)
    assert(R.effects.slots[1].ready==nil)
    slot.valid_ready=true
    render(2.48)
    assert(not R.effects.slots[1].join)
    C.immersive=false
    render(2.52)
    assert(R.effects and find(R.canvas,'image','/icon_stim'))
    C.immersive=true
    state.health=1
    state.place={start=3,name='地震探测仪'}
    for i=0,94 do
        render(3+i/30)
        if i==22 then
            assert(find(R.canvas_top,'text','地震探测仪'))
        elseif i==91 then
            assert(not find(R.canvas_top,'text','地震探测仪'))
        end
    end
    assert(not R.effects.trace and not find(R.canvas_top,'image','/mist_probe'))
    state.place={start=6.15,name='移动雷达'}
    render(6.28)
    state.aiming=true
    render(6.33)
    assert(not R.effects.trace and not find(R.canvas_top,'image','/mist_radar'))
    state.aiming=false
    render(6.35)
    state.place,state.health=nil,0.60
    render(6.37)
    assert(R.effects.trace and R.effects.trace.exit==6.37)
    render(6.55)
    assert(not R.effects.trace)
    state.place,state.health={start=6.55,name='移动雷达'},1
    C.reduce_motion=true
    render(6.58)
    assert(find(R.canvas_top,'text','移动雷达') and not find(R.canvas_top,'image','/etch_sweep'))
    assert(not R.effects.trace)
    C.reduce_motion=false
    state.place=nil
    hud.mod.reset_mission_state()
    assert(P.cache==nil)
    local before=S.now
    S.now,S.player,S.in_mission,S.landed=22,{life='alive',position=p.position,health_frac=0.8},true,true
    S.ui_open,S.locked,S.frozen,S.hud_off,S.flow_bad,S.hub_down=false,false,false,false,false,false
    local played,uploaded,released={}, {}, {}
    local next_h=0
    local function mock_audio(api_ver)
        played,uploaded,released={}, {}, {}
        next_h=0
        MDL3.audio={
            api=api_ver,
            define_format=function(ns,fmt)
                return (ns=='mods/local/division_hud/sfx' or ns=='mods/local/division_hud/vo'
                    or ns=='mods/local/division_hud/manny' or ns=='mods/local/division_hud/vo_ext'
                    or ns=='mods/local/division_hud/radio_ext' or ns=='mods/local/division_hud/easter') and #fmt>0
            end,
            pool=function(ns,roles)
                if ns=='mods/local/division_hud/sfx' then return roles.sfx==4 end
                if ns=='mods/local/division_hud/vo' then return roles.vo==2 end
                if ns=='mods/local/division_hud/manny' then return roles.manny==1 end
                if ns=='mods/local/division_hud/vo_ext' then return roles.vo==2 end
                if ns=='mods/local/division_hud/radio_ext' then return roles.radio==1 end
                if ns=='mods/local/division_hud/easter' then return roles.easter==1 end
                return false
            end,
            upload=function(ns,key,data)
                uploaded[ns]=(uploaded[ns] or 0)+1
                return #data>0
            end,
            ready=function(ns,key) return true end,
            play=function(ns,key,opts)
                next_h=next_h+1
                played[#played+1]={ns=ns,key=key,role=opts.role,volume=opts.volume,h=next_h}
                return next_h
            end,
            info=function(h) return {state='playing'} end,
            halt=function(h) return true end,
            stop=function(ns,role) return true end,
            release=function(ns) released[ns]=(released[ns] or 0)+1 end,
        }
    end
    callbacks['division_hud.cue_volume'](0)
    callbacks['division_hud.voice_volume'](0)
    mock_audio(2)
    stingray=sr
    S.player.life,S.player.health_frac,S.player.entity='alive',0.8,789
    S.aiming,S.heat=false,nil
    for i=0,20 do
        S.now=22+i*0.1
        if i==5 then
            assert(C.cue_volume==0 and C.voice_volume==0 and next(uploaded)==nil)
            callbacks['division_hud.cue_volume'](30)
            callbacks['division_hud.voice_mode'](2) -- sfx only
        end
        hud.draw()
    end
    assert(find(R.canvas_top,'image','/mist_capsule'),'site icon must appear before label')
    assert(not find(R.canvas_top,'text','逃生舱'),'label visible before acquisition')
    S.now=P.cache.active.start+0.40
    hud.draw()
    assert(find(R.canvas_top,'text','逃生舱'),'full game draw has no landmark label')
    assert(uploaded['mods/local/division_hud/sfx']==13 and uploaded['mods/local/division_hud/vo']==nil)
    assert(#played>=1 and played[1].ns=='mods/local/division_hud/sfx')
    callbacks['division_hud.voice_mode'](1) -- off -> release both
    assert((released['mods/local/division_hud/sfx'] or 0)>=1)
    callbacks['division_hud.voice_mode'](3)
    callbacks['division_hud.voice_volume'](40)
    callbacks['division_hud.cue_volume'](30)
    MDL3.audio=nil
    S.now,S.player.health_frac=24.25,0.60
    hud.draw()
    assert(not find(R.canvas_top,'text','逃生舱') and R.effects.low)
    for i,hp in ipairs({1,0.6001,0.60,0.3001,0.30,0.2999,0.05,0.301,0.601}) do
        S.now,S.player.health_frac=24.3+i*0.05,hp
        hud.draw()
        local expected=hp<=0.30 and 2 or hp<=0.60 and 1 or 0
        assert(R.effects.band==expected and not R.failed)
    end
    S.player.health,S.player.health_max,S.player.health_frac=60,100,0.60000002
    S.now=24.8
    hud.draw()
    assert(R.effects.band==1)
    S.player.health,S.player.health_frac=30,0.30000001
    S.now=24.85
    hud.draw()
    assert(R.effects.band==2)
    for _,death in ipairs({{life='dead',health_frac=0.8},{alive=false,health_frac=0.7},
        {life='alive',health_frac=0},{life='alive',health=0,health_max=100}}) do
        S.now,S.player=S.now+0.1,death
        hud.draw()
        for _,layer in ipairs({R.canvas,R.canvas_top,R.canvas_target,R.canvas_waist}) do
            assert(#layer.draws==0,'death must immediately clear every layer')
        end
        S.now,S.player=S.now+0.1,{life='alive',entity=790,health_frac=1,position=p.position}
        hud.draw()
        assert(R.effects.band==0 and R.effects.interference==0 and #R.canvas.draws>0)
    end
    callbacks['division_hud.edge_strength'](0)
    S.now,S.player.health_frac=26,0.25
    hud.draw()
    assert(R.effects.band==2 and not find(R.canvas,'image','/mist_edge'))
    callbacks['division_hud.edge_strength'](0.65)
    S.now,S.player.health_frac=26.1,0.30
    hud.draw()
    assert(find(R.canvas,'image','/mist_edge'))
    S.now,S.player.health_frac=26.15,0.61
    hud.draw()
    assert(R.effects.band==0 and R.effects.edge>0)
    for i=1,4 do S.now=26.15+i*0.1; hud.draw() end
    assert(not find(R.canvas,'image','/mist_edge'))
    callbacks['division_hud.landmarks'](2)
    assert(not C.landmarks and not P.cache.active)
    P.reset()
    callbacks['division_hud.landmarks'](1)
    local n=reads
    sr.World.units=function() error('offline') end
    step(25); step(25.4); step(25.8); step(26.1)
    assert(not step(26.5) and reads==n and P.cache.next_scan>30)
    hud.mod.reset_mission_state()
    S.now,stingray=before,nil
    state=old
    R.reset()
end

-- Exercise the real scan, proximity gate and draw path for each catalog entry.
do
    local P,world,objects=hud.places,{},{}
    local sr={World={units=function() return objects end},
        Unit={alive=function() return true end,
            debug_name=function(o) return '#ID[0'..o.id:upper()..']' end,
            world_position=function(o) return o end},
        Vector3={to_elements=function(o) return o.x,1,1 end}}
    local original=state
    state={avatar=99,health=1,valid_hp=true,stims=2,rounds=5,capacity=10,
        position={x=100,y=1,z=1},stratagems={}}
    local function put(id,dx)
        objects[#objects+1]={id=id,x=100+(dx or 0)}
    end
    local function scan()
        P.reset()
        local pt
        for i=0,16 do
            state.now=i*0.1
            pt=P.tick(world,sr,state)
        end
        return pt
    end
    local tested=0
    local function check(name,icon)
        local pt=scan()
        assert(pt and pt.name==name,name..' missing')
        state.place=pt
        render(pt.start+0.38)
        assert(find(R.canvas_top,'text',name) and find(R.canvas_top,'image','/'..icon),name)
        tested=tested+1
    end
    local function add(k,name,icon,title,radius,ids)
        objects={}
        if k==2 or k==3 then
            put('62d2c45a8b9703cc')
            if k==3 then put('ea014a7f47052935',1) end
            put('6ef13a2eaca2f67a',k==2 and 7 or 27)
            check(name,icon)
            assert(#P.cache.sites==1)
        elseif k==6 or k==27 then
            local first,last=ids:match('(%x+) (%x+)')
            put(first)
            assert(not scan())
            put(last,radius+1)
            assert(not scan())
            objects[2].x=100+radius
            check(name,icon)
            objects[1],objects[2]=objects[2],objects[1]
            check(name,icon)
        else
            for id in ids:gmatch('%x+') do
                objects={}
                put(id)
                check(name,icon)
            end
        end
    end
    -- @catalog_cases
    assert(tested==121)
    objects={}
    for i=1,100 do put('19f988fa225dd1c',i*100) end
    put('a2fe5fc1e19f8f1e')
    check('移动雷达','mist_radar')
    assert(#P.cache.sites==101)
    objects={}
    put('2d3bc1683a54298d')
    put('2d3bc1683a54298d',4)
    check('情报包','mist_data')
    assert(#P.cache.sites==1)
    for i=17,215 do
        state.now=i*0.1
        local pt=P.tick(world,sr,state)
        if i>=48 then assert(not pt,'duplicate after refresh') end
    end
    objects={}
    put('6ef13a2eaca2f67a',6)
    put('ea014a7f47052935',2)
    put('62d2c45a8b9703cc')
    check('黑匣子上传','mist_data')
    assert(#P.cache.sites==1)
    P.reset()
    state=original
    R.reset()
end

-- ISAC + SHD Joint Tactical Channel 6-namespace ping-pong queue & theater unit tests.
do
    local Q, P = hud.cue, hud.places
    local NS_SFX = 'mods/local/division_hud/sfx'
    local NS_VO = 'mods/local/division_hud/vo'
    local NS_MANNY = 'mods/local/division_hud/manny'
    local NS_VO_EXT = 'mods/local/division_hud/vo_ext'
    local NS_RADIO_EXT = 'mods/local/division_hud/radio_ext'
    local NS_EASTER = 'mods/local/division_hud/easter'
    local ALL_NS = { NS_SFX, NS_VO, NS_MANNY, NS_VO_EXT, NS_RADIO_EXT, NS_EASTER }
    local played, halted, stopped, released, uploaded, pools = {}, {}, {}, {}, {}, {}
    local info_state = {}
    local next_h = 0
    local function valid_ns(ns)
        for i = 1, #ALL_NS do if ALL_NS[i] == ns then return true end end
        return false
    end
    local function make_api(ver)
        played, halted, stopped, released, uploaded, pools, info_state = {}, {}, {}, {}, {}, {}, {}
        next_h = 0
        MDL3.audio = {
            api = ver,
            define_format = function(ns, fmt)
                return valid_ns(ns) and #fmt > 0
            end,
            pool = function(ns, roles)
                pools[ns] = roles
                return true
            end,
            upload = function(ns, key, data)
                uploaded[ns] = (uploaded[ns] or 0) + 1
                return #data > 0
            end,
            ready = function() return true end,
            play = function(ns, key, opts)
                next_h = next_h + 1
                played[#played + 1] = { ns = ns, key = key, role = opts.role, volume = opts.volume, h = next_h }
                info_state[next_h] = 'playing'
                return next_h
            end,
            info = function(h) return { state = info_state[h] or 'playing' } end,
            halt = function(h) halted[#halted + 1] = h; return true end,
            stop = function(ns, role) stopped[#stopped + 1] = { ns = ns, role = role }; return true end,
            release = function(ns) released[ns] = (released[ns] or 0) + 1 end,
        }
    end
    local function keys_of()
        local out = {}
        for i = 1, #played do out[i] = played[i].key end
        return table.concat(out, ',')
    end
    local function in_set(val, list)
        for i = 1, #list do if list[i] == val then return true end end
        return false
    end
    local function base_st(t, extra)
        local s = { now = t, in_mission = true, landed = true, avatar = 1, valid_hp = true, health = 1, stims = 2 }
        if extra then for k, v in pairs(extra) do s[k] = v end end
        return s
    end

    C.voice_mode, C.voice_volume, C.cue_volume = 'td2', 40, 30
    C.manny_easter, C.manny_chatter, C.jammer_alert, C.immersive, C.landmarks = true, 'normal', true, true, true
    C.radio_ext, C.easter_banter, C.easter_freq = true, true, 'low'
    Q.set_rng(function() return 0.05 end)

    -- 1. All 6 namespaces configure with upgraded voice pool (sfx=4, vo_ext=2) and async 2/frame upload
    make_api(2)
    Q.release()
    Q.reset_mission()
    Q.update(base_st(10.0))
    assert(pools[NS_SFX].sfx == 4 and pools[NS_VO].vo == 2 and pools[NS_MANNY].manny == 1)
    assert(pools[NS_VO_EXT].vo == 2 and pools[NS_RADIO_EXT].radio == 1 and pools[NS_EASTER].easter == 1)
    assert(Q.upload_stats().uploaded <= 2, 'frame-sliced upload must cap at 2 clips/frame')
    assert(keys_of() == 'sfx_tx_start')
    info_state[played[1].h] = 'ended'
    Q.tick_queue(10.10)
    assert(keys_of() == 'sfx_tx_start') -- still waiting 0.10s gap
    Q.tick_queue(10.22)
    assert(keys_of() == 'sfx_tx_start,vo_auth')
    info_state[played[2].h] = 'ended'
    Q.tick_queue(10.40)
    Q.tick_queue(10.52)
    assert(keys_of() == 'sfx_tx_start,vo_auth,sfx_tx_end')
    info_state[played[3].h] = 'ended'
    Q.tick_queue(10.65)
    Q.tick_queue(10.90)
    assert(played[4] and (played[4].key == 'm_thanks_01' or played[4].key == 'vo_manny_thanks'))
    info_state[played[4].h] = 'ended'
    Q.tick_queue(11.10)
    assert(Q.debug_state().cur == nil)
    -- Pump remaining async upload frames to verify all 183 clips upload cleanly across ticks
    for fi = 1, 120 do Q.tick_queue(11.10 + fi * 0.02, true) end
    assert(uploaded[NS_SFX] == 13 and uploaded[NS_VO] == 55 and uploaded[NS_MANNY] == 15)
    assert(uploaded[NS_VO_EXT] == 34 and uploaded[NS_RADIO_EXT] == 34 and uploaded[NS_EASTER] == 32)

    -- 2. Mode switch: sfx releases all VO/radio/easter namespaces; off / on_disable releases all 6
    C.voice_mode = 'sfx'
    Q.sync_config()
    assert(released[NS_VO] == 1 and released[NS_VO_EXT] == 1 and released[NS_RADIO_EXT] == 1 and released[NS_EASTER] == 1 and not released[NS_SFX])
    C.voice_mode = 'td2'
    for fi = 1, 100 do Q.tick_queue(14.0 + fi * 0.02, true) end
    assert(Q.debug_state().vo_ready and Q.debug_state().radio_ext_ready and Q.debug_state().easter_ready)
    hud.mod.on_disable()
    assert(released[NS_SFX] == 1 and released[NS_VO] == 2 and released[NS_RADIO_EXT] == 2 and released[NS_EASTER] == 2)
    S.enabled = true

    -- 3. api=1 duration fallback chaining + P0 preempt + critical P2 landmark suppression
    make_api(1)
    Q.reset_mission()
    Q.update(base_st(0.0))
    assert(keys_of() == 'sfx_tx_start')
    Q.tick_queue(1.50)
    Q.tick_queue(1.62)
    assert(keys_of() == 'sfx_tx_start,vo_auth')
    Q.update(base_st(1.70, { zone_events = { { event = 'jammer_enter', kind = 45 } } }))
    assert(#stopped >= 1 and played[#played].key == 'sfx_glitch')
    local t_step = 1.70
    for _ = 1, 20 do
        t_step = t_step + 0.80
        Q.tick_queue(t_step)
    end
    local kstr = keys_of()
    assert(kstr:find('sfx_glitch,', 1, true), kstr)
    assert(kstr:find('vo_uplink_lost,sfx_hangup,', 1, true), kstr)
    assert(in_set(played[#played].key, { 'vo_manny_watch', 'm_alert_01', 'ex_kn_truth' }), kstr)
    -- Enter critical health first (triggers P0 critical), then drain, then verify P2 place cue is suppressed
    Q.update(base_st(t_step + 1.0, { health = 0.25 }))
    for _ = 1, 8 do t_step = t_step + 0.80; Q.tick_queue(t_step + 1.0) end
    played = {}
    Q.update(base_st(t_step + 5.0, { health = 0.25, place = { kind = 6, name = '防空导弹站', start = t_step + 4.85, x = 0, y = 0, z = 0 } }))
    assert(#played == 0)

    -- 4. Places.zones: 150m enter / 165m exit hysteresis + destroyed exit + cognitive 60m
    P.reset()
    local j_alive = true
    local j_unit = { id = 'cdb573e646581547', x = 10, y = 0, z = 0 }
    local c_unit = { id = '1445df29152c9be2', x = 510, y = 0, z = 0 }
    local ulist = { j_unit, c_unit }
    local sr_z = {
        World = { units = function() return ulist end },
        Unit = {
            alive = function(u) return u ~= j_unit or j_alive end,
            debug_name = function(u) return '#ID[0' .. u.id:upper() .. ']' end,
            world_position = function(u) return u end,
        },
        Vector3 = { to_elements = function(v) return v.x, v.y, v.z end },
    }
    local wz = {}
    local pstate = { now = 0, avatar = 1, valid_hp = true, health = 1, position = { x = 162, y = 0, z = 0 } }
    for i = 0, 12 do pstate.now = i * 0.1; P.tick(wz, sr_z, pstate) end
    assert(P.cache.scanned and #P.cache.jammers == 1 and #P.cache.cognitives == 1)
    local ev, injam = P.zones({ x = 161, y = 0, z = 0 }, 2, sr_z)
    assert(not ev and not injam)
    ev, injam = P.zones({ x = 160, y = 0, z = 0 }, 2.1, sr_z)
    assert(ev and ev[1].event == 'jammer_enter' and injam)
    -- Jitter between 149m and 164m must NOT exit or re-enter
    for _, dx in ipairs({ 165, 170, 158, 175 }) do
        ev, injam = P.zones({ x = dx, y = 0, z = 0 }, 2.2, sr_z)
        assert(not ev and injam, 'hysteresis broke at ' .. dx)
    end
    ev, injam = P.zones({ x = 176, y = 0, z = 0 }, 2.3, sr_z)
    assert(ev and ev[1].event == 'jammer_exit' and not injam)
    -- Re-enter and destroy unit
    ev, injam = P.zones({ x = 130, y = 0, z = 0 }, 3.0, sr_z)
    assert(ev and ev[1].event == 'jammer_enter' and injam)
    j_alive = false
    ev, injam = P.zones({ x = 130, y = 0, z = 0 }, 3.6, sr_z)
    assert(ev and ev[1].event == 'jammer_exit_destroyed' and not injam)
    -- Cognitive disruptor 60m enter (deduped)
    ev = P.zones({ x = 450, y = 0, z = 0 }, 4.0, sr_z)
    assert(ev and ev[1].event == 'cog_enter')
    ev = P.zones({ x = 450, y = 0, z = 0 }, 4.5, sr_z)
    assert(not ev)

    local function drain_current(t)
        for _ = 1, 6 do
            if not Q.debug_state().cur then break end
            local h = played[#played] and played[#played].h
            if h then info_state[h] = 'ended' end
            t = t + 0.15
            Q.tick_queue(t)
            t = t + 0.35
            Q.tick_queue(t)
        end
        return t
    end

    -- 5. pt.kind lookup & dedup & Manny easter toggle off
    make_api(2)
    Q.reset_mission()
    C.manny_easter = false
    Q.update(base_st(0.0)); drain_current(0.0)
    played = {}
    Q.update(base_st(2.5, { zone_events = { { event = 'jammer_exit_destroyed', kind = 45 } } }))
    drain_current(2.5)
    assert(not keys_of():find('manny', 1, true))
    played = {}
    Q.update(base_st(6.0, { place = { kind = 6, name = '防空导弹站', start = 5.85, x = 10, y = 0, z = 0 } }))
    info_state[played[1].h] = 'ended'; Q.tick_queue(6.15); Q.tick_queue(6.30)
    assert(played[1].key == 'sfx_scan_start' and in_set(played[2].key, { 'vo_sam', 'vx_sam_inact', 'vx_sam_access' }), keys_of())
    -- Duplicate same kind nearby must not re-fire
    drain_current(6.30)
    played = {}
    Q.update(base_st(20.0, { place = { kind = 6, name = '防空导弹站', start = 19.85, x = 15, y = 0, z = 0 } }))
    assert(#played == 0)
    -- Composite kind=2/3 must exist in Places.cache
    local o2 = { { id = '62d2c45a8b9703cc', x = 10, y = 0, z = 0 }, { id = '6ef13a2eaca2f67a', x = 17, y = 0, z = 0 } }
    local sr2 = {
        World = { units = function() return o2 end },
        Unit = { alive = function() return true end, debug_name = function(u) return '#ID[0' .. u.id:upper() .. ']' end, world_position = function(u) return u end },
        Vector3 = { to_elements = function(v) return v.x, v.y, v.z end },
    }
    P.reset()
    local w2 = {}
    local ps2 = { now = 0, avatar = 1, valid_hp = true, health = 1, position = { x = 12, y = 0, z = 0 } }
    local got2
    for i = 0, 16 do ps2.now = i * 0.1; got2 = P.tick(w2, sr2, ps2) end
    assert(got2 and got2.kind == 2 and got2.name == '通信设施')

    -- 6. Health falling edges (60% trauma, 30% critical vs med_aid when stims==0) + rearm
    make_api(2)
    Q.reset_mission()
    Q.update(base_st(0.0)); drain_current(0.0)
    played = {}
    Q.update(base_st(3.0, { health = 0.80, stims = 2 }))
    Q.update(base_st(3.1, { health = 0.55, stims = 2 }))
    assert(keys_of() == 'vo_trauma')
    Q.update(base_st(3.2, { health = 0.25, stims = 0 }))
    info_state[played[#played].h] = 'ended'; Q.tick_queue(3.35); Q.tick_queue(3.50)
    assert(in_set(played[#played].key, { 'vo_med_aid', 'vx_no_heal' }))
    -- Re-arm after healing >75% and cooldown elapsed
    played = {}
    Q.update(base_st(50.0, { health = 0.85, stims = 1 }))
    Q.update(base_st(50.1, { health = 0.28, stims = 1 }))
    info_state[played[#played].h] = 'ended'; Q.tick_queue(50.25); Q.tick_queue(50.40)
    assert(played[#played].key == 'vo_critical')

    -- 7. Squad 5s initial join silence + post-5s join/downed/dead/left/leader
    make_api(2)
    Q.reset_mission()
    Q.update(base_st(0.0, { voice_players = { { peer = 'p2', life = 'alive' } }, voice_host_is_local = false }))
    drain_current(0.0)
    played = {}
    -- Within first 5s: host change & new peer & dead must stay silent
    Q.update(base_st(3.0, { voice_players = { { peer = 'p2', life = 'alive' }, { peer = 'p3', life = 'alive' } }, voice_host_is_local = true }))
    assert(#played == 0)
    -- After 5s: new peer joins -> vo_team_join
    Q.update(base_st(6.0, { voice_players = { { peer = 'p2', life = 'alive' }, { peer = 'p3', life = 'alive' } }, voice_host_is_local = false }))
    Q.update(base_st(6.1, { voice_players = { { peer = 'p2', life = 'alive' }, { peer = 'p3', life = 'alive' }, { peer = 'p4', life = 'alive' } }, voice_host_is_local = false }))
    assert(keys_of() == 'vo_team_join')
    -- Downed & dead (P0)
    Q.update(base_st(6.2, { voice_players = { { peer = 'p2', life = 'downed' }, { peer = 'p3', life = 'alive' }, { peer = 'p4', life = 'alive' } }, voice_host_is_local = false }))
    assert(played[#played].key == 'vo_agent_down')
    Q.update(base_st(6.3, { voice_players = { { peer = 'p2', life = 'dead' }, { peer = 'p3', life = 'alive' }, { peer = 'p4', life = 'alive' } }, voice_host_is_local = false }))
    -- same peer 12s cooldown protects against instant duplicate
    Q.update(base_st(19.0, { voice_players = { { peer = 'p2', life = 'dead' }, { peer = 'p3', life = 'dead' }, { peer = 'p4', life = 'alive' } }, voice_host_is_local = false }))
    assert(played[#played].key == 'vo_agent_dead')
    -- Host promoted -> vo_leader
    drain_current(19.0)
    played = {}
    Q.update(base_st(22.0, { voice_players = { { peer = 'p2', life = 'dead' }, { peer = 'p3', life = 'dead' }, { peer = 'p4', life = 'alive' } }, voice_host_is_local = true }))
    assert(keys_of() == 'vo_leader')
    -- Peer leaves after >=1.5s disappearance
    drain_current(22.0)
    Q.update(base_st(22.5, { voice_players = { { peer = 'p2', life = 'dead' }, { peer = 'p3', life = 'dead' }, { peer = 'p4', life = 'alive' } }, voice_host_is_local = true }))
    played = {}
    Q.update(base_st(23.0, { voice_players = { { peer = 'p2', life = 'dead' }, { peer = 'p3', life = 'dead' } }, voice_host_is_local = true }))
    assert(#played == 0)
    Q.update(base_st(24.1, { voice_players = { { peer = 'p2', life = 'dead' }, { peer = 'p3', life = 'dead' } }, voice_host_is_local = true }))
    assert(in_set(keys_of(), { 'vo_team_left', 'vx_ag_disc' }))
    -- Reconnected peer triggers vx_ag_recon!
    drain_current(24.1)
    played = {}
    Q.update(base_st(25.0, { voice_players = { { peer = 'p2', life = 'dead' }, { peer = 'p3', life = 'dead' }, { peer = 'p4', life = 'alive' } }, voice_host_is_local = true }))
    assert(keys_of() == 'vx_ag_recon')

    -- 8. Supply call (AmmoRack / resupply), bughole clear pool, Q marks (tank/hrt) & jammed call
    make_api(2)
    Q.reset_mission()
    C.manny_easter = true
    Q.update(base_st(0.0)); drain_current(0.0)
    played = {}
    Q.on_stratagem_called({ local_player = true, name = 'AmmoRack' }, nil, 3.0, false)
    assert(in_set(keys_of(), { 'vo_supply_in', 'vx_sup_stat' }))
    Q.on_stratagem_called({ local_player = true, name = 'OrbitalLaser' }, nil, 4.0, true)
    assert(played[#played].key == 'sfx_denied')
    info_state[played[#played].h] = 'ended'; Q.tick_queue(4.15); Q.tick_queue(4.30)
    assert(played[#played].key == 'vo_access_denied')
    drain_current(4.30)
    played = {}
    Q.on_bughole_destroyed({}, 7.0)
    assert(#played == 1 and played[1].role ~= 'sfx')
    drain_current(7.0)
    played = {}
    Q.update(base_st(10.0, { voice_marks = { { entity = 901, name = 'Annihilator Tank', enemy = true, age = 0.2 } } }))
    assert(in_set(played[1].key, { 'vo_tank', 'vx_adapt_arm' }))
    drain_current(10.0)
    played = {}
    Q.update(base_st(31.0, { voice_marks = { { entity = 902, name = 'Bile Titan', enemy = true, age = 0.3 } } }))
    assert(in_set(played[1].key, { 'vx_nemesis', 'vx_prio_tgt', 'vo_hrt', 'rx_k_tgt' }))

    -- 9. reset_mission_state keeps uploaded audio pools while clearing mission state
    for fi = 1, 120 do Q.tick_queue(35.0 + fi * 0.02, true) end
    local up_sfx, up_vo, up_m = uploaded[NS_SFX], uploaded[NS_VO], uploaded[NS_MANNY]
    hud.mod.reset_mission_state()
    assert(Q.debug_state().sfx_ready and Q.debug_state().vo_ready and Q.debug_state().manny_ready)
    assert(Q.debug_state().vo_ext_ready and Q.debug_state().radio_ext_ready and Q.debug_state().easter_ready)
    assert(uploaded[NS_SFX] == up_sfx and uploaded[NS_VO] == up_vo and uploaded[NS_MANNY] == up_m)
    assert(not Q.debug_state().mission.auth_done)
    -- release clears all 6 namespaces cleanly
    local rel_before = {}
    for _, ns in ipairs(ALL_NS) do rel_before[ns] = released[ns] or 0 end
    Q.release()
    for _, ns in ipairs(ALL_NS) do assert((released[ns] or 0) == rel_before[ns] + 1, ns .. ' not released') end
    assert(not Q.debug_state().sfx_ready and not Q.debug_state().radio_ext_ready and not Q.debug_state().easter_ready)

    -- 10. DIVIhud 2.6.1 Manny namespace chatter scaling & toggle release
    make_api(2)
    Q.release()
    Q.reset_mission()
    C.manny_easter, C.manny_chatter, C.radio_ext, C.easter_banter = true, 'high', false, false
    Q.update(base_st(0.0)); drain_current(0.0)
    played = {}
    Q.on_heavy_kill({ id = 777, name = 'Annihilator Tank', max_hp = 3000 }, 30.0)
    assert(#played == 1 and (played[1].ns == NS_MANNY or played[1].ns == NS_VO or played[1].ns == NS_VO_EXT))
    C.manny_chatter = 'low'
    drain_current(30.2)
    played = {}
    Q.set_rng(function() return 0.20 end) -- 0.20 >= 0.35*0.45 (0.1575) -> skip
    Q.on_heavy_kill({ id = 778, name = 'Bile Titan', max_hp = 4000 }, 60.0)
    assert(#played == 0)
    C.manny_chatter = 'normal'
    Q.set_rng(function() return 0.20 end)
    Q.on_heavy_kill({ id = 779, name = 'Bile Titan', max_hp = 4000 }, 60.1)
    assert(#played == 1)
    local rm_before = released[NS_MANNY] or 0
    C.manny_easter = false
    Q.sync_config()
    assert((released[NS_MANNY] or 0) == rm_before + 1 and not Q.debug_state().manny_ready)
    C.manny_easter, C.radio_ext, C.easter_banter = true, true, true

    -- 11. DIVIhud 2.7.0 SHD Joint Tactical Channel tests
    -- 11a. Shuffle Bag non-repeat within full cycle & no back-to-back duplicate across reshuffle
    make_api(2)
    Q.release(); Q.reset_mission()
    local seed_n = 0
    Q.set_rng(function()
        seed_n = seed_n + 1
        return ((seed_n * 37) % 100) / 100
    end)
    local pool4 = { 'vx_sam_inact', 'vx_sam_access', 'vo_sam', 'rx_k_tgt' }
    local seen1, last_c1 = {}, nil
    for i = 1, #pool4 do
        local pk = Q.shuffle_pick('unit_bag', pool4)
        assert(pk and not seen1[pk], 'shuffle bag repeated inside cycle: ' .. tostring(pk))
        seen1[pk] = true
        last_c1 = pk
    end
    local first_c2 = Q.shuffle_pick('unit_bag', pool4)
    assert(first_c2 ~= last_c1, 'cross-cycle repeat detected: ' .. tostring(first_c2))

    -- 11b. Fish Tacos cross-character continuity (Kelso -> Keener AND Keener -> Kelso)
    Q.set_rng(function() return 0.05 end)
    Q.reset_mission()
    Q.update(base_st(0.0)); drain_current(0.0)
    -- Seed Kelso taco directly through idle Stage 2 -> force next idle pick to Keener taco
    Q.debug_state().mission.taco_seen = 'kelso'
    played = {}
    Q.update(base_st(1.0, { position = { x = 0, y = 0, z = 0 }, rounds = 30, weapon = 1 }))
    Q.update(base_st(61.5, { position = { x = 0, y = 0, z = 0 }, rounds = 30, weapon = 1 }))
    assert(keys_of() == 'ex_kn_taco', 'expected Keener taco follow-up, got ' .. keys_of())
    assert(Q.debug_state().mission.taco_seen == 'both')
    -- Reverse direction (Keener -> Kelso)
    Q.reset_mission()
    Q.update(base_st(0.0)); drain_current(0.0)
    Q.debug_state().mission.taco_seen = 'keener'
    played = {}
    Q.update(base_st(1.0, { position = { x = 0, y = 0, z = 0 }, rounds = 30, weapon = 1 }))
    Q.update(base_st(61.5, { position = { x = 0, y = 0, z = 0 }, rounds = 30, weapon = 1 }))
    assert(keys_of() == 'ex_k_taco', 'expected Kelso taco follow-up, got ' .. keys_of())

    -- 11c. Tiered idle ladder 60s -> 120s, movement/aim/fire reset, P1 preempts P3 easter
    Q.reset_mission()
    Q.update(base_st(0.0, { position = { x = 0, y = 0, z = 0 }, rounds = 30, weapon = 1 })); drain_current(0.0)
    played = {}
    Q.update(base_st(30.0, { position = { x = 0, y = 0, z = 0 }, rounds = 30, weapon = 1 }))
    Q.update(base_st(50.0, { position = { x = 2, y = 0, z = 0 }, rounds = 30, weapon = 1 })) -- move resets timer
    Q.update(base_st(70.0, { position = { x = 2, y = 0, z = 0 }, rounds = 30, weapon = 1 })) -- only 20s idle
    assert(#played == 0)
    Q.update(base_st(95.0, { position = { x = 2, y = 0, z = 0 }, rounds = 30, weapon = 1, aiming = true })) -- aim resets
    Q.update(base_st(125.0, { position = { x = 2, y = 0, z = 0 }, rounds = 30, weapon = 1 }))
    assert(#played == 0)
    Q.update(base_st(156.0, { position = { x = 2, y = 0, z = 0 }, rounds = 30, weapon = 1 })) -- 61s idle -> Stage 1
    assert(#played == 1 and played[1].ns == NS_EASTER and Q.debug_state().cur.prio == 3)
    local h_idle1 = played[1].h
    -- P1 jammer exit unconditionally preempts active P3 easter
    Q.update(base_st(157.0, { position = { x = 2, y = 0, z = 0 }, rounds = 30, weapon = 1,
        zone_events = { { event = 'jammer_exit', kind = 45 } } }))
    assert(#halted >= 1 and halted[#halted] == h_idle1 and played[#played].key == 'sfx_jam_off')
    drain_current(157.0)
    -- Stage 2 fires at >=120s idle
    played = {}
    Q.update(base_st(220.0, { position = { x = 2, y = 0, z = 0 }, rounds = 30, weapon = 1 }))
    assert(#played == 1 and played[1].ns == NS_EASTER)

    -- 11d. Friendly-fire P0 HOTFIX 2.8.0: disabled to eliminate false positives (must NOT emit vx_tk_kill/vx_tk_rogue)
    Q.reset_mission()
    Q.update(base_st(0.0, { position = { x = 0, y = 0, z = 0 }, rounds = 30, weapon = 1 })); drain_current(0.0)
    Q.update(base_st(62.0, { position = { x = 0, y = 0, z = 0 }, rounds = 30, weapon = 1 }))
    assert(Q.debug_state().cur and Q.debug_state().cur.prio == 3)
    local h_before_tk = played[#played].h
    local ff_n = #played
    local halt_n = #halted
    S.in_mission, S.ui_open, S.now = true, false, 63.0
    -- Self-kill must NOT trigger friendly fire
    hud.kill_attributed({ enemy = false, killer_self = true, local_killer = true, victim_is_player = true, victim_name = 'Helldiver' })
    assert(#played == ff_n and #halted == halt_n)
    -- Non-self player kill must also stay suppressed while HOTFIX 2.8.0 is active
    hud.kill_attributed({ enemy = false, killer_self = false, local_killer = true, killer_peer = 'p1',
        victim = { peer = 'p2', entity = 202, name = 'Helldiver' }, victim_name = 'Helldiver' })
    assert(#played == ff_n and #halted == halt_n)
    -- Direct call must be a no-op and never emit sfx_glitch / vx_tk_kill / vx_tk_rogue
    Q.on_friendly_fire({ enemy = false, local_killer = true }, 63.5)
    assert(#played == ff_n and #halted == halt_n and not in_set(played[#played].key, { 'vx_tk_kill', 'vx_tk_rogue' }))
    assert(Q.debug_state().cur and Q.debug_state().cur.prio == 3)
    drain_current(63.5)

    -- 11e. Stratagem quips, spore Kelso ex_k_blind, recovery ex_k_scratch, weak point, mission_ended outro
    Q.reset_mission()
    Q.update(base_st(0.0)); drain_current(0.0)
    played = {}
    Q.on_stratagem_called({ local_player = true, name = 'Eagle 500KG Bomb' }, nil, 4.0, false)
    assert(in_set(keys_of(), { 'ex_q_overkill', 'vx_heavy_mun' }))
    drain_current(4.0)
    played = {}
    Q.on_stratagem_called({ local_player = true, name = 'Eagle Napalm Airstrike' }, nil, 30.0, false)
    assert(in_set(keys_of(), { 'ex_q_burn', 'ex_r_burn', 'vx_napalm' }))
    drain_current(30.0)
    played = {}
    Q.update(base_st(35.0, { place = { kind = 52, name = '孢子肺', start = 34.85, x = 0, y = 0, z = 0 } }))
    info_state[played[1].h] = 'ended'; Q.tick_queue(35.15); Q.tick_queue(35.30)
    info_state[played[2].h] = 'ended'; Q.tick_queue(35.50); Q.tick_queue(35.70)
    assert(played[3] and played[3].key == 'ex_k_blind', keys_of())
    drain_current(35.70)
    -- Critical -> heal back >65% -> ex_k_scratch
    Q.update(base_st(40.0, { health = 0.80, stims = 2 }))
    Q.update(base_st(40.1, { health = 0.25, stims = 1 }))
    drain_current(40.1)
    played = {}
    Q.update(base_st(42.0, { health = 0.90, stims = 0 }))
    assert(keys_of() == 'ex_k_scratch')
    drain_current(42.0)
    -- Weak point destroyed
    played = {}
    Q.on_zone_damaged({ local_attacker = true, zones = { { destroyed = true } } }, 45.0)
    assert(keys_of() == 'vx_weak_dst')
    drain_current(45.0)
    -- Mission ended preserves outro across reset_mission_state(true)
    played = {}
    hud.state.now = 50.0
    hud.mission_started({}); hud.mission_ended({}, 50.0)
    assert(in_set(played[#played].key, { 'rx_p_done', 'rx_m_anothday' }))
    hud.mod.reset_mission_state(true)
    assert(Q.debug_state().cur ~= nil, 'mission_ended outro must survive reset_mission_state(true)')

    -- 11f. Toggling radio_ext / easter_banter releases exact corresponding namespaces
    Q.tick_queue(51.0)
    local rr_before, re_before = released[NS_RADIO_EXT] or 0, released[NS_EASTER] or 0
    callbacks['division_hud.radio_ext'](2) -- off
    callbacks['division_hud.easter_banter'](2) -- off
    assert((released[NS_RADIO_EXT] or 0) == rr_before + 1 and not Q.debug_state().radio_ext_ready)
    assert((released[NS_EASTER] or 0) == re_before + 1 and not Q.debug_state().easter_ready)
    callbacks['division_hud.radio_ext'](1)
    callbacks['division_hud.easter_banter'](1)

    Q.set_rng(nil)
    MDL3.audio = nil
    P.reset()
    R.reset()
end

-- DIVIhud 2.6.0 pure TD2 visual, subtitle, badge, hitmarker & squad_cover alignment tests.
do
    local Q, P = hud.cue, hud.places
    screen = { w = 1920, h = 1080, pixel_w = 1920, pixel_h = 1080 }
    C.scale, C.hud_off_x, C.hud_off_y = 0.744, 0, 0
    C.comms_subtitles, C.hitmarker, C.warn_badge = true, true, true
    C.reduce_motion = false

    -- A. 3-layer top bar stack (pack auto-hide + 15 segments + stim blue window + refill shimmer + shot kick)
    state = {
        now = 1.0, avatar = 50, weapon = 77, valid_hp = true, health = 0.80,
        health_hp = 120, health_max = 150, rounds = 20, capacity = 30, mags = 5, mags_max = 8,
        grenades = 2, stims = 4, stratagems = { { type = 69, ready = true } },
    }
    render(1.0)
    local hy_nopack = R.LAY.health_y
    assert(not R.LAY.pack and math.abs(hy_nopack - (R.LAY.y + 3 * R.LAY.s)) < 0.01)
    -- Count 15 distinct TD2 health segment slots on base canvas
    local slot_w, seg_list = {}, {}
    for _, d in ipairs(R.canvas.draws) do
        if d.kind == 'rect' and d.y == R.LAY.health_y and math.abs(d.h - R.LAY.hp_h) < 0.01
            and (not d.color or d.color[4] == nil or d.color[4] > 0) then
            local kx = math.floor(d.x * 10 + 0.5)
            local entry = slot_w[kx]
            if not entry then
                entry = { x = d.x, w = d.w }
                slot_w[kx] = entry
                seg_list[#seg_list + 1] = entry
            elseif d.w > entry.w then
                entry.w = d.w
            end
        end
    end
    table.sort(seg_list, function(a, b) return a.x < b.x end)
    assert(#seg_list == 15, 'expected 15 TD2 HP segments, got ' .. #seg_list)
    local seg_w_draw = seg_list[1].w
    local function hp_gap(k)
        return seg_list[k + 1].x - (seg_list[k].x + seg_w_draw)
    end
    local g_in = hp_gap(1)
    assert(g_in > 0, 'intra-group HP gap must be positive')
    for _, k in ipairs({ 1, 2, 3, 4, 6, 7, 8, 9, 11, 12, 13, 14 }) do
        assert(math.abs(hp_gap(k) - g_in) < 0.05, 'intra-group HP gap mismatch at ' .. k)
    end
    for _, k in ipairs({ 5, 10 }) do
        local gk = hp_gap(k)
        assert(gk > g_in * 1.8 and gk <= g_in * 2.4,
            string.format('5|5|5 HP group gap at %d out of range: %.3f vs %.3f', k, gk, g_in))
    end
    -- Backpack appears -> layer 1 pushes health_y down cleanly
    state.backpack = { count = 3, max = 4 }
    render(1.1)
    assert(R.LAY.pack and R.LAY.health_y > hy_nopack)
    -- Stim falling edge opens 4.0s blue bar window (eases in over 0.12s)
    state.stims = 3
    render(1.2)
    assert(R.effects.stim_until and R.effects.stim_until >= 5.1)
    -- Shot fired triggers crisp recoil kick; stim bar fades in cleanly
    state.rounds = 19
    render(1.25)
    assert(R.effects.stim_alpha > 0 and R.effects.shot_kick > 0.5)
    state.rounds, state.grenades = 30, 3
    render(1.30)
    assert(R.effects.flash_ammo and R.effects.flash_grenade)
    -- reduce_motion zeroes shot_kick
    C.reduce_motion = true
    state.rounds = 29
    render(1.35)
    assert(R.effects.shot_kick == 0)
    C.reduce_motion = false

    -- B. Places.nearest(pos, 3) sorts by 2D distance & returns icons/tags
    local wn = {}
    local objects = {
        { id = 'a1bdb3a13e3633dd', x = 140, y = 0, z = 0 },
        { id = 'e3e46678b5b441fa', x = 145, y = 0, z = 0 }, -- SAM anchor
        { id = '19f988fa225dd1c',  x = 125, y = 0, z = 0 }, -- Escape pod (nearest)
        { id = 'a2fe5fc1e19f8f1e', x = 210, y = 0, z = 0 }, -- Mobile radar (farthest)
        { id = '9a1f728716da05b5', x = 175, y = 0, z = 0 }, -- Flag
    }
    local srn = {
        World = { units = function() return objects end },
        Unit = { alive = function() return true end,
            debug_name = function(u) return '#ID[0' .. u.id:upper() .. ']' end,
            world_position = function(u) return u end },
        Vector3 = { to_elements = function(v) return v.x, v.y, v.z end },
    }
    local psn = { now = 0, avatar = 50, valid_hp = true, health = 1, position = { x = 100, y = 0, z = 0 } }
    for i = 0, 12 do psn.now = i * 0.1; P.tick(wn, srn, psn) end
    local near3 = P.nearest({ x = 100, y = 0, z = 0 }, 3)
    assert(#near3 == 3 and near3[1].name == '逃生舱' and near3[1].dist == 25)
    assert(near3[2].name == '防空导弹站' and near3[2].dist == 40)
    assert(near3[3].name == '升旗点' and near3[3].dist == 75)

    -- C. Bilingual right comms subtitle box (strictly below waist, fades 0.25s, toggleable)
    local h_id = 0
    local st_map = {}
    MDL3.audio = {
        api = 2,
        define_format = function() return true end,
        pool = function() return true end,
        upload = function() return true end,
        ready = function() return true end,
        play = function() h_id = h_id + 1; st_map[h_id] = 'playing'; return h_id end,
        info = function(h) return { state = st_map[h] or 'playing' } end,
        halt = function() return true end,
        stop = function() return true end,
        release = function() end,
    }
    C.voice_mode, C.voice_volume, C.cue_volume = 'td2', 40, 30
    Q.release(); Q.reset_mission()
    Q.update({ now = 2.0, in_mission = true, landed = true, avatar = 50, valid_hp = true, health = 1 })
    st_map[1] = 'ended'; Q.tick_queue(2.15); Q.tick_queue(2.30) -- start vo_auth
    local cap = Q.caption(2.50)
    assert(cap and cap.speaker == 'ISAC' and cap.en:find('credentials', 1, true) and #cap.zh > 0)
    state.caption = cap
    render(2.50)
    local en_draw = find(R.canvas_top, 'text', 'credentials authenticated.')
    assert(not en_draw)
    local b_sub = find(R.canvas_top, 'image', '/glyph_097') -- lowercase 'a' from 'agent'
    assert(b_sub and b_sub.y > R.LAY.bottom and b_sub.x > screen.w * 0.50)
    -- End VO -> fades over 0.25s then disappears; Borda lowercase glyph rendered for EN subtitle!
    assert(find(R.canvas_top, 'image', '/glyph_101'), 'EN subtitle must render lowercase Borda glyphs')
    assert(not en_draw, 'EN subtitle must no longer use native canvas:text')
    st_map[2] = 'ended'; Q.tick_queue(2.60)
    assert(Q.caption(2.70).alpha > 0 and Q.caption(2.70).alpha < 1)
    assert(Q.caption(2.90) == nil)
    -- Disabled subtitle toggle returns nil
    st_map[3] = 'ended'
    C.comms_subtitles = false
    assert(Q.caption(2.65) == nil)
    C.comms_subtitles = true
    MDL3.audio = nil

    -- D. Unified 4-corner white-dot-anchor warning badge priority & info badge
    state.jam_denied, state.in_jammer, state.in_cog, state.health = false, true, true, 0.20
    render(3.0); render(3.08)
    assert(find(R.canvas_top, 'text', '战备干扰区域') and find(R.canvas_top, 'image', '/icon_warn_x'))
    state.jam_denied = true
    render(3.12); render(3.20)
    assert(find(R.canvas_top, 'text', '干扰范围内'))
    state.jam_denied, state.in_jammer, state.in_cog = false, false, true
    render(3.24); render(3.32)
    assert(find(R.canvas_top, 'text', '认知干扰区域'))
    state.in_cog = false
    render(3.36); render(3.44)
    assert(find(R.canvas_top, 'text', '生命体征危急'))
    C.warn_badge = false
    render(3.48)
    assert(not find(R.canvas_top, 'image', '/icon_warn_x'))
    C.warn_badge = true

    -- E. Hitmarker (kill_attributed + entity_zone_damaged dedup) & draw
    hud.state.in_mission, hud.state.ui_open, hud.state.now = true, false, 4.0
    hud.zone_damaged({ local_attacker = true })
    assert(hud.state.hitm and hud.state.hitm.kind == 'weakspot')
    hud.kill_attributed({ local_killer = true, enemy = true, victim = { id = 888 } })
    assert(hud.state.hitm.kind == 'kill' and hud.state.hitm.armor)
    hud.zone_damaged({ local_attacker = true }) -- must not overwrite kill flash during 0.24s
    assert(hud.state.hitm.kind == 'kill')
    state.hitm = hud.state.hitm
    state.cross_x, state.cross_y, state.ret_x, state.ret_y = 960, 540, 960, 540
    render(4.05)
    local red_lines = 0
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'line' and d.color and ((d.color[1] == 216 and d.color[2] == 52 and d.color[3] == 64) or (d.color[1] == 195 and d.color[2] == 56 and d.color[3] == 72)) then red_lines = red_lines + 1 end
    end
    assert(red_lines == 8, 'expected 8 kill #C33848 strokes (4 X + 4 flash), got ' .. red_lines)

    -- F. squad_cover exact vanilla black-mask alignment invariant
    C.squad.enabled = true
    state.players = {
        { is_local = true, slot = 0, peer = 'me', name = 'ME', health = 100, health_max = 100 },
        { is_local = false, slot = 1, peer = 'p1', name = 'ALICE', health = 60, health_max = 100, booster = 2 },
    }
    state.boosters = { { peer = 'p1', booster = 2, seat = 2 } }
    render(4.10)
    local osc = (screen.h / C.squad.ref_h) * (C.squad.ui_scale or 1)
    local exp_x = (C.squad.bar_x - C.squad.cover) * osc
    local exp_y = screen.h - C.squad.bottom * osc - C.squad.cover * osc
    local exp_w = (C.squad.bar_w + C.squad.cover * 2) * osc
    local exp_h = (C.squad.bar_h + C.squad.cover * 2) * osc
    local mask_ok = false
    for _, d in ipairs(R.canvas_top.draws) do
        local c = d.color
        if d.kind == 'rect' and c and c[1] == 0 and c[2] == 0 and c[3] == 0 and (c[4] == nil or c[4] == 255)
            and math.abs(d.x - exp_x) < 0.01 and math.abs(d.y - exp_y) < 0.01
            and math.abs(d.w - exp_w) < 0.01 and math.abs(d.h - exp_h) < 0.01 then
            mask_ok = true
        end
    end
    assert(mask_ok, 'squad_cover black cover mask shifted!')
    -- Restrained 5|5 rectangular spacing check on squad_cover (row 1 at bottom)
    local sq_by = screen.h - C.squad.bottom * osc
    local sq_bh = C.squad.bar_h * osc
    local sq_map, sq_list = {}, {}
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'rect' and math.abs(d.y - sq_by) < 0.01 and math.abs(d.h - sq_bh) < 0.01 then
            local kx = math.floor(d.x * 10 + 0.5)
            local entry = sq_map[kx]
            if not entry then
                entry = { x = d.x, w = d.w }
                sq_map[kx] = entry
                sq_list[#sq_list + 1] = entry
            elseif d.w > entry.w then
                entry.w = d.w
            end
        end
    end
    table.sort(sq_list, function(a, b) return a.x < b.x end)
    assert(#sq_list == 10, 'expected 10 squad_cover segments, got ' .. #sq_list)
    local sq_w = sq_list[1].w
    local function sq_gap(k)
        return sq_list[k + 1].x - (sq_list[k].x + sq_w)
    end
    local sq_in = sq_gap(1)
    assert(sq_in > 0, 'squad_cover intra-group gap must be positive')
    for _, k in ipairs({ 1, 2, 3, 4, 6, 7, 8, 9 }) do
        assert(math.abs(sq_gap(k) - sq_in) < 0.05, 'squad_cover intra-group gap mismatch at ' .. k)
    end
    local sq_mid = sq_gap(5)
    assert(sq_mid > sq_in * 1.8 and sq_mid <= sq_in * 2.4,
        string.format('squad_cover 5|5 group gap out of range: %.3f vs %.3f', sq_mid, sq_in))

    -- G. DIVIhud 2.6.1 refinements: concurrent slot.join + dirty keep-alive, no RDY, SINK x, nearest hysteresis
    C.reduce_motion = false
    state.health = 0.25 -- even while low HP, concurrent ready flashes must trigger!
    state.stratagems = {
        { type = 69, ready = false, cooldown_left = 1, cooldown_base = 60 },
        { type = 124, ready = false, cooldown_left = 1, cooldown_base = 60 },
    }
    state.incoming = { [124] = 12.0 }
    render(5.0)
    state.stratagems[1].ready = true
    state.stratagems[2].ready = true
    render(5.05)
    assert(R.effects.slots[1].join == 5.05 and R.effects.slots[2].join == 5.05)
    local c_before = R.canvas.commits
    render(5.06)
    assert(R.canvas.commits == c_before + 1 and find(R.canvas, 'image', '/mist_light'), 'base must redraw every frame during slot.join flash')
    assert(find(R.canvas, 'image', '/td2_body') and find(R.canvas, 'image', '/td2_slot'))
    -- Ready stratagem draws NO RDY glyphs ('R' = 082, 'D' = 068, 'Y' = 089 absent from strat row)
    for _, d in ipairs(R.canvas_waist.draws) do
        if d.kind == 'image' and d.y >= R.LAY.strat_y and (d.name:sub(-10) == '/glyph_082' or d.name:sub(-10) == '/glyph_089') then
            error('found unexpected RDY glyph on ready stratagem slot')
        end
    end
    -- Heat weapon sub label reads SINK 3
    state.ammo_type, state.heat = 'heat', { frac = 0.45, sinks = 3, locked = false }
    render(5.30)
    assert(find(R.canvas_waist, 'image', '/glyph_083') and find(R.canvas_waist, 'image', '/glyph_075')) -- 'S' and 'K'
    state.ammo_type, state.heat = 'rounds', nil
    -- Places.nearest(pos, 3, now): 0.35s throttle + 8m hysteresis prevents row swapping
    local w_h = {}
    local o_h = {
        { id = '19f988fa225dd1c', x = 150, y = 0, z = 0 },  -- Escape pod: 50m from (100,0)
        { id = 'a2fe5fc1e19f8f1e', x = 100, y = 52, z = 0 }, -- Mobile radar: 52m from (100,0), 72m apart
    }
    local sr_h = {
        World = { units = function() return o_h end },
        Unit = { alive = function() return true end, debug_name = function(u) return '#ID[0' .. u.id:upper() .. ']' end, world_position = function(u) return u end },
        Vector3 = { to_elements = function(v) return v.x, v.y, v.z end },
    }
    P.reset()
    local ps_h = { now = 0, avatar = 1, valid_hp = true, health = 1, position = { x = 100, y = 0, z = 0 } }
    for i = 0, 12 do ps_h.now = i * 0.1; P.tick(w_h, sr_h, ps_h) end
    local r1 = P.nearest({ x = 100, y = 0, z = 0 }, 2, 10.0)
    assert(r1[1].name == '逃生舱' and r1[2].name == '移动雷达')
    local r2 = P.nearest({ x = 100, y = 4, z = 0 }, 2, 10.1) -- throttled (<0.35s)
    assert(r2 == r1)
    -- At (100,4): radar=48m vs pod=50.2m (delta 2.2m < 8m hysteresis) -> order must hold!
    local r3 = P.nearest({ x = 100, y = 4, z = 0 }, 2, 10.5)
    assert(r3[1].name == '逃生舱' and r3[2].name == '移动雷达', '8m hysteresis must prevent swap')
    -- At (100,15): radar=37m vs pod=52.2m (delta 15.2m > 8m) -> swaps cleanly
    local r4 = P.nearest({ x = 100, y = 15, z = 0 }, 2, 11.0)
    assert(r4[1].name == '移动雷达' and r4[2].name == '逃生舱')

    -- 2.7.0 latency position modes (safe / top_left / mid_left / off) + all 9 speaker captions
    C.latency.enabled = true
    state.latency = { local_host = false, rows = { { ms = 307 } } }
    callbacks['division_hud.latency_pos'](1) -- safe (default)
    render(5.40)
    local lat_safe = find(R.canvas_top, 'text', '307 ms')
    assert(lat_safe and lat_safe.y > screen.h * 0.58 and lat_safe.y < screen.h * 0.72,
        'safe latency y out of range: ' .. tostring(lat_safe and lat_safe.y) .. ' pos=' .. tostring(C.latency.pos) .. ' en=' .. tostring(C.latency.enabled))
    callbacks['division_hud.latency_pos'](2) -- top_left
    render(5.42)
    local lat_top = find(R.canvas_top, 'text', '307 ms')
    assert(lat_top and lat_top.y < 80)
    callbacks['division_hud.latency_pos'](3) -- mid_left
    render(5.44)
    local lat_mid = find(R.canvas_top, 'text', '307 ms')
    assert(lat_mid and math.abs(lat_mid.y - screen.h * 0.5) < 40)
    callbacks['division_hud.latency_pos'](4) -- off
    render(5.46)
    assert(not find(R.canvas_top, 'text', '307 ms'))
    callbacks['division_hud.latency_pos'](1)
    for _, spk in ipairs({ 'ISAC', 'MANNY', 'KELSO', 'DISPATCH', 'PILOT', 'QUARTER', 'RHODES', 'KEENER', 'NPC' }) do
        state.caption = { key = 'test_' .. spk, speaker = spk, active = true, alpha = 1, t = 0.5,
            en = "Fish tacos? Good job, Agent.", zh = '鱼肉卷饼测试字幕。' }
        render(5.50)
    end
    state.caption = nil

    -- 2.7.1 ui_lang ('en' / 'zh' / 'bi') switching tests
    local function assert_no_cjk(cv, ctx)
        for _, d in ipairs(cv.draws) do
            if d.kind == 'text' and type(d.name) == 'string' then
                assert(not d.name:find('[\228-\233][\128-\191][\128-\191]'), ctx .. ' leaked CJK: ' .. d.name)
            end
        end
    end
    callbacks['division_hud.ui_lang'](1) -- 'en'
    assert(C.ui_lang == 'en')
    state.health = 0.25
    -- EN subtitles across all 9 speakers (short 1-line & long 2-line wrap + compact box height)
    for _, spk in ipairs({ 'ISAC', 'MANNY', 'KELSO', 'DISPATCH', 'PILOT', 'QUARTER', 'RHODES', 'KEENER', 'NPC' }) do
        state.caption = { key = 'en_s_' .. spk, speaker = spk, active = true, alpha = 1, t = 0.4,
            en = 'Target down.', zh = '目标倒下。' }
        render(5.55)
        assert_no_cjk(R.canvas_top, 'en subtitle short ' .. spk)
    end
    local short_box = nil
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'image' and d.name:sub(-10) == '/td2_comms' then short_box = d end
    end
    assert(short_box and short_box.h < 38 * R.LAY.s, 'short EN caption box should be compact')
    state.caption = { key = 'en_long', speaker = 'MANNY', active = true, alpha = 1, t = 0.4,
        en = 'Looks like you earned yourself another bounty. Well done, Agent.',
        zh = '看来你又拿下一笔赏金。' }
    render(5.58)
    assert_no_cjk(R.canvas_top, 'en subtitle wrapped')
    local long_box = nil
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'image' and d.name:sub(-10) == '/td2_comms' then long_box = d end
    end
    assert(long_box and long_box.h >= 38 * R.LAY.s and long_box.h <= 48 * R.LAY.s, 'wrapped EN caption box height out of range')
    state.caption = nil
    -- EN warning badges (all 4 states)
    for _, wc in ipairs({
        { jd = true, jam = true, cog = true, hp = 0.2 },
        { jd = false, jam = true, cog = false, hp = 0.9 },
        { jd = false, jam = false, cog = true, hp = 0.9 },
        { jd = false, jam = false, cog = false, hp = 0.2 },
    }) do
        state.jam_denied, state.in_jammer, state.in_cog, state.health = wc.jd, wc.jam, wc.cog, wc.hp
        render(5.60)
        assert_no_cjk(R.canvas_top, 'en warning badge')
    end
    state.jam_denied, state.in_jammer, state.in_cog, state.health = false, false, false, 0.9
    -- EN POI discovery cards (all key kinds)
    for _, pk in ipairs({ { 6, '防空导弹站' }, { 7, '导弹发射井' }, { 8, '逃生舱' }, { 72, '机器人前哨' } }) do
        state.place = { kind = pk[1], name = pk[2], start = 5.5, x = 20, y = 0, z = 0 }
        render(5.85)
        assert_no_cjk(R.canvas_top, 'en POI ' .. pk[1])
    end
    state.place = nil
    -- EN enemy_card & hit_pct zero CJK leak (Chinese fallback -> HOSTILE, English name_en -> BILE TITAN)
    state.enemies = { { key = 1, name = '重装构筑泰坦', sx = 960, sy = 380, hp = 1200, max = 2000, frac = 0.6 } }
    render(5.90)
    assert_no_cjk(R.canvas_top, 'en enemy card fallback')
    state.enemies = { { key = 1, name = '重装构筑泰坦', name_en = 'BILE TITAN', sx = 960, sy = 380, hp = 1200, max = 2000, frac = 0.6 } }
    render(5.92)
    assert_no_cjk(R.canvas_top, 'en enemy card name_en')
    state.enemies = nil
    -- ZH-only mode renders Chinese subtitle cleanly
    callbacks['division_hud.ui_lang'](3)
    assert(C.ui_lang == 'zh')
    state.caption = { key = 'zh_only', speaker = 'MANNY', active = true, alpha = 1, t = 0.4,
        en = 'Target down.', zh = '目标倒下。' }
    render(5.95)
    assert(find(R.canvas_top, 'text', '目标倒下。'))
    -- BI mode restores bilingual EN + ZH
    callbacks['division_hud.ui_lang'](2)
    assert(C.ui_lang == 'bi')
    render(5.98)
    assert(find(R.canvas_top, 'text', '目标倒下。') and find(R.canvas_top, 'image', '/glyph_084'))
    state.caption = nil

    for _, cv in ipairs({ R.canvas, R.canvas_waist, R.canvas_target, R.canvas_top }) do
        assert(#cv.draws < 400, 'unexpected draw bloat: ' .. #cv.draws)
    end
    C.squad.enabled = false
    P.reset()
    R.reset()
end

-- Slice 1 (P0): Guard primitives, fixed-rect count invariance, quantized canvas_waist early-exit
do
    local G = hud.guard
    assert(G, 'guard module must be exposed')
    local t_clk = 100.0
    G.set_clock(function() return t_clk end)
    G.reset_circuits()
    -- Single error opens circuit for 1s (escalates 1 -> 2 -> 4 -> 8)
    local ok, err = G.run('m_err', function() error('boom') end)
    assert(not ok and tostring(err):find('boom', 1, true))
    assert(G.circuit_state('m_err').open and G.circuit_state('m_err').backoff == 2)
    local ok2, why2 = G.run('m_err', function() return 1 end)
    assert(not ok2 and why2 == 'circuit_open')
    t_clk = 101.5
    -- Second error escalates backoff 1 -> 2 -> 4
    local ok3 = G.run('m_err', function() error('boom2') end)
    assert(not ok3 and G.circuit_state('m_err').backoff == 4)
    -- Single >=120ms stall trips circuit immediately (2.8.1 relaxed for 25-30 FPS)
    local ok_s, res_s = G.run('m_slow1', function() t_clk = t_clk + 0.125; return 42 end)
    assert(ok_s and res_s == 42 and G.circuit_state('m_slow1').open)
    -- Normal 20ms frame (25-30 FPS budget) must NOT trip circuit
    for i = 1, 6 do
        G.run('m_25fps', function() t_clk = t_clk + 0.020 end)
        assert(not G.circuit_state('m_25fps').open)
    end
    -- Four consecutive >=28ms calls trip circuit
    for i = 1, 3 do
        G.run('m_slow4', function() t_clk = t_clk + 0.030 end)
        assert(not G.circuit_state('m_slow4').open)
    end
    G.run('m_slow4', function() t_clk = t_clk + 0.030 end)
    assert(G.circuit_state('m_slow4').open)
    -- Stable calls reset backoff back to 1
    t_clk = t_clk + 20
    for i = 1, 10 do G.run('m_err', function() return true end) end
    assert(G.circuit_state('m_err').backoff == 1)
    G.reset_circuits()
    G.set_clock(nil)

    -- 1.2s respawn / world-switch settle guard (scalars only)
    G.life_reset()
    local chg, setl = G.life(101, 'w1', true, 10.0)
    assert(chg and not setl and math.abs(G.settle_remaining(10.0) - 1.2) < 0.001)
    assert(not G.settled(11.1) and G.settled(11.21))
    chg, setl = G.life(101, 'w1', true, 11.3)
    assert(not chg and setl)
    chg, setl = G.life(102, 'w1', true, 12.0)
    assert(chg and not setl and not G.settled(13.0) and G.settled(13.21))

    -- FOV 0.5s cache + fallback 52 deg
    G.reset_fov()
    local fov_reads = 0
    local mock_sr = { Application = { user_setting = function(k) fov_reads = fov_reads + 1; return k == 'vertical_fov' and 70 or nil end } }
    local d1, r1 = G.fov(mock_sr, 1.0)
    local d2 = G.fov(mock_sr, 1.3)
    assert(d1 == 70 and d2 == 70 and fov_reads == 1 and math.abs(r1 - math.rad(70)) < 1e-6)
    G.fov(mock_sr, 1.6)
    assert(fov_reads == 2)
    G.reset_fov()
    local df = G.fov(nil, 2.0)
    assert(df == 52)

    -- 120 <-> 30 Hz hysteresis adaptive fx_step
    G.fx_reset()
    local hz
    for i = 1, 7 do _, hz = G.fx_step(1 / 60, 'auto', 9.0); assert(hz == 120) end
    _, hz = G.fx_step(1 / 60, 'auto', 9.0); assert(hz == 30)
    for i = 1, 29 do _, hz = G.fx_step(1 / 60, 'auto', 3.0); assert(hz == 30) end
    _, hz = G.fx_step(1 / 60, 'auto', 3.0); assert(hz == 120)
    local due_bad = G.fx_step(5.0, 'auto', 3.0)
    assert(not due_bad)

    -- same_pixels length mismatch guard & quantization
    local ps = G.pixel_slot()
    assert(not G.same_pixels(ps, 3, 10.2, 20.4, 'ok'))
    assert(G.same_pixels(ps, 3, 10.4, 20.1, 'ok'))
    assert(not G.same_pixels(ps, 2, 10.4, 20.1))

    -- Fixed-rect count invariance on Waist 15-seg HP bar & canvas_waist early-exit
    R.reset()
    screen = { w = 1920, h = 1080, pixel_w = 1920, pixel_h = 1080 }
    R.begin(1920)
    local function rect_count(cv, y0, y1)
        local n = 0
        for _, d in ipairs(cv.draws) do
            if d.kind == 'rect' and (not y0 or (d.y >= y0 and d.y <= y1)) then n = n + 1 end
        end
        return n
    end
    local prev_rm = C.reduce_motion
    C.reduce_motion = true
    local s1 = { now = 20.0, avatar = 77, weapon = 1, valid_hp = true, health = 1.0,
        rounds = 30, capacity = 30, mags = 4, grenades = 2, stims = 4, stratagems = {} }
    R.dirty = true; R.hud(s1)
    local rc_100 = rect_count(R.canvas, R.LAY.health_y - 2, R.LAY.health_y + R.LAY.hp_h + 2)
    s1.now = 20.05; s1.health = 0.45; R.dirty = true; R.hud(s1)
    local rc_45 = rect_count(R.canvas, R.LAY.health_y - 2, R.LAY.health_y + R.LAY.hp_h + 2)
    s1.now = 20.10; s1.health = 0.0; R.dirty = true; R.hud(s1)
    local rc_0 = rect_count(R.canvas, R.LAY.health_y - 2, R.LAY.health_y + R.LAY.hp_h + 2)
    C.reduce_motion = prev_rm
    assert(rc_100 == rc_45 and rc_45 == rc_0,
        string.format('waist fixed rect count broke: %d vs %d vs %d', rc_100, rc_45, rc_0))
    -- Identical frame skips canvas_waist redraw via same_pixels early-exit
    s1.now = 20.11; s1.health = 0.8; R.dirty = true; R.hud(s1)
    local commits_a = R.canvas_waist.commits
    s1.now = 20.12; R.hud(s1)
    assert(R.canvas_waist.commits == commits_a, 'identical frame must skip canvas_waist redraw')
    s1.now = 20.13; s1.rounds = 29; R.hud(s1)
    assert(R.canvas_waist.commits == commits_a + 1, 'ammo change must redraw canvas_waist')
    -- Fixed-rect count invariance on enemy_card (heavy 10-seg + normal)
    for _, emax in ipairs({ 2000, 400 }) do
        local ec_counts = {}
        for _, frac in ipairs({ 1.0, 0.5, 0.05 }) do
            R.reset(); R.begin(1920)
            local es = { now = 21.0, avatar = 78, weapon = 1, valid_hp = true, health = 0.9,
                rounds = 30, capacity = 30, mags = 4, grenades = 2, stims = 4, stratagems = {},
                enemies = { { key = 5, name = 'TEST', name_en = 'TEST', sx = 960, sy = 380,
                    hp = math.floor(emax * frac), max = emax, frac = frac } } }
            R.dirty = true; R.hud(es)
            ec_counts[#ec_counts + 1] = rect_count(R.canvas_target)
        end
        assert(ec_counts[1] == ec_counts[2] and ec_counts[2] == ec_counts[3],
            'enemy_card fixed rect count broke for max=' .. emax)
    end
    R.reset()
end

-- Slice 2 (v2): 5-level TD2 hitmarker (including 8-tri diamond weakspot yellow X #E2BA54) + 4-color right damage column
do
    R.reset(); R.begin(1920)
    screen = { w = 1920, h = 1080, pixel_w = 1920, pixel_h = 1080 }
    local base_s2 = { now = 30.0, avatar = 88, weapon = 1, valid_hp = true, health = 0.9,
        rounds = 30, capacity = 30, mags = 4, grenades = 2, stims = 4, stratagems = {},
        cross_x = 960, cross_y = 540, ret_x = 960, ret_y = 540, ret_on = true }
    -- weakspot diamond yellow X (#E2BA54) -> 16 triangles (8 outline + 8 yellow petals)
    base_s2.hitm = { kind = 'weakspot', t0 = 29.95 }
    R.dirty = true; R.hud(base_s2)
    local tri_n, y_tri = 0, 0
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'triangle' then
            tri_n = tri_n + 1
            if d.color and d.color[1] == 230 and d.color[2] == 190 and d.color[3] == 82 then y_tri = y_tri + 1 end
        end
    end
    assert(tri_n == 16 and y_tri == 8, string.format('weakspot diamond expected 16 tris (8 yellow), got %d (%d)', tri_n, y_tri))
    -- kill thick red X (#C33848) + head (#DF433D) + armor (#73AFAD) + hit (#B93C4C)
    for _, spec in ipairs({
        { 'kill', 216, 52, 64 },
        { 'head', 223, 67, 61 },
        { 'armor', 115, 175, 173 },
        { 'hit', 185, 60, 76 },
    }) do
        base_s2.hitm = { kind = spec[1], t0 = 29.95 }
        R.hud(base_s2)
        local found_col = false
        for _, d in ipairs(R.canvas_top.draws) do
            if d.kind == 'line' and d.color and d.color[1] == spec[2] and d.color[2] == spec[3] and d.color[3] == spec[4] then
                found_col = true; break
            end
        end
        assert(found_col, 'hitmarker missing expected TD2 color for ' .. spec[1])
    end
    -- 4-color right damage column test via draw state
    local dmg_list = {
        { t = '42', x = 1138, y = 558, c = { 244, 244, 242 }, a = 250, s = 22, glyph = true },
        { t = '118', x = 1138, y = 584, c = { 115, 175, 173 }, a = 250, s = 22, glyph = true },
        { t = '340', x = 1138, y = 610, c = { 226, 138, 43 }, a = 250, s = 27, glyph = true },
        { t = '920', x = 1138, y = 636, c = { 223, 67, 61 }, a = 250, s = 27, glyph = true },
    }
    base_s2.damage = dmg_list
    base_s2.hitm = nil
    R.hud(base_s2)
    assert(C.damage.layout == 'column', 'default damage layout must be column')
    R.reset()
end

-- Slice 3 (v2): all-type backpack 20-seg top white rail + dark-orange pulse scan + threat banner
do
    R.reset(); R.begin(1920)
    screen = { w = 1920, h = 1080, pixel_w = 1920, pixel_h = 1080 }
    local bp_s = { now = 40.0, avatar = 91, weapon = 1, valid_hp = true, health = 0.85,
        rounds = 30, capacity = 30, mags = 4, grenades = 2, stims = 4, stratagems = {} }
    -- No backpack hides rail and reclaims top_pad
    R.dirty = true; R.hud(bp_s)
    assert(not R.LAY.pack)
    -- Valid backpack types show 20-segment top white rail
    for _, btype in ipairs({ 'deposit', 'shield', 'directional_shield', 'jump_pack', 'hover_pack',
        'recharge', 'health', 'warp_pack', 'guard_dog', 'explosive' }) do
        bp_s.now = bp_s.now + 0.05
        bp_s.pack_bar = { type = btype, fill = 0.65, low = false, recharging = false }
        R.dirty = true; R.hud(bp_s)
        assert(R.LAY.pack, 'top rail must show for backpack type ' .. btype)
    end
    -- Pulse scan wave (alpha <= 36), enemy markers capped at 8, and #AB4C4B threat banner EN/ZH
    local P3 = hud.pulse
    assert(P3, 'pulse module must be exposed')
    P3.reset()
    local ents = {}
    for i = 1, 14 do ents[i] = { x = i * 2, y = 10, z = 0, t = 41.0 } end
    bp_s.now = 41.35
    bp_s.pulse_wave_t0 = 41.0
    bp_s.pulse_banner_t0 = 41.0
    bp_s.pulse_count = 9
    bp_s.pulse_entities = ents
    bp_s.project_fn = function(x) return 400 + x * 20, 320 end
    C.ui_lang = 'en'
    assert(P3.banner_text(9, 'en') == '09 THREATS DETECTED')
    assert(P3.banner_text(9, 'bi') == '侦测到 09 个威胁')
    R.dirty = true; R.hud(bp_s)
    local wave_a, mark_n, banner_glass, banner_tint = nil, 0, false, false
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'image' and d.name:sub(-14) == 'td2_pulse_scan' then
            local wa = d.color and d.color[4] or 255
            if not wave_a or wa > wave_a then wave_a = wa end
        elseif d.kind == 'image' and d.name:sub(-15) == 'td2_detect_mark' then
            mark_n = mark_n + 1
        elseif d.kind == 'image' and d.name:sub(-8) == 'td2_body' then
            banner_glass = true
        elseif d.kind == 'rect' and d.color and d.color[1] == 178 and d.color[2] == 44 and d.color[3] == 46 and (d.color[4] or 0) <= 140 then
            banner_tint = true
        end
    end
    assert(wave_a and wave_a <= 78, 'pulse wave alpha must be <= 78, got ' .. tostring(wave_a))
    assert(mark_n == 16, 'expected 8 markers (8 tier + 8 shadow = 16 draws), got ' .. mark_n)
    assert(banner_glass and banner_tint, 'threat banner frosted td2_body + translucent crimson tint missing')
    -- Trigger cooldown check (>= 15s)
    P3.reset()
    assert(P3.trigger(100.0, 5, true) == true)
    assert(P3.trigger(110.0, 6, true) == false)
    assert(P3.trigger(116.0, 7, true) == true)
    P3.reset()
    R.reset()
end

-- Slice 4A (v2): 4-point pinhole basis, Liang-Barsky clip_line, non-bounce throw arc, D.strikes()
do
    local A = hud.arc
    assert(A, 'arc module must be exposed')
    -- 4-point basis exactness + near plane rejection
    local calls_p = 0
    local function proj_mock(x, y, z)
        calls_p = calls_p + 1
        local d = y + 5
        if d <= 0 then return nil end
        return 960 + x * 400 / d, 540 - (z - 1) * 400 / d, d
    end
    local b = A.make_basis({ x = 0, y = 0, z = 0 }, proj_mock)
    assert(b and calls_p == 4, 'make_basis must call project_fn exactly 4 times')
    local u, v, d = A.project_basis(b, 3, 10, 2)
    assert(u and math.abs(u - (960 + 3 * 400 / 15)) < 1e-4)
    assert(A.project_basis(b, 0, -4.8, 0) == nil, 'near plane depth <= 0.5 must return nil')
    -- Liang-Barsky clipping: crossing center yields 2 segments; fully inside yields 0
    local obs = { { x = 100, y = 100, w = 50, h = 50 } }
    local segs = A.clip_line(0, 125, 250, 125, obs)
    assert(#segs == 2 and segs[1].x2 <= 100.01 and segs[2].x1 >= 149.99)
    assert(#A.clip_line(110, 110, 140, 140, obs) == 0)
    -- Throw detection & velocity formula (2.8.4: int/string MUST return nil without touching Unit.*)
    local bad_unit_calls = 0
    local mock_sr = { Unit = {
        alive = function(u) assert(type(u) == 'userdata'); return true end,
        has_animation_state_machine = function(u) assert(type(u) == 'userdata'); return true end,
        animation_get_variable = function(u, k)
            if type(u) ~= 'userdata' then bad_unit_calls = bad_unit_calls + 1; error('crash!') end
            return k == 'weapon_selected' and 41 or nil
        end,
    } }
    assert(A.detect_throw_kind(mock_sr, 1) == nil and bad_unit_calls == 0, 'int player.unit must never hit Unit.*')
    assert(A.detect_throw_kind(mock_sr, 'u1') == nil and bad_unit_calls == 0, 'string unit must never hit Unit.*')
    local fake_ud = newproxy(true)
    assert(A.detect_throw_kind(mock_sr, fake_ud) == 'grenade_throw')
    local lp_n = A.launch_params('grenade_throw', { x = 0, y = 0, z = 0 }, { x = 0, y = 1, z = 0 }, { x = 0, y = 0, z = 0 }, 1.0)
    local lp_h = A.launch_params('heavy_grenade_throw', { x = 0, y = 0, z = 0 }, { x = 0, y = 1, z = 0 }, { x = 0, y = 0, z = 0 }, 1.0)
    local lp_b = A.launch_params('grenade_throw', { x = 0, y = 0, z = 0 }, { x = 0, y = 1, z = 0 }, { x = 0, y = 0, z = 0 }, 1.3)
    assert(math.abs(lp_n.speed - 22.4339) < 0.02, 'neutral normal speed mismatch: ' .. tostring(lp_n.speed))
    assert(math.abs(lp_h.speed - 16.6277) < 0.02, 'neutral heavy speed mismatch: ' .. tostring(lp_h.speed))
    assert(math.abs(lp_b.speed / lp_n.speed - 1.3) < 0.001, 'boost 1.3 ratio mismatch')
    local arc_n = A.sample_arc(lp_n.origin, lp_n.velocity, 'grenade_throw', nil, 0, 110)
    assert(arc_n and #arc_n.pts > 10 and arc_n.dist > 10)
    -- Integrated draw via M3.hud verifies td2_caution low-alpha texture hook & obstacle clipping
    R.reset(); R.begin(1920)
    screen = { w = 1920, h = 1080, pixel_w = 1920, pixel_h = 1080 }
    local s4 = {
        now = 50.0, avatar = 99, weapon = 1, valid_hp = true, health = 0.9, settled = true,
        rounds = 30, capacity = 30, mags = 4, grenades = 2, stims = 4, stratagems = {},
        throw_arc = arc_n,
        strikes = {
            { kind = 'barrage', danger = 12,
              center = { x = 0, y = 14, z = 0 },
              next = { { x = -2, y = 14 }, { x = 2, y = 15 } },
              in_flight = { { x = 0, y = 14 } } },
            { kind = 'eagle', shape = 'strafe',
              from = { x = -8, y = 18, z = 0 }, to = { x = 8, y = 18, z = 0 }, width = 4 },
        },
        project_fn = function(x, y, z)
            local dd = y + 6
            if dd <= 0.5 then return nil end
            return 960 + x * 420 / dd, 560 - (z - 1.2) * 420 / dd, dd
        end,
    }
    C.throw_arc = true
    R.dirty = true; R.hud(s4)
    local has_caution, caution_a, has_throw_col = false, 0, false
    for _, dr in ipairs(R.canvas_top.draws) do
        if dr.kind == 'image' and dr.name:sub(-11) == 'td2_caution' then
            has_caution = true
            caution_a = math.max(caution_a, dr.color and dr.color[4] or 0)
        elseif dr.kind == 'line' and dr.color and dr.color[1] == 251 and dr.color[2] == 235 and dr.color[3] == 225 then
            has_throw_col = true
        end
    end
    assert(has_throw_col, 'throw arc warm-white #FBEBE1 missing')
    assert(has_caution and caution_a <= 55, 'td2_caution missing or alpha > 55: ' .. tostring(caution_a))
    R.reset()
end

-- 2.8.1 & 2.8.2 regression suite:
--   1) M3.hud sub-module error isolation + M3.drop() clears waist_sig
--   2) End-capped slender continuous white backpack rail + feathered td2_pack_sheen sweep
--   3) Fig.2 tier-colored unsegmented solid enemy HP bars (red/purple/gold) + narrow 6-seg weakpoint bar
--   4) strikes == {} empty table STILL triggers Arc.detect_throw_kind throw arc
--   5) Hitmarker strictly anchored to fixed cross_x/cross_y (never chases ret_x/ret_y)
--   6) Torso/limb sub-part never overwrites main enemy species name or emits bare part title
--   7) Frosted etched crimson threat banner (td2_body + translucent crimson tint alpha <= 140)
--   8) Fig.2 pulse 4-corner lock brackets + 1px stem + caret + manual_trigger + dual-wave alpha <= 78
--   9) World-anchor bone follow + fallback + edge clamp + locked/reduce_motion zeroing
--  10) StratagemIcons.on_unknown fires once per unknown stratagem key
--  11) RawData 1.007.200 armor_set numeric IDs & weakspot hashes
do
    local A, P3 = hud.arc, hud.pulse
    -- (1) Sub-module error isolation & M3.drop() waist_sig reset
    R.reset(); R.begin(1920)
    screen = { w = 1920, h = 1080, pixel_w = 1920, pixel_h = 1080 }
    local orig_pdraw = P3.draw
    P3.draw = function() error('simulated pulse crash') end
    local iso_s = { now = 60.0, avatar = 201, weapon = 1, valid_hp = true, health = 0.8, settled = true,
        rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {} }
    R.dirty = true; R.hud(iso_s)
    assert(not R.failed and R.canvas ~= nil and R.canvas_waist.commits > 0, 'sub-module error must not drop main HUD')
    P3.draw = orig_pdraw
    R.drop(); R.begin(1920); R.hud(iso_s)
    assert(R.canvas_waist.commits == 1, 'fresh canvas after M3.drop() must redraw waist labels')

    -- (2) Slender end-capped continuous white backpack bar + feathered td2_pack_sheen image
    local bp_t = { now = 62.0, avatar = 202, weapon = 1, valid_hp = true, health = 0.9,
        rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {},
        pack_bar = { type = 'shield', fill = 0.80, low = false, recharging = false } }
    C.reduce_motion = false
    R.dirty = true; R.hud(bp_t)
    bp_t.now = 62.0 + (4.2 - (62.0 % 4.2)) + 0.34 -- mid-sweep frame
    R.dirty = true; R.hud(bp_t)
    local white_bar, end_caps, sheen_img, grey_brick = 0, 0, false, false
    for _, d in ipairs(R.canvas.draws) do
        if d.kind == 'rect' and d.color then
            if math.abs(d.y - (R.LAY.pack_y + 0.9 * R.LAY.s)) < 0.1 and d.color[1] == 255 and d.color[2] == 255 and d.color[3] == 255 and (d.color[4] or 0) >= 240 and d.w > R.LAY.bar_w * 0.5 then
                white_bar = white_bar + 1
            elseif math.abs(d.y - (R.LAY.pack_y - 0.8 * R.LAY.s)) < 0.2 and d.w <= 2 and d.color[1] == 255 and d.color[2] == 255 and d.color[3] == 255 and (d.color[4] or 0) >= 200 then
                end_caps = end_caps + 1
            elseif d.color[1] == 26 and d.color[2] == 36 and d.color[3] == 44 then
                grey_brick = true
            end
        elseif d.kind == 'image' and d.name == 'mods/local/division_hud/img/td2_pack_sheen' and d.color and (d.color[4] or 0) > 80 then
            sheen_img = true
        end
    end
    assert(white_bar == 1, 'backpack bar must be 1 continuous solid white rect, got ' .. white_bar)
    assert(end_caps == 2, 'backpack bar must have 2 crisp 1px vertical end-caps, got ' .. end_caps)
    assert(sheen_img and not grey_brick, 'backpack bar must use feathered td2_pack_sheen (no grey brick rect)')

    -- (3) Fig.2 tier-colored unsegmented solid enemy HP bars + narrow 6-seg weakpoint bar (hidden when nil)
    for _, spec in ipairs({
        { 400, 208, 69, 62, 0.5 },    -- normal #D0453E with weakpoint bar
        { 750, 155, 107, 232, nil },  -- elite #9B6BE8 WITHOUT weakpoint bar
        { 2000, 229, 184, 66, 0.65 }, -- heavy #E5B842 with weakpoint bar
    }) do
        R.reset(); R.begin(1920)
        local es = { now = 65.0, avatar = 203, weapon = 1, valid_hp = true, health = 0.9,
            rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {},
            enemies = { { key = 9, name = 'TEST', name_en = 'TEST', sx = 960, sy = 380,
                hp = math.floor(spec[1] * 0.55), max = spec[1], frac = 0.55, zone_frac = spec[5] } } }
        R.dirty = true; R.hud(es)
        es.now = 65.12; es.enemies[1].hp = math.floor(spec[1] * 0.18); es.enemies[1].frac = 0.18; R.hud(es)
        es.now = 65.22; R.hud(es)
        local solid_cnt, has_tier_col, wp_visible = 0, false, 0
        for _, d in ipairs(R.canvas_target.draws) do
            if d.kind == 'rect' and d.color and (d.color[4] or 255) > 100 then
                if d.color[1] == spec[2] and d.color[2] == spec[3] and d.color[3] == spec[4] and d.h >= 3 then
                    has_tier_col = true; solid_cnt = solid_cnt + 1
                elseif d.color[1] == 246 and d.color[2] == 238 and d.color[3] == 206 and d.h <= 2.6 then
                    wp_visible = wp_visible + 1
                end
            end
        end
        assert(has_tier_col and solid_cnt == 1, 'enemy HP must be 1 unsegmented tier-colored bar for max=' .. spec[1] .. ' got=' .. solid_cnt)
        if spec[5] then
            assert(wp_visible >= 1 and wp_visible <= 6, 'weakpoint bar must render <=6 visible segs, got ' .. wp_visible)
        else
            assert(wp_visible == 0, 'weakpoint bar must stay strictly hidden when zone_frac is nil')
        end
    end

    -- (4) strikes == {} empty table STILL triggers Arc.detect_throw_kind throw arc for real userdata!
    -- Non-userdata (int/string) must safely stay nil without calling Unit.*.
    R.reset(); R.begin(1920)
    local prev_sr = rawget(_G, 'stingray')
    local detect_calls = 0
    _G.stingray = {
        Unit = {
            alive = function(u) assert(type(u) == 'userdata'); return true end,
            has_animation_state_machine = function(u) assert(type(u) == 'userdata'); return true end,
            animation_find_variable = function(u, n)
                assert(type(u) == 'userdata')
                return (n == 'weapon_selected') and 7 or nil
            end,
            animation_get_variable = function(u, idx)
                assert(type(u) == 'userdata')
                detect_calls = detect_calls + 1
                return idx == 7 and 41 or nil
            end,
        },
    }
    C.throw_arc = true
    local bad_arc_s = { now = 65.9, avatar = 205, avatar_unit = 12345, in_mission = true, ui_open = false, settled = true,
        valid_hp = true, health = 0.9, rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {},
        strikes = {}, position = { x = 0, y = 0, z = 0 }, forward = { x = 0, y = 1, z = 0 }, velocity = { x = 0, y = 0, z = 0 },
        project_fn = function(x, y, z) local dd = y + 4; return dd > 0.5 and (960 + x * 460 / dd) or nil, dd > 0.5 and (560 - (z - 1.1) * 460 / dd) or nil, dd end }
    R.dirty = true; R.hud(bad_arc_s)
    assert(detect_calls == 0, 'int player.unit must never reach Unit.animation_*')
    local arc_s = { now = 66.0, avatar = 205, avatar_unit = newproxy(true), in_mission = true, ui_open = false, settled = true,
        valid_hp = true, health = 0.9, rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {},
        strikes = {}, position = { x = 0, y = 0, z = 0 }, forward = { x = 0, y = 1, z = 0 }, velocity = { x = 0, y = 0, z = 0 },
        project_fn = function(x, y, z) local dd = y + 4; return dd > 0.5 and (960 + x * 460 / dd) or nil, dd > 0.5 and (560 - (z - 1.1) * 460 / dd) or nil, dd end }
    R.dirty = true; R.hud(arc_s)
    _G.stingray = prev_sr
    local has_arc_orange = false
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'line' and d.color and d.color[1] == 233 and d.color[2] == 130 and d.color[3] == 49 then
            has_arc_orange = true; break
        end
    end
    assert(detect_calls >= 1 and has_arc_orange, 'empty strikes={} must NOT suppress Arc.detect_throw_kind throw arc!')

    -- (5) Hitmarker anchored to fixed cross_x/cross_y (NEVER chases dynamic ret_x/ret_y)
    R.reset(); R.begin(1920)
    C.hitmarker = true
    local hm_s = { now = 67.0, avatar = 206, weapon = 1, valid_hp = true, health = 0.9,
        rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {},
        cross_x = 960, cross_y = 540, ret_x = 1320, ret_y = 310,
        hitm = { kind = 'kill', t0 = 66.96 } }
    R.dirty = true; R.hud(hm_s)
    local near_center, near_ret = 0, 0
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'line' and d.color and ((d.color[1] == 216 and d.color[2] == 52 and d.color[3] == 64) or (d.color[1] == 195 and d.color[2] == 56 and d.color[3] == 72)) then
            if math.abs(d.x - 960) < 40 and math.abs(d.y - 540) < 40 then near_center = near_center + 1 end
            if math.abs(d.x - 1320) < 40 and math.abs(d.y - 310) < 40 then near_ret = near_ret + 1 end
        end
    end
    assert(near_center >= 4 and near_ret == 0, 'hitmarker must stay at fixed cross_x/cross_y, not ret_x/ret_y')

    -- (6) Torso/limb sub-part must not overwrite main enemy name or produce bare part title
    assert(R.is_part_only_name('torso') and R.is_part_only_name('Left Leg') and R.is_part_only_name('躯干'))
    assert(not R.is_part_only_name('BILE TITAN') and not R.is_part_only_name('强袭虫'))

    -- (7) & (8) Frosted etched crimson threat banner + Fig.2 pulse 4-corner lock brackets + 1px stems + manual_trigger
    R.reset(); R.begin(1920); P3.reset()
    assert(P3.manual_trigger(68.0, 5, true) == true)
    local ps = { now = 68.30, avatar = 207, weapon = 1, valid_hp = true, health = 0.9,
        rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {},
        pulse_entities = {
            { x = -3, y = 12, z = 0.6, max_health = 300, dist = 12, t = 68.30, reveal_age = 0.55 },
            { x = 0, y = 14, z = 0.8, max_health = 750, dist = 14, t = 68.30, reveal_age = 0.55 },
            { x = 3, y = 16, z = 1.0, max_health = 2200, dist = 16, t = 68.30, reveal_age = 0.55 },
        },
        project_fn = function(x, y, z) local dd = y + 4; return 960 + x * 460 / dd, 560 - (z - 1.1) * 460 / dd, dd end }
    R.dirty = true; R.hud(ps)
    local has_banner_glass, has_banner_tint, has_stem, has_bracket_gold, max_wave_a = false, false, false, false, 0
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'image' and d.name == 'mods/local/division_hud/img/td2_body' then has_banner_glass = true end
        if d.kind == 'image' and (d.name == 'mods/local/division_hud/img/td2_pulse_scan' or d.name == 'mods/local/division_hud/img/td2_radial_grid') and d.color then
            if (d.color[4] or 0) > max_wave_a then max_wave_a = d.color[4] or 0 end
        end
        if d.kind == 'rect' and d.color and d.color[1] == 178 and d.color[2] == 44 and d.color[3] == 46 then
            assert((d.color[4] or 0) <= 140, 'crimson banner tint must stay frosted/translucent, alpha=' .. tostring(d.color[4]))
            has_banner_tint = true
        end
        if d.kind == 'line' and d.color then
            if d.color[1] == 229 and d.color[2] == 184 and d.color[3] == 66 then has_bracket_gold = true end
            if d.opts and math.abs(d.x - d.opts[1]) < 0.1 and math.abs(d.y - d.opts[2]) > 14 then has_stem = true end
        end
    end
    assert(has_banner_glass and has_banner_tint, 'threat banner must use td2_body frosted glass + translucent crimson tint')
    assert(has_bracket_gold and has_stem, 'pulse must render Fig.2 4-corner lock brackets and crisp 1px vertical stem')
    assert(max_wave_a > 0 and max_wave_a <= 78, 'dual-wave pulse alpha out of range: ' .. tostring(max_wave_a))

    -- (9) World-anchor follow mode + locked/reduce_motion zeroing + edge clamp
    R.reset(); R.begin(1920)
    C.reduce_motion, C.waist_motion, C.waist_strength, C.follow_mode = false, true, 1.0, 'world'
    local ms = { now = 70.0, avatar = 204, weapon = 1, valid_hp = true, health = 0.9,
        rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {},
        position = { x = 0, y = 0, z = 0 }, forward = { x = 0, y = 1, z = 0 }, aiming = false }
    R.dirty = true; R.hud(ms)
    local x0 = R.LAY.x
    ms.now = 70.12; ms.world_anchor_x = x0 + 95; ms.world_anchor_y = R.LAY.y - 40; R.hud(ms)
    ms.now = 70.24; R.hud(ms)
    assert(R.LAY.x > x0 + 8 and R.LAY.x + R.LAY.total_w <= 1915, 'world anchor must smoothly track and clamp on-screen')
    local prev_fm = C.follow_mode
    C.follow_mode = 'locked'; R.hud(ms)
    assert(R.LAY.x == x0 and R.LAY.par_x == 0, 'follow_mode=locked must lock panel stationary')
    C.follow_mode = prev_fm
    C.reduce_motion = true; R.hud(ms)
    assert(R.LAY.par_x == 0 and R.LAY.par_y == 0, 'reduce_motion must zero parallax')
    C.reduce_motion = false

    -- (10) One-shot unknown stratagem logger
    if type(hud.stratagem_icons) == 'table' then
        local seen = {}
        hud.stratagem_icons.reset_unknown_log()
        hud.stratagem_icons.on_unknown = function(info) seen[#seen + 1] = info end
        hud.stratagem_icons.resolve({ name = 'shield_breaker_live_test', type = 999 })
        hud.stratagem_icons.resolve({ name = 'shield_breaker_live_test', type = 999 })
        assert(#seen == 1 and seen[1].type == 999, 'on_unknown must fire exactly once per unknown key')
    end

    -- (11) RawData 1.007.200 objective armor_set IDs & weakspot hashes
    assert(A.armor_boost(1010744048) == 1.3 and A.armor_boost(-622549180) == 1.3)
    assert(A.armor_boost(1247043334) == 1.2 and A.armor_boost(-972263315) == 1.2)
    assert(R.WEAKSPOT_HASHES['2354409673'] and R.WEAKSPOT_HASHES['2601604451'] and R.WEAKSPOT_HASHES['2976822860'])
    assert(R.classify_zone({ name = 'zone_2354409673', damage = 50 }) == 'weakspot')
    assert(R.classify_zone({ name = 'helmet', damage = 50 }) == 'armor')
    assert(R.classify_zone({ name = 'head', damage = 50 }) == 'head')
    R.reset()
end

-- 2.8.5 regression suite:
--   1) M3.project_fn 2560x1440 (px=0.75, py=0.75) scaling + depth <= 0.5 backface culling
--   2) Pulse Fig.2 4-corner bracket translucent holo backing (alpha 42-62)
--   3) enemy_name tail lookup for charger_tier2 + internal codename blocking
--   4) hitmarker_anchor dual-mode switch ('fixed' screen center default vs 'reticle')
--   5) scan3d hidden modes (0.01 enemy ground rings & -20 vertical holo pillars) + one-shot logs
--   6) Slice B stratagem holo pillar + countdown, Slice C rangefinder, Slice D ground compass
do
    -- (1) 2560x1440 reference coordinate scaling & behind-camera culling
    local S = hud.state
    local prev_sr, prev_cam, prev_fwd, prev_sc = rawget(_G, 'stingray'), S.aim_cam, S.aim_fwd, screen
    screen = { w = 1920, h = 1080, pixel_w = 2560, pixel_h = 1440 }
    R.reset(); R.begin(2560)
    assert(math.abs(R.px - 0.75) < 1e-4 and math.abs(R.py - 0.75) < 1e-4)
    _G.stingray = {
        Application = { main_world = function() return 'mw' end },
        World = { units_by_resource = function() return { 'cam_u' } end },
        Unit = { camera = function() return 'cam' end },
        Vector3 = function(x, y, z) return { x = x, y = y, z = z } end,
        Camera = { world_to_screen = function(_, v) return { x = 1600, y = 400 } end },
    }
    S.aim_cam = { x = 0, y = 0, z = 1 }
    S.aim_fwd = { x = 0, y = 1, z = 0 }
    S.hud_world, S.hud_world_t = 'mw', (S.now or 0) - 10
    S.cam_cache, S.cam_frame = nil, nil
    local rx, ry, dep = R.project_fn(0, 20, 1)
    assert(rx and ry and math.abs(rx - 1200) < 0.01 and math.abs(ry - 780) < 0.01 and math.abs(dep - 20) < 0.01,
        'project_fn must scale physical 2560x1440 -> 1920x1080 ref px and flip Y, got ' .. tostring(rx) .. ',' .. tostring(ry))
    assert(R.project_fn(0, -5, 1) == nil, 'project_fn must cull behind-camera depth <= 0.5')
    _G.stingray, S.aim_cam, S.aim_fwd, screen = prev_sr, prev_cam, prev_fwd, prev_sc
    S.cam_cache = nil
    R.reset(); R.begin(1920)

    -- (2) Pulse Fig.2 bracket translucent holo backing tile check
    local P3 = hud.pulse
    P3.reset()
    local pb_s = { now = 80.0, avatar = 301, weapon = 1, valid_hp = true, health = 0.9,
        rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {},
        pulse_entities = { { x = 0, y = 12, z = 0.6, max_health = 2200, dist = 12, t = 80.0, reveal_age = 0.55 } },
        project_fn = function() return 960, 400, 12 end }
    R.dirty = true; R.hud(pb_s)
    local has_backing = false
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'rect' and d.color and d.color[1] == 229 and d.color[2] == 184 and d.color[3] == 66 then
            local a = d.color[4] or 0
            if a >= 40 and a <= 62 and d.w >= 8 and d.h >= 8 then has_backing = true end
        end
    end
    assert(has_backing, 'pulse 4-corner bracket must include translucent holo backing (alpha 42-62)')

    -- (3) Enemy tail lookup for charger_tier2 & internal codename blocking
    C.ui_lang = 'bi'
    assert(hud.enemy_name({ name = 'charger_tier2' }) == '巨兽级强袭虫', 'charger_tier2 must map to 巨兽级强袭虫')
    assert(hud.enemy_name({ display_name = 'charger_tier2' }) == '巨兽级强袭虫')
    assert(hud.enemy_name({ name = 'unknown_bot_variant_99' }) == '敌人', 'unknown codename must not leak raw')
    assert(hud.enemy_name({ name = 'torso' }) == '敌人', 'torso must not leak')
    C.ui_lang = 'en'
    assert(hud.enemy_name({ name = 'charger_tier2' }) == 'CHARGER', 'EN mode must format charger_tier2 cleanly')
    assert(hud.enemy_name({ name = 'torso' }) == 'HOSTILE')
    C.ui_lang = 'bi'

    -- (4) hitmarker_anchor dual-mode switch ('fixed' screen center vs 'reticle')
    R.reset(); R.begin(1920)
    C.hitmarker = true; C.hitmarker_anchor = 'fixed'
    local ha_s = { now = 81.0, avatar = 302, weapon = 1, valid_hp = true, health = 0.9,
        rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {},
        cross_x = 1220, cross_y = 320, ret_x = 1320, ret_y = 280,
        hitm = { kind = 'kill', t0 = 80.96 } }
    R.dirty = true; R.hud(ha_s)
    local at_mid, at_ret = 0, 0
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'line' and d.color and ((d.color[1] == 216 and d.color[2] == 52 and d.color[3] == 64) or (d.color[1] == 195 and d.color[2] == 56 and d.color[3] == 72)) then
            if math.abs(d.x - 960) < 40 and math.abs(d.y - 540) < 40 then at_mid = at_mid + 1 end
            if math.abs(d.x - 1320) < 40 and math.abs(d.y - 280) < 40 then at_ret = at_ret + 1 end
        end
    end
    assert(at_mid >= 4 and at_ret == 0, 'hitmarker_anchor=fixed must stay dead-center even when cross_x/ret_x move')
    C.hitmarker_anchor = 'reticle'
    R.dirty = true; R.hud(ha_s)
    local at_ret2 = 0
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'line' and d.color and ((d.color[1] == 216 and d.color[2] == 52 and d.color[3] == 64) or (d.color[1] == 195 and d.color[2] == 56 and d.color[3] == 72)) then
            if math.abs(d.x - 1320) < 40 and math.abs(d.y - 280) < 40 then at_ret2 = at_ret2 + 1 end
        end
    end
    assert(at_ret2 >= 4, 'hitmarker_anchor=reticle must track ret_x/ret_y')
    C.hitmarker_anchor = 'fixed'

    -- (5) Slice A scan_root 0-byte hidden modes (0.01 rings & -20 pillars)
    local S3 = R.scan3d
    C.pulse_3d_rings, C.holo_pillars = true, true
    local fq, fn = S3.build_fx_quads({
        pulse_entities = { { x = 10, y = 20, z = 0, max_health = 2200, t = 82.0 } },
        jammers = { { x = 40, y = 50, z = 0 } },
        nearest_places = { { kind = 75, x = 80, y = 10, z = 0 } },
    }, 82.0)
    assert(fn == 3 and fq[1].mode == 0.01 and fq[2].mode == -20 and fq[3].mode == -20, 'scan3d FX modes mismatch')

    -- (6) Slice C rangefinder + Slice D ground compass + Slice B stratagem pillar ETA
    R.reset(); R.begin(1920)
    C.rangefinder, C.ground_compass = true, true
    local fc_s = { now = 83.0, avatar = 303, in_mission = true, ui_open = false, settled = true,
        valid_hp = true, health = 0.9, rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {},
        position = { x = 0, y = 0, z = 0 },
        aim_raw = { camera_hit = true, impact = { x = 0, y = 39.5, z = 0 } },
        strikes = { { kind = 'barrage', danger = 6, center = { x = -4, y = 14, z = 0 }, eta = 3.2 } },
        project_fn = function(x, y, z) local dd = y + 4; return dd > 0.5 and (960 + x * 460 / dd) or nil, dd > 0.5 and (560 - (z - 1.1) * 460 / dd) or nil, dd end }
    C.ui_lang = 'bi'
    R.dirty = true; R.hud(fc_s)
    local has_rf, has_north, has_eta = false, false, false
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'image' and d.name and d.name:find('/img/glyph_051', 1, true) then has_rf = true end
        if d.kind == 'text' and d.name == '39.5 米' then error('rangefinder must use Waist.glyph, not system text') end
        if d.kind == 'text' and d.name == '北' then has_north = true end
        if d.kind == 'image' and d.name and d.name:sub(-9) == 'glyph_058' then has_eta = true end -- ':' in 00:03
    end
    assert(has_rf and has_north and has_eta, string.format('missing rf=%s north=%s eta=%s', tostring(has_rf), tostring(has_north), tostring(has_eta)))
    assert(specs['division_hud.hitmarker_anchor'] and specs['division_hud.pulse_3d_strength'] and specs['division_hud.rangefinder'] and specs['division_hud.ground_compass'])
    R.reset()
end

-- 2.8.6 regression suite:
--   1) scan3d callable/__call/rawget(_G) probe + per-field type diag + amber strike 3D scan rings
--   2) M.get_camera() debug_camera_pose selection + +/-45 deg camera rotation invariance
--   3) Brightened, thicker Arc.draw_compass (#F8FAFC / #E86C2A North / shadow backing)
--   4) Pulse progressive reveal (0.05s fuzzy expanded -> 0.55s tight crisp lock)
--   5) siege_engine bypasses sealed (enemy_name / mark_prewarm / Pulse.poll)
--   6) Arc.draw_strikes skips duplicate 2D rings when ctx.scan3d_strikes_live=true
do
    local S3, P3, A = R.scan3d, hud.pulse, hud.arc
    local S = hud.state

    -- (1) scan3d callable/__call + global rawget(_G, 'ProceduralMesh') + per-field diag + strike rings
    local callable_v3 = setmetatable({}, { __call = function(_, x, y, z) return { x, y, z } end })
    local prev_pm = rawget(_G, 'ProceduralMesh')
    _G.ProceduralMesh = {
        MO_VIEWPORT_VISIBLE_FLAG = 1, MO_TRIANGLE_LIST = 1, MO_VIEWPORT_CONTEXT = 1,
        create = function() return {} end, set_materials = function() return true end,
        set_visibility = function() return true end, set_bounding_box = function() return true end,
        set_batch_info = function() return true end, add_resource = function() return true end,
    }
    local sr_alt = {
        RenderBuffer = {
            format = function() return 1 end, create_description = function() return {} end,
            create_buffer = function() return {} end, update_buffer = function() return true end,
        },
        World = { spawn_unit = function() return {} end },
        Vector3 = callable_v3,
    }
    local ok_api, _, _, _, _, diag_ok = S3.has_native_api(sr_alt)
    assert(ok_api, 'scan3d must accept __call Vector3 & global ProceduralMesh: ' .. tostring(diag_ok))
    _G.ProceduralMesh = prev_pm
    local ok_bad, _, _, _, _, diag_bad = S3.has_native_api({ RenderBuffer = {}, World = {} })
    assert(not ok_bad and diag_bad:find('RB.create_buffer=nil', 1, true), 'diag_str must list exact missing fields: ' .. tostring(diag_bad))
    local sq, sn = S3.build_fx_quads({
        strikes = { { kind = 'barrage', center = { x = 5, y = 10, z = 0 }, danger = 8 } },
    }, 90.0)
    assert(sn == 1 and sq[1].mode == 0.01 and sq[1].col[1] == 232 and sq[1].col[2] == 108 and sq[1].col[3] == 42,
        'strike 3D ring must use mode 0.01 & TD2 amber #E86C2A')

    -- (2) debug_camera_pose selection + +/-45 deg camera rotation invariance
    local prev_sr, prev_sc = rawget(_G, 'stingray'), screen
    screen = { w = 1920, h = 1080, pixel_w = 1920, pixel_h = 1080 }
    local cam_yaw = 0
    local function rot_fwd(yaw) return { x = math.sin(yaw), y = math.cos(yaw), z = 0 } end
    local function cam_pose_for(yaw) return { t = { x = 0, y = 0, z = 1 }, f = rot_fwd(yaw) } end
    local c_decoy, c_main = { id = 'decoy' }, { id = 'main' }
    _G.stingray = {
        Application = { main_world = function() return 'mw' end },
        World = {
            units_by_resource = function() return { 'u_decoy', 'u_main' } end,
            debug_camera_pose = function() return cam_pose_for(cam_yaw) end,
        },
        Unit = {
            camera = function(u) return (u == 'u_main') and c_main or c_decoy end,
        },
        Matrix4x4 = {
            translation = function(p) return p.t end,
            forward = function(p) return p.f end,
        },
        Vector3 = function(x, y, z) return { x = x, y = y, z = z } end,
        Camera = {
            world_pose = function(c) return (c == c_main) and cam_pose_for(cam_yaw) or { t = { x = 50, y = 50, z = 10 }, f = { x = 0, y = -1, z = 0 } } end,
            world_to_screen = function(_, v)
                local f = rot_fwd(cam_yaw)
                local rx, ry = f.y, -f.x
                local dx, dy = v.x, v.y
                local dep = dx * f.x + dy * f.y
                local side = dx * rx + dy * ry
                if dep <= 0.1 then return { x = -9999, y = -9999 } end
                return { x = 960 + (side / dep) * 600, y = 540 - (v.z - 1) * 400 / dep }
            end,
        },
    }
    S.hud_world, S.hud_world_t = 'mw', -10
    S.now = 91.0; S.cam_cache, S.cam_frame = nil, nil
    cam_yaw = math.rad(-45)
    local x_left = R.project_fn(0, 10, 1)
    S.now = 91.1; S.cam_cache, S.cam_frame = nil, nil
    cam_yaw = math.rad(45)
    local x_right = R.project_fn(0, 10, 1)
    assert(S.active_cam_src == 'debug_camera_pose', 'must select active camera via debug_camera_pose')
    assert(x_left and x_right and x_left > 1100 and x_right < 820,
        'world North (0,10,1) must swing across screen opposite +/-45 deg camera yaw: ' .. tostring(x_left) .. ' vs ' .. tostring(x_right))
    _G.stingray, screen = prev_sr, prev_sc
    S.cam_cache, S.cam_frame = nil, nil

    -- (3) Brightened, thicker ground compass check
    local c_lines, has_w, has_a, has_sh = 0, false, false, false
    local max_th = 0
    local cctx = {
        line = function(_, _, _, _, th, col, a)
            c_lines = c_lines + 1
            if th > max_th then max_th = th end
            if col[1] == 248 and col[2] == 250 and col[3] == 252 and a >= 168 then has_w = true end
            if col[1] == 232 and col[2] == 108 and col[3] == 42 and a >= 240 then has_a = true end
            if col[1] == 10 and col[2] == 12 and col[3] == 16 and a >= 120 then has_sh = true end
        end,
        label = function() end,
        project = function(x, y, z) return 960 + x * 40, 540 - y * 40, 10 end,
        s = 1.0,
    }
    A.draw_compass(cctx, { x = 0, y = 0, z = 0 }, {}, 'bi')
    assert(c_lines == 48 and has_w and has_a and has_sh and max_th >= 4.2, 'compass brightness/thickness/shadow check failed')

    -- (4) Pulse progressive reveal (0.05s fuzzy capture vs 0.55s crisp tight lock)
    R.reset(); R.begin(1920); P3.reset()
    local function sample_reveal(rage)
        R.reset(); R.begin(1920)
        R.dirty = true
        R.hud({ now = 92.0, avatar = 310, valid_hp = true, health = 0.9, rounds = 20, capacity = 30,
            mags = 3, grenades = 2, stims = 4, stratagems = {},
            pulse_entities = { { entity = 'r1', x = 0, y = 12, z = 0.6, max_health = 2200, dist = 12, t = 92.0, reveal_age = rage } },
            project_fn = function() return 960, 400, 12 end })
        local max_br, has_fog, stems = 0, false, 0
        for _, d in ipairs(R.canvas_top.draws) do
            if d.kind == 'line' and d.color and d.color[1] == 229 and d.color[2] == 184 and d.color[3] == 66 then
                local dx = math.abs(d.x - 960)
                if dx > max_br then max_br = dx end
                if d.opts and math.abs(d.x - d.opts[1]) < 0.1 and math.abs(d.y - d.opts[2]) > 8 then stems = stems + 1 end
            elseif d.kind == 'image' and d.name and d.name:sub(-8) == 'td2_body' then
                has_fog = true
            end
        end
        return max_br, has_fog, stems
    end
    local br_fuzzy, fog_fuzzy = sample_reveal(0.05)
    local br_lock, fog_lock, stem_lock = sample_reveal(0.55)
    assert(br_fuzzy > br_lock + 3 and fog_fuzzy and not fog_lock and stem_lock >= 1,
        string.format('reveal failed: fuzzy=(%.1f,%s) lock=(%.1f,%s,%d)', br_fuzzy, tostring(fog_fuzzy), br_lock, tostring(fog_lock), stem_lock))

    -- (5) siege_engine codename bypasses sealed
    C.ui_lang = 'bi'
    assert(hud.enemy_name({ name = 'siege_engine' }) == '噪轰引擎')
    assert(hud.enemy_name({ semantic_id = 'enemy/v1/automatons/siege_engine' }) == '噪轰引擎')
    C.ui_lang = 'en'
    assert(hud.enemy_name({ name = 'siege_engine' }) == 'SIEGE ENGINE')
    C.ui_lang = 'bi'
    P3.reset()
    P3.poll({ entities = function() return { { entity = 'se1', name = 'siege_engine', max_health = 2200, position = { x = 1, y = 10, z = 0 } } } end },
        { x = 0, y = 0, z = 0 }, 95.0, true)
    assert(P3.state().entities[1].name == '噪轰引擎', 'Pulse.poll leaked raw siege_engine: ' .. tostring(P3.state().entities[1].name))

    -- (6) Arc.draw_strikes skips 2D rings when ctx.scan3d_strikes_live=true
    local n_live, n_fb = 0, 0
    local function count_strike_lines(live_flag)
        local cnt = 0
        A.draw_strikes({
            scan3d_strikes_live = live_flag,
            line = function() cnt = cnt + 1 end,
            glyph = function() end,
            project = function(x, y, z) return 960 + x * 20, 540 - z * 20, y + 4 end,
            s = 1.0,
        }, { { kind = 'barrage', center = { x = 0, y = 10, z = 0 }, danger = 6, eta = 3.0 } }, {})
        return cnt
    end
    n_live = count_strike_lines(true)
    n_fb = count_strike_lines(false)
    assert(n_live > 0 and n_fb > n_live + 10, string.format('3D/2D strike ring handoff failed: live=%d fb=%d', n_live, n_fb))
    R.reset()
end

-- 2.8.7 regression suite:
--   1) P0 Y-flip proof (me_feet bottom-left -> lower half, me_head above me_feet) + proj_diag fields
--   2) Per-render-frame camera cache (M3.cam_seq) never stalls at 10Hz tick S.now
--   3) 3-wave chained pulse scan (3.55s cadence, 1.00/0.78/0.56 gain) + 0.22s segmented shock arc
--   4) scan3d upgraded WIDTH=2.2, STRENGTH=4.8, gain scaling preserved
--   5) Punchy kill/head hitmarkers (1.38x pop, 0.40s linger, shock ring, 0.06s head white core)
--   6) Ground compass bold strokes (2.6/3.4/4.2*s, shadow +1.4*s, labels 13/15*s)
do
    local S = hud.state
    local P3 = hud.pulse
    local S3 = R.scan3d
    local A = R.arc

    -- (1) Y-flip proof & proj_diag
    local prev_sr, prev_sc, prev_player = rawget(_G, 'stingray'), screen, S.player
    screen = { w = 1920, h = 1080, pixel_w = 1920, pixel_h = 1080 }
    local cam_calls = 0
    _G.stingray = {
        Application = { main_world = function() return 'mw287' end },
        World = {
            units_by_resource = function() cam_calls = cam_calls + 1; return { 'u_main' } end,
            debug_camera_pose = function() return { t = { x = 0, y = -8, z = 2 }, f = { x = 0, y = 1, z = 0 } } end,
        },
        Unit = { camera = function() return { id = 'c287' } end },
        Matrix4x4 = { translation = function(p) return p.t end, forward = function(p) return p.f end },
        Vector3 = function(x, y, z) return { x = x, y = y, z = z } end,
        Camera = {
            world_pose = function() return { t = { x = 0, y = -8, z = 2 }, f = { x = 0, y = 1, z = 0 } } end,
            -- Bottom-left origin (Y-up): higher world z -> larger raw y
            world_to_screen = function(_, v) return { x = 960 + v.x * 20, y = 200 + v.z * 177.78 } end,
        },
    }
    S.hud_world, S.hud_world_t = 'mw287', -10
    S.player = { position = { x = 0, y = 0, z = 0 } }
    S.proj_diag_logged = false
    S.cam_cache, S.cam_frame = nil, nil
    R.cam_seq = 1
    local _, vy_feet = R.project_fn(0, 0, 0)
    local _, vy_head = R.project_fn(0, 0, 1.8)
    assert(vy_feet and vy_head and vy_feet > 700 and vy_head < vy_feet,
        string.format('Y-flip failed: feet=%.1f head=%.1f (expected head < feet & feet in lower screen)', vy_feet or -1, vy_head or -1))
    assert(S.proj_diag_logged == true and S.cam_cache_mode == 'render_seq')
    -- (2) Same cam_seq hits cache; bumped cam_seq refreshes even when S.now stays constant
    local calls_before = cam_calls
    S.now = 100.0
    hud.mod.get_camera()
    assert(cam_calls == calls_before, 'same cam_seq must reuse frame camera cache')
    R.cam_seq = 2
    hud.mod.get_camera()
    assert(cam_calls == calls_before + 1, 'bumped cam_seq must refresh camera even if S.now is unchanged')
    _G.stingray, screen, S.player = prev_sr, prev_sc, prev_player
    S.cam_cache, S.cam_frame, R.cam_seq = nil, nil, nil

    -- (3) 3-wave chained pulse scan + 0.22s center shock arc
    P3.reset()
    local prev_waves = C.pulse_waves
    local prev_s3_start = S3.start
    local s3_calls, cue_calls = {}, 0
    local prev_cue_fn = hud.cue and hud.cue.on_pulse_scan
    S3.start = function(t, pos, col, gain) s3_calls[#s3_calls + 1] = { t = t, gain = gain } end
    if hud.cue then hud.cue.on_pulse_scan = function() cue_calls = cue_calls + 1 end end
    C.pulse_waves = 3
    P3.manual_trigger(10.0, 4, false)
    assert(#s3_calls == 1 and math.abs(s3_calls[1].gain - 1.0) < 1e-4)
    local pst = P3.state()
    assert(pst.wave_idx == 1 and pst.waves_total == 3 and math.abs(pst.next_wave_t - 13.55) < 1e-4)
    R.reset(); R.begin(1920); R.dirty = true
    R.hud({ now = 13.60, avatar = 401, valid_hp = true, health = 0.9, rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {} })
    assert(pst.wave_idx == 2 and #s3_calls == 2 and math.abs(s3_calls[2].gain - 0.78) < 1e-4)
    R.dirty = true
    R.hud({ now = 17.20, avatar = 401, valid_hp = true, health = 0.9, rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {} })
    assert(pst.wave_idx == 3 and pst.next_wave_t == nil and #s3_calls == 3 and math.abs(s3_calls[3].gain - 0.56) < 1e-4)
    assert(cue_calls <= 1, 'follow-up pulse waves must not re-fire voice cues')
    S3.start = prev_s3_start
    if hud.cue then hud.cue.on_pulse_scan = prev_cue_fn end
    -- Shock arc visible at age=0.06, gone at age=0.30
    local function count_shock_lines(age)
        R.reset(); R.begin(1920); R.dirty = true
        R.hud({ now = 20.0 + age, avatar = 402, valid_hp = true, health = 0.9, rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {},
            pulse_wave_t0 = 20.0 })
        local cnt, max_a = 0, 0
        for _, d in ipairs(R.canvas_top.draws) do
            if d.kind == 'line' and d.color and ((d.color[1] == 255 and d.color[2] == 248 and d.color[3] == 236)
                or (d.color[1] == 232 and d.color[2] == 128 and d.color[3] == 52)) then
                cnt = cnt + 1
                if (d.color[4] or 0) > max_a then max_a = d.color[4] or 0 end
            end
        end
        return cnt, max_a
    end
    local sc_on, sa_on = count_shock_lines(0.06)
    local sc_off = count_shock_lines(0.30)
    assert(sc_on >= 8 and sa_on <= 185 and sc_off == 0,
        string.format('pulse shock arc mismatch: on=%d (a=%d) off=%d', sc_on, sa_on, sc_off))
    C.pulse_waves = prev_waves

    -- (4) scan3d upgraded parameters
    assert(S3.WIDTH == 2.2 and S3.STRENGTH == 4.8 and S3.WAVE_COUNT == 3 and S3.WAVE_INTERVAL == 3.55)

    -- (5) Punchy kill & head hitmarkers
    local function draw_hm(kind, age)
        R.reset(); R.begin(1920); R.dirty = true
        R.hud({ now = 30.0 + age, avatar = 403, valid_hp = true, health = 0.9, rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {},
            hitm = { kind = kind, t0 = 30.0 } })
        local ring_n, white_n, max_ra, kill_n = 0, 0, 0, 0
        for _, d in ipairs(R.canvas_top.draws) do
            if d.kind == 'line' and d.color then
                if d.color[1] == 216 and d.color[2] == 52 and d.color[3] == 64 then kill_n = kill_n + 1 end
                if d.color[1] == 255 and d.color[2] == 230 and d.color[3] == 200 then
                    ring_n = ring_n + 1
                    if (d.color[4] or 0) > max_ra then max_ra = d.color[4] or 0 end
                end
                if d.color[1] == 255 and d.color[2] == 255 and d.color[3] == 255 then white_n = white_n + 1 end
            end
        end
        return kill_n, ring_n, max_ra, white_n
    end
    local kn1, rn1, mra1 = draw_hm('kill', 0.05)
    local kn2, rn2 = draw_hm('kill', 0.35)
    local _, _, _, hwn = draw_hm('head', 0.03)
    assert(kn1 >= 4 and rn1 >= 12 and mra1 <= 160 and kn2 >= 4 and rn2 == 0 and hwn >= 4,
        string.format('2.8.7 hitmarker failed: k1=%d r1=%d ra=%d k2=%d r2=%d hw=%d', kn1, rn1, mra1, kn2, rn2, hwn))

    -- (6) Ground compass bolder strokes & enlarged labels
    local ths, lbl_sz = {}, {}
    A.draw_compass({
        line = function(_, _, _, _, th) ths[string.format('%.1f', th)] = true end,
        label = function(_, _, _, sz) lbl_sz[string.format('%.0f', sz)] = true end,
        project = function(x, y) return 960 + x * 40, 540 - y * 40, 10 end,
        s = 1.0,
    }, { x = 0, y = 0, z = 0 }, {}, 'bi')
    assert(ths['2.6'] and ths['3.4'] and ths['4.2'] and ths['4.0'] and ths['4.8'] and ths['5.6'], 'compass stroke widths mismatch')
    assert(lbl_sz['13'] and lbl_sz['15'], 'compass label sizes mismatch')
    R.reset()
end

-- 2.8.8 regression suite:
--   1) Rangefinder uses Waist.glyph (never system text) and avoids the top backpack rail end-cap
--   2) Threat banner (bi/zh) splits out %02d via Waist.glyph centered between Chinese prefix/suffix
--   3) Floating damage column sits in the upper-right safe zone: zero overlap with waist panel & yt >= 140
do
    local S = hud.state
    local P3 = hud.pulse

    -- (1) Rangefinder renders 18.2M via Waist.glyph images (never system text) & clears backpack rail
    R.reset(); R.begin(1920)
    C.ui_lang = 'bi'; C.rangefinder = true
    R.dirty = true
    R.hud({ now = 40.0, avatar = 501, in_mission = true, ui_open = false, settled = true,
        valid_hp = true, health = 0.9, rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {},
        position = { x = 0, y = 0, z = 0 },
        aim_raw = { camera_hit = true, impact = { x = 0, y = 18.2, z = 0 } } })
    local sys_rf_hit, has_m, has_dot, rf_min_x, rf_max_x = false, false, false, 99999, -1
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'text' and d.name and d.name:find('18.2', 1, true) then sys_rf_hit = true end
        if d.kind == 'image' and d.name and math.abs(d.y - (R.sh * 0.5 + 14 * R.s)) < 12 then
            if d.name:find('/img/glyph_077', 1, true) then has_m = true end
            if d.name:find('/img/glyph_046', 1, true) then has_dot = true end
            if d.name:find('/img/glyph_', 1, true) then
                if d.x < rf_min_x then rf_min_x = d.x end
                if d.x + (d.w or 0) > rf_max_x then rf_max_x = d.x + (d.w or 0) end
            end
        end
    end
    local g_lay = R.LAY
    assert(g_lay and g_lay.x and g_lay.total_w, 'waist layout missing after R.hud')
    assert(has_m and has_dot and not sys_rf_hit, 'rangefinder must render 18.2M with Waist.glyph, not system text')
    assert(rf_max_x < g_lay.x or rf_min_x < R.sw * 0.5,
        string.format('rangefinder must clear backpack rail left edge: [%.1f, %.1f] lay.x=%.1f', rf_min_x, rf_max_x, g_lay.x))

    -- (2) Threat banner bi/zh splits %02d via Waist.glyph ('0'=glyph_048, '9'=glyph_057) between prefix/suffix
    R.reset(); R.begin(1920); P3.reset()
    C.ui_lang = 'bi'
    R.dirty = true
    R.hud({ now = 41.0, avatar = 502, in_mission = true, ui_open = false, settled = true,
        valid_hp = true, health = 0.9, rounds = 20, capacity = 30, mags = 3, grenades = 2, stims = 4, stratagems = {},
        pulse_banner_t0 = 40.0, pulse_count = 9 })
    local pre_x, suf_x, zero_x, nine_x
    for _, d in ipairs(R.canvas_top.draws) do
        if d.kind == 'text' then
            if d.name == '侦测到' then pre_x = d.x end
            if d.name == '个威胁' then suf_x = d.x end
        elseif d.kind == 'image' and d.name then
            if d.name:find('/img/glyph_048', 1, true) then zero_x = d.x end
            if d.name:find('/img/glyph_057', 1, true) then nine_x = d.x end
        end
    end
    assert(pre_x and zero_x and nine_x and suf_x and pre_x < zero_x and zero_x < nine_x and nine_x < suf_x,
        string.format('bi/zh threat banner must split 09 into Waist.glyph: pre=%s 0=%s 9=%s suf=%s',
            tostring(pre_x), tostring(zero_x), tostring(nine_x), tostring(suf_x)))

    -- (3) Floating damage column upper-right safe zone: zero waist overlap & yt >= 140
    C.damage.layout = 'column'
    local saved_dmg, saved_now = S.dmg, S.now
    S.now = 50.0
    S.dmg = {}
    for i = 1, 9 do
        S.dmg[i] = { d = 100 + i * 25, t0 = 50.0 - i * 0.05, pop_t = 50.0 - i * 0.05, tier = (i >= 7 and 4 or 1) }
    end
    local bd = R.build_damage
    if not bd then
        hud.tick(0.016)
        bd = R.build_damage
    end
    assert(type(bd) == 'function', 'RenderM3.build_damage must be exposed for regression verification')
    local col_out = bd()
    assert(col_out and #col_out == 9, 'expected 9 floating damage column rows')
    local waist_right = g_lay.x + g_lay.total_w
    for i = 1, #col_out do
        local e = col_out[i]
        local yt = R.sh - e.y - e.s
        assert(e.x >= waist_right + 12, string.format('damage column overlaps waist panel: x=%.1f <= %.1f', e.x, waist_right + 12))
        assert(yt >= 140, string.format('damage column intrudes on top-right native tracker: yt=%.1f < 140', yt))
    end
    S.dmg, S.now = saved_dmg, saved_now
    R.reset()
end

-- 2.8.9 regression suite:
--   1) M.get_camera() fast-path validates cached handle with 0 units_by_resource rescans on steady frames
--   2) perf_preset option exists and switches 'balanced' <-> 'low'
--   3) scan3d.stats() returns numeric counters & idle frame stays silent
do
    local S = hud.state
    local S3 = R.scan3d
    local prev_sr, prev_sc = rawget(_G, 'stingray'), screen
    screen = { w = 1920, h = 1080, pixel_w = 1920, pixel_h = 1080 }
    local res_calls, pose_calls = 0, 0
    local cam_units = {}
    local cam_objs = {}
    for i = 1, 41 do
        local u = { idx = i }
        cam_units[i] = u
        cam_objs[u] = { idx = i }
    end
    local yaw = 0
    local function fwd() return { x = math.sin(yaw), y = math.cos(yaw), z = 0 } end
    _G.stingray = {
        Application = { main_world = function() return 'mw289' end },
        World = {
            units_by_resource = function() res_calls = res_calls + 1; return cam_units end,
            debug_camera_pose = function() return { t = { x = 0, y = 0, z = 2 }, f = fwd() } end,
        },
        Unit = { camera = function(u) return cam_objs[u] end },
        Matrix4x4 = { translation = function(p) return p.t end, forward = function(p) return p.f end },
        Camera = {
            world_pose = function(c)
                pose_calls = pose_calls + 1
                if c.idx == 41 then return { t = { x = 0, y = 0, z = 2 }, f = fwd() } end
                return { t = { x = 99, y = 99, z = 9 }, f = { x = 0, y = -1, z = 0 } }
            end,
        },
    }
    S.hud_world, S.hud_world_t = 'mw289', 0
    S.cam_cache, S.cam_frame, S.cam_world, S.cam_rescan_t = nil, nil, nil, 0
    S.now = 10.0; R.cam_seq = 1
    local c1 = hud.mod.get_camera()
    assert(c1 and c1.idx == 41 and res_calls == 1, 'initial lookup must select camera #41 in 1 rescan')
    local base_res = res_calls
    local base_pose = pose_calls
    -- 10 flicking frames within 1.0s must validate cached handle directly with 0 rescans & 1 pose check/frame
    for f = 1, 10 do
        yaw = f * 0.1
        S.now = 10.0 + f * 0.016
        R.cam_seq = 1 + f
        local cf = hud.mod.get_camera()
        assert(cf and cf.idx == 41, 'cached active camera must stay locked during flick')
    end
    assert(res_calls == base_res, 'steady camera frames must NOT call units_by_resource, got ' .. tostring(res_calls - base_res))
    assert(pose_calls - base_pose == 10, 'expected 1 pose check per frame, got ' .. tostring(pose_calls - base_pose))
    -- Switching camera pose mismatch triggers immediate rescan
    yaw = 0.0
    local orig_wp = _G.stingray.Camera.world_pose
    _G.stingray.Camera.world_pose = function(c)
        if c.idx == 1 then return { t = { x = 0, y = 0, z = 2 }, f = fwd() } end
        return { t = { x = 99, y = 99, z = 9 }, f = { x = 0, y = -1, z = 0 } }
    end
    S.now = 10.5; R.cam_seq = 20
    local c2 = hud.mod.get_camera()
    assert(c2 and c2.idx == 1 and res_calls == base_res + 1, 'pose mismatch must immediately rescan & recover')
    _G.stingray.Camera.world_pose = orig_wp
    _G.stingray, screen = prev_sr, prev_sc
    S.cam_cache, S.cam_frame, S.cam_world, S.cam_rescan_t, R.cam_seq = nil, nil, nil, nil, nil

    -- (2) perf_preset option & callbacks
    assert(specs['division_hud.perf_preset'] and specs['division_hud.perf_preset'].type == 'choice')
    callbacks['division_hud.perf_preset'](2)
    assert(C.perf_preset == 'low')
    callbacks['division_hud.perf_preset'](1)
    assert(C.perf_preset == 'balanced')

    -- (3) scan3d stats API exists
    if S3 and type(S3.stats) == 'function' then
        local up, bb = S3.stats(true)
        assert(type(up) == 'number' and type(bb) == 'number')
    end
    R.reset()
end

-- Controlled 1080p full-panorama preview frame showcasing all DIVIhud 2.8.9 TD2 features.
screen = { w = 1920, h = 1080, pixel_w = 1920, pixel_h = 1080 }
C.scale = 0.744
C.hud_off_x, C.hud_off_y = 0, 0
C.squad.enabled = true
C.latency.enabled = true
C.comms_subtitles, C.hitmarker, C.warn_badge = true, true, true
C.pulse_scan, C.pulse_alpha, C.throw_arc = true, 1.0, true
C.ret.enabled = true
callbacks['division_hud.ui_lang'](font_profile == 'ofl' and 1 or 2)
local p_arc_pts = {}
for i = 0, 18 do
    local t = i / 18
    p_arc_pts[#p_arc_pts + 1] = { x = -1.2 - t * 3.8, y = 1.5 + t * 4.5, z = 1.1 + math.sin(t * math.pi) * 2.2 - t * 1.1 }
end
state = {
    now = 10.0, avatar = 999, weapon = 1, valid_hp = true, settled = true,
    health = 0.86, health_hp = 129, health_max = 150,
    rounds = 11, capacity = 45, mags = 5, mags_max = 8, mode = 'mag',
    backpack = { count = 3, max = 4 },
    pack_bar = { type = 'shield', fill = 0.78, low = false, recharging = true },
    grenades = 1, stims = 4,
    wm_mode = 'AUTO', wm_ammo = 'AP', wm_zero = '50m',
    cross_x = 960, cross_y = 540, ret_x = 960, ret_y = 540, ret_on = true,
    stratagems = {
        { type = 69, ready = false, cooldown_left = 1, cooldown_base = 60 },
        { type = 124, ready = false, cooldown_left = 24, cooldown_base = 60 },
        { type = 86, ready = true },
        { type = 17, ready = false, cooldown_left = 73, cooldown_base = 120 },
    },
    incoming = { [86] = 12.8 },
    nearest_places = {
        { kind = 6, name = '防空导弹站', icon = 'mist_fort', tag = 'SAM', dist = 42 },
        { kind = 13, name = '移动雷达', icon = 'mist_radar', tag = 'RADAR', dist = 118 },
        { kind = 36, name = '升旗点', icon = 'mist_evac', tag = 'FLAG', dist = 264 },
    },
    place = { kind = 6, name = '防空导弹站', start = 9.40, x = 42, y = 0, z = 0 },
    in_jammer = true,
    pulse_wave_t0 = 9.88,
    pulse_banner_t0 = 9.45,
    pulse_count = 9,
    pulse_entities = {
        { entity = 'pe1', x = -4.2, y = 12, z = 0.6, max_health = 320, dist = 12, t = 10.0, reveal_age = 0.55 },
        { entity = 'pe2', x = -1.6, y = 14, z = 0.8, max_health = 780, dist = 14, t = 10.0, reveal_age = 0.55 },
        { entity = 'pe3', x = 2.4, y = 15, z = 0.5, max_health = 2200, dist = 16, t = 10.0, reveal_age = 0.55 },
        { entity = 'pe4', x = 5.1, y = 16, z = 0.7, max_health = 400, dist = 18, t = 10.0, reveal_age = 0.08 },
    },
    position = { x = 0, y = 0, z = 0 },
    aim_raw = { camera_hit = true, impact = { x = 0, y = 39.5, z = 0 } },
    throw_arc = { pts = p_arc_pts, land = p_arc_pts[#p_arc_pts], dist = 5.0 },
    strikes = {
        { kind = 'eagle', shape = 'strafe',
          from = { x = -9, y = 19, z = 0 }, to = { x = 1, y = 17, z = 0 }, width = 4 },
        { kind = 'barrage', danger = 6, eta = 3.2, center = { x = -4.5, y = 13, z = 0 },
          next = { { x = -4.5, y = 13 } }, in_flight = { { x = -3.8, y = 13.5 } } },
    },
    project_fn = function(x, y, z)
        local dd = y + 4
        if dd <= 0.5 then return nil end
        return 960 + x * 460 / dd, 560 - (z - 1.1) * 460 / dd, dd
    end,
    caption = {
        key = 'ex_kn_taco', speaker = 'KEENER', active = true, alpha = 1, t = 1.15,
        en = "Mari's fish tacos really do hit the spot.",
        zh = '玛丽的鱼肉卷饼确实绝了。',
    },
    hitm = { kind = 'weakspot', t0 = 10.22 },
    enemies = {
        { key = 2, name = '巨兽级强袭虫', name_en = 'CHARGER', sx = 960, sy = 340, hp = 1320, max = 2200, frac = 0.60, zone_frac = 0.68 },
    },
    overhead = {
        { key = 3, name = '精英破坏者', name_en = 'DEVASTATOR', sx = 720, sy = 410, hp = 520, max = 780, frac = 0.67, zone_frac = 0.45 },
        { key = 4, name = '标准突击兵', name_en = 'TROOPER', sx = 500, sy = 455, hp = 180, max = 320, frac = 0.56 },
    },
    damage = {
        { t = '42', x = 1536, y = 583, c = { 244, 244, 242 }, a = 240, s = 22, glyph = true },
        { t = '118', x = 1536, y = 609, c = { 115, 175, 173 }, a = 245, s = 22, glyph = true },
        { t = '340', x = 1536, y = 635, c = { 226, 138, 43 }, a = 250, s = 26, glyph = true },
        { t = '920', x = 1536, y = 661, c = { 223, 67, 61 }, a = 255, s = 27, glyph = true },
    },
    players = {
        { is_local = true, slot = 0, peer = 'me', name = 'ME', health = 129, health_max = 150 },
        { is_local = false, slot = 3, peer = 'a', name = 'VIPER', health = 100, health_max = 100, booster = 1 },
        { is_local = false, slot = 2, peer = 'b', name = 'NOMAD', health = 28, health_max = 100, booster = 3 },
        { is_local = false, slot = 1, peer = 'c', name = 'GHOST', health = 72, health_max = 100, booster = 5 },
    },
    boosters = {
        { peer = 'a', booster = 1, seat = 4 },
        { peer = 'b', booster = 3, seat = 3 },
        { peer = 'c', booster = 5, seat = 2 },
    },
    latency = { local_host = false, rows = { { ms = 307 } } },
}
render(10.0)
-- Simulate stim falling edge (blue bar) + slot 1 becoming ready + enemy hit at 12.74 -> 12.90 (0.16s after hit, 0.30s mid feathered pack sheen sweep!)
state.stims = 3
state.stratagems[1].ready = true
render(12.60)
state.enemies[1].hp = 484
state.enemies[1].frac = 0.22
render(12.74)
-- 2.8.3: M3.scan3d pure Lua 5.1 Stingray ProceduralMesh/RenderBuffer tests & graceful 2D fallback
do
    local S3 = R.scan3d
    assert(S3 and S3.MATERIAL == 'content/HolographicHUD/material/scan_root')
    assert(S3.pack_rgb({ 232, 108, 42 }) == 232 + 256 * 108 + 65536 * 42)
    -- Graceful fallback when ProceduralMesh/RenderBuffer absent
    local saved_p3d = C.pulse_3d
    C.pulse_3d = true
    S3.stop()
    S3.start(100.0, { 1, 2, 3 })
    assert(not S3.step({ now = 100.3, in_mission = true, ui_open = false, world = 'w1', me_pos = { 1, 2, 3 } }, {}))
    assert(not S3.is_active(100.3))
    -- Mock native Stingray APIs
    local calls = { updated = 0, vis = {}, mats = nil, destroyed = 0, units = 0, destroyed_units = 0 }
    local mock_sr = {
        Vector3 = function(x, y, z) return { x, y, z } end,
        Unit = { alive = function() return true end },
        World = {
            spawn_unit = function(w, res) calls.units = calls.units + 1; return { w = w, res = res } end,
            destroy_unit = function() calls.destroyed_units = calls.destroyed_units + 1 end,
        },
        RenderBuffer = {
            RB_FLOAT_COMPONENT = 1, RB_POSITION_SEMANTIC = 1, RB_NORMAL_SEMANTIC = 2, RB_TEXCOORD_SEMANTIC = 3,
            RB_VERTEX_DESCRIPTION = 1, RB_VALIDITY_UPDATABLE = 1, RB_VALIDITY_STATIC = 2,
            RB_VERTEX_BUFFER_VIEW = 1, RB_INDEX_BUFFER_VIEW = 2,
            format = function() return 99 end,
            create_description = function() return { kind = 'decl' } end,
            create_buffer = function() return { kind = 'buf' } end,
            update_buffer = function(_, _, arr) calls.updated = calls.updated + 1; if #arr == 60 then calls.last_v = arr end; return true end,
            destroy_buffer = function() calls.destroyed = calls.destroyed + 1 end,
            destroy_description = function() calls.destroyed = calls.destroyed + 1 end,
        },
        ProceduralMesh = {
            MO_VIEWPORT_VISIBLE_FLAG = 1, MO_TRIANGLE_LIST = 1, MO_VIEWPORT_CONTEXT = 1,
            create = function() return { kind = 'pmesh' } end,
            set_batch_info = function() return true end,
            add_resource = function() return true end,
            set_materials = function(_, m) calls.mats = m; return true end,
            set_bounding_box = function() return true end,
            set_visibility = function(_, _, v) calls.vis[#calls.vis + 1] = v; return true end,
            destroy = function() calls.destroyed = calls.destroyed + 1 end,
        },
    }
    S3.start(200.0, { x = 10, y = 20, z = 3 })
    local ok3 = S3.step({ now = 200.5, in_mission = true, ui_open = false, world = 'w1', me_pos = { 10, 20, 3 }, cam_pos = { 10, 14, 5 } }, mock_sr)
    assert(ok3 and S3.is_active(200.5), 'scan3d should activate with mock Stingray PMesh/RBuf')
    assert(calls.mats and calls.mats[1] == S3.MATERIAL and calls.updated >= 1)
    assert(math.abs(calls.last_v[8] - 0.5 * S3.SPEED) < 0.01, 'radius should expand at S3.SPEED')
    assert(calls.last_v[3] == S3.pack_rgb(S3.COLOUR), 'scan3d should use TD2 amber-orange RGB')
    -- Disabled toggle hides mesh cleanly
    C.pulse_3d = false
    assert(not S3.step({ now = 200.6, in_mission = true, ui_open = false, world = 'w1', cam_pos = { 10, 14, 5 } }, mock_sr))
    assert(not S3.is_active(200.6))
    -- Re-enable and expire beyond REACH -> writes -35 sentinel & hides
    C.pulse_3d = true
    assert(not S3.step({ now = 210.0, in_mission = true, ui_open = false, world = 'w1', cam_pos = { 10, 14, 5 } }, mock_sr))
    assert(calls.last_v[8] == -35)
    -- Cleanup destroys host unit + primary/FX PMesh + primary/FX VB/IB + decl cleanly
    S3.drop(true, mock_sr)
    assert(calls.destroyed_units == 1 and calls.destroyed == 7, 'scan3d cleanup leaked resources, got ' .. tostring(calls.destroyed))
    C.pulse_3d = saved_p3d
    assert(specs['division_hud.pulse_3d'] and specs['division_hud.pulse_3d'].type == 'choice')
    -- 2.8.10 A-3 regression: S3.drop(false) MUST make zero native destroy calls (RB.destroy_*/PM.destroy/W.destroy_unit)
    calls.destroyed, calls.destroyed_units = 0, 0
    C.pulse_3d = true
    S3.start(220.0, { x = 1, y = 2, z = 3 })
    assert(S3.step({ now = 220.2, in_mission = true, ui_open = false, world = 'w2', me_pos = { 1, 2, 3 }, cam_pos = { 1, -4, 5 } }, mock_sr))
    S3.drop(false, mock_sr)
    assert(calls.destroyed == 0 and calls.destroyed_units == 0, 'A-3: drop(false) must not call native destroy!')
end
-- 2.8.10 regression suite: A-1/A-5/A-7, Mission Gate, Horde >=16, Far-Strike >=120m, GUI item budget, Cue throttle
do
    local saved_hd2, saved_sr, saved_audio = HD2Data, stingray, MDL3.audio
    local saved_in_m, saved_landed, saved_ui = S.in_mission, S.landed, S.ui_open
    local saved_en = S.enabled

    -- (a) A-1 / A-5 / A-7: world switch (7 -> 8) wipes cam_cache & blocks wm_update GameSession calls
    local gs_calls, w2s_calls = 0, 0
    local cur_w = 'world_7'
    stingray = {
        Application = { main_world = function() return cur_w end },
        Camera = {
            world_pose = function() return {} end,
            world_to_screen = function() w2s_calls = w2s_calls + 1; return { x = 100, y = 100 } end,
        },
        World = {
            units_by_resource = function() return {} end,
            debug_camera_pose = function() return {} end,
        },
        Matrix4x4 = { translation = function() return { x = 0, y = 0, z = 0 } end, forward = function() return { x = 0, y = 1, z = 0 } end },
        Network = { game_session = function() gs_calls = gs_calls + 1; return 'gs' end, peer_id = function() return 1 end },
        GameSession = { in_session = function() gs_calls = gs_calls + 1; return true end },
        Vector3 = function(x, y, z) return { x = x, y = y, z = z } end,
        Unit = { camera = function() return nil end },
    }
    S.cam_cache, S.cam_frame, S.cam_world = 'stale_cam_7', R.cam_seq, 'world_7'
    S.hud_world, S.hud_world_t = 'world_7', -100
    S.in_mission, S.landed, S.ui_open = true, true, false
    cur_w = 'world_8'
    local c_after = hud.mod.get_camera()
    assert(c_after == nil and S.cam_cache == nil and w2s_calls == 0, 'A-1: stale cam_7 must be invalidated on world 7->8')
    hud.mod.wm_update(10.0)
    assert(gs_calls == 0, 'A-7: wm_update must not touch GameSession during world settle')
    S.ui_open = true
    hud.mod.wm_update(20.0)
    assert(gs_calls == 0, 'A-7: wm_update must not touch GameSession while ESC ui_open')

    -- (b) Mission Gate: 100 frames in ship -> <=5 mission(), ZERO aim/player/window/audio/world calls
    local mc = { mission = 0, aim = 0, player = 0, win = 0, audio = 0, world = 0 }
    HD2Data = {
        state = function() return 'ready' end,
        mission = function() mc.mission = mc.mission + 1; return { in_mission = false, now = 0 } end,
        player = function() mc.player = mc.player + 1; return nil end,
        aim = function() mc.aim = mc.aim + 1; return nil end,
        on = function() return { unsubscribe = function() end } end,
    }
    stingray.Application = { main_world = function() mc.world = mc.world + 1; return nil end }
    stingray.Window = { get_main_window = function() mc.win = mc.win + 1; return nil end, show_cursor = function() return false end }
    MDL3.audio = {
        api = 2,
        define_format = function() mc.audio = mc.audio + 1; return true end,
        pool = function() return true end,
        upload = function() mc.audio = mc.audio + 1; return true end,
        ready = function() return true end,
        release = function() end,
    }
    S.enabled, S.in_mission, S.mission_t_check, S._ship_gate_cleared = true, nil, nil, false
    S.cam_cache, S.cam_frame, S.cam_world = 'stale_ship_cam', 123, 'old_w'
    for i = 1, 100 do hud.mod.on_update(nil, 1 / 60) end
    assert(mc.mission <= 5 and mc.aim == 0 and mc.player == 0 and mc.win == 0 and mc.audio == 0 and mc.world == 0,
        'Mission Gate leaked calls in ship!')
    assert(S.cam_cache == nil, 'Mission Gate must wipe cam_cache on ship entry')

    -- (c) Horde >= 16 priority & far-strike >= 120m culling & simulated GUI count budget
    local P = hud.pulse
    local A = hud.arc
    local horde_list = {}
    for i = 1, 32 do
        horde_list[i] = {
            x = (i % 8 - 4) * 5, y = 20 + i, z = 0, dist = 10 + i,
            max_health = (i >= 30) and 3000 or 300,
            tier = (i >= 30) and 5 or 1,
            name = 'Enemy ' .. i, t = 12.85,
        }
    end
    local saved_preset = C.perf_preset
    C.perf_preset = 'balanced'
    local drawn_b = 0
    P.reset()
    P.trigger(12.80, 32, false)
    local p_state = { now = 12.90, in_mission = true, ui_open = false, pulse_entities = horde_list, me_pos = { 0, 0, 0 } }
    local orig_proj = function(x, y, z) return 960 + x * 4, 540 - y * 2, 10 end
    R.canvas = R.canvas_top
    pcall(R.canvas_top.begin, R.canvas_top)
    P.draw(p_state, { x = 1400, y = 500, total_w = 240, bottom = 600, s = 1 }, orig_proj)
    local pst = P.stats()
    assert(pst.horde_active == true and pst.last_drawn_brackets <= P.HORDE_MAX_BRACKETS,
        'Horde >=16 must cap brackets at <=6, got ' .. tostring(pst.last_drawn_brackets))
    C.perf_preset = 'low'
    P.draw(p_state, { x = 1400, y = 500, total_w = 240, bottom = 600, s = 1 }, orig_proj)
    assert(P.stats().last_drawn_brackets <= P.HORDE_MAX_BRACKETS_LOW,
        'Low preset horde must cap brackets at <=4')
    C.perf_preset = saved_preset
    pcall(R.canvas_top.finish, R.canvas_top)

    -- Far-strike >= 120m culling
    local a_lines = 0
    local a_ctx = {
        line = function() a_lines = a_lines + 1 end,
        rect = function() a_lines = a_lines + 1 end,
        glyph = function() a_lines = a_lines + 1 end,
        label = function() a_lines = a_lines + 1 end,
        project = function(x, y, z) return 960 + x, 540 + y, 50 end,
        me_pos = { x = 0, y = 0, z = 0 },
        s = 1, lang = 'en', now = 1.0,
    }
    A.draw_strikes(a_ctx, {
        { kind = 'orbital', position = { x = 150, y = 0, z = 0 }, blast = 12 },
        { kind = 'barrage', center = { x = 0, y = 135, z = 0 }, danger = 45, next = { { x = 0, y = 135, z = 0 } } },
        { kind = 'eagle', from = { x = 200, y = 0, z = 0 }, to = { x = 240, y = 0, z = 0 }, target = { x = 220, y = 0, z = 0 } },
    }, {})
    assert(a_lines == 0 and A.stats().culled_strikes >= 3,
        'Far strikes >=120m must be culled with 0 draws, got lines=' .. tostring(a_lines) .. ' culled=' .. tostring(A.stats().culled_strikes))

    -- Restore globals & state before panorama preview
    HD2Data, stingray, MDL3.audio = saved_hd2, saved_sr, saved_audio
    S.in_mission, S.landed, S.ui_open, S.enabled = saved_in_m, saved_landed, saved_ui, saved_en
end
state.pulse_wave_t0 = 12.74
state.pulse_banner_t0 = 12.25
for _, pe in ipairs(state.pulse_entities) do pe.t = 12.90 end
state.hitm = { kind = 'weakspot', t0 = 12.84 }
state.place = { kind = 6, name = '防空导弹站', start = 12.20, x = 42, y = 0, z = 0 }
state.caption.t = 1.15
base, labels, target, top = render(12.90)
return { base.draws, labels.draws, target.draws, top.draws }

