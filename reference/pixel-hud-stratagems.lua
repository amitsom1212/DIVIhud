local SG_ICON = {
    -- 飞鹰
    [3] = 'eagle_500kg_bomb', [18] = 'eagle_airstrike', [31] = 'eagle_airstrike',
    [36] = 'eagle_strafing_run', [39] = 'eagle_smoke_strike', [50] = 'eagle_strafing_run',
    [51] = 'eagle_rearm', [68] = 'eagle_cluster_bomb', [129] = 'eagle_gas_strike',
    [136] = 'eagle_napalm_airstrike', [143] = 'eagle_110mm_rocket_pods',
    [150] = 'eagle_110mm_rocket_pods', [106] = 'eagle_airstrike',
    -- 轨道
    [4] = 'orbital_gatling_barrage', [5] = 'orbital_illumination_flare',
    [21] = 'orbital_walking_barrage', [35] = 'orbital_ems_strike', [42] = 'orbital_gas_strike',
    [60] = 'orbital_railcannon_strike', [64] = 'orbital_walking_barrage',
    [77] = 'orbital_smoke_strike', [86] = 'orbital_precision_strike',
    [109] = 'orbital_napalm_barrage', [110] = 'orbital_laser', [121] = 'orbital_precision_strike',
    [128] = 'orbital_120mm_he_barrage', [139] = 'orbital_precision_strike',
    [145] = 'orbital_illumination_flare',
    -- 哨戒炮 / 迫击炮 / 特斯拉
    [8] = 'flame_sentry', [23] = 'laser_sentry', [45] = 'ems_mortar_sentry',
    [54] = 'gas_mortar_sentry', [55] = 'rocket_sentry', [69] = 'machine_gun_sentry',
    [72] = 'rocket_sentry', [107] = 'tesla_tower', [120] = 'mortar_sentry',
    [124] = 'machine_gun_sentry', [140] = 'autocannon_sentry',
    -- 固定炮位 / 战斗机甲
    [9] = 'anti_tank_emplacement', [148] = 'hmg_emplacement',
    [10] = 'emancipator_exosuit', [27] = 'patriot_exosuit', [38] = 'patriot_exosuit',
    [91] = 'breakthrough_exosuit', [94] = 'lumberer_exosuit',
    -- 载具
    [26] = 'supply_frv', [108] = 'fast_recon_vehicle', [138] = 'incinerator_frv',
    -- 地雷
    [12] = 'anti_tank_mines', [47] = 'gas_mine', [122] = 'anti_personnel_minefield',
    [142] = 'incendiary_mines',
    -- 支援武器
    [6] = 'spear', [13] = 'stalwart', [14] = 'c4_pack', [15] = 'expendable_anti_tank',
    [16] = 'eat_411', [25] = 'autocannon', [33] = 'heavy_machine_gun',
    [40] = 'expendable_napalm', [56] = 'airburst_rocket_launcher', [58] = 'railgun',
    [63] = 'sterilizer', [65] = 'laser_cannon', [66] = 'las_44_nova', [71] = 'arc_thrower',
    [78] = 'spear', [83] = 'grenade_launcher', [90] = 'flamethrower', [92] = 'solo_silo',
    [95] = 'machine_gun', [100] = 'spear', [102] = 'machine_gun', [113] = 'maxigun',
    [115] = 'flamethrower', [116] = 'speargun', [125] = 'sterilizer', [130] = 'gl_28',
    [133] = 'recoilless_rifle', [134] = 'grenade_launcher',
    [144] = 'anti_materiel_rifle', [151] = 'expendable_anti_tank', [153] = 'laser_cannon',
    -- 背包
    [22] = 'shield_generator_relay', [24] = 'warp_pack', [30] = 'dark_fluid_vessel',
    [44] = 'shield_generator_pack', [57] = 'hover_pack', [70] = 'directional_shield',
    [99] = 'ballistic_shield_backpack', [104] = 'supply_pack', [137] = 'jump_pack',
    [147] = 'jump_pack', [20] = 'supply_pack', [80] = 'supply_pack', [93] = 'supply_pack',
    -- 护卫犬
    [76] = 'guard_dog', [118] = 'guard_dog_rover', [146] = 'guard_dog_breath',
    -- 补给 / 增援 / 撤离
    [34] = 'resupply', [112] = 'resupply', [127] = 'reinforce', [96] = 'reinforce',
    [7] = 'sos_beacon', [37] = 'sos_beacon', [41] = 'sos_beacon', [101] = 'sos_beacon',
    [114] = 'sos_beacon', [149] = 'sos_beacon', [152] = 'sos_beacon',
    [126] = 'call_in_super_destroyer',
    -- 任务道具 / 旗帜 / 钻机 / 上传
    [11] = 'super_earth_flag', [88] = 'super_earth_flag', [117] = 'one_true_flag',
    [19] = 'seismic_probe', [67] = 'seismic_probe', [29] = 'seaf_artillery',
    [119] = 'seaf_artillery', [73] = 'prospecting_drill', [97] = 'prospecting_drill',
    [132] = 'hive_breaker_drill', [74] = 'cargo_container', [141] = 'cargo_container',
    [43] = 'hellbomb', [135] = 'hellbomb', [32] = 'hellbomb_portable', [123] = 'hellbomb_portable',
    [89] = 'c4_pack', [49] = 'upload_data', [82] = 'upload_data', [79] = 'upload_data',
    [131] = 'upload_data', [105] = 'upload_data', [28] = 'amw_20_apex',
    [61] = 'grenadier_battlement', [59] = 'flame_sentry',
}
-- 指令码 → 图标：HD2Data 的 D.stratagem_catalog()[type].code 是 up/right/down/left 数组，
-- 转成 WASD 串后查这张表，比按 type 号猜内部名（OrbitalShot/Shell/Barrage）精确得多。
-- 表由 tools\build_sg_code_map.py 从 sequences.json（110 个战备）生成。
local SG_CODE = {
    ['adwww'] = 'upload_data',
    ['asaaswd'] = 'supply_frv',
    ['asdadsw'] = 'breakthrough_exosuit',
    ['asdasww'] = 'incinerator_frv',
    ['asdsaswad'] = 'td_110_maelstrom',
    ['asdsaswsw'] = 'bastion_mk_xvi',
    ['asdsdsw'] = 'fast_recon_vehicle',
    ['asdwass'] = 'patriot_exosuit',
    ['asdwasw'] = 'emancipator_exosuit',
    ['asdwdaw'] = 'lumberer_exosuit',
    ['awsdss'] = 'hive_breaker_drill',
    ['ddas'] = 'orbital_ems_strike',
    ['ddd'] = 'orbital_airburst_strike',
    ['dddaaa'] = 'orbital_illumination_flare',
    ['ddsads'] = 'orbital_120mm_he_barrage',
    ['ddsadw'] = 'orbital_napalm_barrage',
    ['ddsd'] = 'orbital_gas_strike',
    ['ddsw'] = 'orbital_smoke_strike',
    ['ddw'] = 'orbital_precision_strike',
    ['dsaww'] = 'orbital_gatling_barrage',
    ['dsdsds'] = 'orbital_walking_barrage',
    ['dswds'] = 'orbital_laser',
    ['dswwass'] = 'orbital_380mm_he_barrage',
    ['dwssd'] = 'orbital_railcannon_strike',
    ['dwws'] = 'seaf_artillery',
    ['saad'] = 'gas_mine',
    ['saas'] = 'incendiary_mines',
    ['saawsa'] = 'amw_20_apex',
    ['sadaw'] = 'cqc_20',
    ['sadda'] = 'recoilless_rifle',
    ['sadds'] = 'defoliation_tool',
    ['saddw'] = 'one_true_flag',
    ['sadsad'] = 'warp_pack',
    ['sadsww'] = 'maxigun',
    ['sadws'] = 'anti_materiel_rifle',
    ['sasdwa'] = 'bullet_storm',
    ['sasswa'] = 'ballistic_shield_backpack',
    ['saswa'] = 'laser_cannon',
    ['saswd'] = 'machine_gun',
    ['saswwa'] = 'stalwart',
    ['saswwd'] = 'autocannon',
    ['saswws'] = 'supply_pack',
    ['sawaas'] = '40_k_meltagun',
    ['sawad'] = 'epoch',
    ['sawas'] = 'grenade_launcher',
    ['sawaww'] = 'gl_28',
    ['sawd'] = 'anti_personnel_minefield',
    ['sawsa'] = 'sterilizer',
    ['sawsd'] = 'commando',
    ['sawss'] = 'heavy_machine_gun',
    ['sawsw'] = 'flamethrower',
    ['saww'] = 'anti_tank_mines',
    ['sdsad'] = 'grenadier_battlement',
    ['sdsawd'] = 'speargun',
    ['sdswaa'] = 'arc_thrower',
    ['sdswad'] = 'railgun',
    ['sdwad'] = 'gl_52_de_escalator',
    ['sdwwdw'] = 'c4_pack',
    ['sdwww'] = 'hellbomb_portable',
    ['ssadad'] = 'shield_generator_relay',
    ['ssadss'] = 'prospecting_drill',
    ['ssawa'] = 'expendable_napalm',
    ['ssawd'] = 'expendable_anti_tank',
    ['ssaws'] = 'eat_411',
    ['ssdsww'] = 'cremator',
    ['sssww'] = 'cargo_container',
    ['sswad'] = 'quasar_cannon',
    ['sswd'] = 'resupply',
    ['sswsd'] = 'sta_x3_w_a_s_p_launcher',
    ['sswss'] = 'spear',
    ['swadad'] = 'shield_generator_pack',
    ['swadda'] = 'hmg_emplacement',
    ['swaddd'] = 'anti_tank_emplacement',
    ['swadww'] = 'directional_shield',
    ['swaswdsw'] = 'hellbomb',
    ['swawaa'] = 'guard_dog_hot_dog',
    ['swawda'] = 'guard_dog_k_9',
    ['swawdd'] = 'guard_dog_rover',
    ['swawds'] = 'guard_dog',
    ['swawdw'] = 'guard_dog_breath',
    ['swda'] = 'gatling_sentry',
    ['swdda'] = 'rocket_sentry',
    ['swdds'] = 'mortar_sentry',
    ['swddw'] = 'machine_gun_sentry',
    ['swdsa'] = 'gas_mortar_sentry',
    ['swdsd'] = 'ems_mortar_sentry',
    ['swdss'] = 'solo_silo',
    ['swdswd'] = 'laser_sentry',
    ['swdsww'] = 'flame_sentry',
    ['swdwad'] = 'tesla_tower',
    ['swdwaw'] = 'autocannon_sentry',
    ['swsw'] = 'super_earth_flag',
    ['swwad'] = 'airburst_rocket_launcher',
    ['swwsad'] = 'hover_pack',
    ['swwsw'] = 'jump_pack',
    ['wadsww'] = 'dark_fluid_vessel',
    ['wdad'] = 'eagle_gas_strike',
    ['wdd'] = 'eagle_strafing_run',
    ['wdsd'] = 'eagle_airstrike',
    ['wdssd'] = 'eagle_cluster_bomb',
    ['wdsss'] = 'eagle_500kg_bomb',
    ['wdsw'] = 'eagle_napalm_airstrike',
    ['wdwa'] = 'eagle_110mm_rocket_pods',
    ['wdws'] = 'eagle_smoke_strike',
    ['wsdaw'] = 'reinforce',
    ['wsdw'] = 'sos_beacon',
    ['wswsws'] = 'tectonic_drill',
    ['wwadss'] = 'seismic_probe',
    ['wwawd'] = 'eagle_rearm',
    ['wwssadad'] = 'call_in_super_destroyer',
    ['wwssds'] = 'cargo_container',
}
local DIR_KEY = { up = 'w', right = 'd', down = 's', left = 'a' }
local function sg_code_key(code)
    local t = {}
    for i = 1, #code do t[i] = DIR_KEY[code[i]] or tostring(code[i]) end
    return table.concat(t)
end
-- Build-independent internal stratagem name -> icon slug table (immune to Dec 8+ numeric type ID shifts!)
P.SG_NAME_ICON = {
    ['air_burst_rocket_launcher'] = 'airburst_rocket_launcher', ['ammobackpack'] = 'supply_pack',
    ['ammorack'] = 'resupply', ['ammorack_presidentreward'] = 'resupply', ['arcthrower'] = 'arc_thrower',
    ['automaticcannon'] = 'autocannon', ['ballisticshield'] = 'ballistic_shield_backpack',
    ['beltfedgrenadelauncher'] = 'gl_28', ['bombercarpet500'] = 'eagle_500kg_bomb',
    ['bombercarpetbomb'] = 'eagle_cluster_bomb', ['bombercarpetnapalm'] = 'eagle_napalm_airstrike',
    ['bombercarpetwasp'] = 'eagle_110mm_rocket_pods', ['bombergas'] = 'eagle_gas_strike',
    ['bombergunpods'] = 'eagle_strafing_run', ['bombernuke'] = 'eagle_500kg_bomb',
    ['bomberrearm'] = 'eagle_rearm', ['bombersmoke'] = 'eagle_smoke_strike', ['c4'] = 'c4_pack',
    ['callindestroyer'] = 'call_in_super_destroyer', ['carpetbomb'] = 'eagle_airstrike',
    ['carryablebombsting'] = 'hellbomb_portable', ['carrydata'] = 'upload_data', ['chem_gun'] = 'sterilizer',
    ['cover_grenade_launcher'] = 'grenadier_battlement', ['cyborgcarrydata'] = 'upload_data',
    ['darkfluidbackpack'] = 'dark_fluid_vessel', ['datajack'] = 'upload_data',
    ['directionalenergyshield'] = 'directional_shield', ['displacementbackpack'] = 'warp_pack',
    ['drillingcharge'] = 'hive_breaker_drill', ['drone_flamethrower'] = 'guard_dog_hot_dog',
    ['drone_gasprojector'] = 'guard_dog_breath', ['drone_laser_rifle'] = 'guard_dog_rover',
    ['drone_stun'] = 'guard_dog_k_9', ['dronemg'] = 'guard_dog',
    ['dropoffcargocontainer'] = 'cargo_container', ['dropoffcombatwalker'] = 'patriot_exosuit',
    ['dropoffcombatwalker_autocannon'] = 'emancipator_exosuit',
    ['dropoffcombatwalker_breacher'] = 'breakthrough_exosuit',
    ['dropoffcombatwalker_presidentreward'] = 'patriot_exosuit',
    ['dropoffcombatwalkerlumberer'] = 'lumberer_exosuit', ['dropofffrv'] = 'fast_recon_vehicle',
    ['dropofffrv_flamer'] = 'incinerator_frv', ['dropofffrv_flamer_booster'] = 'incinerator_frv',
    ['dropofffrv_gunner_booster'] = 'fast_recon_vehicle', ['dropofffrv_supply'] = 'supply_frv',
    ['dropofffrv_supply_booster'] = 'supply_frv', ['dropoffhellbomb'] = 'hellbomb',
    ['dropoffpoisondrill'] = 'prospecting_drill', ['dropoffseafsquad'] = 'seaf_artillery',
    ['dropoffspecialcargocontainer'] = 'cargo_container', ['dropofftank'] = 'bastion_mk_xvi',
    ['dropofftankstorm'] = 'td_110_maelstrom', ['eagleairstrike'] = 'eagle_airstrike',
    ['eagleairstrikegas'] = 'eagle_gas_strike', ['eagleairstrikenapalm'] = 'eagle_napalm_airstrike',
    ['eagleairstrikesmoke'] = 'eagle_smoke_strike', ['eaglebomb'] = 'eagle_500kg_bomb',
    ['eaglecas'] = 'eagle_airstrike', ['eagleclusterbombs'] = 'eagle_cluster_bomb',
    ['eagleflyby'] = 'eagle_strafing_run', ['eaglemissile'] = 'eagle_110mm_rocket_pods',
    ['eaglerearm'] = 'eagle_rearm', ['eaglerocket'] = 'eagle_110mm_rocket_pods',
    ['eaglestrafe'] = 'eagle_strafing_run', ['emergencyextractionbeacon'] = 'sos_beacon',
    ['energyshield'] = 'shield_generator_relay', ['energyshieldbackpack'] = 'shield_generator_pack',
    ['expendable_machinegun'] = 'machine_gun', ['expendablemassiverocketlauncher'] = 'eat_411',
    ['expendablenapalmlauncher'] = 'expendable_napalm', ['extract'] = 'sos_beacon',
    ['extractionbeacon'] = 'sos_beacon', ['fafmissilelauncher'] = 'spear',
    ['fafmissilelauncherhelghast'] = 'spear', ['flamethrower'] = 'flamethrower',
    ['grenadelauncher'] = 'grenade_launcher', ['grenadelaunchertactical'] = 'grenade_launcher',
    ['harpoon_gun'] = 'speargun', ['healthpackrack'] = 'supply_pack',
    ['healthpackrack_presidentreward'] = 'supply_pack', ['heavy_flamethrower'] = 'flamethrower',
    ['heavy_mg'] = 'heavy_machine_gun', ['hellbombbackpack'] = 'hellbomb_portable',
    ['hoverpackbackpack'] = 'hover_pack', ['immediateextractionbeacon'] = 'sos_beacon',
    ['jumppackbackpack'] = 'jump_pack', ['jumppackbackpack_presidentreward'] = 'jump_pack',
    ['lasercannon'] = 'laser_cannon', ['laserguidedmissilelauncher'] = 'spear',
    ['laserpulsecannon'] = 'laser_cannon', ['laserrifleion'] = 'las_44_nova',
    ['latoneshot'] = 'expendable_anti_tank', ['latoneshot_booster'] = 'expendable_anti_tank',
    ['lightmachinegun'] = 'stalwart', ['machinegun'] = 'machine_gun',
    ['machinegun_presidentreward'] = 'machine_gun', ['medicbackpack_presidentreward'] = 'supply_pack',
    ['melee_chainsaw_greatsword'] = 'defoliation_tool', ['melee_flag'] = 'one_true_flag',
    ['melee_sledge_hammer'] = 'cqc_20', ['minedeployer'] = 'anti_personnel_minefield',
    ['minedeployer_antitank'] = 'anti_tank_mines', ['minedeployer_gasmines'] = 'gas_mine',
    ['minedeployer_incendiarymines'] = 'incendiary_mines', ['minigun'] = 'maxigun',
    ['minimissile'] = 'solo_silo', ['missionhellbombbackpack'] = 'hellbomb_portable',
    ['mobilecommsrelay'] = 'upload_data', ['nuke'] = 'hellbomb', ['oilrigextract'] = 'sos_beacon',
    ['orbitalbarrage'] = 'orbital_120mm_he_barrage', ['orbitalconfetti'] = 'orbital_illumination_flare',
    ['orbitalgas'] = 'orbital_gas_strike', ['orbitalgatlingbarrage'] = 'orbital_gatling_barrage',
    ['orbitalilluminationflare'] = 'orbital_illumination_flare', ['orbitallaser'] = 'orbital_laser',
    ['orbitalnapalmbarrage'] = 'orbital_napalm_barrage', ['orbitalrailcannon'] = 'orbital_railcannon_strike',
    ['orbitalshell'] = 'orbital_precision_strike', ['orbitalshot'] = 'orbital_precision_strike',
    ['orbitalsmoke'] = 'orbital_smoke_strike', ['orbitalstrike'] = 'orbital_precision_strike',
    ['orbitalstun'] = 'orbital_ems_strike', ['orbitalwalkingbarrage'] = 'orbital_walking_barrage',
    ['orbitalwalkingbarragesmoke'] = 'orbital_walking_barrage',
    ['piercer_rifle_sting'] = 'anti_materiel_rifle', ['plasmablaster'] = 'las_44_nova',
    ['prospectingdrill'] = 'prospecting_drill', ['railgun'] = 'railgun', ['raiseflag'] = 'super_earth_flag',
    ['raiseflag_no_clear_area'] = 'super_earth_flag', ['recoilless'] = 'recoilless_rifle',
    ['reinforcementbeacon'] = 'reinforce', ['remoteexplosives'] = 'c4_pack', ['seaf_gun'] = 'seaf_artillery',
    ['seismicprobe'] = 'seismic_probe', ['sniper'] = 'anti_materiel_rifle',
    ['sniperrifleduo'] = 'amw_20_apex', ['sosbeacon'] = 'sos_beacon', ['spiresterilizer'] = 'sterilizer',
    ['tcs03thumper'] = 'seismic_probe', ['turretautocannon'] = 'autocannon_sentry',
    ['turretflamethrower'] = 'flame_sentry', ['turretlasercannon'] = 'laser_sentry',
    ['turretmachinegun'] = 'machine_gun_sentry', ['turretmachinegungpmg'] = 'machine_gun_sentry',
    ['turretmanned'] = 'hmg_emplacement', ['turretmannedantitank'] = 'anti_tank_emplacement',
    ['turretmortar'] = 'mortar_sentry', ['turretmortar_gas'] = 'gas_mortar_sentry',
    ['turretmortar_staticfield'] = 'ems_mortar_sentry', ['turretrocket'] = 'rocket_sentry',
    ['turretrocket_presidentreward'] = 'rocket_sentry', ['turrettesla'] = 'tesla_tower',
    ['tutorial_extract'] = 'sos_beacon', ['tutorial_reinforcementbeacon'] = 'reinforce',
    ['uploaddiscovery'] = 'upload_data',
}
local function sg_icon(it)
    local ty = it and it.type
    if not ty then return '_unknown' end
    local d = P.sg_cat and P.sg_cat[ty]
    local nm = tostring((d and d.name) or (it and it.name) or ''):lower()
    if nm ~= '' then
        if nm:find('apex', 1, true) or nm:find('amw-20', 1, true) or nm:find('amw_20', 1, true)
           or nm:find('sniper_rifle_duo', 1, true) or nm == 'sniperrifleduo' then
            return 'amw_20_apex'
        elseif nm:find('solo_silo', 1, true) or nm:find('minimissile', 1, true) then
            return 'solo_silo'
        elseif nm:find('battlement', 1, true) then
            return 'grenadier_battlement'
        end
    end
    if d and type(d.code) == 'table' then
        local slug = SG_CODE[sg_code_key(d.code)]
        if slug then return slug end
    end
    if nm ~= '' then
        local by_name = P.SG_NAME_ICON and P.SG_NAME_ICON[nm]
        if by_name then return by_name end
        return '_unknown'
    end
    return SG_ICON[ty] or '_unknown'
end
P.sg_icon = sg_icon
