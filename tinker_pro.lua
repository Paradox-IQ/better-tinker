local qLocalization = (function()
	local lib = {}

	local a = function(...)
		return ...
	end

	local state = {
		lang = Menu.Find("SettingsHidden", "", "", "", "Main", "Language"),
		instances = {},
	}

	local setters = {
		ToolTip = "tooltip",
	}

	local helpers
	do
		helpers = {
			resolve = a(function(root, path)
				for key in path:gmatch("[^.]+") do
					if type(root) ~= "table" then
						return
					end

					root = root[key]
				end

				return root
			end),

			is_object = a(function(value)
				return type(value) == "table" or type(value) == "userdata"
			end),

			has_method = a(function(object, name)
				return helpers.is_object(object) and type(object[name]) == "function"
			end),

			is_menu_object = a(function(value)
				return helpers.has_method(value, "Name") and helpers.has_method(value, "Type")
			end),

			is_list = a(function(value)
				if type(value) ~= "table" or #value == 0 then
					return false
				end

				for i = 1, #value do
					if type(value[i]) ~= "string" then
						return false
					end
				end

				return true
			end),

			is_indexed_list = a(function(object)
				return helpers.has_method(object, "List") and not helpers.has_method(object, "ListEnabled")
			end),
		}
	end

	function lib.new(translations)
		local languages = {}

		for i, name in ipairs(state.lang and state.lang:List() or {}) do
			local code = name:match("%a+")

			if code and translations[code] then
				languages[i - 1] = code
			end
		end

		local localization = {
			translations = translations,
			languages = languages,
			objects = {},
		}

		local methods
		do
			methods = {
				get_language = a(function(language_index)
					if language_index == nil and state.lang then
						language_index = state.lang:Get()
					end

					return localization.languages[language_index] or "en"
				end),

				localize = a(function(path, language_index)
					if type(path) ~= "string" then
						return path
					end

					local language = methods.get_language(language_index)

					return helpers.resolve(localization.translations[language], path)
						or helpers.resolve(localization.translations.en, path)
						or path
				end),

				has = a(function(path)
					if type(path) ~= "string" then
						return false
					end

					return helpers.resolve(localization.translations.en, path) ~= nil
						or helpers.resolve(localization.translations[methods.get_language()], path) ~= nil
				end),

				localize_items = a(function(items, language_index)
					local result, localized = {}, false

					for i = 1, #items do
						local value = items[i]

						if methods.has(value) then
							result[i] = methods.localize(value, language_index)
							localized = true
						else
							result[i] = value
						end
					end

					return result, localized
				end),

				apply = a(function(object, kind, path, language_index)
					if kind == "label" then
						object:ForceLocalization(methods.localize(path, language_index))
					elseif kind == "tooltip" then
						object:ToolTip(methods.localize(path, language_index))
					elseif kind == "items" then
						local value = object:Get()

						object:Update((methods.localize_items(path, language_index)))
						object:Set(value)
					end
				end),

				track = a(function(object, kind, path, apply_now)
					local record = localization.objects[object]

					if record == nil then
						record = {}
						localization.objects[object] = record
					end

					record[kind] = path

					if apply_now then
						methods.apply(object, kind, path)
					end
				end),

				register = a(function(object, path)
					if not methods.has(path) or not helpers.has_method(object, "ForceLocalization") then
						return
					end

					methods.track(object, "label", path, true)
				end),

				update = a(function(language_index)
					for object, record in pairs(localization.objects) do
						for kind, path in pairs(record) do
							methods.apply(object, kind, path, language_index)
						end
					end
				end),

				wrap = a(function(target, bind_self)
					if not helpers.is_object(target) then
						return target
					end

					local proxy

					proxy = setmetatable({}, {
						__index = function(_, key)
							local member = target[key]

							if type(member) ~= "function" then
								return member
							end

							return function(...)
								local args = table.pack(...)

								if bind_self and args[1] == proxy then
									table.remove(args, 1)
									args.n = args.n - 1
								end

								if key == "Switch" and args.n < 2 then
									args[2] = false
									args.n = 2
								end

								local name_path, item_paths

								if setters[key] then
									if methods.has(args[1]) then
										methods.track(target, setters[key], args[1], false)

										args[1] = methods.localize(args[1])
									end
								else
									local name_index = bind_self and 1 or args.n

									if methods.has(args[name_index]) then
										name_path = args[name_index]
									end

									local items_index

									if key == "Combo" then
										items_index = 2
									elseif key == "Update" and helpers.is_indexed_list(target) then
										items_index = 1
									end

									if items_index ~= nil and helpers.is_list(args[items_index]) then
										local items, localized = methods.localize_items(args[items_index])

										if localized then
											item_paths = args[items_index]
											args[items_index] = items
										end
									end
								end

								local results

								if bind_self then
									results = table.pack(member(target, table.unpack(args, 1, args.n)))
								else
									results = table.pack(member(table.unpack(args, 1, args.n)))
								end

								for i = 1, results.n do
									local result = results[i]

									if helpers.is_menu_object(result) then
										if name_path then
											methods.register(result, name_path)
										end

										if item_paths then
											methods.track(result, "items", item_paths, false)
											item_paths = nil
										end

										results[i] = methods.wrap(result, true)
									end
								end

								if item_paths then
									methods.track(target, "items", item_paths, false)
								end

								return table.unpack(results, 1, results.n)
							end
						end,

						__newindex = function(_, key, value)
							target[key] = value
						end,
					})

					return proxy
				end),
			}
		end

		state.instances[methods] = true

		return {
			GetLanguage = methods.get_language,

			Get = methods.localize,
			Localize = methods.localize,

			Update = methods.update,
			Register = methods.register,

			Wrap = methods.wrap,

			WrapLibrary = function(library)
				return methods.wrap(library, false)
			end,
		}
	end

	if state.lang then
		state.lang:SetCallback(function(this)
			local language_index = this:Get()

			for methods in pairs(state.instances) do
				methods.update(language_index)
			end
		end, true)
	else
		Log.Write("[qLocalization] Language widget not found, using English fallback")
	end

	return lib
end)()
local localization = qLocalization.new({
	en = {
		tnk_group_farm = "Auto Farm",
		tnk_enable = "Enable",
		tnk_enable_tip = "Master switch for Auto Farm, Smart Escape, Bottle/Neutral auto-use, and Farm HUD.",
		tnk_gear_extra = "Extra",
		tnk_debug = "Debug log",
		tnk_debug_tip = "Records farm decisions, March math, stuns, and GPM stats to debug.log and memory buffer.",
		tnk_debug_dump = "Save Debug Log File",
		tnk_debug_dump_tip = "Exports the buffered telemetry log + settings snapshot to scripts/tinker_pro_debug.log.",
		tnk_toast_log_saved = "Debug log saved",
		tnk_toast_log_empty = "Debug log buffer is empty",
		tnk_pause_manual = "Pause on Manual Order",
		tnk_pause_manual_tip = "Temporarily pauses auto-farm when you manually move, attack, or cast.",
		tnk_manual_pause_sec = "Manual Pause Time",
		tnk_manual_pause_sec_tip = "Seconds to pause auto-farm after a manual command.",
		tnk_respect_allies = "Respect Allied Cores",
		tnk_respect_allies_tip = "Avoids stealing camps that an allied core hero is actively farming nearby.",
		tnk_farm_key = "Auto-Farm Toggle",
		tnk_farm_key_tip = "Toggle key to start or stop Smart Auto-Farm.",
		tnk_bind_farm_name = "Tinker Pro: Auto-Farm",
		tnk_farm_mode = "Farm Mode",
		tnk_farm_mode_tip = "Smart balances safe lanes, double camps, and stacks. Jungle Only skips lanes. Lanes Only prioritizes waves.",
		tnk_mode_smart = "Smart",
		tnk_mode_jungle = "Jungle Only",
		tnk_mode_lanes = "Lanes Priority",
		tnk_dmg_margin = "Damage Margin",
		tnk_dmg_margin_tip = "Extra March damage buffer for creep movement and Dragon solo survival (+% safer kill, -% greedier).",
		tnk_auto_stack = "Auto Stack Camps",
		tnk_auto_stack_tip = "Pulls nearby Ancient/Large camps at :53-:55 when unable to clear before :00 and steps out of spawn boxes.",
		tnk_precast_wave = "Pre-Cast Wave March",
		tnk_precast_wave_tip = "Anticipates the next incoming lane creep wave (within 3.5s) from safe Fog/High Ground before rotating.",
		tnk_umbrella_synergy = "Umbrella Module Synergy",
		tnk_umbrella_synergy_tip = "Yields for 0.3s to built-in Kill Stealer or Auto-Dodger orders instead of triggering manual pause.",
		tnk_use_finishers = "Smart Finishers",
		tnk_use_finishers_tip = "Finishes lone fat neutral survivors (like Granite Golems or Black Dragons) with Shiva, Laser, or right-clicks instead of extra March+Rearm.",
		tnk_gear_finishers = "Finisher Options",
		tnk_fin_shiva = "Use Shiva Blast",
		tnk_fin_laser = "Finish Neutrals with Laser",
		tnk_fin_laser_tip = "Uses Laser on lone surviving tanky neutrals (from mid/late game) only when Laser kills them and saves a full Rearm+March while keeping TP mana.",
		tnk_fin_laser_min_lvl = "Laser Finisher Min Level",
		tnk_fin_laser_min_lvl_tip = "Never uses Laser to finish neutrals below this hero level so early-game mana is preserved.",
		tnk_fin_aa = "Finish with Right-Click",
		tnk_auto_bottle = "Smart Bottle",
		tnk_auto_bottle_tip = "Uses Bottle efficiently for HP/mana outside combat and sips during Rearm/TP without cancelling.",
		tnk_gear_bottle = "Bottle & Channel Cast",
		tnk_bottle_channel = "Sip Bottle During Rearm/TP",
		tnk_bottle_channel_tip = "Automatically drinks Bottle while channeling Rearm or Keen Conveyance without interrupting it.",
		tnk_bottle_fountain_tp = "Sip Bottle on Fountain TP",
		tnk_bottle_fountain_tp_tip = "Sips Bottle while teleporting out of Fountain so Fountain aura refills it to 3/3 before arrival.",
		tnk_manual_channel_items = "Safe Manual Items in Channel",
		tnk_manual_channel_items_tip = "Lets you manually press Bottle, Mango, Mana Draught, Clarity, or Salve during Rearm/TP without cancelling it.",
		tnk_blink_travel = "Blink + Keen Travel",
		tnk_blink_travel_tip = "Uses Blink between camps/waves and Keen Conveyance to waves or Fountain when mana/HP is low.",
		tnk_gear_blink = "Travel & Fountain",
		tnk_blink_hold_dark = "Hold Blink on Dark Map",
		tnk_blink_hold_dark_tip = "Keeps Blink off cooldown instead of spending it for short moves when all enemies are missing.",
		tnk_fountain_mana = "Fountain Min Mana",
		tnk_fountain_mana_tip = "Wait at Fountain until mana reaches this percentage before teleporting out.",
		tnk_fountain_hp = "Fountain Min HP",
		tnk_fountain_hp_tip = "Wait at Fountain until health reaches this percentage before teleporting out.",
		tnk_group_safety = "Map Awareness & Escape",
		tnk_smart_escape = "Smart Escape",
		tnk_smart_escape_tip = "Detects nearby gankers, projectiles, or sudden damage and escapes using Blink, Turrets self-jump, Warp, Laser, and saves.",
		tnk_gear_escape = "Escape Tools",
		tnk_esc_blink = "Escape with Blink",
		tnk_esc_turret_jump = "Turrets Self-Jump",
		tnk_esc_warp = "Warp Grenade Threat",
		tnk_esc_laser = "Laser Blind Threat",
		tnk_esc_items = "Defensive Items",
		tnk_esc_vis_warn = "Retreat on Vision in Dark Map",
		tnk_esc_farm_only = "Only During Auto-Farm",
		tnk_esc_farm_only_tip = "Automatic Smart Escape only triggers while Auto-Farm is active. Manual Escape Key always works anytime.",
		tnk_escape_key = "Manual Escape Key",
		tnk_escape_key_tip = "Hold to force Smart Escape toward your cursor (Wind Waker, Glimmer, Blink, Ethereal, Turrets Rearm loop).",
		tnk_bind_escape_name = "Tinker Pro: Smart Escape",
		tnk_esc_seq = "Escape Item Sequence",
		tnk_esc_seq_tip = "Priority order between Blink Dagger and defensive items during escape.",
		tnk_esc_seq_smart = "WW / Glimmer -> Blink",
		tnk_esc_seq_blink = "Blink -> WW / Glimmer",
		tnk_esc_dir_mode = "Escape Direction",
		tnk_esc_dir_mode_tip = "Direction used by Smart Escape: follow your mouse cursor, retreat straight to allied Fountain, or flee to the nearest allied Tower.",
		tnk_esc_dir_cursor = "Toward Cursor",
		tnk_esc_dir_fountain = "Toward Fountain",
		tnk_esc_dir_tower = "Toward Nearest Ally Tower",
		tnk_esc_rearm_turrets = "Auto-Rearm After Turrets Push",
		tnk_esc_rearm_turrets_tip = "Channels Rearm when Deploy Turrets is on cooldown during hold-to-escape.",
		tnk_esc_glimmer_break = "Glimmer Break Window",
		tnk_esc_glimmer_break_tip = "Seconds before Glimmer fades to push with Turrets and Blink away.",
		tnk_caution_level = "Caution Profile",
		tnk_caution_level_tip = "Controls how aggressively Tinker farms exposed lanes and enemy jungle when enemies are missing.",
		tnk_caut_greedy = "Greedy",
		tnk_caut_balanced = "Balanced",
		tnk_caut_safe = "Safe",
		tnk_enemy_mem_sec = "Enemy Fog Memory",
		tnk_enemy_mem_sec_tip = "Seconds to remember last-seen enemy positions with expanding danger circles in fog.",
		tnk_danger_radius = "Danger Avoidance Radius",
		tnk_danger_radius_tip = "Minimum safety radius around visible enemies and active threat zones.",
		tnk_group_visuals = "HUD & Map",
		tnk_hud_status = "Status Pill HUD",
		tnk_hud_status_tip = "Compact draggable HUD showing Auto-Farm state, map safety, GPM, and current target.",
		tnk_hud_map = "Interactive Farm Map",
		tnk_hud_map_tip = "Draggable tactical map to toggle individual camps and lanes on/off and view enemy memory.",
		tnk_map_key = "Toggle Farm Map Key",
		tnk_map_key_tip = "Quick hotkey to open or close the Interactive Farm Map.",
		tnk_bind_map_name = "Tinker Pro: Farm Map",
		tnk_world_visuals = "World Route & Badges",
		tnk_world_visuals_tip = "Draws route line, March direction arrow, target cast plan, and enemy memory rings in world.",
		tnk_ui_style = "HUD Visual Style",
		tnk_ui_style_tip = "Live theme style synced with Umbrella Menu.Style().",
		tnk_style_minimal = "Minimal",
		tnk_style_classic = "Classic",
		tnk_style_glow = "Glow",
		tnk_style_arcane = "Cyber",
		tnk_hud_toasts = "Side Alert Toasts",
		tnk_hud_toasts_tip = "Clickable right-edge alerts on TP, Dodge, or Escape (LMB jumps camera, RMB closes).",
		tnk_gear_hud_extra = "HUD Behavior",
		tnk_hide_under_menu = "Hide HUD Under Menu",
		tnk_hide_under_menu_tip = "Hides script HUD cards when Umbrella menu is opened.",
		tnk_hud_ctrl_drag = "Ctrl+LMB to Drag HUD",
		tnk_hud_ctrl_drag_tip = "Requires holding Ctrl to drag HUD cards so clicks in fight never displace them.",
		tnk_pill_dodge_btn = "Dodge",
		tnk_pill_prewave = "Pre-Wave",
		tnk_toast_tp = "Enemy TP Nearby",
		tnk_toast_dodge = "Turret Dodge",
		tnk_toast_escape = "Danger Escape",
		tnk_group_dodge = "Turret Auto-Dodger",
		tnk_group_dodge_rules = "Threat Categories",
		tnk_dodge_enable = "Enable",
		tnk_dodge_enable_tip = "Automatically places Deploy Turrets to knock Tinker away from incoming enemy initiations.",
		tnk_dodge_panel_key = "Dodge Spell List Key",
		tnk_dodge_panel_key_tip = "Hotkey to open or close the per-hero enemy ability dodge list.",
		tnk_bind_dodge_name = "Tinker Pro: Dodge List",
		tnk_dodge_panel_open = "Show Dodge Spell List",
		tnk_dodge_panel_open_tip = "Shows the draggable in-match panel to toggle individual enemy spells and Blink.",
		tnk_dodge_invis_safe = "Skip While Invisible",
		tnk_dodge_invis_safe_tip = "Does not break Glimmer or invisibility unless a lethal global ult forces escape.",
		tnk_dodge_preserve_tp = "Protect Safe Fountain TP",
		tnk_dodge_preserve_tp_tip = "Avoids interrupting Keen Conveyance when only non-lethal blink/melee occurs far away.",
		tnk_dodge_safe_dir = "Smart Safe Knockback Angle",
		tnk_dodge_safe_dir_tip = "Adjusts turret placement angle so 400u knockback does not throw Tinker into cliffs or enemy towers.",
		tnk_dodge_blinks = "Dodge Enemy Blinks",
		tnk_dodge_blinks_tip = "Dodges Blink Dagger, AM Blink, PA Phantom Strike, and QoP Blink onto Tinker.",
		tnk_dodge_ults = "Dodge Global / AoE Ultimates",
		tnk_dodge_ults_tip = "Dodges Black Hole, Chronosphere, Reverse Polarity, Ravage, Echo Stomp, Static Storm.",
		tnk_dodge_stuns = "Dodge Stuns & Hooks",
		tnk_dodge_stuns_tip = "Dodges linear hooks/spears/arrows and point or targeted enemy disables.",
		tnk_dodge_charges = "Dodge Charges & Jumps",
		tnk_dodge_charges_tip = "Dodges Blast Off, Charge, Nether Strike, Skewer, Rolling Boulder, Pangolier, Onslaught.",
		tnk_dodge_melee = "Push Attacking Melee Cores",
		tnk_dodge_melee_tip = "Drops turret 185u toward melee heroes winding up an attack on Tinker.",
		tnk_gear_dodge_melee = "Melee Filter",
		tnk_dodge_melee_min = "Active After Minute",
		tnk_dodge_melee_min_tip = "Minutes into the match before melee right-click push activates.",
		tnk_dodge_panel_title = "Dodge Spell List",
		tnk_dodge_panel_empty = "No visible enemy heroes yet",
		tnk_dodge_melee_lbl = "Melee Attack",
		tnk_dodge_tip_toggle = "LMB: Toggle",
		tnk_hud_on = "ON",
		tnk_hud_off = "OFF",
		tnk_hud_pause = "PAUSED",
		tnk_hud_free = "FREE",
		tnk_hud_caut = "CAUT",
		tnk_hud_dark = "DARK",
		tnk_pill_off = "Auto-Farm Off",
		tnk_pill_double = "Double Camp",
		tnk_pill_camp = "Jungle Camp",
		tnk_pill_lane = "Lane Wave",
		tnk_pill_stack = "Stacking",
		tnk_pill_travel = "Moving",
		tnk_pill_fountain = "Fountain",
		tnk_pill_escape = "Escaping!",
		tnk_pill_wait = "Waiting Creeps",
		tnk_pill_pause = "Manual Pause",
		tnk_pill_map_btn = "Map",
		tnk_map_safe = "Safe",
		tnk_map_risk = "Caution",
		tnk_map_dark = "Dark Map",
		tnk_map_title = "Farm Map",
		tnk_map_stats = "%d/%d camps  |  %d pairs",
		tnk_map_preset_all = "All",
		tnk_map_preset_mine = "My Side",
		tnk_map_preset_tri = "Tri+Safe",
		tnk_map_preset_safe = "Safe",
		tnk_map_preset_anc = "Ancients+",
		tnk_map_preset_none = "Clear",
		tnk_map_stack_btn = "Stack",
		tnk_map_pair_lbl = "Double Spot",
		tnk_map_click_hint = "LMB: toggle",
		tnk_map_pair_hint = "LMB: toggle both camps",
		tnk_map_stacks_fmt = "Stacks: x%d",
		tnk_map_respawn_fmt = "Respawn: %ds",
		tnk_map_lane_top = "Top",
		tnk_map_lane_mid = "Mid",
		tnk_map_lane_bot = "Bot",
		tnk_camp_small = "Small",
		tnk_camp_med = "Medium",
		tnk_camp_large = "Large",
		tnk_camp_anc = "Ancient",
		tnk_side_rad = "Radiant",
		tnk_side_dir = "Dire",
		tnk_st_idle = "IDLE",
		tnk_st_travel = "TRAVEL",
		tnk_st_farm = "FARMING",
		tnk_st_stack = "STACKING",
		tnk_st_fountain = "FOUNTAIN",
		tnk_st_escape = "ESCAPE",
		tnk_group_update = "Auto Update",
		tnk_upd_mode = "Mode",
		tnk_upd_mode_tip = "Ask: shows update card and waits until you click Reload (never auto-reloads). Auto: installs silently and reloads only in main menu. Off: manual check only.",
		tnk_upd_m_ask = "Ask me",
		tnk_upd_m_auto = "Auto",
		tnk_upd_m_off = "Off",
		tnk_upd_status_lbl = "v1.1.0",
		tnk_upd_check = "Check / Update",
		tnk_upd_check_tip = "Check GitHub for a newer version and open the update card if available.",
		tnk_upd_changelog = "What's New",
		tnk_upd_changelog_tip = "Open a compact summary of changes for the current or available version.",
		tnk_upd_reload = "Reload Scripts",
		tnk_upd_reload_tip = "Reload Umbrella scripts now to apply the downloaded update.",
		tnk_upd_st_idle = "%s (latest)",
		tnk_upd_st_checking = "%s (checking...)",
		tnk_upd_st_downloading = "Downloading %s...",
		tnk_upd_st_avail = "Available: %s",
		tnk_upd_st_ready = "Installed %s (reload)",
		tnk_upd_st_err = "%s (no response)",
		tnk_upd_st_nowrite = "%s (write error)",
		tnk_upd_st_off = "%s (auto off)",
		tnk_upd_st_dup = "%s (duplicates: %d)",
		tnk_upd_card_title = "Tinker Pro",
		tnk_upd_card_sub_avail = "Update available",
		tnk_upd_card_sub_done = "Updated",
		tnk_upd_card_sub_cur = "What's new",
		tnk_upd_card_dl = "Downloading update...",
		tnk_upd_card_ready = "Update installed. Reload scripts to apply.",
		tnk_upd_card_fallback = "Stability fixes and small improvements.",
		tnk_upd_btn_update = "Update",
		tnk_upd_btn_later = "Later",
		tnk_upd_btn_skip = "Skip",
		tnk_upd_btn_reload = "Reload now",
		tnk_upd_btn_ok = "Got it",
		tnk_upd_toast_ready = "[Tinker Pro] Updated to %s! Reloading...",
		tnk_upd_toast_ready_manual = "[Tinker Pro] Updated to %s! Click Reload to apply.",
		tnk_upd_toast_avail = "[Tinker Pro] New version %s is available",
		tnk_upd_toast_latest = "[Tinker Pro] Already on the latest version (%s)",
		tnk_upd_toast_dedup = "[Tinker Pro] Removed %d duplicate copy(ies), kept %s. If they return, clean C:\\Umbrella\\scripts",
		tnk_upd_toast_dedup_lock = "[Tinker Pro] Found %d duplicate script file(s) in scripts/ that could not be removed automatically. Delete extra copies manually.",
		tnk_chain_routing = "2-Step Chain Routing",
		tnk_chain_routing_tip = "Prefers targets that allow chaining to an adjacent camp or pair before teleporting home.",
		tnk_tower_defend = "Auto Tower Wave Defense",
		tnk_tower_defend_tip = "Boosts priority for large enemy creep waves pushing an unguarded allied tower.",
		tnk_gear_tower_def = "Tower Defense Settings",
		tnk_tower_defend_min = "Min Wave Creeps",
		tnk_tower_defend_min_tip = "Minimum enemy creeps near an allied tower to trigger priority defense.",
		tnk_tower_defend_mult = "Priority Boost",
		tnk_tower_defend_mult_tip = "GPS multiplier applied to large waves threatening an allied tower.",
		tnk_gear_prewave = "Pre-Wave Settings",
		tnk_precast_max_wait = "Max Pre-Wave Wait",
		tnk_precast_max_wait_tip = "Maximum seconds before the next incoming enemy wave to wait, Rearm, and pre-cast March.",
		tnk_fin_aa_max_hits = "AA Finisher Max Hits",
		tnk_fin_aa_max_hits_tip = "Finish low-HP neutral survivors up to this many right-clicks before March or leaving.",
		tnk_camp_kite_hp = "Camp Kite HP Threshold",
		tnk_camp_kite_hp_tip = "Step back from aggressive neutrals when Tinker HP falls below this percent while March is on cooldown.",
		tnk_hud_gpm = "Live GPM & CS Tracker",
		tnk_hud_gpm_tip = "Tracks live Gold/min, CS/min, XP/min, and stacks across your Auto-Farm session or whole match.",
		tnk_gear_gpm = "GPM Tracker Settings",
		tnk_gpm_mode = "Display Mode",
		tnk_gpm_mode_tip = "Choose where to display live GPM statistics.",
		tnk_gpm_m_both = "Status Pill + Card",
		tnk_gpm_m_pill = "Status Pill Only",
		tnk_gpm_m_card = "Floating Card Only",
		tnk_gpm_source = "Time Window",
		tnk_gpm_source_tip = "Session measures active Auto-Farm speed from start or Reset; Match measures overall game rate.",
		tnk_gpm_src_sess = "Farm Session",
		tnk_gpm_src_match = "Whole Match",
		tnk_gpm_show_cs = "Show CS / min",
		tnk_gpm_show_xpm = "Show XPM",
		tnk_gpm_show_stacks = "Show Stacks",
		tnk_gpm_reset = "Reset Session Stats",
		tnk_gpm_reset_tip = "Reset active Auto-Farm GPM, CS, XPM, and timer counters to zero.",
		tnk_gpm_card_title = "Farm Tracker",
		tnk_gpm_lbl_sess = "SESSION",
		tnk_gpm_lbl_match = "MATCH",
		tnk_gpm_lbl_cs = "CS",
		tnk_gpm_lbl_xpm = "XPM",
		tnk_gpm_lbl_gold = "Earned",
		tnk_gpm_lbl_stacks = "Stacks",
		tnk_gear_world_vis = "World Visual Layers",
		tnk_vis_route = "Route & Pull Lines",
		tnk_vis_march_box = "March Preview Box",
		tnk_vis_badge = "Cast Plan Badge",
		tnk_vis_enemy_rings = "Enemy & Fog Rings",
		tnk_vis_escape_line = "Escape Route & Blink",
		tnk_gear_sidelanes = "Side-Lane Timer",
		tnk_side_lanes_auto = "Auto-Open Top/Bot by Minute",
		tnk_side_lanes_auto_tip = "Keeps Top and Bot waves locked until the chosen minute (still defends ally towers).",
		tnk_side_lanes_min = "Top/Bot Start Minute",
		tnk_side_lanes_min_tip = "Game minute when Top and Bot lane waves unlock for auto-farm.",
		tnk_ally_lane_policy = "Allied Lane Policy",
		tnk_ally_lane_policy_tip = "Choose whether to yield lane waves to nearby allied cores (Pos 1/3), any ally, or farm greedily.",
		tnk_alp_greedy = "Greedy",
		tnk_alp_cores = "Yield to Cores",
		tnk_alp_all = "Yield to Any Ally",
		tnk_ally_lane_radius = "Lane Yield Radius",
		tnk_ally_lane_radius_tip = "Skips a lane wave if a protected ally is within this radius of the wave.",
		tnk_wait_precast = "Pre-Cast March at :59",
		tnk_wait_precast_tip = "Casts the first March 1s before :00 while waiting at a camp so robots hit on spawn.",
		tnk_gear_stack = "Stack Settings",
		tnk_max_camp_stacks = "Max Stacks Before Clear",
		tnk_max_camp_stacks_tip = "Stops stacking a camp once it reaches this count and prioritizes clearing the stacked bounty.",
		tnk_stack_stop_lvl = "Stop Stacking at Level",
		tnk_stack_stop_lvl_tip = "Disables auto-stacking once Tinker reaches this hero level so camps are cleared directly for higher GPM.",
		tnk_fin_aa_max_lvl = "AA Finisher Max Level",
		tnk_fin_aa_max_lvl_tip = "Stops right-clicking neutral survivors above this level so high-level Tinker moves instantly between spots.",
		tnk_fountain_adaptive = "Adaptive Fountain Leave",
		tnk_fountain_adaptive_tip = "Lowers the leave mana threshold slightly at high mana pools (1400+) under Bottle TP regen.",
		tnk_blink_before_tp = "Blink/Turrets Before Unsafe TP",
		tnk_blink_before_tp_tip = "Blinks deep into trees before TP when on the enemy half, under enemy tower, or exposed on river/enemy wave. Uses Turrets only under real enemy threat, never in your own safe jungle.",
		tnk_auto_neutral_items = "Auto Neutral Items",
		tnk_auto_neutrals_tip = "Automatically uses active Neutral Artifacts for mana/HP sustain, travel mobility, farm speed, and escape.",
		tnk_gear_neutrals = "Neutral Items Settings",
		tnk_neut_sustain = "Sustain",
		tnk_neut_mobility = "Travel Mobility",
		tnk_neut_escape = "Escape Saves",
		tnk_neut_farm = "Farm Clear",
		tnk_grab_wisdom = "Grab Shrine of Wisdom",
		tnk_grab_wisdom_tip = "Opportunistically claims a nearby active Shrine of Wisdom after finishing adjacent camps when safe.",
		tnk_gear_wisdom = "Shrine of Wisdom Settings",
		tnk_grab_wisdom_enemy = "Allow Enemy Shrine",
		tnk_grab_wisdom_dist = "Max Detour Radius",
		tnk_pill_wisdom = "Wisdom Shrine",
		tnk_farm_preset = "Farm Tempo Preset",
		tnk_farm_preset_tip = "Auto adapts farming style by hero level (Early: stacks+AA, Mid: fast pairs+Wisdom, Late 18+: high-GPM split-push). Manual uses your raw sliders.",
		tnk_fp_auto = "Auto by Level",
		tnk_fp_custom = "Manual",
		tnk_fp_split = "Max Split-Push",
		tnk_ward_detect = "Enemy Ward Detector",
		tnk_ward_detect_tip = "Detects hidden enemy Observer Wards when visible with no enemies nearby, marks them on Farm Map, and scales risk dynamically by nearby/missing enemies.",
		tnk_toast_ward = "Suspected Enemy Ward",
		tnk_group_combat = "Combo",
		tnk_tab_dodge = "Turret Dodger",
		tnk_tab_farm = "Auto Farm",
		tnk_group_combat_hud = "Combat HUD & Constructor",
		tnk_group_combat_items = "Items & Protections",
		tnk_group_combat_helpers = "Auto Helpers",
		tnk_combat_enable = "Enable",
		tnk_combat_enable_tip = "Master switch for Tinker Pro tactical combat engine, Hit & Run, Linken Breaker, and Auto-Blind.",
		tnk_combat_key = "Combat Key",
		tnk_combat_key_tip = "Hold to execute the active Combat Slot rotation on the best target. Auto-Farm automatically yields while held.",
		tnk_bind_combat_name = "Tinker Pro: Combat",
		tnk_combat_slot = "Active Combat Slot",
		tnk_combat_slot_tip = "Choose from 4 tactical styles (including Adaptive Dynamic Auto) or 3 custom constructor slots. Switchable on-the-fly on the Slot Bar HUD.",
		tnk_slot_1 = "1: Auto",
		tnk_slot_2 = "2: Burst / Starforge",
		tnk_slot_3 = "3: Perma-Lock",
		tnk_slot_4 = "4: Siege",
		tnk_slot_5 = "5: Custom 1",
		tnk_slot_6 = "6: Custom 2",
		tnk_slot_7 = "7: Custom 3",
		tnk_slot_1_short = "AUTO",
		tnk_slot_2_short = "BURST",
		tnk_slot_3_short = "LOCK",
		tnk_slot_4_short = "SIEGE",
		tnk_slot_5_short = "C1",
		tnk_slot_6_short = "C2",
		tnk_slot_7_short = "C3",
		tnk_slot_1_desc = "Adaptive Dynamic Brain. Tracks enemy escapes/BKB CDs, allied CC/stuns, your items/Shard/Aghs, and danger zones (Chrono/Black Hole) to switch between Burst, Lock, and Siege.",
		tnk_slot_2_desc = "7.42 Solo Burst (Hex, predicted Starforge/Meteor Hammer on moving Hex or allied CC/Eul, EBlade->Dagon, Pure Laser, Rearm). Blinks only with clear line of sight and outside danger zones.",
		tnk_slot_3_desc = "Perma-Lock (Warp Flare + Deploy Turrets + EBlade->Dagon + Rearm). Drops Turrets BEHIND enemy (+115u knock-in) and chains Warp Flare + Rearm nonstop, saving Laser only for lethal finish.",
		tnk_slot_4_desc = "Backline Siege & Aghs Heal (March + Artillery Turrets). Stays safely back (700-1450u), aims 24-angle March through max enemies & wounded Aghs allies AND drops max-range Turrets + Rearm (+Glimmer).",
		tnk_slot_5_desc = "Custom Combo Slot 1. Build exact icon sequence in the Constructor.",
		tnk_slot_6_desc = "Custom Combo Slot 2. Build exact icon sequence in the Constructor.",
		tnk_slot_7_desc = "Custom Combo Slot 3. Build exact icon sequence in the Constructor.",
		tnk_combat_slot_next = "Next Combat Slot",
		tnk_combat_slot_next_tip = "Press to cycle forward through Combat Slots 1-7.",
		tnk_bind_slot_next = "Tinker Pro: Next Slot",
		tnk_combat_slot_prev = "Previous Combat Slot",
		tnk_combat_slot_prev_tip = "Press to cycle backward through Combat Slots 1-7.",
		tnk_bind_slot_prev = "Tinker Pro: Prev Slot",
		tnk_combat_target_mode = "Target Priority",
		tnk_combat_target_mode_tip = "How Combat picks your main target within acquisition radius.",
		tnk_ctm_cursor = "Closest to Cursor",
		tnk_ctm_lowhp = "Lowest HP",
		tnk_ctm_threat = "Highest Threat / Carry",
		tnk_combat_target_lock = "Lock Target While Held",
		tnk_combat_target_lock_tip = "Keeps focusing the locked hero while Combat key is held until dead, invulnerable, or out of range.",
		tnk_combat_target_radius = "Cursor Target Radius",
		tnk_combat_target_radius_tip = "Search radius around cursor for acquiring a combat target.",
		tnk_combat_hitrun = "Hit & Run",
		tnk_combat_hitrun_tip = "Weaves right-clicks and smooth distance-keeping movement between casts without interrupting Rearm or TP.",
		tnk_gear_hitrun = "Hit & Run Settings",
		tnk_combat_keep_dist = "Keep Distance %",
		tnk_combat_keep_dist_tip = "Preferred standoff distance as percentage of your attack/cast range (0% = close in, 100% = max range kite).",
		tnk_combat_move_cursor = "Move to Cursor When Idle",
		tnk_combat_move_cursor_tip = "Walks toward your mouse cursor when holding Combat key with no valid enemy in range.",
		tnk_combat_move_cursor_fight = "Move to Cursor in Combo",
		tnk_combat_move_cursor_fight_tip = "Continuously walks toward your mouse cursor while holding Combat key instead of automatic Hit & Run spacing.",
		tnk_combat_blink_mode = "Combat Blink Style",
		tnk_combat_blink_mode_tip = "Controls how Blink Dagger is used during combat.",
		tnk_combat_blink_cursor = "Blink to Cursor in Combo",
		tnk_combat_blink_cursor_tip = "Blinks straight toward your mouse cursor on cooldown while holding Combat key (avoids AoE danger zones, respects Blink OFF badge).",
		tnk_cblk_smart = "Smart Safe Reposition",
		tnk_cblk_cursor = "Blink Toward Cursor",
		tnk_cblk_off = "Manual Blink Only",
		tnk_gear_cblink = "Combat Blink Settings",
		tnk_combat_blink_safe_dist = "Blink Safe Distance",
		tnk_combat_blink_safe_dist_tip = "Minimum standoff distance from target when Smart Blink repositions Tinker.",
		tnk_combat_blink_trees = "Prefer Tree / Fog Cover",
		tnk_combat_blink_trees_tip = "In Siege mode only, prefers safe spots near trees with fog cover. Burst and Lock always require clear line of sight.",
		tnk_combat_art_ratio = "Siege Turret Reach",
		tnk_combat_art_ratio_tip = "How deeply the enemy must be inside Deploy Turrets missile search radius (650-800u) when casting at max range (lower = stricter hit, higher = max ~1450u edge poke).",
		tnk_combat_march_policy = "Combat March Policy",
		tnk_combat_march_policy_tip = "Controls when March of the Machines is woven into Burst (Siege mode always spams both March and Turrets).",
		tnk_cmarch_auto = "Smart",
		tnk_cmarch_always = "Always Weave",
		tnk_cmarch_rearm2 = "Rearm Lv2+ or Controlled",
		tnk_cmarch_off = "Disable March in Combo",
		tnk_combat_bar_show = "Combat Slot Bar HUD",
		tnk_combat_bar_show_tip = "Compact draggable HUD bar showing Slots 1-7 with 1-click switch and tooltips.",
		tnk_gear_cbar = "Slot Bar Settings",
		tnk_combat_bar_wheel = "Mouse Wheel Switch",
		tnk_combat_bar_wheel_tip = "Scroll mouse wheel while hovering the Combat Slot Bar to switch modes quickly.",
		tnk_combat_bar_tips = "Show Style Tooltips",
		tnk_combat_bar_tips_tip = "Displays build recommendations and behavior explanation when hovering any slot.",
		tnk_combat_bar_style = "Slot Bar Layout",
		tnk_combat_bar_style_tip = "Choose visual layout for the Combat Slot Bar (synced with your HUD Visual Style and Menu.Style theme).",
		tnk_cbar_cards = "Icon Cards",
		tnk_cbar_pill = "Compact Pill",
		tnk_cbar_mini = "Minimalist",
		tnk_cbar_nobind = "NO KEY",
		tnk_cbar_nobind_tip = "Combo key is not bound! Set Combo Key in Main Settings.",
		tnk_combat_show_custom = "Show Custom Slots on Bar",
		tnk_combat_show_custom_tip = "Shows Custom Constructor Slots 5-7 on the Slot Bar. Disable to keep only the 4 main styles.",
		tnk_inv_item_badges = "Inventory ON/OFF Badges",
		tnk_inv_item_badges_tip = "Draws clickable ON/OFF badges directly over your 6 inventory slots (bottom-right) to quickly toggle items in Combat.",
		tnk_gear_inv_badges = "Inventory Badges Options",
		tnk_inv_ctrl_toggle = "Ctrl+Click to Toggle Item",
		tnk_inv_ctrl_toggle_tip = "Requires holding Ctrl when clicking an inventory slot so normal clicks never toggle items.",
		tnk_badge_on = "ON",
		tnk_badge_off = "OFF",
		tnk_bld_hint_icons = "LMB drag | RMB remove",
		tnk_combat_builder_open = "Combo Constructor",
		tnk_combat_builder_open_tip = "Opens the visual drag-free click builder to customize action sequences for Custom Slots 6, 7, and 8.",
		tnk_combat_world_vis = "Combat World Visuals",
		tnk_combat_world_vis_tip = "Draws subtle target lock ring and Siege turret reach ring.",
		tnk_combat_linken_items = "Auto Linken Breaker",
		tnk_combat_linken_pop_tip = "Choose what can break Linken’s Sphere. Drag icons to set priority.",
		tnk_gear_linken = "Linken Breaker Priority",
		tnk_lnk_force = "Force Staff / Hurricane Pike",
		tnk_lnk_atos = "Rod of Atos",
		tnk_lnk_eul = "Eul / Wind Waker",
		tnk_lnk_nullifier = "Nullifier",
		tnk_lnk_warp = "Warp Flare",
		tnk_lnk_eblade = "Ethereal Blade",
		tnk_lnk_orchid = "Orchid / Bloodthorn",
		tnk_lnk_laser = "Laser",
		tnk_lnk_dagon = "Dagon",
		tnk_lnk_hex = "Hex",
		tnk_combat_respect_bkb = "Respect BKB / Debuff Immunity",
		tnk_combat_respect_bkb_tip = "Skips magic-blocked items/spells into BKB while still using valid Pure Laser, March, or saves.",
		tnk_combat_respect_lotus = "Respect Lotus Orb",
		tnk_combat_respect_lotus_tip = "Avoids reflecting Hex, Dagon, or Ethereal into active Lotus Orb (except lethal kills).",
		tnk_combat_respect_bm = "Respect Blade Mail",
		tnk_combat_respect_bm_tip = "Holds heavy burst nukes into active Blade Mail when Tinker HP is below 55%.",
		tnk_combat_items_list = "Combat Items",
		tnk_cmb_use_items_tip = "Choose combat items and drag their icons to set priority.",
		tnk_gear_citems = "Combat Items Selection",
		tnk_ci_hex = "Scythe of Vyse",
		tnk_ci_eblade = "Ethereal Blade",
		tnk_ci_dagon = "Dagon",
		tnk_ci_starforge = "Starforge / Meteor Hammer",
		tnk_ci_caduceus = "Caduceus",
		tnk_ci_shiva = "Shiva's Guard",
		tnk_ci_orchid = "Orchid / Bloodthorn",
		tnk_ci_atos = "Rod of Atos / Gleipnir",
		tnk_ci_nullifier = "Nullifier",
		tnk_ci_force = "Force Staff / Hurricane Pike",
		tnk_ci_eul = "Eul / Wind Waker",
		tnk_ci_bkb = "Auto BKB",
		tnk_ci_sustain = "Sustain Saves",
		tnk_ci_neutrals = "Offensive Neutrals",
		tnk_cmb_turret_mode = "Combat Turrets Mode",
		tnk_cmb_turret_mode_tip = "Controls how Combat uses Deploy Turrets. Always synced with Turret Auto-Dodger and 0.56s mobility lock.",
		tnk_combat_glimmer_rearm = "Glimmer Cape During Rearm",
		tnk_combat_glimmer_rearm_tip = "Automatically casts Glimmer Cape on Tinker during Rearm channel (non-cancelling) when enemies are within 1350u.",
		tnk_combat_turret_pull = "Knock-In Turret Behind Enemy",
		tnk_combat_turret_pull_tip = "In Perma-Lock mode, places Deploy Turrets +115u behind the target so impact knocks them back toward Tinker.",
		tnk_combat_warp_no_cc = "Skip Warp Flare on CC Target",
		tnk_combat_warp_no_cc_tip = "In Burst/Dynamic modes, avoids knocking a Hexed or Stunned target 300u out of Starforge/Laser range (Perma-Lock always chains Warp).",
		tnk_ctur_style = "Style Default",
		tnk_ctur_both = "Offense + Self-Push",
		tnk_ctur_off = "Offense Placement Only",
		tnk_ctur_kite = "Self-Push Kite Only",
		tnk_blind_enable = "Auto Laser Blind",
		tnk_blind_enable_tip = "Automatically casts Laser on an enemy physical carry actively attacking Tinker or a wounded ally (never cancels Rearm/TP).",
		tnk_gear_blind = "Auto Blind Options",
		tnk_blind_self = "Protect Self",
		tnk_blind_allies = "Protect Wounded Allies",
		tnk_blind_ally_hp = "Ally HP Threshold",
		tnk_blind_ally_hp_tip = "Cast Laser blind on enemy carry attacking an ally below this HP percentage.",
		tnk_bld_title = "Combo Constructor",
		tnk_bld_seq = "Sequence",
		tnk_bld_palette = "Add Action",
		tnk_bld_clear = "Clear",
		tnk_bld_default = "Reset Slot",
		tnk_bld_empty = "Empty slot - click actions below to build sequence",
		tnk_bld_opt_blink = "Auto Blink",
		tnk_bld_opt_linken = "Pop Linken",
		tnk_bld_opt_hitrun = "Hit & Run",
		tnk_bld_opt_rearm = "Loop Rearm",
		tnk_act_hex = "Hex",
		tnk_act_eblade = "EBlade",
		tnk_act_dagon = "Dagon",
		tnk_act_caduceus = "Caduceus",
		tnk_act_force = "Force / Pike / Caduceus",
		tnk_act_orchid = "Orchid / Bloodthorn",
		tnk_act_shiva = "Shiva's Guard",
		tnk_act_nullifier = "Nullifier",
		tnk_act_atos = "Atos / Gleipnir",
		tnk_act_eul = "Eul / Wind Waker",
		tnk_act_starforge = "Starforge / Meteor Hammer",
		tnk_act_glimmer = "Glimmer Cape",
		tnk_act_bkb = "BKB",
		tnk_act_laser = "Laser",
		tnk_act_march = "March",
		tnk_act_turrets = "Turrets",
		tnk_act_warp = "Warp",
		tnk_act_blink = "Blink",
		tnk_act_rearm = "Rearm",
		tnk_group_cfg = "Profiles & Configs",
		tnk_group_cfg_share = "Share & Import / Export",
		tnk_cfg_preset = "Config Profile",
		tnk_cfg_std = "Standard",
		tnk_cfg_preset_tip = "Built-in Standard config plus your own saved configs. Keybinds and updater settings are never overwritten.",
		tnk_cfg_load = "Load Selected Config",
		tnk_cfg_name = "Config Name",
		tnk_cfg_name_tip = "Enter a name to save a new config or rename the selected user config.",
		tnk_cfg_save = "Save / Create Config",
		tnk_cfg_rename = "Rename Selected",
		tnk_cfg_delete = "Delete Selected",
		tnk_cfg_reset_std = "Reset All to Standard",
		tnk_cfg_code = "Config Code TNK1",
		tnk_cfg_code_tip = "Save or Export fills this field (Ctrl+A, Ctrl+C to copy). Paste a TNK1 share code here and click Import.",
		tnk_cfg_export = "Export to Share Code",
		tnk_cfg_import = "Import from Share Code",
		tnk_cfg_status = "Status: ready",
		tnk_cfg_backup = "Configs Backup",
		tnk_cfg_st_loaded = "Loaded config: %s",
		tnk_cfg_st_saved = "Saved config: %s",
		tnk_cfg_st_renamed = "Renamed to: %s",
		tnk_cfg_st_deleted = "Deleted config: %s",
		tnk_cfg_st_exported = "Exported TNK1 code (%d chars)",
		tnk_cfg_st_imported = "Imported config: %s",
		tnk_cfg_st_reset = "Restored Standard defaults",
		tnk_cfg_st_err_name = "Enter a valid config name",
		tnk_cfg_st_err_std = "Built-in Standard cannot be modified or deleted",
		tnk_cfg_st_err_code = "Invalid or corrupted TNK1 share code",
		tnk_cfg_st_err_sel = "Select a user config first",
		tnk_toast_blind = "Auto Laser Blind",
		tnk_toast_slot = "Combat Style",
		tnk_toast_tp_abort = "Dangerous TP Aborted",
		tnk_antifail_rearm = "Anti-Fail Rearm & TP",
		tnk_antifail_rearm_tip = "Blocks accidental movement, attacks, spells, and external scripts from cancelling Rearm or Teleport channels.",
		tnk_gear_antifail = "Anti-Fail Settings",
		tnk_antifail_tp = "Protect Teleport (Keen / TP)",
		tnk_antifail_tp_tip = "Also protects Keen Conveyance and Town Portal Scroll channels from accidental or external-script interruption.",
		tnk_antifail_queue = "Pre-Queue Next Action",
		tnk_antifail_queue_tip = "Buffers a spell, item, or move pressed during TP/Rearm and executes it right after the channel finishes.",
		tnk_antifail_stop_mode = "Manual Stop Behavior",
		tnk_antifail_stop_mode_tip = "Controls how your Stop (S) / Hold key cancels a protected channel. External LastHit Stop orders are always blocked.",
		tnk_af_stop_dbl = "Double-tap Stop (S)",
		tnk_af_stop_single = "Single Stop (S)",
		tnk_af_stop_block = "Block Stop (Escape Only)",
		tnk_queue_next = "NEXT",
		tnk_farm_strict_lock = "Lock Auto-Farm Input",
		tnk_farm_strict_lock_tip = "Locks out accidental mouse clicks and external scripts while Auto-Farm is active until you manually toggle Auto-Farm off (Escape still works).",
		tnk_farm_stop_on_fight = "Stop Auto-Farm on Fight / TP",
		tnk_farm_stop_on_fight_tip = "Automatically turns off Auto-Farm (and its toggle bind) when you hold Combo, manually cast Keen Teleport / TP Scroll, or manually cast a spell/item on an enemy hero.",
		tnk_march_spam_key = "March Spam Key",
		tnk_march_spam_key_tip = "Hold to continuously spam March of the Machines toward your cursor + Rearm (great for blind wave push or defense without a target).",
		tnk_bind_mspam_name = "Tinker Pro: March Spam",
		tnk_gear_mspam = "March Spam Options",
		tnk_mspam_glimmer = "Glimmer During Rearm",
		tnk_mspam_glimmer_tip = "Automatically uses Glimmer Cape during Rearm while holding March Spam if enemies are nearby.",
		tnk_mspam_blink = "Blink Toward Cursor",
		tnk_mspam_blink_tip = "Automatically Blinks safely toward your cursor between March + Rearm cycles while held.",
		tnk_mspam_bottle = "Bottle / Mana Draught in Rearm",
		tnk_mspam_bottle_tip = "Uses Bottle or Mana Draught non-interruptingly during Rearm while spamming Marches.",
		tnk_pill_mspam = "March Spam",
		tnk_hud_edge_dock = "Magnetic Edge Dock & Fold",
		tnk_hud_edge_dock_tip = "Snaps Status Pill to left/right screen edges with a fold chevron toggle.",
		tnk_gear_map_vis = "Farm Map Visuals",
		tnk_map_visual_style = "Map Visual Style",
		tnk_map_visual_style_tip = "Visual appearance of the Interactive Farm Map lanes, camps, and minimap tint.",
		tnk_map_st_neon = "Neon Roads",
		tnk_map_st_accent = "Menu Accent",
		tnk_map_st_classic = "Classic Tactical",
		tnk_map_show_tooltips = "Camp Hover Tooltips",
		tnk_map_show_tooltips_tip = "Shows camp tier, stack count, respawn timer, and toggle hint when hovering spots on the Farm Map.",
		tnk_map_show_towers = "Show Towers & Waves",
		tnk_map_show_towers_tip = "Displays tower markers, Outposts, and predicted incoming enemy creep waves on the Farm Map.",
		tnk_esc_invis_warn = "Escape Invis / VBE Threats",
		tnk_esc_invis_warn_tip = "Detects invisible enemies (Riki, Slark Shadow Blade, BH, Nyx, Clinkz, Weaver, Smoke) via unexplained Visible-By-Enemy on you or nearby allies/creeps and MapHack invis-cast spots, aborting Rearm/TP to escape immediately.",
		tnk_toast_invis = "Invis / VBE Threat",
		tnk_farm_assist = "Farm Assistant (Spots & Hints)",
		tnk_farm_assist_tip = "Shows clickable world double-camp spots and chess-style best-spot hints while playing manually (when full Auto-Farm is OFF).",
		tnk_gear_assist = "Farm Assistant Options",
		tnk_farm_assist_click = "Click-to-Farm Double Spots",
		tnk_farm_assist_click_tip = "Click any double-camp world badge while playing manually to auto-position and cast alternating Marches on both camps (cancels on manual move).",
		tnk_farm_assist_hint = "Best Next Spot Hint",
		tnk_farm_assist_hint_tip = "Highlights the highest-GPM safe spot or upcoming :51 stack window with a subtle world guide line while playing manually.",
		tnk_assist_best = "BEST",
		tnk_assist_stack_fmt = "STACK :%02d",
		tnk_ks_hint = "Kill Stealer Active (Synergy)",
		tnk_ks_hint_tip = "Built-in Umbrella Kill Stealer is enabled. Tinker Pro yields briefly to its casts; disable right-click steal in Kill Stealer if auto-attacks cancel mid-combo.",
	},
	ru = {
		tnk_group_farm = "Автофарм",
		tnk_enable = "Включить",
		tnk_enable_tip = "Главный переключатель Автофарма, Смарт-Эскейпа, авто-Ботла/нейтралок и HUD фарма.",
		tnk_gear_extra = "Дополнительно",
		tnk_debug = "Лог отладки",
		tnk_debug_tip = "Пишет решения фарма, расчет жуков, станы и статистику GPM в debug.log и буфер памяти.",
		tnk_debug_dump = "Сохранить лог в файл",
		tnk_debug_dump_tip = "Выгружает накопленный лог и срез настроек в scripts/tinker_pro_debug.log.",
		tnk_toast_log_saved = "Лог отладки сохранен",
		tnk_toast_log_empty = "Буфер лога отладки пуст",
		tnk_pause_manual = "Пауза при ручном управлении",
		tnk_pause_manual_tip = "Временно ставит автофарм на паузу, когда вы вручную двигаетесь, атакуете или кастуете.",
		tnk_manual_pause_sec = "Длительность паузы",
		tnk_manual_pause_sec_tip = "На сколько секунд приостанавливать автофарм после ручного приказа.",
		tnk_respect_allies = "Уступать союзным корам",
		tnk_respect_allies_tip = "Не забирает споты, которые прямо сейчас бьет союзный кор рядом.",
		tnk_farm_key = "Клавиша автофарма",
		tnk_farm_key_tip = "Переключатель запуска и остановки умного автофарма.",
		tnk_bind_farm_name = "Tinker Pro: Автофарм",
		tnk_farm_mode = "Режим фарма",
		tnk_farm_mode_tip = "Умный сочетает безопасные линии, двойные кемпы и стаки. Только лес игнорирует линии. Приоритет линий фокусирует волны.",
		tnk_mode_smart = "Умный",
		tnk_mode_jungle = "Только лес",
		tnk_mode_lanes = "Приоритет линий",
		tnk_dmg_margin = "Запас урона жуков",
		tnk_dmg_margin_tip = "Запас урона в процентах на движение крипов и соло-драконов (+% надежнее, -% жаднее).",
		tnk_auto_stack = "Автостак кемпов",
		tnk_auto_stack_tip = "Отводит ближних Древних или Больших крипов на :53-:55, если не успеть добить до :00, и выходит из бокса спавна.",
		tnk_precast_wave = "Прекаст под след. пачку",
		tnk_precast_wave_tip = "Предвидит следующую волну линии (до 3.5 с) и кидает диагональных жуков из безопасного ХГ/кустов.",
		tnk_umbrella_synergy = "Синергия с модулями Umbrella",
		tnk_umbrella_synergy_tip = "Уступает 0.3 с встроенным Kill Stealer и Auto-Dodger, не уводя автофарм в ручную паузу.",
		tnk_use_finishers = "Умное добивание",
		tnk_use_finishers_tip = "Добивает одиночных жирных нейтралов (например, Гранитного голема или Черного дракона) Шивой, Лазером или тычкой вместо лишнего Rearm+March.",
		tnk_gear_finishers = "Способы добивания",
		tnk_fin_shiva = "Использовать Shiva Blast",
		tnk_fin_laser = "Добивать нейтралов Лазером",
		tnk_fin_laser_tip = "Добивает выжившего жирного нейтрала Лазером (с мид/лейт гейма), только когда Лазер реально убивает крипа, экономит Rearm+March и оставляет ману на ТП домой.",
		tnk_fin_laser_min_lvl = "Лазер на добив с уровня",
		tnk_fin_laser_min_lvl_tip = "Не тратит Лазер на добивание нейтралов ниже этого уровня героя, чтобы не проседать по мане в начале игры.",
		tnk_fin_aa = "Добивать автоатакой",
		tnk_auto_bottle = "Умный Bottle",
		tnk_auto_bottle_tip = "Пьет Bottle вне боя и прямо во время Rearm/TP без отмены каста.",
		tnk_gear_bottle = "Ботл и каст в ченнеле",
		tnk_bottle_channel = "Пить Bottle во время Rearm/TP",
		tnk_bottle_channel_tip = "Автоматически нажимает Bottle во время ченнела Rearm или Keen Conveyance без срыва каста.",
		tnk_bottle_fountain_tp = "Пить Bottle во время TP с фонтана",
		tnk_bottle_fountain_tp_tip = "Делает глоток при телепорте с фонтана, чтобы аура сразу восстановила 3/3 заряда до прилета.",
		tnk_manual_channel_items = "Безопасные предметы в ченнеле",
		tnk_manual_channel_items_tip = "Позволяет вручную нажимать Bottle, Mango, Mana Draught, Clarity и Salve во время Rearm/TP без отмены каста.",
		tnk_blink_travel = "Blink + Keen Conveyance",
		tnk_blink_travel_tip = "Использует Blink между спотами и линиями, а также Keen Conveyance к волнам и на фонтан.",
		tnk_gear_blink = "Перемещение и фонтан",
		tnk_blink_hold_dark = "Беречь Blink в темной карте",
		tnk_blink_hold_dark_tip = "Не тратит Blink на короткие перебежки, когда враги пропали с карты.",
		tnk_fountain_mana = "Мин. мана на фонтане",
		tnk_fountain_mana_tip = "Ждать на фонтане до этого процента маны перед вылетом.",
		tnk_fountain_hp = "Мин. HP на фонтане",
		tnk_fountain_hp_tip = "Ждать на фонтане до этого процента здоровья перед вылетом.",
		tnk_group_safety = "Опасность карты и Эскейп",
		tnk_smart_escape = "Смарт-Эскейп",
		tnk_smart_escape_tip = "Замечает гангеров, летящие скиллы или резкий урон и уходит через Blink, прыжок Турелями, Варп, Лазер и сейвы.",
		tnk_gear_escape = "Инструменты побега",
		tnk_esc_blink = "Побег через Blink",
		tnk_esc_turret_jump = "Прыжок Турелями",
		tnk_esc_warp = "Варп-граната в угрозу",
		tnk_esc_laser = "Лазер в угрозу",
		tnk_esc_items = "Защитные предметы",
		tnk_esc_vis_warn = "Отступать при засвете в темноте",
		tnk_esc_farm_only = "Только во время Автофарма",
		tnk_esc_farm_only_tip = "Автоматический Смарт-Эскейп срабатывает только при включенном Автофарме. Клавиша ручного побега работает всегда.",
		tnk_escape_key = "Клавиша ручного побега",
		tnk_escape_key_tip = "Зажми для побега к курсору (Wind Waker, Glimmer, Blink, Ethereal и цикл Турели -> Rearm).",
		tnk_bind_escape_name = "Tinker Pro: Смарт-Эскейп",
		tnk_esc_seq = "Порядок побега",
		tnk_esc_seq_tip = "Приоритет между Блинком и защитными предметами при побеге.",
		tnk_esc_seq_smart = "WW / Глиммер -> Блинк",
		tnk_esc_seq_blink = "Блинк -> WW / Глиммер",
		tnk_esc_dir_mode = "Направление побега",
		tnk_esc_dir_mode_tip = "Куда уводить Тинкера при Смарт-Эскейпе: за курсором мыши, строго к союзному фонтану или к ближайшей союзной башне.",
		tnk_esc_dir_cursor = "К курсору",
		tnk_esc_dir_fountain = "К фонтану",
		tnk_esc_dir_tower = "К ближайшей башне",
		tnk_esc_rearm_turrets = "Реарм после толчка Турелями",
		tnk_esc_rearm_turrets_tip = "Жмет Rearm при откате Турелей во время удержания клавиши побега.",
		tnk_esc_glimmer_break = "Порог конца инвиза",
		tnk_esc_glimmer_break_tip = "За сколько секунд до конца Glimmer нажимать Турели и Блинк.",
		tnk_caution_level = "Профиль осторожности",
		tnk_caution_level_tip = "Регулирует риск при фарме открытых линий и чужого леса, когда врагов не видно.",
		tnk_caut_greedy = "Жадный",
		tnk_caut_balanced = "Сбалансированный",
		tnk_caut_safe = "Осторожный",
		tnk_enemy_mem_sec = "Память врагов в тумане",
		tnk_enemy_mem_sec_tip = "Сколько секунд помнить последнюю позицию врага с расширяющимся кругом угрозы.",
		tnk_danger_radius = "Радиус избегания врагов",
		tnk_danger_radius_tip = "Минимальная дистанция безопасности от видимых врагов и зон угрозы.",
		tnk_group_visuals = "HUD и Карта",
		tnk_hud_status = "Плашка статуса HUD",
		tnk_hud_status_tip = "Компактная перетаскиваемая панель: вкл/выкл фарма, безопасность карты, GPM и цель.",
		tnk_hud_map = "Интерактивная карта спотов",
		tnk_hud_map_tip = "Перетаскиваемая тактическая карта для включения/выключения отдельных кемпов, линий и просмотра угроз.",
		tnk_map_key = "Клавиша карты спотов",
		tnk_map_key_tip = "Быстрая клавиша открытия и закрытия карты фарма.",
		tnk_bind_map_name = "Tinker Pro: Карта фарма",
		tnk_world_visuals = "Маршрут и метки в мире",
		tnk_world_visuals_tip = "Рисует маршрут, направление жуков, план кастов на споте и круги памяти врагов.",
		tnk_ui_style = "Стиль HUD панелей",
		tnk_ui_style_tip = "Живая тема оформления, синхронизированная с Menu.Style().",
		tnk_style_minimal = "Минимал",
		tnk_style_classic = "Классика",
		tnk_style_glow = "Свечение",
		tnk_style_arcane = "Неон",
		tnk_hud_toasts = "Боковые тост-алерты",
		tnk_hud_toasts_tip = "Кликабельные карточки справа при TP врага, додже или эскейпе (ЛКМ - камера, ПКМ - закрыть).",
		tnk_gear_hud_extra = "Поведение HUD",
		tnk_hide_under_menu = "Скрывать HUD под меню",
		tnk_hide_under_menu_tip = "Прячет HUD-панели скрипта, когда открыто меню Umbrella.",
		tnk_hud_ctrl_drag = "Ctrl+ЛКМ для перетаскивания",
		tnk_hud_ctrl_drag_tip = "Требует зажатия Ctrl для перемещения плашек, чтобы не сбить их в бою.",
		tnk_pill_dodge_btn = "Додж",
		tnk_pill_prewave = "Под пачку",
		tnk_toast_tp = "TP врага рядом",
		tnk_toast_dodge = "Додж турелью",
		tnk_toast_escape = "Опасность! Побег",
		tnk_group_dodge = "Автододжер Турелями",
		tnk_group_dodge_rules = "Категории угроз",
		tnk_dodge_enable = "Включить",
		tnk_dodge_enable_tip = "Автоматически откидывает Тинкера Турелями от вражеских блинков, станов и рывков.",
		tnk_dodge_panel_key = "Клавиша списка доджа",
		tnk_dodge_panel_key_tip = "Открывает или закрывает панель выбора спеллов врагов для автододжа турелями.",
		tnk_bind_dodge_name = "Tinker Pro: Список доджа",
		tnk_dodge_panel_open = "Показать список доджа",
		tnk_dodge_panel_open_tip = "Отображает перетаскиваемую панель настройки доджа по каждому врагу.",
		tnk_dodge_invis_safe = "Не кастовать в инвизе",
		tnk_dodge_invis_safe_tip = "Не сбивает невидимость, кроме смертельных глобал-ультимейтов.",
		tnk_dodge_preserve_tp = "Не сбивать сейфовый TP",
		tnk_dodge_preserve_tp_tip = "Не отменяет Keen Conveyance ради далеких/нелетальных угроз.",
		tnk_dodge_safe_dir = "Умный угол отскока 400u",
		tnk_dodge_safe_dir_tip = "Корректирует угол сброса Турели, чтобы не откинуть в клифф или под вражеский тавр.",
		tnk_dodge_blinks = "Доджить вражеские Блинки",
		tnk_dodge_blinks_tip = "Откидывается от Blink Dagger, блинка AM, QoP и Phantom Strike в Тинкера.",
		tnk_dodge_ults = "Доджить AoE / глобал-ульты",
		tnk_dodge_ults_tip = "Реагирует на Black Hole, Chronosphere, RP, Ravage, Echo Stomp, Static Storm.",
		tnk_dodge_stuns = "Доджить станы и хуки",
		tnk_dodge_stuns_tip = "Откидывается от летящих хуков/копий/стрел, таргетных и AoE станов.",
		tnk_dodge_charges = "Доджить рывки и влеты",
		tnk_dodge_charges_tip = "Реагирует на Blast Off, разбег Бары, Skewer, Rolling Boulder, шар Панго, Onslaught.",
		tnk_dodge_melee = "Откидываться от мили-атак",
		tnk_dodge_melee_tip = "Ставит Турель на 185u в сторону мили-кора при замахе тычки по Тинкеру.",
		tnk_gear_dodge_melee = "Фильтр мили-атак",
		tnk_dodge_melee_min = "Работает с минуты",
		tnk_dodge_melee_min_tip = "С какой минуты матча включать защиту от автоатак мили-героев.",
		tnk_dodge_panel_title = "Список доджа по врагам",
		tnk_dodge_panel_empty = "Пока нет видимых врагов",
		tnk_dodge_melee_lbl = "Мили-атака",
		tnk_dodge_tip_toggle = "ЛКМ: Вкл/Выкл",
		tnk_hud_on = "ВКЛ",
		tnk_hud_off = "ВЫКЛ",
		tnk_hud_pause = "ПАУЗА",
		tnk_hud_free = "ФРИ",
		tnk_hud_caut = "РИСК",
		tnk_hud_dark = "ТЬМА",
		tnk_pill_off = "Автофарм выкл",
		tnk_pill_double = "Двойной кемп",
		tnk_pill_camp = "Фарм кемпа",
		tnk_pill_lane = "Фарм линии",
		tnk_pill_stack = "Стак кемпа",
		tnk_pill_travel = "Перелет",
		tnk_pill_fountain = "Фонтан",
		tnk_pill_escape = "Эскейп!",
		tnk_pill_wait = "Ждем крипов",
		tnk_pill_pause = "Пауза",
		tnk_pill_map_btn = "Карта",
		tnk_map_safe = "Чисто",
		tnk_map_risk = "Осторожно",
		tnk_map_dark = "Все пропали",
		tnk_map_title = "Карта фарма",
		tnk_map_stats = "%d/%d спотов  |  %d пар",
		tnk_map_preset_all = "Все",
		tnk_map_preset_mine = "Свой лес",
		tnk_map_preset_tri = "Тройка+",
		tnk_map_preset_safe = "Сейф",
		tnk_map_preset_anc = "Древние+",
		tnk_map_preset_none = "Сброс",
		tnk_map_stack_btn = "Автостак",
		tnk_map_pair_lbl = "Двойной спот",
		tnk_map_click_hint = "ЛКМ: вкл/выкл",
		tnk_map_pair_hint = "ЛКМ: вкл/выкл оба спота",
		tnk_map_stacks_fmt = "Стаки: x%d",
		tnk_map_respawn_fmt = "Респавн: %dc",
		tnk_map_lane_top = "Топ",
		tnk_map_lane_mid = "Мид",
		tnk_map_lane_bot = "Бот",
		tnk_camp_small = "Малый",
		tnk_camp_med = "Средний",
		tnk_camp_large = "Большой",
		tnk_camp_anc = "Древние",
		tnk_side_rad = "Свет",
		tnk_side_dir = "Тьма",
		tnk_st_idle = "ОЖИДАНИЕ",
		tnk_st_travel = "ПЕРЕЛЕТ",
		tnk_st_farm = "ФАРМ",
		tnk_st_stack = "СТАК",
		tnk_st_fountain = "ФОНТАН",
		tnk_st_escape = "ЭСКЕЙП",
		tnk_group_update = "Автообновление",
		tnk_upd_mode = "Режим",
		tnk_upd_mode_tip = "Спрашивать: показывает карточку и ждет нажатия Перезагрузить (сам не перезагружает). Авто: ставит тихо и перезагружает только в главном меню. Выкл: только вручную.",
		tnk_upd_m_ask = "Спрашивать",
		tnk_upd_m_auto = "Авто",
		tnk_upd_m_off = "Выкл",
		tnk_upd_status_lbl = "v1.1.0",
		tnk_upd_check = "Проверить / Обновить",
		tnk_upd_check_tip = "Проверить новую версию на GitHub и открыть карточку обновления.",
		tnk_upd_changelog = "Что нового",
		tnk_upd_changelog_tip = "Открыть краткий список изменений текущей или новой версии.",
		tnk_upd_reload = "Перезагрузить скрипты",
		tnk_upd_reload_tip = "Сразу перезагрузить скрипты Umbrella для применения обновления.",
		tnk_upd_st_idle = "%s (последняя)",
		tnk_upd_st_checking = "%s (проверка...)",
		tnk_upd_st_downloading = "Скачивание %s...",
		tnk_upd_st_avail = "Доступна %s",
		tnk_upd_st_ready = "Готова %s (релоад)",
		tnk_upd_st_err = "%s (нет ответа)",
		tnk_upd_st_nowrite = "%s (ошибка записи)",
		tnk_upd_st_off = "%s (авто выкл)",
		tnk_upd_st_dup = "%s (дубликаты: %d)",
		tnk_upd_card_title = "Tinker Pro",
		tnk_upd_card_sub_avail = "Доступно обновление",
		tnk_upd_card_sub_done = "Установлено",
		tnk_upd_card_sub_cur = "Что нового",
		tnk_upd_card_dl = "Скачиваем обновление...",
		tnk_upd_card_ready = "Обновление готово. Перезагрузите скрипты.",
		tnk_upd_card_fallback = "Улучшения стабильности и мелкие исправления.",
		tnk_upd_btn_update = "Обновить",
		tnk_upd_btn_later = "Позже",
		tnk_upd_btn_skip = "Пропустить",
		tnk_upd_btn_reload = "Перезагрузить",
		tnk_upd_btn_ok = "Понятно",
		tnk_upd_toast_ready = "[Tinker Pro] Обновлен до %s! Перезагрузка...",
		tnk_upd_toast_ready_manual = "[Tinker Pro] Обновлен до %s! Нажмите Перезагрузить.",
		tnk_upd_toast_avail = "[Tinker Pro] Доступна новая версия %s",
		tnk_upd_toast_latest = "[Tinker Pro] У вас уже последняя версия (%s)",
		tnk_upd_toast_dedup = "[Tinker Pro] Удалены дубликаты скрипта (%d шт.), оставлен %s. Если вернутся, очистите C:\\Umbrella\\scripts",
		tnk_upd_toast_dedup_lock = "[Tinker Pro] Найдены дубликаты скрипта (%d шт.) в папке scripts/, не удалось удалить автоматически. Удалите лишние копии вручную.",
		tnk_chain_routing = "Цепочка маршрута",
		tnk_chain_routing_tip = "Отдает приоритет целям, после которых хватает маны забрать соседний кемп или пару перед базой.",
		tnk_tower_defend = "Автосейв башен от волн",
		tnk_tower_defend_tip = "Повышает приоритет крупных пачек вражеских крипов, заходящих на пустую союзную вышку.",
		tnk_gear_tower_def = "Настройки защиты башен",
		tnk_tower_defend_min = "Мин. крипов в волне",
		tnk_tower_defend_min_tip = "Минимальное число крипов рядом с союзной башней для срабатывания защиты.",
		tnk_tower_defend_mult = "Бонус приоритета",
		tnk_tower_defend_mult_tip = "Множитель GPS для крупной волны, угрожающей союзной башне.",
		tnk_gear_prewave = "Настройки пред-волны",
		tnk_precast_max_wait = "Макс. ожидание волны",
		tnk_precast_max_wait_tip = "За сколько секунд до прихода следующей вражеской пачки ждать, жать Rearm и прекастить March.",
		tnk_fin_aa_max_hits = "Макс. тычек добивания",
		tnk_fin_aa_max_hits_tip = "Добивать лоу-ХП нейтралов с руки в пределах этого числа атак перед новым March или уходом.",
		tnk_camp_kite_hp = "Порог ХП для кайта кемпа",
		tnk_camp_kite_hp_tip = "Отступать от бьющих нейтралов, когда ХП Тинкера падает ниже этого процента на КД March.",
		tnk_hud_gpm = "Живой трекер GPM и CS",
		tnk_hud_gpm_tip = "Показывает реальный GPM, CS/мин, XPM и стаки за сессию автофарма или за весь матч.",
		tnk_gear_gpm = "Настройки трекера GPM",
		tnk_gpm_mode = "Режим отображения",
		tnk_gpm_mode_tip = "Где показывать статистику GPM.",
		tnk_gpm_m_both = "Пилюля + Карточка",
		tnk_gpm_m_pill = "Только в пилюле",
		tnk_gpm_m_card = "Только карточка",
		tnk_gpm_source = "Окно подсчета",
		tnk_gpm_source_tip = "Сессия считает чистый темп с включения или сброса; Матч считает общую статистику игры.",
		tnk_gpm_src_sess = "Сессия фарма",
		tnk_gpm_src_match = "Весь матч",
		tnk_gpm_show_cs = "Показывать CS / мин",
		tnk_gpm_show_xpm = "Показывать XPM",
		tnk_gpm_show_stacks = "Показывать стаки",
		tnk_gpm_reset = "Сбросить статистику сессии",
		tnk_gpm_reset_tip = "Обнулить счетчики GPM, CS, XPM, золота и таймера текущей сессии фарма.",
		tnk_gpm_card_title = "Трекер фарма",
		tnk_gpm_lbl_sess = "СЕССИЯ",
		tnk_gpm_lbl_match = "МАТЧ",
		tnk_gpm_lbl_cs = "Крипы",
		tnk_gpm_lbl_xpm = "XPM",
		tnk_gpm_lbl_gold = "Заработано",
		tnk_gpm_lbl_stacks = "Стаки",
		tnk_gear_world_vis = "Слои визуализации в мире",
		tnk_vis_route = "Маршрут и линии отвода",
		tnk_vis_march_box = "Рамка зоны маршей",
		tnk_vis_badge = "Плашка кастов",
		tnk_vis_enemy_rings = "Кольца врагов и тумана",
		tnk_vis_escape_line = "Линия побега и Blink",
		tnk_gear_sidelanes = "Таймер боковых линий",
		tnk_side_lanes_auto = "Авто-открытие Топ/Бот по минуте",
		tnk_side_lanes_auto_tip = "Не ходит на Топ и Бот до указанной минуты (защита своих вышек остается активной).",
		tnk_side_lanes_min = "Минута открытия Топ/Бот",
		tnk_side_lanes_min_tip = "Игровая минута, с которой Топ и Бот открываются для автофарма.",
		tnk_ally_lane_policy = "Уступка линий союзникам",
		tnk_ally_lane_policy_tip = "Уступать ли пачки на линии союзным корам (Поз 1/3), всем союзникам или фармить жадно на себя.",
		tnk_alp_greedy = "Жадно",
		tnk_alp_cores = "Уступать корам",
		tnk_alp_all = "Уступать любому союзнику",
		tnk_ally_lane_radius = "Радиус уступки пачки",
		tnk_ally_lane_radius_tip = "Пропускает пачку, если защищенный союзник находится ближе этого радиуса.",
		tnk_wait_precast = "Прекаст маршей в :59",
		tnk_wait_precast_tip = "Кидает первых маршей за 1с до :00 в режиме WAIT, чтобы роботы били сразу со спавном.",
		tnk_gear_stack = "Настройки стаков",
		tnk_max_camp_stacks = "Макс. стаков до зачистки",
		tnk_max_camp_stacks_tip = "После этого числа стаков прекращает стакать кемп и в приоритете забирает накопленные стаки.",
		tnk_stack_stop_lvl = "Стоп автостака с уровня",
		tnk_stack_stop_lvl_tip = "Отключает автостак после достижения этого уровня, чтобы Тинкер сразу выфармливал кемпы ради макс. GPM.",
		tnk_fin_aa_max_lvl = "Автоатака до уровня",
		tnk_fin_aa_max_lvl_tip = "Выше этого уровня не тратит время на тычки по крипам, мгновенно перелетая на следующий спот.",
		tnk_fountain_adaptive = "Адаптивный выход с фонтана",
		tnk_fountain_adaptive_tip = "При большом пуле маны (1400+) вылетает с фонтана чуть раньше под глотком Bottle в TP.",
		tnk_blink_before_tp = "Блинк/Турели перед опасным ТП",
		tnk_blink_before_tp_tip = "Блинкается в деревья перед TP только на чужой половине, под вражеской вышкой или на открытой пачке. Турели тратит только при реальной угрозе врагов, никогда в своем лесу.",
		tnk_auto_neutral_items = "Авто-нейтралки",
		tnk_auto_neutrals_tip = "Автоматически использует активные нейтральные предметы для маны/ХП, передвижения, фарма и сейва в эскейпе.",
		tnk_gear_neutrals = "Настройки нейтралок",
		tnk_neut_sustain = "Реген",
		tnk_neut_mobility = "Передвижение",
		tnk_neut_escape = "Сейв в Эскейпе",
		tnk_neut_farm = "Ускорение фарма",
		tnk_grab_wisdom = "Забирать Алтарь мудрости",
		tnk_grab_wisdom_tip = "Если рядом после зачистки кемпа и безопасно, залетает забрать активный Алтарь мудрости (семерку).",
		tnk_gear_wisdom = "Настройки Алтаря мудрости",
		tnk_grab_wisdom_enemy = "Брать вражеский",
		tnk_grab_wisdom_dist = "Макс. радиус крюка",
		tnk_pill_wisdom = "Алтарь мудрости",
		tnk_farm_preset = "Профиль темпа фарма",
		tnk_farm_preset_tip = "Авто подстраивает стиль под уровень (Early: стаки+тычки, Mid: быстрые пары+Алтарь, Late 18+: сплит-пуш 3 линий). Ручной использует только ваши ползунки.",
		tnk_fp_auto = "Авто по уровню",
		tnk_fp_custom = "Ручной",
		tnk_fp_split = "Макс. сплит-пуш",
		tnk_ward_detect = "Детектор вражеских вардов",
		tnk_ward_detect_tip = "Находит скрытые вражеские варды (видимость без врагов рядом), отмечает их на Карте фарма и снижает штраф почти до 0, если враги видны на другом краю карты.",
		tnk_toast_ward = "Подозрение на вражеский вард",
		tnk_group_combat = "Комбо",
		tnk_tab_dodge = "Додж турелями",
		tnk_tab_farm = "Автофарм",
		tnk_group_combat_hud = "HUD комбо и Конструктор",
		tnk_group_combat_items = "Предметы и Защита",
		tnk_group_combat_helpers = "Авто-помощники",
		tnk_combat_enable = "Включить",
		tnk_combat_enable_tip = "Главный переключатель боевого движка Tinker Pro, Hit & Run, авто-сбития Линки и авто-блайнда.",
		tnk_combat_key = "Клавиша комбо",
		tnk_combat_key_tip = "Удерживайте для атаки лучшей цели по выбранному стилю/слоту. Автофарм автоматически уступает управление.",
		tnk_bind_combat_name = "Tinker Pro: Комбо",
		tnk_combat_slot = "Активный слот комбо",
		tnk_combat_slot_tip = "4 тактических стиля (включая умный Динамик) + 3 кастомных слота конструктора. Переключаются прямо на панели слотов в игре.",
		tnk_slot_1 = "1: Авто",
		tnk_slot_2 = "2: Прокаст / Starforge",
		tnk_slot_3 = "3: Лок",
		tnk_slot_4 = "4: Осада",
		tnk_slot_5 = "5: Кастом 1",
		tnk_slot_6 = "6: Кастом 2",
		tnk_slot_7 = "7: Кастом 3",
		tnk_slot_1_short = "АВТО",
		tnk_slot_2_short = "ПРОКАСТ",
		tnk_slot_3_short = "ЛОК",
		tnk_slot_4_short = "ОСАДА",
		tnk_slot_5_short = "К1",
		tnk_slot_6_short = "К2",
		tnk_slot_7_short = "К3",
		tnk_slot_1_desc = "Умный динамический мозг. Оценивает КД эскейпов/БКБ цели, контроль тимы, твои шмотки/Шард/Аганим и опасные зоны (Хроно/БХ): сам переключает Прокаст, Лок и Осаду.",
		tnk_slot_2_desc = "Соло-прокаст 7.42 (Хекс, предикт Starforge / Meteor Hammer по бегущей свинке или под стан тимы/Еул, Етерил->Дагон, Лазер, Rearm). Блинкается только с чистым виженом вне опасных AoE.",
		tnk_slot_3_desc = "Перма-лок (Шард + Турели + Етерил->Дагон + Rearm). Ставит Турели ЗА СПИНУ врага (+115u откидывание назад) и крутит Шард + Турели + Rearm без остановки. Лазер только на добивание.",
		tnk_slot_4_desc = "Дальняя осада и Аганим-хил (Марши + Артиллерия Турелями). Держит 700-1450u, целит Марши по 24 углам через макс. союзников/врагов И спамит дальние Турели (до 1500u) + Rearm (+Glimmer).",
		tnk_slot_5_desc = "Кастомный слот 1. Соберите точную иконочную цепочку в Конструкторе.",
		tnk_slot_6_desc = "Кастомный слот 2. Соберите точную иконочную цепочку в Конструкторе.",
		tnk_slot_7_desc = "Кастомный слот 3. Соберите точную иконочную цепочку в Конструкторе.",
		tnk_combat_slot_next = "Следующий слот комбо",
		tnk_combat_slot_next_tip = "Нажмите для переключения вперед по слотам комбо 1-7.",
		tnk_bind_slot_next = "Tinker Pro: След. слот",
		tnk_combat_slot_prev = "Предыдущий слот комбо",
		tnk_combat_slot_prev_tip = "Нажмите для переключения назад по слотам комбо 1-7.",
		tnk_bind_slot_prev = "Tinker Pro: Пред. слот",
		tnk_combat_target_mode = "Приоритет цели",
		tnk_combat_target_mode_tip = "Как боевой движок выбирает главную цель в радиусе захвата.",
		tnk_ctm_cursor = "Ближе к курсору",
		tnk_ctm_lowhp = "Меньше всего HP",
		tnk_ctm_threat = "Главная угроза / Керри",
		tnk_combat_target_lock = "Фиксация цели",
		tnk_combat_target_lock_tip = "Держит выбранного врага в фокусе пока зажата клавиша комбо, пока он жив и в зоне досягаемости.",
		tnk_combat_target_radius = "Радиус захвата у курсора",
		tnk_combat_target_radius_tip = "Максимальная дистанция от курсора для поиска боевой цели.",
		tnk_combat_hitrun = "Hit & Run",
		tnk_combat_hitrun_tip = "Вплетает тычки и плавное удержание дистанции между кастами, никогда не сбивая Rearm или ТП.",
		tnk_gear_hitrun = "Настройки Hit & Run",
		tnk_combat_keep_dist = "Держать дистанцию %",
		tnk_combat_keep_dist_tip = "Желаемая дистанция от цели в процентах от дальности атаки/каста (0% = ближе, 100% = максимальный кайт).",
		tnk_combat_move_cursor = "Идти к курсору без цели",
		tnk_combat_move_cursor_tip = "Двигается к курсору при зажатой клавише комбо, если рядом нет подходящей цели.",
		tnk_combat_move_cursor_fight = "Бежать к курсору в комбо",
		tnk_combat_move_cursor_fight_tip = "Постоянно бежит к курсору при зажатом Комбо вместо автоматического удержания дистанции Hit & Run.",
		tnk_combat_blink_mode = "Стиль боевого Блинка",
		tnk_combat_blink_mode_tip = "Как именно использовать Blink Dagger во время комбо.",
		tnk_combat_blink_cursor = "Блинк к курсору в комбо",
		tnk_combat_blink_cursor_tip = "Блинкуется прямо к курсору по КД во время удержания Комбо (обходит опасные AoE и учитывает бейдж Блинк ВЫКЛ).",
		tnk_cblk_smart = "Умный сейв-репозишн",
		tnk_cblk_cursor = "Блинк в сторону курсора",
		tnk_cblk_off = "Только ручной Блинк",
		tnk_gear_cblink = "Настройки боевого Блинка",
		tnk_combat_blink_safe_dist = "Безопасная дистанция Блинка",
		tnk_combat_blink_safe_dist_tip = "Минимальная дистанция, которую Умный Блинк старается держать от вражеской цели.",
		tnk_combat_blink_trees = "Предпочитать кусты / туман",
		tnk_combat_blink_trees_tip = "Только в режиме Осады выбирает сейв-точки у деревьев. Прокаст и Лок всегда требуют чистый вижен без деревьев на линии.",
		tnk_combat_art_ratio = "Дальность ракет Осады",
		tnk_combat_art_ratio_tip = "Насколько глубоко враг должен попадать в радиус поиска ракет Турелей (650-800u) с макс. каста (меньше = надежнее, больше = макс. ~1450u по краю).",
		tnk_combat_march_policy = "Политика Маршей в бою",
		tnk_combat_march_policy_tip = "Когда вплетать March of the Machines в Прокаст (режим Осады всегда спамит и Марши, и Турели).",
		tnk_cmarch_auto = "Умно",
		tnk_cmarch_always = "Всегда вплетать",
		tnk_cmarch_rearm2 = "Rearm 2+ или цель в контроле",
		tnk_cmarch_off = "Не кидать Марши в комбо",
		tnk_combat_bar_show = "Панель слотов комбо",
		tnk_combat_bar_show_tip = "Компактная перетаскиваемая панель слотов 1-7: переключение кликом или колесиком и подсказки при наведении.",
		tnk_gear_cbar = "Настройки панели слотов",
		tnk_combat_bar_wheel = "Переключать колесиком мыши",
		tnk_combat_bar_wheel_tip = "Прокрутка колесика над панелью слотов быстро переключает стили боя.",
		tnk_combat_bar_tips = "Подсказки по стилям",
		tnk_combat_bar_tips_tip = "Показывает описание стиля и подходящие предметы при наведении на слот.",
		tnk_combat_bar_style = "Стиль панели слотов",
		tnk_combat_bar_style_tip = "Выбор макета панели слотов комбо (синхронизирован с вашим стилем HUD и темой Menu.Style).",
		tnk_cbar_cards = "Карточки с иконками",
		tnk_cbar_pill = "Компактная капсула",
		tnk_cbar_mini = "Минимализм",
		tnk_cbar_nobind = "НЕТ БИНДА",
		tnk_cbar_nobind_tip = "Клавиша комбо не назначена! Назначьте Клавишу комбо в Основные настройки.",
		tnk_combat_show_custom = "Показать слоты Конструктора",
		tnk_combat_show_custom_tip = "Показывает кастомные слоты 5-7 на панели. Выключите, чтобы оставить только 4 основных стиля.",
		tnk_inv_item_badges = "Переключатель шмоток в инвентаре",
		tnk_inv_item_badges_tip = "Рисует кликабельные бейджи ВКЛ/ВЫКЛ прямо на 6 слотах инвентаря справа снизу для быстрого включения/выключения предметов в комбо.",
		tnk_gear_inv_badges = "Настройки бейджей инвентаря",
		tnk_inv_ctrl_toggle = "Переключать через Ctrl+Клик",
		tnk_inv_ctrl_toggle_tip = "Требует зажать Ctrl при клике на предмет в инвентаре, чтобы случайные клики не переключали его.",
		tnk_badge_on = "ВКЛ",
		tnk_badge_off = "ВЫКЛ",
		tnk_bld_hint_icons = "ЛКМ переместить | ПКМ убрать",
		tnk_combat_builder_open = "Конструктор комбо",
		tnk_combat_builder_open_tip = "Открывает визуальный конструктор для сборки точных цепочек в кастомных слотах 6, 7 и 8.",
		tnk_combat_world_vis = "Боевая графика в мире",
		tnk_combat_world_vis_tip = "Рисует аккуратное кольцо цели в бою и радиус работы Осады.",
		tnk_combat_linken_items = "Авто-сбитие Линки",
		tnk_combat_linken_pop_tip = "Выберите, чем сбивать Линку. Перетаскивайте иконки для изменения приоритета.",
		tnk_gear_linken = "Приоритет сбития Линки",
		tnk_lnk_force = "Force Staff / Hurricane Pike",
		tnk_lnk_atos = "Rod of Atos",
		tnk_lnk_eul = "Eul / Wind Waker",
		tnk_lnk_nullifier = "Nullifier",
		tnk_lnk_warp = "Warp Flare",
		tnk_lnk_eblade = "Ethereal Blade",
		tnk_lnk_orchid = "Orchid / Bloodthorn",
		tnk_lnk_laser = "Лазер",
		tnk_lnk_dagon = "Dagon",
		tnk_lnk_hex = "Хекс",
		tnk_combat_respect_bkb = "Учитывать БКБ / Иммун к эффектам",
		tnk_combat_respect_bkb_tip = "Не тратит заблокированные магические предметы в БКБ, продолжая бить чистым Лазером, Маршами и сейвами.",
		tnk_combat_respect_lotus = "Учитывать Lotus Orb",
		tnk_combat_respect_lotus_tip = "Не отражает в себя Хекс, Дагон и Етерил в активный Лотус (кроме летального добивания).",
		tnk_combat_respect_bm = "Учитывать Blade Mail",
		tnk_combat_respect_bm_tip = "Придерживает сильный прокаст в активную БМ, если у Тинкера меньше 55% HP.",
		tnk_combat_items_list = "Боевые предметы",
		tnk_cmb_use_items_tip = "Выберите боевые предметы и перетаскивайте иконки для изменения приоритета.",
		tnk_gear_citems = "Выбор боевых предметов",
		tnk_ci_hex = "Scythe of Vyse",
		tnk_ci_eblade = "Ethereal Blade",
		tnk_ci_dagon = "Dagon",
		tnk_ci_starforge = "Starforge / Meteor Hammer",
		tnk_ci_caduceus = "Caduceus",
		tnk_ci_shiva = "Shiva's Guard",
		tnk_ci_orchid = "Orchid / Bloodthorn",
		tnk_ci_atos = "Rod of Atos / Gleipnir",
		tnk_ci_nullifier = "Nullifier",
		tnk_ci_force = "Force Staff / Hurricane Pike",
		tnk_ci_eul = "Eul / Wind Waker",
		tnk_ci_bkb = "Авто БКБ",
		tnk_ci_sustain = "Сейв-сустейн",
		tnk_ci_neutrals = "Боевые нейтралки",
		tnk_cmb_turret_mode = "Режим Турелей в бою",
		tnk_cmb_turret_mode_tip = "Как комбо использует Deploy Turrets. Всегда синхронизировано с Авто-Доджером и замком 0.56с.",
		tnk_combat_glimmer_rearm = "Глиммер во время Rearm",
		tnk_combat_glimmer_rearm_tip = "Автоматически кидает Glimmer Cape на себя во время каста Rearm (без срыва канала), если враги в радиусе 1350u.",
		tnk_combat_turret_pull = "Откидывать Турелью к себе",
		tnk_combat_turret_pull_tip = "В режиме Лок ставит Турели за спину врага (+115u), чтобы удар откидывал его назад в турели.",
		tnk_combat_warp_no_cc = "Не кидать Шард в контроль",
		tnk_combat_warp_no_cc_tip = "В Прокасте и Динамике не отталкивает Шардом врага в Хексе/стане из зоны Starforge и Лазера (в Локе Шард работает всегда).",
		tnk_ctur_style = "По выбранному стилю",
		tnk_ctur_both = "Урон + Отскок",
		tnk_ctur_off = "Только в атаку",
		tnk_ctur_kite = "Только отскок-кайт",
		tnk_blind_enable = "Авто-Блайнд Лазером",
		tnk_blind_enable_tip = "Автоматически кидает Лазер во вражеского физ-керри, который бьет Тинкера или раненого союзника (не сбивает Rearm/ТП).",
		tnk_gear_blind = "Настройки Авто-Блайнда",
		tnk_blind_self = "Защищать себя",
		tnk_blind_allies = "Защищать раненых союзников",
		tnk_blind_ally_hp = "Порог HP союзника",
		tnk_blind_ally_hp_tip = "Ослеплять вражеского керри, если он бьет союзника ниже этого процента HP.",
		tnk_bld_title = "Конструктор комбо",
		tnk_bld_seq = "Цепочка",
		tnk_bld_palette = "Добавить действие",
		tnk_bld_clear = "Очистить",
		tnk_bld_default = "Сброс слота",
		tnk_bld_empty = "Слот пуст - кликните по действиям ниже, чтобы собрать цепочку",
		tnk_bld_opt_blink = "Авто Блинк",
		tnk_bld_opt_linken = "Сбить Линку",
		tnk_bld_opt_hitrun = "Hit & Run",
		tnk_bld_opt_rearm = "Цикл Rearm",
		tnk_act_hex = "Хекс",
		tnk_act_eblade = "Етерил",
		tnk_act_dagon = "Дагон",
		tnk_act_caduceus = "Кадуцей",
		tnk_act_force = "Форс / Пайк / Кадуцей",
		tnk_act_orchid = "Орчид / Бладторн",
		tnk_act_shiva = "Шива",
		tnk_act_nullifier = "Нуллифаер",
		tnk_act_atos = "Атос / Глейпнир",
		tnk_act_eul = "Еул / Винд Вейкер",
		tnk_act_starforge = "Starforge / Meteor Hammer",
		tnk_act_glimmer = "Глиммер",
		tnk_act_bkb = "БКБ",
		tnk_act_laser = "Лазер",
		tnk_act_march = "Марши",
		tnk_act_turrets = "Турели",
		tnk_act_warp = "Шард",
		tnk_act_blink = "Блинк",
		tnk_act_rearm = "Rearm",
		tnk_group_cfg = "Профили и Конфиги",
		tnk_group_cfg_share = "Код конфига и Импорт / Экспорт",
		tnk_cfg_preset = "Профиль конфига",
		tnk_cfg_std = "Standard",
		tnk_cfg_preset_tip = "Встроенный Standard конфиг и ваши сохраненные профили. Бинды клавиш и настройки автообновления не перезаписываются.",
		tnk_cfg_load = "Загрузить выбранный",
		tnk_cfg_name = "Название конфига",
		tnk_cfg_name_tip = "Введите имя для сохранения нового конфига или переименования выбранного пользовательского.",
		tnk_cfg_save = "Сохранить / Создать",
		tnk_cfg_rename = "Переименовать",
		tnk_cfg_delete = "Удалить выбранный",
		tnk_cfg_reset_std = "Сбросить все в Standard",
		tnk_cfg_code = "Код конфига TNK1",
		tnk_cfg_code_tip = "Сохранение или Экспорт заполняют поле (Ctrl+A, Ctrl+C скопировать). Вставьте код TNK1 и нажмите Импорт.",
		tnk_cfg_export = "Экспорт в код",
		tnk_cfg_import = "Импорт из кода",
		tnk_cfg_status = "Статус: готов",
		tnk_cfg_backup = "Резерв конфигов",
		tnk_cfg_st_loaded = "Загружен конфиг: %s",
		tnk_cfg_st_saved = "Сохранен конфиг: %s",
		tnk_cfg_st_renamed = "Переименован в: %s",
		tnk_cfg_st_deleted = "Удален конфиг: %s",
		tnk_cfg_st_exported = "Экспортирован код TNK1 (%d симв.)",
		tnk_cfg_st_imported = "Импортирован конфиг: %s",
		tnk_cfg_st_reset = "Восстановлены настройки Standard",
		tnk_cfg_st_err_name = "Введите корректное имя конфига",
		tnk_cfg_st_err_std = "Встроенный Standard нельзя менять или удалять",
		tnk_cfg_st_err_code = "Неверный или поврежденный код TNK1",
		tnk_cfg_st_err_sel = "Сначала выберите пользовательский конфиг",
		tnk_toast_blind = "Авто-Блайнд",
		tnk_toast_slot = "Стиль боя",
		tnk_toast_tp_abort = "Опасный ТП отменен",
		tnk_antifail_rearm = "Анти-фейл Rearm и ТП",
		tnk_antifail_rearm_tip = "Блокирует случайные клики движения, атаки, касты и сторонние скрипты (ластхит и др.) во время Rearm и Телепорта.",
		tnk_gear_antifail = "Настройки анти-фейла",
		tnk_antifail_tp = "Защита телепорта (Keen / ТП)",
		tnk_antifail_tp_tip = "Защищает каст Keen Conveyance и свитка ТП от случайного или скриптового сбития.",
		tnk_antifail_queue = "Буфер следующей кнопки",
		tnk_antifail_queue_tip = "Запоминает нажатый во время ТП/Rearm скилл, предмет или ход и мгновенно применяет его сразу после конца канала.",
		tnk_antifail_stop_mode = "Отмена клавишей Стоп (S)",
		tnk_antifail_stop_mode_tip = "Как ваша клавиша Стоп (S) отменяет защищенный канал. Автоматический Стоп от ластхит-скриптов блокируется всегда.",
		tnk_af_stop_dbl = "Двойной Стоп (S)",
		tnk_af_stop_single = "Одиночный Стоп (S)",
		tnk_af_stop_block = "Блокировать Стоп",
		tnk_queue_next = "ДАЛЕЕ",
		tnk_farm_strict_lock = "Защита автофарма (блок кликов)",
		tnk_farm_strict_lock_tip = "Полностью блокирует случайные клики и сторонние скрипты пока активен Автофарм, пока вы сами его не выключите (Эскейп продолжает работать).",
		tnk_farm_stop_on_fight = "Выключать автофарм при бое / ТП",
		tnk_farm_stop_on_fight_tip = "Автоматически отключает Автофарм (и сбрасывает тоггл кнопки), когда вы зажимаете Комбо, вручную жмете Keen Teleport / свиток ТП или даете скилл/предмет по вражескому герою.",
		tnk_march_spam_key = "Клавиша спама Маршей",
		tnk_march_spam_key_tip = "Удерживайте для непрерывного спама March of the Machines в сторону курсора + Rearm (для отпуша линий и дефа хайграунда без цели).",
		tnk_bind_mspam_name = "Tinker Pro: Спам Маршей",
		tnk_gear_mspam = "Настройки спама Маршей",
		tnk_mspam_glimmer = "Глиммер во время Rearm",
		tnk_mspam_glimmer_tip = "Автоматически прожимает Glimmer Cape во время Rearm при спаме Маршей, если рядом есть враги.",
		tnk_mspam_blink = "Блинк к курсору",
		tnk_mspam_blink_tip = "Автоматически безопасно блинкается в сторону курсора между циклами Маршей и Rearm при удержании клавиши.",
		tnk_mspam_bottle = "Ботл / Колба в Rearm",
		tnk_mspam_bottle_tip = "Безопасно пьет Bottle или Mana Draught во время Rearm при спаме Маршей без срыва канала.",
		tnk_pill_mspam = "Спам Маршей",
		tnk_hud_edge_dock = "Магнитное сворачивание у края",
		tnk_hud_edge_dock_tip = "Примагничивает пилюлю статуса к левому/правому краю экрана с кнопкой сворачивания.",
		tnk_gear_map_vis = "Оформление карты фарма",
		tnk_map_visual_style = "Стиль карты",
		tnk_map_visual_style_tip = "Визуальный стиль линий, кемпов и подложки на Интерактивной карте фарма.",
		tnk_map_st_neon = "Неоновые линии",
		tnk_map_st_accent = "Под цвет темы",
		tnk_map_st_classic = "Классический",
		tnk_map_show_tooltips = "Подсказки при наведении",
		tnk_map_show_tooltips_tip = "Показывать тип кемпа, стаки, таймер респавна и подсказку при наведении курсора на споты карты.",
		tnk_map_show_towers = "Показывать вышки и волны",
		tnk_map_show_towers_tip = "Показывать маркеры вышек, аванпосты и прогноз движения вражеских волн на Карте фарма.",
		tnk_esc_invis_warn = "Побег от инвизников (VBE)",
		tnk_esc_invis_warn_tip = "Ловит инвизников (Рики, Сларк с Shadow Blade, BH, Никс, Клинкз, Вивер, Смок) по необъяснимому засвету VBE на тебе, союзниках или крипах рядом и точкам ухода в инвиз на MapHack, сразу отменяя Rearm/ТП для побега.",
		tnk_toast_invis = "Инвизник рядом (VBE)",
		tnk_farm_assist = "Помощник фарма (споты и советы)",
		tnk_farm_assist_tip = "Показывает в мире кликабельные точки двойного фарма и подсказку лучшего следующего спота при ручной игре (когда Автофарм выкл).",
		tnk_gear_assist = "Настройки Помощника фарма",
		tnk_farm_assist_click = "Клик по двойному споту",
		tnk_farm_assist_click_tip = "Клик по метке двойного спота в мире при ручной игре сам поставит Тинкера на идеальную точку, скинет Марши в оба кемпа и вернет управление (отменяется любым кликом хода).",
		tnk_farm_assist_hint = "Подсказка лучшего спота",
		tnk_farm_assist_hint_tip = "Подсвечивает самый выгодный безопасный спот или тайминг стака :51 аккуратной линией при ручной игре.",
		tnk_assist_best = "ЛУЧШИЙ",
		tnk_assist_stack_fmt = "СТАК :%02d",
		tnk_ks_hint = "Активен встроенный Kill Stealer",
		tnk_ks_hint_tip = "У вас включен встроенный Kill Stealer Umbrella. Tinker Pro уступает его кастам; если сбиваются тычки в комбо, отключите стил с руки в настройках Kill Stealer.",
	},
})

local UI = localization.WrapLibrary(Menu)
local L = localization.Get

local K = {
	AUTO_NEUTRAL_ITEMS = {
		item_mana_draught = { "Mana Draught", "ns" },
		item_arcane_ring = { "Arcane Ring", "ns" },
		item_essence_ring = { "Essence Ring", "ns" },
		item_polliwog_charm = { "Polliwog Charm", "ns" },
		item_seeds_of_serenity = { "Seeds of Serenity", "ns" },
		item_gale_guard = { "Gale Guard", "ns", "ne" },
		item_ash_legion_shield = { "Ash Legion Shield", "ns", "ne" },
		item_trusty_shovel = { "Trusty Shovel", "ns" },
		item_stonefeather_satchel = { "Stonefeather Satchel", "ns" },
		item_kobold_cup = { "Kobold Cup", "nm", "ne" },
		item_pogo_stick = { "Tumbler’s Toy", "nm", "ne" },
		item_force_boots = { "Force Boots", "nm", "ne" },
		item_fallen_sky = { "Fallen Sky", "nm", "ne" },
		item_jidi_pollen_bag = { "Jidi Pollen Bag", "nf" },
		item_havoc_hammer = { "Havoc Hammer", "nf" },
		item_rippers_lash = { "Ripper’s Lash", "nf" },
		item_crippling_crossbow = { "Crippling Crossbow", "nf" },
		item_ex_machina = { "Ex Machina", "nf", "ne" },
		item_sisters_shroud = { "Sister’s Shroud", "ne" },
		item_pyrrhic_cloak = { "Pyrrhic Cloak", "ne" },
		item_minotaur_horn = { "Minotaur Horn", "ne" },
		item_outworld_staff = { "Outworld Staff", "ne" },
		item_book_of_shadows = { "Book of Shadows", "ne" },
		item_trickster_cloak = { "Trickster Cloak", "ne" },
		item_ninja_gear = { "Ninja Gear", "ne" },
		item_flicker = { "Flicker", "ne" },
		item_psychic_headband = { "Psychic Headband", "ne" },
	},
	HERO_NAME = "npc_dota_hero_tinker",
	HERO_ICON = "panorama/images/heroes/icons/npc_dota_hero_tinker_png.vtex_c",
	TAB_NAME = "Tinker Pro",
	SCRIPT_TITLE = "Tinker Pro",
	DB_KEY = "tinker_pro",
	FINGERPRINT_KEY = "tnk_group_main",
	VERSION = "v1.0.14",
	DUP_GUARD_MIN_VER = { 1, 0, 0 },
	CHANGELOG = {
		ru = {
			"Добавлен опциональный тумблер Выключать автофарм при бое / ТП: при зажатии кнопки Комбо, ручном Keen Teleport / свитке ТП или ручном касте по вражескому герою Автофарм сразу отключается (вместе с тогглом), не мешая драке после прилета",
		},
		en = {
			"Added optional toggle Stop Auto-Farm on Fight / TP: automatically disables Auto-Farm (and resets its toggle bind) when holding Combo, manually casting Keen Teleport / TP Scroll, or manually casting a spell/item on an enemy hero so farm never hijacks teamfights",
		},
	},
	CHANGELOG_HISTORY = {
		{
			ver = "v1.0.14",
			ru = {
				"Добавлен опциональный тумблер Выключать автофарм при бое / ТП: при зажатии кнопки Комбо, ручном Keen Teleport / свитке ТП или ручном касте по вражескому герою Автофарм сразу отключается (вместе с тогглом), не мешая драке после прилета",
			},
			en = {
				"Added optional toggle Stop Auto-Farm on Fight / TP: automatically disables Auto-Farm (and resets its toggle bind) when holding Combo, manually casting Keen Teleport / TP Scroll, or manually casting a spell/item on an enemy hero so farm never hijacks teamfights",
			},
		},
		{
			ver = "v1.0.13",
			ru = {
				"Починен честный релоад автоапдейтера: в режиме Спрашивать и при ручной установке через карточку скрипты больше не перезагружаются сами через 1.2с, а ждут нажатия кнопки Перезагрузить",
				"Кнопка Позже и закрытие карточки теперь отменяют отложенную перезагрузку, а в режиме Авто добавлена межскриптовая защита: авторелоад в главном меню ждет окончания загрузки других скриптов Better *",
			},
			en = {
				"Fixed honest auto-updater reload behavior: in Ask mode or after manual Update click, scripts no longer auto-reload after 1.2s and wait until you explicitly click Reload",
				"Clicking Later or closing the card now cancels any pending auto-reload, and Auto mode now coordinates across Better * scripts so main-menu reload waits if another script is still downloading",
			},
		},
		{
			ver = "v1.0.12",
			ru = {
				"Починен ложный побег и срыв ТП от глобальных способностей (ульта Зевса, Global Silence, Wrath of Nature, Rocket Flare, Thirst, Track, Amplify): глобальные партиклы, звуки и временный обзор больше не принимаются за врага/инвизника рядом и не сбивают Keen Teleport",
				"Устранены суицидальные прыжки и ТП на опасные линии: запрещены блинки и ТП за реку на темной карте и вблизи вражеских вышек, починен обход опции Беречь Blink в темноте на дальней дистанции, добавлена строгая проверка безопасности в перехвате волны",
				"Переработан точный расчет маны в Автофарме: единая формула с учетом активного тика Bottle, реального лимита глотков за время каста (60 маны/2.7с), Mana Draught и Arcane Ring; убран слив последней маны в Rearm без запаса на ТП домой",
				"Добавлено умное опциональное добивание нейтралов Лазером (в шестеренке Умное добивание, с настраиваемым мин. уровнем, по умолчанию с 12 ур.): добивает одиночных жирных крипов только когда Лазер убивает, экономит Rearm+March и сохраняет ману на ТП",
			},
			en = {
				"Fixed false panic-escapes and TP cancels from global abilities (Zeus Thundergod's Wrath, Global Silence, Wrath of Nature, Rocket Flare, Thirst, Track, Amplify): global particles, sounds, and temporary reveals no longer spoof a nearby fog/invis enemy or abort Keen Teleport",
				"Eliminated suicidal lane jumps and TPs: blocked cross-river blinks and creep TPs on dark/cautious maps and near enemy towers, fixed dark-map Blink hold bypass at long distance, and gated lane wave hijack with full safety checks",
				"Reworked Auto-Farm mana math into one accurate source of truth: accounts for active Bottle buff, realistic sip rate (60 mana/2.7s), Mana Draught and Arcane Ring; fixed spending final mana on Rearm without leaving Keen TP reserve",
				"Added optional smart Laser neutral finisher (in Smart Finishers gear with configurable min hero level, default lvl 12): finishes lone tanky survivors only when Laser kills them, saves a full Rearm+March, and preserves home TP mana",
			},
		},
		{
			ver = "v1.0.11",
			ru = {
				"Починен баг ручного отступления (Smart Escape): скрипт больше не сбивает собственный ультимейт Rearm на следующем тике после его запуска для отката турелей и блинка",
				"Умный анти-оверконтроль Шарда (Warp Grenade), Хекса и Атоса в 1: Авто, 2: Прокаст и 3: Лок: не тратит 0.2с на Шард поверх долгого стана/Хроно/Блэкхола/Хекса (выше ДПС), но автоматически продлевает контроль стык-в-стык за ~0.5с до окончания (Хекс за 0.35с, только поверх жесткого стана)",
				"Усилен Автододж Турелями через внутренний LinearProjectilesManager Umbrella: теперь ловит и уклоняется от партикловых снарядов вроде Bushwhack (Hoodwink), Blast Off (Techies) и Celestial Hammer (Dawnbreaker)",
			},
			en = {
				"Fixed manual Smart Escape bug: no longer self-aborts its own Rearm on the next tick after starting Rearm to refresh Turrets and Blink",
				"Smart chain-CC anti-overcontrol for Shard (Warp Grenade), Hex, and Atos across 1: Auto, 2: Burst, and 3: Lock: skips wasting 0.2s cast point on Warp over long stuns/Chrono/Black Hole/Hex for higher DPS, then seamlessly chains it right before CC expires (~0.5s window; Hex at 0.35s over hard stuns only)",
				"Upgraded Turret Auto-Dodger with Umbrella's internal LinearProjectilesManager to catch particle-based projectiles like Hoodwink Bushwhack, Techies Blast Off, and Dawnbreaker Celestial Hammer",
			},
		},
		{
			ver = "v1.0.10",
			ru = {
				"Крупная переработка Автофарма: убраны простои на фонтане (быстрый вылет с учетом 3с ауры, сброс кэша кемпов ровно в :00 и ранний пре-ТП к респавну), починен игнор 3x-4x стакнутой тройки (мульти-заходы с быстрым рефилом и реальная оценка голды стаков), ускорен ранний фарм на 6-11 ур. и кэширование спотов без фризов",
				"Добавлен Помощник фарма (клик по метке двойного спота в мире сам встает и кастует Марши + шахматная подсказка лучшего спота/стака при ручной игре), Анти-фейл Rearm и ТП + буфер следующей кнопки, тумблер Защита автофарма и отдельный бинд Спам Маршей",
				"Усилена защита от ганков и AoE: ловит инвизников по VBE (на себе, союзниках и крипах) и точкам ухода в инвиз на MapHack, обходит союзные и вражеские Хроносферы/Блэкхолы, активно вылезает из Static Storm, тучки Рики и опасных зон, отменяет опасный ТП и Rearm",
				"Починено Умное комбо (1: Авто / Прокаст / Лок): аккуратный подход на край дальности Лазера, Шарда и предметов вместо спама одних турелей; ручка перетаскивания панели комбо теперь работает без Ctrl; обновлены HUD пилюля и 3 стиля Карты фарма",
			},
			en = {
				"Major Auto-Farm overhaul: eliminated Fountain idle stalls (faster departure using full linger aura, instant :00 camp cache reset, earlier pre-respawn TP), fixed ignored 3x-4x stacked Triangles (multi-trip clearing + true stack gold valuation), boosted early-game lvl 6-11 tempo, and cached pair building",
				"Added Farm Assistant (click double-camp world badges for instant auto-clear + best-spot/stack hints in manual play), Anti-Fail Rearm & TP with Next-Action Queue, Auto-Farm Input Lock, and dedicated March Spam keybind",
				"Upgraded threat & AoE defense: catches invisible enemies via VBE (self/allies/creeps) and MapHack invis-cast positions, avoids ally & enemy Chronosphere/Black Hole, actively escapes Static Storm, Riki Smoke Screen and lethal AoEs, and reliably aborts Rearm/TP",
				"Fixed Smart Combo (1: Auto / Burst / Lock): steps safely to outer edge of Laser, Shard, and item range instead of spamming only Turrets; Combo Bar top grip drags directly without Ctrl; added magnetic edge-dock Status Pill and 3 Farm Map styles",
			},
		},
		{
			ver = "v1.0.9",
			ru = {
				"Починен дедлок в комбо 1: Авто и 2: Прокаст с Meteor Hammer / Starforge и Шардом: раньше Метеор ждал Warp Grenade, а Warp ждал Метеор, из-за чего Тинкер спамил только Лазер + Реарм; теперь Метеор кастуется сразу с защитой падения от сбития Warp",
				"Починены Турели в 1: Авто и 2: Прокаст: в режиме Авто турели теперь всегда ставятся в радиусе боя (а не только по оглушенной цели), добавлено умное боевое применение Caduceus (добивание и подтягивание идущего на тебя врага)",
			},
			en = {
				"Fixed deadlock in 1: Auto and 2: Burst with Meteor Hammer / Starforge and Shard: previously Meteor waited for Warp Grenade while Warp waited for Meteor, leaving Tinker spamming only Laser + Rearm; Meteor now casts immediately while shielding its fall from Warp knockback",
				"Fixed Deploy Turrets in 1: Auto and 2: Burst: Auto turret mode now always deploys turrets in combat range (not only on stunned targets), plus added smart offensive Caduceus casts (lethal finish and pulling approaching enemies)",
			},
		},
		{
			ver = "v1.0.8",
			ru = {
				"Починен критический баг расчета урона в тройке и на двойных кемпах: Тинкер больше не улетает на ТП после 1 Марша с полной маной и не оставляет недобитых эншентов, добавлен запас урона для жирных эншентов и запрещен ранний сброс Реарма в лесу",
				"Починен перекрестный каст Маршей на двойных кемпах (включая 7+21): убраны дублирующиеся углы в одном направлении, выбор точки стояния теперь требует перпендикулярную пару углов (влево + вверх под 90 градусов)",
				"Улучшено разбиение кемпов на пары (оптимальный подбор максимума пар вместо жадного) и авто-переключение соло-цели в пару при респавне соседа, чтобы скрипт не фармил кемп в соло рядом с живым парным кемпом",
			},
			en = {
				"Fixed critical double-camp and Triangle damage calculation bug: Tinker no longer TPs out after 1 March with full mana or leaves tanky Ancients alive, added extra damage buffer for Ancients and disabled early Rearm skip on neutral camps",
				"Fixed cross-hatch March angles on double camps (including 7+21): removed near-duplicate angles and required genuinely non-parallel perpendicular cast directions (e.g. left + up at 90 degrees) when picking stand spots",
				"Upgraded double-camp pairing to maximum-cardinality matching plus automatic solo-to-pair upgrade on respawn so Tinker never farms a camp solo when its pair partner is alive nearby",
			},
		},
		{
			ver = "v1.0.7",
			ru = {
				"Починен Лазер в режиме 1: Авто (и в Локе/Осаде/Конструкторе): снят запрет на каст Лазера с Шардом, Лазер в Локе дается до Warp Grenade, уточнена базовая дальность 600 и добавлена защита анимации каста 0.4с с учетом разворота и пинга",
				"Починен ТП на союзных крипов и перебежки в автофарме: Keen Conveyance 2+ ур. и тревел-Блинк теперь работают при врагах в тумане с проверкой риска, поправлена оценка времени ТП на крипов и убраны лишние пробежки пешком к далеким и умирающим пачкам",
				"Улучшено расположение карточек автообновления между скриптами серии Better, чтобы окна обновлений выстраивались аккуратно друг под другом без наложения",
			},
			en = {
				"Fixed Laser in 1: Auto (and Lock/Siege/Constructor): removed the Shard restriction in Lock, cast Laser before Warp Grenade knockback, fixed base cast range to 600, and added turn/ping-aware 0.4s cast-point protection",
				"Fixed allied lane-creep Keen Conveyance TPs and pathing in Auto-Farm: lvl 2+ creep TP and lane travel Blink now work cleanly when enemies are in fog with risk checks, fixed creep TP ETA math, and stopped long on-foot walks or ping-ponging to dying waves",
				"Improved shared update card stacking across Better scripts so multiple update windows stack neatly without overlapping",
			},
		},
		{
			ver = "v1.0.6",
			ru = {
				"Усилен запас урона Маршей в лейте и на двойных кемпах (минимум 2 Марша на живую пару и перекрестные направления каста), чтобы эншенты и кемпы не выживали при отводе во время ТП",
				"Умный выбор крипа для Keen Conveyance: не телепортируется на одиночного дальника под фокусом без милишников впереди и предпочитает свежую вторую пачку позади",
				"Фильтр ТП на линию: не тратит Keen Conveyance на умирающую пачку из 2 крипов",
			},
			en = {
				"Increased late-game and double-camp March overkill margin (minimum 2 Marches on live pairs with cross-hatch cast angles) so Ancients and camps do not survive when chasing during TP",
				"Smarter Keen Conveyance creep anchor selection: avoids exposed lone ranged creeps without melee shields and prefers the fresh approaching wave right behind",
				"Tightened lane wave TP filter so Tinker does not waste Keen Conveyance on 2 dying lane creeps",
			},
		},
		{
			ver = "v1.0.5",
			ru = {
				"Починен боевой Блинк и защита канала Rearm: убран штраф фермерского риска, добавлены тумблеры Блинк к курсору в комбо и Бежать к курсору в комбо, комбо больше не сбивает собственный Rearm",
				"Переработан полноценный Hit & Run (догоняет цель на точную ренжу с предиктом) + строгий порядок шагов в Конструкторе, режим Авто (слот 1) не залипает в Осаде, убраны дубли турелей (18 иконок)",
				"Исправлены фантомные ~TP WAVE и беготня у Т3/Фонтана: убран слепой TP WAVE, добавлены проверки линии фронта, базы и наличия крипов, снят лок старой точки линии и цикл PRE-WAVE",
				"Исправлен фарм в лейте и тройке: убраны тычки по кемпам в лейте (учтен уровень и LATE-фаза), убраны подвисания WAIT / CHECK / PEEK и лишний кайт при высоком ХП, согласованы точки тройки и прыжок турелями",
				"Исправлены зоны фарма нижнего леса (слияние Camps.GetAll и JungleCampsManager, правильное деление сторон у реки, пары до 2180, дефолты v4) и стак боковых кемпов рядом с тройкой",
			},
			en = {
				"Fixed Combat Blink and Rearm channel shield: removed farm risk penalty, added Blink to Cursor and Move to Cursor in Combo toggles, and prevented Combo orders from canceling Rearm",
				"Rebuilt full Hit & Run chasing into exact cast range + strict sequential execution in Combo Constructor, fixed Auto mode (slot 1) falling into Siege, and merged duplicate Turret icons (18 clean icons)",
				"Fixed Auto-Farm phantom ~TP WAVE and T3/Fountain loops (removed blind TP WAVE, added frontline/base/creep checks, unlocked stale lane stand_pos, fixed PRE-WAVE loop)",
				"Fixed late-game Auto-Farm and Triangle routing: disabled camp auto-attacks in LATE/high-level phase, removed WAIT / CHECK / PEEK stalls and unnecessary high-HP camp kiting, and synced Triangle safe-stand + turret jump",
				"Fixed bottom jungle farm zones (merged Camps.GetAll + JungleCampsManager, fixed river team split, 2180u pair range, v4 defaults) and side-camp stacking next to the triangle",
			},
		},
		{
			ver = "v1.0.4",
			ru = {
				"Авто-восстановление биндов Комбо, Эскейпа, Фарма, Карты и Доджа после переноса вкладок в v1.0.3 + индикатор НЕТ БИНДА на панели слотов, если клавиша комбо не назначена",
				"Переключатель Включить в Автофарме больше не отключает Комбо и Автододж Турелями: боевой движок, панель слотов и бейджи инвентаря работают независимо",
				"Исправлена панель слотов и бейджи: убрано перекрытие ручки с Status HUD, добавлен захват KEY_UP и Alt+Клик по слотам, кастомные слоты К1-К3 не сбрасываются на слот 1",
				"Добавлен Eul / Wind Waker в список боевых предметов и бейджей инвентаря, а также локализованы подсказки иконок MultiSelect",
				"Убран режим Кайт (слот 4) - в боевой панели остались 4 основных стиля (Авто, Прокаст, Лок, Осада) и 3 кастомных слота К1-К3 (5-7) с авто-миграцией сохраненных цепочек",
				"Исправлен баг в Прокасте (слот 2): Кадуцей и Форс больше не кидаются на себя лицом к врагу под Starforge/Meteor Hammer",
				"Добавлены Ethereal Blade и Dagon (с учетом полета Этериала и тумблеров предметов) в режим Лок (слот 3)",
			},
			en = {
				"Auto-restored Combo, Escape, Farm, Map, and Dodger keybinds after the v1.0.3 tab move plus a NO KEY indicator on the Combat Bar when unbound",
				"Decoupled Auto Farm -> Enable from Combat and Turret Dodger so turning off Auto-Farm no longer disables Combo, Combat Bar, or Inventory Badges",
				"Fixed Combat Bar grip overlap with Status HUD, added KEY_UP swallow and Alt+Click slot toggling, and stopped custom slots C1-C3 from resetting to slot 1",
				"Added Eul / Wind Waker to combat items and inventory badges, and localized MultiSelect item tooltips",
				"Removed Kite mode (slot 4) - Combat Bar now features 4 core styles (Auto, Burst, Lock, Siege) plus 3 custom slots C1-C3 (5-7) with automatic migration of saved sequences",
				"Fixed Burst mode (slot 2): Caduceus and Force Staff no longer self-cast toward enemies during Starforge/Meteor Hammer combos",
				"Added Ethereal Blade and Dagon (with EBlade flight sync and item toggles) to Perma-Lock mode (slot 3)",
			},
		},
		{
			ver = "v1.0.3",
			ru = {
				"Обновлен интерфейс, визуалы и карта фарма: вкладка Автофарм вынесена отдельно перед Конфигами, боевые и нейтральные предметы переведены на сетки иконок с перетаскиванием приоритета, исправлено размытие тем и работа бейджей ВКЛ/ВЫКЛ прямо в инвентаре",
				"Ускорен выход из стака на :58-:00: убрана лишняя задержка после спавна, добавлен мгновенный переход на ближнюю пачку крипов или ранний Rearm на позиции отвода",
				"Оптимизирован фарм линий и добавлен проактивный ТП на волну (TP WAVE): Тинкер не тратит лишних Маршей на стыке пачек, захватывает дальнего крипа на линии и заранее прилетает под столкновение волн",
			},
			en = {
				"UI, visuals, and Farm Map overhaul: moved Auto Farm into its own tab before Configs, upgraded combat/neutral items to draggable icon grids, restored theme blur sync, and fixed inventory ON/OFF badges for MultiSelect item lists",
				"Faster stack-pull release at :58-:00: removed the post-spawn idle delay and added instant transition to nearby lane waves or proactive Rearm at the pull spot",
				"Smarter lane wave clearing and proactive TP WAVE: capped redundant Marches across consecutive waves, improved backline ranged creep aiming, and added timed Keen Conveyance TPs for incoming lane waves",
			},
		},
		{
			ver = "v1.0.2",
			ru = {
				"Исправлен баг, из-за которого после ТП с фонтана на мид/лайн Тинкер сначала нажимал лишний Rearm вместо мгновенного каста March (3-секундная остаточная аура фонтана ошибочно считалась нахождением на базе)",
				"Также в первые 3 секунды после ТП с базы теперь корректно работают Автододжер Турелями, Смарт-Эскейп и абуз Bottle",
				"Убран лишний Rearm -> TP сразу после телепортации, когда до пачки крипов осталось пару шагов пешком",
			},
			en = {
				"Fixed a bug where Tinker cast an unnecessary Rearm instead of instant March right after teleporting from Fountain to mid/lane (lingering 3s Fountain aura buff was falsely treated as still being in Fountain)",
				"Turret Auto-Dodger, Smart Escape, and Bottle linger logic now work immediately in the first 3 seconds after leaving Fountain",
				"Prevented redundant Rearm -> TP right after arriving when the wave is already within short walking distance",
			},
		},
		{
			ver = "v1.0.1",
			ru = {
				"Убраны лишние иконки у вкладок меню (Додж турелями и Боевая логика) - теперь все 4 вкладки в едином чистом стиле",
				"Добавлен общий стек карточек автообновления (_G.__better_upd_cards): при одновременном апдейте нескольких скриптов линейки Better карточки выстраиваются столбиком друг под другом без наложения и закрываются по одной",
			},
			en = {
				"Removed extra icons from menu tabs (Turret Dodger and Combat) so all 4 top tabs match Umbrella's clean style",
				"Added shared auto-updater card stack (_G.__better_upd_cards): simultaneous update cards from multiple Better scripts now stack vertically without overlapping and close one by one",
			},
		},
		{
			ver = "v1.0.0",
			ru = {
				"Первый публичный релиз Better Tinker (патч 7.42): умный автофарм линий, двойных кемпов, автостаки :53-:55, прекаст пачек, Алтарь мудрости и деф вышек",
				"Боевой движок из 5 стилей + Конструктор: Авто-Динамик, Прокаст/Starforge (с предиктом бегущей свинки и кастом под контроль тимы), Перма-Лок Шард+Турели, Орбитальный Кайт и Осада (Марши + дальние Турели + Аганим-хил)",
				"Умный боевой Блинк с проверкой линии видимости и обходом Хроносферы, Блэкхола и других опасных AoE",
				"Рабочее сбитие Линки, Глиммер в канале Rearm, Смарт-Эскейп (к курсору, фонтану или башне), Автододжер Турелями с антифейл-синергией к Auto-Disabler и быстрые бейджи ВКЛ/ВЫКЛ на инвентаре",
				"Интерактивная карта спотов, живой трекер GPM, профили конфигов с кодами TNK1 и встроенное автообновление",
			},
			en = {
				"First public release of Better Tinker (Patch 7.42): smart Auto-Farm for safe lanes, double camps, :53-:55 auto-stacking, wave precast, Wisdom Shrine, and tower defense",
				"5 tactical combat styles + Constructor: Dynamic Auto, Burst/Starforge (with moving Hex prediction and allied CC follow-up), Perma-Lock (Shard+Turrets), Orbital Kite, and Siege (smart-aimed March + max-range Turrets + Aghs Heal)",
				"Line-of-sight safe Blink and automatic avoidance of Chronosphere, Black Hole, and enemy AoE danger zones",
				"Reliable Linken Breaker, Glimmer during Rearm channel, Smart Escape (Cursor/Fountain/Tower), Turret Auto-Dodger synced with Auto-Disabler, and inventory ON/OFF badges",
				"Interactive Farm Map HUD, live GPM tracker, TNK1 config profiles, and built-in auto-updater",
			},
		},
	},
	UPD_MIRRORS = {
		{ name = "GitHub Raw", base = "https://raw.githubusercontent.com/Paradox-IQ/better-tinker/", bust = true },
		{ name = "jsDelivr GCore", base = "https://gcore.jsdelivr.net/gh/Paradox-IQ/better-tinker@", bust = false },
		{ name = "jsDelivr Fastly", base = "https://fastly.jsdelivr.net/gh/Paradox-IQ/better-tinker@", bust = false },
		{ name = "jsDelivr CDN", base = "https://cdn.jsdelivr.net/gh/Paradox-IQ/better-tinker@", bust = false },
	},
	UPD_FILE = "tinker_pro.lua",
	UPD_MIN_BYTES = 10000,
	UPD_CHECK_SEC = 1800,
	MARCH_HALF = 900,
	MARCH_SPEED = 400,
	MARCH_RATE = 24,
	MARCH_CLUSTER_HIT_FRAC = 0.118,
	MARCH_SOLO_HIT_FRAC = 0.092,
	CFG_PREFIX = "TNK1",
	CFG_FILE = "tinker_pro_presets.txt",
	TURRET_SEARCH_RAD = { 650, 700, 750, 800 },
	TURRET_CAST_BASE = 600,
	COMBAT_SLOTS = {
		{ id = 1, kind = "dynamic", key = "tnk_slot_1", short = "tnk_slot_1_short", desc = "tnk_slot_1_desc", icon = "panorama/images/spellicons/tinker_rearm_png.vtex_c" },
		{ id = 2, kind = "burst", key = "tnk_slot_2", short = "tnk_slot_2_short", desc = "tnk_slot_2_desc", icon = "panorama/images/items/starforge_png.vtex_c" },
		{ id = 3, kind = "lock", key = "tnk_slot_3", short = "tnk_slot_3_short", desc = "tnk_slot_3_desc", icon = "panorama/images/spellicons/tinker_warp_grenade_png.vtex_c" },
		{ id = 4, kind = "siege", key = "tnk_slot_4", short = "tnk_slot_4_short", desc = "tnk_slot_4_desc", icon = "panorama/images/spellicons/tinker_march_of_the_machines_png.vtex_c" },
		{ id = 5, kind = "custom", key = "tnk_slot_5", short = "tnk_slot_5_short", desc = "tnk_slot_5_desc", icon = "panorama/images/spellicons/tinker_laser_png.vtex_c" },
		{ id = 6, kind = "custom", key = "tnk_slot_6", short = "tnk_slot_6_short", desc = "tnk_slot_6_desc", icon = "panorama/images/spellicons/tinker_laser_png.vtex_c" },
		{ id = 7, kind = "custom", key = "tnk_slot_7", short = "tnk_slot_7_short", desc = "tnk_slot_7_desc", icon = "panorama/images/spellicons/tinker_laser_png.vtex_c" },
	},
	ESCAPE_SPELLS = {
		antimage_blink = true,
		queenofpain_blink = true,
		puck_phase_shift = true,
		puck_illusory_orb = true,
		faceless_void_time_walk = true,
		storm_spirit_ball_lightning = true,
		ember_spirit_activate_fire_remnant = true,
		slark_pounce = true,
		slark_dark_pact = true,
		weaver_shukuchi = true,
		morphling_waveform = true,
		mirana_leap = true,
		phantom_assassin_phantom_strike = true,
		riki_blink_strike = true,
		life_stealer_rage = true,
		juggernaut_blade_fury = true,
		void_spirit_astral_step = true,
		void_spirit_dissimilate = true,
		phoenix_icarus_dive = true,
		sandking_burrowstrike = true,
		shredder_timber_chain = true,
		oracle_false_promise = true,
		abaddon_borrowed_time = true,
		item_blink = true,
		item_arcane_blink = true,
		item_swift_blink = true,
		item_overwhelming_blink = true,
		item_manta = true,
		item_black_king_bar = true,
		item_cyclone = true,
		item_wind_waker = true,
		item_force_staff = true,
		item_hurricane_pike = true,
	},
	BUILDER_ACTIONS = {
		{ id = "laser", code = "l", key = "tnk_act_laser", icon = "panorama/images/spellicons/tinker_laser_png.vtex_c" },
		{ id = "march", code = "m", key = "tnk_act_march", icon = "panorama/images/spellicons/tinker_march_of_the_machines_png.vtex_c" },
		{ id = "turrets", code = "t", key = "tnk_act_turrets", icon = "panorama/images/spellicons/tinker_deploy_turrets_png.vtex_c" },
		{ id = "warp", code = "w", key = "tnk_act_warp", icon = "panorama/images/spellicons/tinker_warp_grenade_png.vtex_c" },
		{ id = "rearm", code = "r", key = "tnk_act_rearm", icon = "panorama/images/spellicons/tinker_rearm_png.vtex_c" },
		{ id = "blink", code = "b", key = "tnk_act_blink", icon = "panorama/images/items/blink_png.vtex_c", pair = { { "item_arcane_blink", "panorama/images/items/arcane_blink_png.vtex_c" }, { "item_swift_blink", "panorama/images/items/swift_blink_png.vtex_c" }, { "item_overwhelming_blink", "panorama/images/items/overwhelming_blink_png.vtex_c" } } },
		{ id = "hex", code = "h", key = "tnk_act_hex", icon = "panorama/images/items/sheepstick_png.vtex_c" },
		{ id = "starforge", code = "x", key = "tnk_act_starforge", icon = "panorama/images/items/meteor_hammer_png.vtex_c", pair = { { "item_starforge", "panorama/images/items/starforge_png.vtex_c" } } },
		{ id = "eblade", code = "e", key = "tnk_act_eblade", icon = "panorama/images/items/ethereal_blade_png.vtex_c" },
		{ id = "dagon", code = "d", key = "tnk_act_dagon", icon = "panorama/images/items/dagon_5_png.vtex_c" },
		{ id = "force", code = "f", key = "tnk_act_force", icon = "panorama/images/items/force_staff_png.vtex_c", pair = { { "item_caduceus", "panorama/images/items/caduceus_png.vtex_c" }, { "item_hurricane_pike", "panorama/images/items/hurricane_pike_png.vtex_c" } } },
		{ id = "orchid", code = "o", key = "tnk_act_orchid", icon = "panorama/images/items/orchid_png.vtex_c", pair = { { "item_bloodthorn", "panorama/images/items/bloodthorn_png.vtex_c" } } },
		{ id = "atos", code = "a", key = "tnk_act_atos", icon = "panorama/images/items/rod_of_atos_png.vtex_c", pair = { { "item_gungir", "panorama/images/items/gungir_png.vtex_c" } } },
		{ id = "eul", code = "u", key = "tnk_act_eul", icon = "panorama/images/items/cyclone_png.vtex_c", pair = { { "item_wind_waker", "panorama/images/items/wind_waker_png.vtex_c" } } },
		{ id = "shiva", code = "s", key = "tnk_act_shiva", icon = "panorama/images/items/shivas_guard_png.vtex_c" },
		{ id = "glimmer", code = "g", key = "tnk_act_glimmer", icon = "panorama/images/items/glimmer_cape_png.vtex_c" },
		{ id = "nullifier", code = "n", key = "tnk_act_nullifier", icon = "panorama/images/items/nullifier_png.vtex_c" },
		{ id = "bkb", code = "k", key = "tnk_act_bkb", icon = "panorama/images/items/black_king_bar_png.vtex_c" },
	},
	HUD_INV_ITEMS = {
		item_sheepstick = { w = "cmb_use_items", item = "tnk_ci_hex" },
		item_starforge = { w = "cmb_use_items", item = "tnk_ci_starforge" },
		item_meteor_hammer = { w = "cmb_use_items", item = "tnk_ci_starforge" },
		item_ethereal_blade = { w = "cmb_use_items", item = "tnk_ci_eblade" },
		item_dagon = { w = "cmb_use_items", item = "tnk_ci_dagon" },
		item_dagon_2 = { w = "cmb_use_items", item = "tnk_ci_dagon" },
		item_dagon_3 = { w = "cmb_use_items", item = "tnk_ci_dagon" },
		item_dagon_4 = { w = "cmb_use_items", item = "tnk_ci_dagon" },
		item_dagon_5 = { w = "cmb_use_items", item = "tnk_ci_dagon" },
		item_caduceus = { w = "cmb_use_items", item = "tnk_ci_caduceus" },
		item_force_staff = { w = "cmb_use_items", item = "tnk_ci_force" },
		item_hurricane_pike = { w = "cmb_use_items", item = "tnk_ci_force" },
		item_cyclone = { w = "cmb_use_items", item = "tnk_ci_eul" },
		item_wind_waker = { w = "cmb_use_items", item = "tnk_ci_eul" },
		item_shivas_guard = { w = "cmb_use_items", item = "tnk_ci_shiva" },
		item_orchid = { w = "cmb_use_items", item = "tnk_ci_orchid" },
		item_bloodthorn = { w = "cmb_use_items", item = "tnk_ci_orchid" },
		item_rod_of_atos = { w = "cmb_use_items", item = "tnk_ci_atos" },
		item_gungir = { w = "cmb_use_items", item = "tnk_ci_atos" },
		item_nullifier = { w = "cmb_use_items", item = "tnk_ci_nullifier" },
		item_black_king_bar = { w = "cmb_use_items", item = "tnk_ci_bkb" },
		item_bloodstone = { w = "cmb_use_items", item = "tnk_ci_sustain" },
		item_eternal_shroud = { w = "cmb_use_items", item = "tnk_ci_sustain" },
		item_lotus_orb = { w = "cmb_use_items", item = "tnk_ci_sustain" },
		item_glimmer_cape = { w = "combat_glimmer_rearm" },
		item_blink = { w = "combat_blink_mode", blink = true },
		item_arcane_blink = { w = "combat_blink_mode", blink = true },
		item_swift_blink = { w = "combat_blink_mode", blink = true },
		item_overwhelming_blink = { w = "combat_blink_mode", blink = true },
	},
	COMBAT_LINKEN_KEYS = { "tnk_lnk_force", "tnk_lnk_atos", "tnk_lnk_eul", "tnk_lnk_nullifier", "tnk_lnk_warp", "tnk_lnk_eblade", "tnk_lnk_orchid", "tnk_lnk_laser", "tnk_lnk_dagon", "tnk_lnk_hex" },
	COMBAT_ITEM_KEYS = { "tnk_ci_bkb", "tnk_ci_sustain", "tnk_ci_hex", "tnk_ci_orchid", "tnk_ci_atos", "tnk_ci_nullifier", "tnk_ci_eblade", "tnk_ci_dagon", "tnk_ci_shiva", "tnk_ci_caduceus", "tnk_ci_force", "tnk_ci_eul", "tnk_ci_neutrals", "tnk_ci_starforge" },
	CUSTOM_DEFAULTS = {
		[5] = { actions = { "hex", "starforge", "eblade", "dagon", "laser", "rearm" }, opt_blink = true, opt_linken = true, opt_hitrun = true, opt_rearm = true },
		[6] = { actions = { "warp", "turrets", "rearm", "glimmer" }, opt_blink = false, opt_linken = true, opt_hitrun = true, opt_rearm = true },
		[7] = { actions = { "laser", "warp", "turrets", "rearm", "glimmer" }, opt_blink = false, opt_linken = true, opt_hitrun = true, opt_rearm = true },
	},
	DANGER_MOD_ZONES = {
		modifier_faceless_void_chronosphere = 500,
		modifier_faceless_void_chronosphere_thinker = 500,
		modifier_faceless_void_chronosphere_freeze = 500,
		modifier_enigma_black_hole_thinker = 420,
		modifier_disruptor_static_storm = 550,
		modifier_disruptor_static_storm_thinker = 550,
		modifier_disruptor_kinetic_field_thinker = 350,
		modifier_mars_arena_of_blood = 550,
		modifier_mars_arena_of_blood_thinker = 550,
		modifier_jakiro_macropyre_thinker = 320,
		modifier_warlock_upheaval = 560,
		modifier_abyssal_underlord_pit_of_malice_thinker = 400,
		modifier_abyssal_underlord_firestorm_thinker = 425,
		modifier_bloodseeker_blood_bath_thinker = 600,
		modifier_viper_nethertoxin_thinker = 400,
		modifier_alchemist_acid_spray_thinker = 450,
		modifier_enigma_midnight_pulse_thinker = 600,
		modifier_faceless_void_time_zone_thinker = 350,
		modifier_muerta_the_calling_aura = 580,
		modifier_dark_willow_bramble_maze_thinker = 440,
		modifier_kunkka_torrent_thinker = 260,
		modifier_puck_dream_coil_thinker = 410,
		modifier_skywrath_mage_mystic_flare_thinker = 180,
		modifier_riki_smoke_screen_thinker = 400,
		modifier_ancient_apparition_ice_vortex_thinker = 290,
	},
	DANGER_CHAN_ABS = {
		enigma_black_hole = 450,
		crystal_maiden_freezing_field = 760,
		sandking_epicenter = 540,
		warlock_upheaval = 560,
	},
	CC_STATE_MAP = {
		[Enum.ModifierState.MODIFIER_STATE_STUNNED] = true,
		[Enum.ModifierState.MODIFIER_STATE_ROOTED] = true,
		[Enum.ModifierState.MODIFIER_STATE_HEXED] = true,
	},
	AURA_CC_MODS = {
		"modifier_faceless_void_chronosphere_freeze",
		"modifier_enigma_black_hole_pull",
		"modifier_bane_fiends_grip",
		"modifier_shadow_shaman_shackles",
		"modifier_pudge_dismember",
		"modifier_batrider_flaming_lasso",
		"modifier_legion_commander_duel",
	},
	INVULN_TIMED_MODS = {
		"modifier_eul_cyclone",
		"modifier_wind_waker",
		"modifier_obsidian_destroyer_astral_imprisonment_prison",
		"modifier_shadow_demon_disruption",
	},
	WISDOM_FALLBACK = {
		{ x = -7320, y = -3120, team = 2 },
		{ x = 7320, y = 3400, team = 3 },
	},
	MUD_SPLIT_EHP = 373,
	PAIR_MAX_DIST = 2180,
	MARCH_PAIR_CAST_OFFSET = 38,
	TURRET_DODGE_OFFSET = 185,
	LANE_PATHS = {
		[1] = {
			{ -6608, -4064 },
			{ -6592, -3408 },
			{ -6501, -872 },
			{ -6336, 1856 },
			{ -6250, 5880 },
			{ -5275, 6036 },
			{ -128, 6016 },
			{ 3552, 5776 },
		},
		[2] = {
			{ -4640, -4144 },
			{ -3190, -2926 },
			{ -1544, -1408 },
			{ -500, -350 },
			{ 524, 652 },
			{ 2496, 2112 },
			{ 4272, 3759 },
		},
		[3] = {
			{ -3952, -6112 },
			{ -360, -6256 },
			{ 4860, -6379 },
			{ 6260, -5950 },
			{ 6269, -2240 },
			{ 6400, 384 },
			{ 6336, 3032 },
			{ 6272, 3648 },
		},
	},
	MAP_MIN = -9472,
	MAP_MAX = 9472,
	MAP_SPAN = 18944,
	MAP_TEXTURES = {
		"materials/overviews/dota_tga_d8178876.vtex_c",
		"materials/overviews/dota_psd.vtex_c",
		"materials/overviews/dota_minimal_psd_f4e53729.vtex_c",
	},
	HALT_MSGS = {
		{ msg = "CDOTAClientMsg_TeleportRequiresHalt", cvar = "dota_player_teleport_requires_halt" },
		{ msg = "CDOTAClientMsg_ChannelRequiresHalt", cvar = "dota_player_channel_requires_halt" },
		{ msg = "CDOTAClientMsg_InteractionChannelsRequireHalt", cvar = "dota_player_interaction_channels_require_halt" },
	},
	CHANNEL_KEY_MODS = {
		Enum.ButtonCode.KEY_LSHIFT,
		Enum.ButtonCode.KEY_RSHIFT,
		Enum.ButtonCode.KEY_LALT,
		Enum.ButtonCode.KEY_RALT,
		Enum.ButtonCode.KEY_LCONTROL,
		Enum.ButtonCode.KEY_RCONTROL,
	},
	GANKERS = {
		npc_dota_hero_storm_spirit = true,
		npc_dota_hero_spirit_breaker = true,
		npc_dota_hero_nyx_assassin = true,
		npc_dota_hero_riki = true,
		npc_dota_hero_bounty_hunter = true,
		npc_dota_hero_puck = true,
		npc_dota_hero_legion_commander = true,
		npc_dota_hero_axe = true,
		npc_dota_hero_queenofpain = true,
		npc_dota_hero_pudge = true,
		npc_dota_hero_lion = true,
		npc_dota_hero_shadow_shaman = true,
		npc_dota_hero_slark = true,
		npc_dota_hero_ember_spirit = true,
		npc_dota_hero_void_spirit = true,
		npc_dota_hero_night_stalker = true,
		npc_dota_hero_spectre = true,
		npc_dota_hero_furion = true,
		npc_dota_hero_clockwerk = true,
		npc_dota_hero_clinkz = true,
		npc_dota_hero_sand_king = true,
		npc_dota_hero_earthshaker = true,
		npc_dota_hero_magnataur = true,
		npc_dota_hero_centaur = true,
		npc_dota_hero_slardar = true,
		npc_dota_hero_tiny = true,
		npc_dota_hero_mars = true,
		npc_dota_hero_tidehunter = true,
		npc_dota_hero_batrider = true,
		npc_dota_hero_enigma = true,
		npc_dota_hero_faceless_void = true,
		npc_dota_hero_primal_beast = true,
		npc_dota_hero_marci = true,
		npc_dota_hero_tusk = true,
		npc_dota_hero_doom_bringer = true,
	},
	INVIS_HEROES = {
		npc_dota_hero_riki = true,
		npc_dota_hero_bounty_hunter = true,
		npc_dota_hero_nyx_assassin = true,
		npc_dota_hero_clinkz = true,
		npc_dota_hero_weaver = true,
		npc_dota_hero_slark = true,
		npc_dota_hero_mirana = true,
		npc_dota_hero_treant = true,
		npc_dota_hero_invoker = true,
		npc_dota_hero_sand_king = true,
		npc_dota_hero_templar_assassin = true,
		npc_dota_hero_hoodwink = true,
	},
	BLINK_ITEMS = { "item_blink", "item_swift_blink", "item_overwhelming_blink", "item_arcane_blink" },
	HERO_GAP_SPELLS = {
		queenofpain_blink = 1150,
		antimage_blink = 1100,
		storm_spirit_ball_lightning = 1450,
		void_spirit_astral_step = 1050,
		puck_illusory_orb = 1100,
		ember_spirit_activate_fire_remnant = 1350,
		faceless_void_time_walk = 750,
		magnataur_skewer = 1000,
		techies_suicide = 1000,
		phantom_assassin_phantom_strike = 1000,
		riki_blink_strike = 850,
		slark_pounce = 750,
		sandking_burrowstrike = 800,
		primal_beast_onslaught = 1200,
		marci_companion_run = 850,
		earth_spirit_rolling_boulder = 1100,
		rattletrap_hookshot = 1800,
		spirit_breaker_charge_of_darkness = 1600,
		spirit_breaker_nether_strike = 850,
		pudge_meat_hook = 1250,
		mars_spear = 1100,
		earthshaker_fissure = 1350,
		pangolier_swashbuckle = 900,
		tiny_toss = 900,
		tusk_snowball = 1100,
		monkey_king_tree_dance = 1000,
		dawnbreaker_celestial_hammer = 1000,
		shredder_timber_chain = 1100,
		spectre_haunt = 900,
		furion_teleportation = 900,
		batrider_flaming_lasso = 500,
		legion_commander_duel = 550,
		axe_berserkers_call = 500,
	},
	HERO_CC_SPELLS = {
		lion_impale = true,
		lion_voodoo = true,
		shadow_shaman_voodoo = true,
		shadow_shaman_shackles = true,
		bane_fiends_grip = true,
		pudge_dismember = true,
		puck_dream_coil = true,
		enigma_black_hole = true,
		magnataur_reverse_polarity = true,
		faceless_void_chronosphere = true,
		tidehunter_ravage = true,
		earthshaker_echo_slam = true,
		mars_arena_of_blood = true,
		disruptor_static_storm = true,
		disruptor_kinetic_field = true,
		centaur_hoof_stomp = true,
		slardar_slithereen_crush = true,
		tiny_avalanche = true,
		sven_storm_bolt = true,
		dragon_knight_dragon_tail = true,
		chaos_knight_chaos_bolt = true,
		vengefulspirit_magic_missile = true,
		nyx_assassin_impale = true,
		leshrac_split_earth = true,
		lina_light_strike_array = true,
		beastmaster_primal_roar = true,
		witch_doctor_paralyzing_cask = true,
		primal_beast_pulverize = true,
		marci_grapple = true,
		skywrath_mage_ancient_seal = true,
		night_stalker_crippling_fear = true,
		legion_commander_duel = true,
		axe_berserkers_call = true,
		batrider_flaming_lasso = true,
		elder_titan_echo_stomp = true,
		mirana_arrow = true,
	},
	DODGE_THREATS = {
		item_blink = { cat = "blink" },
		item_arcane_blink = { cat = "blink" },
		item_swift_blink = { cat = "blink" },
		item_overwhelming_blink = { cat = "blink" },
		antimage_blink = { cat = "blink" },
		queenofpain_blink = { cat = "blink" },
		phantom_assassin_phantom_strike = { cat = "blink" },
		riki_blink_strike = { cat = "blink" },
		faceless_void_time_walk = { cat = "blink", radius = 650 },
		slark_pounce = { cat = "blink", radius = 750 },
		storm_spirit_ball_lightning = { cat = "blink", radius = 900 },
		marci_companion_run = { cat = "blink", radius = 850 },
		huskar_life_break = { cat = "blink", radius = 650 },
		ursa_earthshock = { cat = "blink", area = true, radius = 420 },
		chaos_knight_reality_rift = { cat = "blink", radius = 750 },
		enigma_black_hole = { cat = "ult", global = true, radius = 470 },
		magnataur_reverse_polarity = { cat = "ult", global = true, radius = 480 },
		faceless_void_chronosphere = { cat = "ult", global = true, radius = 500 },
		tidehunter_ravage = { cat = "ult", area = true, radius = 1250 },
		earthshaker_echo_slam = { cat = "ult", area = true, radius = 600 },
		disruptor_kinetic_field = { cat = "ult", area = true, point = true, radius = 420 },
		disruptor_static_storm = { cat = "ult", area = true, point = true, radius = 520 },
		mars_arena_of_blood = { cat = "ult", area = true, point = true, radius = 580 },
		doom_bringer_doom = { cat = "ult", global = true, radius = 620 },
		puck_dream_coil = { cat = "ult", point = true, radius = 440 },
		treant_overgrowth = { cat = "ult", area = true, radius = 825 },
		nevermore_requiem = { cat = "ult", area = true, radius = 700 },
		sandking_epicenter = { cat = "ult", area = true, radius = 620 },
		obsidian_destroyer_sanity_eclipse = { cat = "ult", point = true, radius = 600 },
		crystal_maiden_freezing_field = { cat = "ult", area = true, radius = 820 },
		winter_wyvern_winters_curse = { cat = "ult", global = true, radius = 850 },
		warlock_rain_of_chaos = { cat = "ult", point = true, radius = 620 },
		kunkka_ghostship = { cat = "ult", point = true, radius = 450 },
		dark_seer_vacuum = { cat = "ult", point = true, radius = 560 },
		phoenix_supernova = { cat = "ult", area = true, radius = 1200 },
		centaur_hoof_stomp = { cat = "stun", area = true, mod = "modifier_centaur_hoof_stomp_windup", radius = 380 },
		elder_titan_echo_stomp = { cat = "stun", area = true, radius = 500 },
		slardar_slithereen_crush = { cat = "stun", area = true, radius = 370 },
		leshrac_split_earth = { cat = "stun", point = true, radius = 320 },
		lina_light_strike_array = { cat = "stun", point = true, radius = 300 },
		lion_impale = { cat = "stun", linear = true, radius = 900, speed = 1600 },
		mars_spear = { cat = "stun", linear = true, radius = 1400, speed = 1400 },
		sven_storm_bolt = { cat = "stun", proj = true },
		earthshaker_fissure = { cat = "stun", point = true, radius = 1400 },
		nyx_assassin_impale = { cat = "stun", linear = true, radius = 900, speed = 1600 },
		dragon_knight_dragon_tail = { cat = "stun", proj = true },
		chaos_knight_chaos_bolt = { cat = "stun", proj = true },
		vengefulspirit_magic_missile = { cat = "stun", proj = true },
		mirana_arrow = { cat = "stun", linear = true, radius = 2600, speed = 950 },
		tiny_avalanche = { cat = "stun", point = true, radius = 450 },
		tiny_toss = { cat = "stun", area = true, radius = 320 },
		shadow_shaman_voodoo = { cat = "stun" },
		shadow_shaman_shackles = { cat = "stun" },
		lion_voodoo = { cat = "stun" },
		bane_fiends_grip = { cat = "stun" },
		witch_doctor_paralyzing_cask = { cat = "stun", proj = true },
		beastmaster_primal_roar = { cat = "stun" },
		pudge_dismember = { cat = "stun" },
		pudge_meat_hook = { cat = "stun", linear = true, radius = 1350, speed = 1450 },
		rattletrap_hookshot = { cat = "stun", linear = true, radius = 2400, speed = 4000 },
		rattletrap_power_cogs = { cat = "stun", area = true, radius = 280 },
		batrider_flaming_lasso = { cat = "stun" },
		legion_commander_duel = { cat = "stun" },
		axe_berserkers_call = { cat = "stun", area = true, radius = 340 },
		crystal_maiden_frostbite = { cat = "stun", radius = 650 },
		windrunner_shackleshot = { cat = "stun", proj = true, radius = 850 },
		kunkka_torrent = { cat = "stun", point = true, radius = 280 },
		invoker_sun_strike = { cat = "stun", point = true, radius = 240 },
		invoker_tornado = { cat = "stun", linear = true, radius = 2000, speed = 1000 },
		jakiro_ice_path = { cat = "stun", linear = true, radius = 1250, speed = 1400 },
		dark_willow_bramble_maze = { cat = "stun", point = true, radius = 520 },
		underlord_pit_of_malice = { cat = "stun", point = true, radius = 460 },
		night_stalker_crippling_fear = { cat = "stun", area = true, radius = 420 },
		tusk_ice_shards = { cat = "stun", linear = true, radius = 1800, speed = 1200 },
		hoodwink_bushwhack = { cat = "stun", point = true, radius = 320 },
		snapfire_firesnap_cookie = { cat = "stun", point = true, radius = 340 },
		rubick_telekinesis = { cat = "stun", radius = 680 },
		grimstroke_ink_creature = { cat = "stun", proj = true },
		ogre_magi_fireblast = { cat = "stun", radius = 560 },
		skeleton_king_hellfire_blast = { cat = "stun", proj = true },
		alchemist_unstable_concoction_throw = { cat = "stun", proj = true },
		naga_siren_ensnare = { cat = "stun", proj = true },
		meepo_earthbind = { cat = "stun", point = true, radius = 300 },
		puck_waning_rift = { cat = "stun", area = true, radius = 420 },
		ember_spirit_searing_chains = { cat = "stun", area = true, radius = 420 },
		primal_beast_pulverize = { cat = "stun", radius = 360 },
		muerta_dead_shot = { cat = "stun", linear = true, radius = 1100, speed = 2000 },
		ringmaster_tame_the_beasts = { cat = "stun", point = true, radius = 430 },
		storm_spirit_electric_vortex = { cat = "stun", radius = 380 },
		item_rod_of_atos = { cat = "stun", proj = true },
		item_gungir = { cat = "stun", point = true, radius = 420 },
		techies_suicide = { cat = "charge", mod = "modifier_techies_suicide_leap" },
		magnataur_skewer = { cat = "charge", mod = "modifier_magnataur_skewer_movement", speed = 904 },
		spirit_breaker_charge_of_darkness = { cat = "charge", mod = "modifier_spirit_breaker_charge_of_darkness" },
		spirit_breaker_nether_strike = { cat = "charge" },
		earth_spirit_rolling_boulder = { cat = "charge", mod = "modifier_earth_spirit_rolling_boulder_caster" },
		pangolier_gyroshell = { cat = "charge", mod = "modifier_pangolier_gyroshell" },
		pangolier_swashbuckle = { cat = "charge", radius = 900 },
		primal_beast_onslaught = { cat = "charge", mod = "modifier_primal_beast_onslaught_movement_adjustable" },
		primal_beast_trample = { cat = "charge", mod = "modifier_primal_beast_trample", radius = 320 },
		ember_spirit_activate_fire_remnant = { cat = "charge" },
		tusk_walrus_kick = { cat = "charge" },
		tusk_snowball = { cat = "charge", mod = "modifier_tusk_snowball_movement" },
		void_spirit_astral_step = { cat = "charge" },
		sandking_burrowstrike = { cat = "charge" },
		dawnbreaker_solar_guardian = { cat = "charge", point = true, radius = 520 },
		dawnbreaker_celestial_hammer = { cat = "stun", point = true, radius = 300 },
		shredder_timber_chain = { cat = "charge", linear = true, radius = 1400, speed = 2200 },
	},
	PHYS_CORES = {
		npc_dota_hero_phantom_assassin = true,
		npc_dota_hero_ursa = true,
		npc_dota_hero_sven = true,
		npc_dota_hero_juggernaut = true,
		npc_dota_hero_antimage = true,
		npc_dota_hero_drow_ranger = true,
		npc_dota_hero_sniper = true,
		npc_dota_hero_troll_warlord = true,
		npc_dota_hero_slark = true,
		npc_dota_hero_faceless_void = true,
		npc_dota_hero_life_stealer = true,
		npc_dota_hero_skeleton_king = true,
		npc_dota_hero_chaos_knight = true,
		npc_dota_hero_templar_assassin = true,
		npc_dota_hero_monkey_king = true,
		npc_dota_hero_marci = true,
		npc_dota_hero_clinkz = true,
		npc_dota_hero_riki = true,
		npc_dota_hero_phantom_lancer = true,
		npc_dota_hero_terrorblade = true,
		npc_dota_hero_morphling = true,
		npc_dota_hero_bloodseeker = true,
		npc_dota_hero_weaver = true,
		npc_dota_hero_medusa = true,
		npc_dota_hero_spectre = true,
		npc_dota_hero_alchemist = true,
		npc_dota_hero_lycan = true,
		npc_dota_hero_night_stalker = true,
		npc_dota_hero_razor = true,
		npc_dota_hero_legion_commander = true,
		npc_dota_hero_windrunner = true,
		npc_dota_hero_muerta = true,
		npc_dota_hero_dragon_knight = true,
		npc_dota_hero_broodmother = true,
		npc_dota_hero_meepo = true,
		npc_dota_hero_kunkka = true,
		npc_dota_hero_huskar = true,
		npc_dota_hero_naga_siren = true,
		npc_dota_hero_lone_druid = true,
		npc_dota_hero_slardar = true,
		npc_dota_hero_abaddon = true,
		npc_dota_hero_dawnbreaker = true,
	},
	HEAVY_MAGICS = {
		npc_dota_hero_zuus = true,
		npc_dota_hero_skywrath_mage = true,
		npc_dota_hero_lion = true,
		npc_dota_hero_lina = true,
		npc_dota_hero_invoker = true,
		npc_dota_hero_pugna = true,
		npc_dota_hero_leshrac = true,
		npc_dota_hero_necrolyte = true,
		npc_dota_hero_queenofpain = true,
		npc_dota_hero_storm_spirit = true,
		npc_dota_hero_void_spirit = true,
		npc_dota_hero_tinker = true,
		npc_dota_hero_puck = true,
		npc_dota_hero_sand_king = true,
		npc_dota_hero_obsidian_destroyer = true,
		npc_dota_hero_nevermore = true,
		npc_dota_hero_crystal_maiden = true,
		npc_dota_hero_jakiro = true,
		npc_dota_hero_witch_doctor = true,
		npc_dota_hero_disruptor = true,
		npc_dota_hero_ancient_apparition = true,
		npc_dota_hero_venomancer = true,
		npc_dota_hero_techies = true,
		npc_dota_hero_earthshaker = true,
		npc_dota_hero_snapfire = true,
		npc_dota_hero_shredder = true,
		npc_dota_hero_tiny = true,
		npc_dota_hero_phoenix = true,
		npc_dota_hero_rubick = true,
		npc_dota_hero_shadow_shaman = true,
		npc_dota_hero_dark_willow = true,
	},
	FALLBACK_CAMPS = {
		{ tier = 1, x = -1962, y = -4740, z = 312, bmin = { -2304, -5088 }, bmax = { -1619, -4393 } },
		{ tier = 3, x = 4099, y = 63, z = 214, bmin = { 3528, -402 }, bmax = { 4670, 528 } },
		{ tier = 3, x = -4797, y = -104, z = 292, bmin = { -5349, -592 }, bmax = { -4245, 385 } },
		{ tier = 1, x = 193, y = -5154, z = 108, bmin = { -251, -5532 }, bmax = { 636, -4776 } },
		{ tier = 2, x = -1512, y = -3458, z = -20, bmin = { -2036, -3881 }, bmax = { -988, -3034 } },
		{ tier = 2, x = 4751, y = -3904, z = 56, bmin = { 4379, -4313 }, bmax = { 5122, -3495 } },
		{ tier = 1, x = -766, y = 4912, z = 86, bmin = { -1216, 4520 }, bmax = { -316, 5304 } },
		{ tier = 1, x = 3392, y = -1216, z = 300, bmin = { 3008, -1536 }, bmax = { 3776, -896 } },
		{ tier = 0, x = 4045, y = -5043, z = 94, bmin = { 3647, -5438 }, bmax = { 4443, -4648 } },
		{ tier = 2, x = 7937, y = -57, z = 204, bmin = { 7617, -409 }, bmax = { 8257, 295 } },
		{ tier = 2, x = -4854, y = 3991, z = 98, bmin = { -5212, 3584 }, bmax = { -4496, 4398 } },
		{ tier = 1, x = 1152, y = 4096, z = -20, bmin = { 783, 3772 }, bmax = { 1521, 4420 } },
		{ tier = 1, x = -4032, y = 895, z = 44, bmin = { -4368, 535 }, bmax = { -3696, 1255 } },
		{ tier = 1, x = -769, y = -7685, z = -32, bmin = { -1068, -8019 }, bmax = { -469, -7350 } },
		{ tier = 1, x = 307, y = 7710, z = 236, bmin = { -40, 7358 }, bmax = { 654, 8062 } },
		{ tier = 2, x = 1088, y = 2536, z = -20, bmin = { 637, 2142 }, bmax = { 1539, 2931 } },
		{ tier = 0, x = 8448, y = 1216, z = 428, bmin = { 8192, 896 }, bmax = { 8704, 1536 } },
		{ tier = 2, x = -8261, y = -431, z = 204, bmin = { -8645, -815 }, bmax = { -7877, -47 } },
		{ tier = 0, x = -2964, y = 7412, z = 127, bmin = { -3319, 7060 }, bmax = { -2609, 7764 } },
		{ tier = 1, x = -2568, y = 3857, z = 369, bmin = { -2923, 3543 }, bmax = { -2213, 4171 } },
		{ tier = 0, x = 2671, y = -8370, z = 16, bmin = { 2344, -8714 }, bmax = { 2999, -8027 } },
		{ tier = 1, x = 1832, y = -4033, z = 158, bmin = { 1458, -4448 }, bmax = { 2206, -3618 } },
		{ tier = 0, x = -3940, y = 4946, z = 76, bmin = { -4260, 4550 }, bmax = { -3620, 5341 } },
		{ tier = 0, x = -7982, y = -1783, z = 212, bmin = { -8357, -2173 }, bmax = { -7608, -1392 } },
		{ tier = 1, x = 2080, y = 7896, z = 250, bmin = { 1629, 7524 }, bmax = { 2531, 8268 } },
		{ tier = 1, x = -2480, y = -8400, z = -32, bmin = { -2856, -8768 }, bmax = { -2104, -8032 } },
		{ tier = 1, x = 4399, y = -8290, z = 16, bmin = { 4072, -8634 }, bmax = { 4727, -7947 } },
		{ tier = 1, x = -4240, y = 8256, z = 127, bmin = { -4595, 7904 }, bmax = { -3885, 8608 } },
	},
}

local H = {}

function H.upd_escape_pat(s)
	return (tostring(s or ""):gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"))
end

function H.upd_parse_ver(s)
	local t = tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")
	local a, b, c = t:match("^v?(%d+)%.(%d+)%.(%d+)$")
	if not a then
		return nil
	end
	return { tonumber(a), tonumber(b), tonumber(c) }
end

function H.upd_ver_cmp(va, vb)
	if not va or not vb then return nil end
	for i = 1, 3 do
		if va[i] < vb[i] then return -1 end
		if va[i] > vb[i] then return 1 end
	end
	return 0
end

function H.upd_read_file(path)
	if not path or not io or type(io.open) ~= "function" then
		return nil
	end
	local f = io.open(path, "rb")
	if not f then
		return nil
	end
	local data = f:read("*a")
	f:close()
	return data
end

function H.upd_write_file(path, content)
	if not path or type(content) ~= "string" or not io or type(io.open) ~= "function" then
		return false
	end
	local orig = H.upd_read_file(path)
	local bak = path .. ".backup"
	local tmp = path .. ".tmp"
	local bak_ok = false
	if orig and #orig > 0 then
		local fb = io.open(bak, "wb")
		if fb then
			local ok_bw = fb:write(orig)
			local ok_bf = fb:flush()
			local ok_bc = fb:close()
			if ok_bw and ok_bf ~= false and ok_bc ~= false and H.upd_read_file(bak) == orig then
				bak_ok = true
			end
		end
	end
	local has_rm = os and type(os.remove) == "function"
	local has_rn = os and type(os.rename) == "function"
	local ft = io.open(tmp, "wb")
	if ft then
		local ok_tw = ft:write(content)
		local ok_tf = ft:flush()
		local ok_tc = ft:close()
		local verify = H.upd_read_file(tmp)
		if ok_tw and ok_tf ~= false and ok_tc ~= false and verify == content then
			if has_rm and has_rn then
				local ok_ren = os.rename(tmp, path)
				if not ok_ren then
					os.remove(path)
					ok_ren = os.rename(tmp, path)
				end
				if ok_ren and H.upd_read_file(path) == content then
					return true
				end
			end
		end
		if has_rm then
			os.remove(tmp)
		end
	end
	local fw = io.open(path, "wb")
	if fw then
		local ok_fw = fw:write(content)
		local ok_ff = fw:flush()
		local ok_fc = fw:close()
		if ok_fw and ok_ff ~= false and ok_fc ~= false and H.upd_read_file(path) == content then
			return true
		end
	end
	if orig and #orig > 0 and H.upd_read_file(path) ~= orig then
		local restored = false
		if bak_ok and has_rn then
			restored = os.rename(bak, path) == true and H.upd_read_file(path) == orig
		end
		if not restored then
			local fr = io.open(path, "wb")
			if fr then
				fr:write(orig)
				fr:flush()
				fr:close()
			end
		end
	end
	return false
end

function H.upd_validate_script(body, target_ver)
	if type(body) ~= "string" or #body < K.UPD_MIN_BYTES then
		return false
	end
	if body:sub(1, 3) == "\239\187\191" then
		body = body:sub(4)
	end
	if body:find("^%s*<") then
		return false
	end
	local rv = body:match('^%s*VERSION%s*=%s*"([^"]+)"') or body:match('\r?\n%s*VERSION%s*=%s*"([^"]+)"')
	local rv_t = H.upd_parse_ver(rv)
	local tv_t = H.upd_parse_ver(target_ver)
	if not rv_t or not tv_t or H.upd_ver_cmp(rv_t, tv_t) ~= 0 then
		return false
	end
	if not body:find("return%s+script%s*$") then
		return false
	end
	if type(load) == "function" then
		local chunk = load(body, K.DB_KEY .. "_upd", "t")
		if not chunk then
			return false
		end
	end
	return true
end

function H.upd_kv_get(key, def)
	if type(db) == "userdata" or type(db) == "table" then
		local v = db[K.DB_KEY .. "_" .. key]
		if v ~= nil and v ~= "" then
			return v
		end
	end
	if Config and type(Config.ReadString) == "function" then
		local cv = Config.ReadString(K.DB_KEY, key, "")
		if cv ~= nil and cv ~= "" then
			return cv
		end
	end
	return def
end

function H.upd_kv_set(key, val)
	if type(db) == "userdata" or type(db) == "table" then
		if val == nil or val == "" then
			db[K.DB_KEY .. "_" .. key] = nil
		else
			db[K.DB_KEY .. "_" .. key] = val
		end
	end
	if Config and type(Config.WriteString) == "function" then
		Config.WriteString(K.DB_KEY, key, val == nil and "" or tostring(val))
	end
end

function H.upd_can_open(path)
	if not path or not io or type(io.open) ~= "function" then
		return false
	end
	local f = io.open(path, "rb")
	if not f then
		return false
	end
	f:close()
	return true
end

function H.upd_scripts_dir()
	local dir = ""
	if Engine and type(Engine.GetCheatDirectory) == "function" then
		dir = tostring(Engine.GetCheatDirectory() or ""):gsub("\\", "/"):gsub("/+$", "")
	end
	if dir ~= "" and (H.upd_can_open(dir .. "/scripts/" .. K.UPD_FILE) or H.upd_can_open(dir .. "/debug.log") or H.upd_can_open(dir .. "/gui.json")) then
		return dir .. "/scripts", dir
	end
	if H.upd_can_open("scripts/" .. K.UPD_FILE) or H.upd_can_open("debug.log") or H.upd_can_open("gui.json") then
		return "scripts", "."
	end
	if dir ~= "" then
		return dir .. "/scripts", dir
	end
	return nil, nil
end

function H.upd_is_browser_dup_name(fname)
	local low = tostring(fname or ""):lower()
	local canon_low = K.UPD_FILE:lower()
	if low == "" or low == canon_low then
		return false
	end
	local stem = canon_low:gsub("%.lua$", "")
	local esc = H.upd_escape_pat(stem)
	if low:match("^" .. esc .. "%s*%(%d+%)") then
		return true
	end
	if low:match("^" .. esc .. "[_%-]%d+%.lua$") then
		return true
	end
	if low:match("^" .. esc .. "%s*%-") then
		return true
	end
	return false
end

function H.upd_read_log_scripts(cheat_dir)
	local out = {}
	if not cheat_dir or not io or type(io.open) ~= "function" then
		return out
	end
	local log_path = (cheat_dir == "." or cheat_dir == "") and "debug.log" or (cheat_dir .. "/debug.log")
	local f = io.open(log_path, "rb")
	if not f then
		return out
	end
	local txt = nil
	if type(f.seek) == "function" then
		local sz = f:seek("end")
		if type(sz) == "number" then
			f:seek("set", math.max(0, sz - 65536))
			txt = f:read(65536)
		end
	end
	if not txt then
		txt = f:read("*a")
	end
	f:close()
	if type(txt) ~= "string" or #txt == 0 then
		return out
	end
	local last_pos = nil
	local from = 1
	while true do
		local p = txt:find("loaded userscripts:", from, true)
		if not p then
			break
		end
		last_pos = p + 19
		from = last_pos
	end
	if not last_pos then
		return out
	end
	local chunk = txt:sub(last_pos)
	local started = false
	for raw in chunk:gmatch("([^\r\n]*)[\r\n]?") do
		local line = raw:gsub("^%s+", ""):gsub("%s+$", "")
		if line == "" then
			if started then
				break
			end
		else
			local valid = line:find("%.lua$") and (not line:find('[/\\:%*%?"<>|]')) and (not line:find("..", 1, true))
			if not valid then
				if started then
					break
				end
			else
				started = true
				out[#out + 1] = line
			end
		end
	end
	return out
end

function H.upd_inspect_file(path, fname)
	if not path or not io or type(io.open) ~= "function" then
		return nil
	end
	local f = io.open(path, "rb")
	if not f then
		return nil
	end
	local sz = nil
	local head_txt, tail_txt = nil, nil
	if type(f.seek) == "function" then
		sz = f:seek("end")
		if type(sz) == "number" then
			if sz < K.UPD_MIN_BYTES then
				f:close()
				return nil
			end
			f:seek("set", 0)
			head_txt = f:read(math.min(sz, 393216))
			f:seek("set", math.max(0, sz - 128))
			tail_txt = f:read(128)
		end
	end
	if not head_txt then
		head_txt = f:read("*a")
		tail_txt = head_txt and head_txt:sub(-128) or ""
		sz = head_txt and #head_txt or 0
	end
	f:close()
	if type(head_txt) ~= "string" or #head_txt < K.UPD_MIN_BYTES or type(tail_txt) ~= "string" then
		return nil
	end
	if not head_txt:find(K.FINGERPRINT_KEY, 1, true) then
		return nil
	end
	if not head_txt:find('HERO_NAME%s*=%s*"' .. H.upd_escape_pat(K.HERO_NAME) .. '"') then
		return nil
	end
	if not head_txt:find('DB_KEY%s*=%s*"' .. H.upd_escape_pat(K.DB_KEY) .. '"') then
		return nil
	end
	if not tail_txt:find("return%s+script%s*$") then
		return nil
	end
	local ver = head_txt:match('\r?\n%s*VERSION%s*=%s*"(v?%d+%.%d+%.%d+)"') or head_txt:match('^%s*VERSION%s*=%s*"(v?%d+%.%d+%.%d+)"')
	local ver_t = H.upd_parse_ver(ver) or { 0, 0, 0 }
	return {
		name = fname,
		path = path,
		size = sz,
		ver = ver or "v0.0.0",
		ver_t = ver_t,
		is_canon = (fname:lower() == K.UPD_FILE:lower()),
	}
end

function H.upd_scan_files(include_log)
	local sdir, cdir = H.upd_scripts_dir()
	if not sdir then
		return {}
	end
	local cands = {}
	local seen = {}
	local function add_cand(nm)
		if type(nm) ~= "string" or nm == "" then
			return
		end
		local low = nm:lower()
		if not seen[low] then
			seen[low] = true
			cands[#cands + 1] = nm
		end
	end
	if include_log and cdir then
		local logged = H.upd_read_log_scripts(cdir)
		for i = 1, #logged do
			add_cand(logged[i])
		end
	end
	local stem = K.UPD_FILE:gsub("%.lua$", "")
	add_cand(K.UPD_FILE)
	for i = 1, 25 do
		add_cand(stem .. " (" .. tostring(i) .. ").lua")
	end
	for i = 1, 15 do
		add_cand(stem .. "(" .. tostring(i) .. ").lua")
		add_cand(stem .. "_" .. tostring(i) .. ".lua")
		add_cand(stem .. "-" .. tostring(i) .. ".lua")
	end
	add_cand(stem .. " (1) (1).lua")
	add_cand(stem .. " (2) (1).lua")
	add_cand(stem .. " - Copy.lua")
	add_cand(stem .. " - копия.lua")
	local found = {}
	for i = 1, #cands do
		local nm = cands[i]
		local rec = H.upd_inspect_file(sdir .. "/" .. nm, nm)
		if rec then
			found[#found + 1] = rec
		end
	end
	return found
end

function H.upd_consolidate_files()
	local sdir = H.upd_scripts_dir()
	if not sdir then
		return 0, 0, false
	end
	local files = H.upd_scan_files(true)
	if #files <= 1 then
		return 0, 0, false
	end
	local best = nil
	local canon = nil
	local had_prefix_old = false
	for i = 1, #files do
		local f = files[i]
		if f.is_canon then
			canon = f
		end
		if H.upd_ver_cmp(f.ver_t, K.DUP_GUARD_MIN_VER) < 0 then
			had_prefix_old = true
		end
		if not best then
			best = f
		else
			local cmp = H.upd_ver_cmp(f.ver_t, best.ver_t)
			if cmp > 0 or (cmp == 0 and f.is_canon and not best.is_canon) then
				best = f
			end
		end
	end
	local my_ver_t = H.upd_parse_ver(K.VERSION)
	if not best or (my_ver_t and H.upd_ver_cmp(best.ver_t, my_ver_t) < 0) then
		return 0, #files, false
	end
	local canon_path = sdir .. "/" .. K.UPD_FILE
	local canon_ok = false
	if canon and H.upd_ver_cmp(canon.ver_t, best.ver_t) == 0 then
		local cb = H.upd_read_file(canon.path)
		if cb and H.upd_validate_script(cb, canon.ver) then
			canon_ok = true
			canon_path = canon.path
		end
	end
	if not canon_ok then
		local src_bytes = H.upd_read_file(best.path)
		if src_bytes and H.upd_validate_script(src_bytes, best.ver) then
			if src_bytes:sub(1, 3) == "\239\187\191" then
				src_bytes = src_bytes:sub(4)
			end
			if H.upd_write_file(canon_path, src_bytes) and H.upd_read_file(canon_path) == src_bytes then
				canon_ok = true
			end
		end
	end
	if not canon_ok then
		return 0, #files - 1, false
	end
	local canon_low = canon_path:lower()
	local removed = 0
	local locked = 0
	for i = 1, #files do
		local f = files[i]
		if f.path:lower() ~= canon_low and not f.is_canon then
			if os and type(os.remove) == "function" then
				os.remove(f.path)
			end
			if H.upd_read_file(f.path) == nil then
				removed = removed + 1
				if Log and type(Log.Write) == "function" then
					Log.Write("[" .. K.SCRIPT_TITLE .. "] Removed duplicate script: " .. f.name .. " (" .. f.ver .. ")")
				end
			else
				locked = locked + 1
				if Log and type(Log.Write) == "function" then
					Log.Write("[" .. K.SCRIPT_TITLE .. "] Failed to remove duplicate script: " .. f.name)
				end
			end
		end
	end
	local need_reload = had_prefix_old or (my_ver_t ~= nil and H.upd_ver_cmp(best.ver_t, my_ver_t) > 0)
	return removed, locked, need_reload
end

do
	local inst_key = "__" .. K.DB_KEY .. "_inst"
	local scan_key = "__" .. K.DB_KEY .. "_scan"
	local cb_mgr = _G and _G["CallbacksManager"]
	local load_gen = (type(cb_mgr) == "table" and tonumber(cb_mgr.load_count)) or 0
	local now_clk = (os and type(os.clock) == "function") and os.clock() or 0
	local prev = _G and _G[inst_key] or nil
	local same_pass = type(prev) == "table" and prev.loaded == false and prev.gen == load_gen and math.abs(now_clk - (prev.at or 0)) < 15.0
	if same_pass then
		prev.blocked = (prev.blocked or 0) + 1
		if Log and type(Log.Write) == "function" then
			Log.Write("[" .. K.SCRIPT_TITLE .. "] Skipped duplicate instance (" .. K.VERSION .. "), primary " .. tostring(prev.ver or "") .. " is already active")
		end
		return {}
	end
	local scan = _G and _G[scan_key] or nil
	local disk_files = nil
	if type(scan) == "table" and scan.gen == load_gen and math.abs(now_clk - (scan.at or 0)) < 15.0 and type(scan.files) == "table" then
		disk_files = scan.files
	else
		disk_files = H.upd_scan_files(true)
		if _G then
			_G[scan_key] = { gen = load_gen, at = now_clk, files = disk_files }
		end
	end
	local my_ver_t = H.upd_parse_ver(K.VERSION)
	if my_ver_t and #disk_files >= 2 then
		for i = 1, #disk_files do
			local f = disk_files[i]
			if H.upd_ver_cmp(f.ver_t, my_ver_t) > 0 then
				if Log and type(Log.Write) == "function" then
					Log.Write("[" .. K.SCRIPT_TITLE .. "] Yielding " .. K.VERSION .. " to newer file " .. f.name .. " (" .. f.ver .. ")")
				end
				return {}
			end
		end
	end
	local prev_menu = Menu and type(Menu.Find) == "function" and (Menu.Find("Heroes", "Hero List", K.TAB_NAME, L("tnk_tab_farm"), "tnk_group_farm", "tnk_enable")
		or Menu.Find("Heroes", "Hero List", K.TAB_NAME, "Main Settings", K.FINGERPRINT_KEY, "tnk_enable")) ~= nil
	if prev_menu and #disk_files >= 2 then
		local shim_inst = { gen = load_gen, loaded = false, ver = K.VERSION, at = now_clk, cleanup_only = true }
		if _G then
			_G[inst_key] = shim_inst
		end
		local shim_done = false
		local shim_reload_at = nil
		return {
			OnScriptsLoaded = function()
				shim_inst.loaded = true
				if shim_done then
					return
				end
				shim_done = true
				if _G then
					_G[scan_key] = nil
				end
				local removed, locked = H.upd_consolidate_files()
				if removed > 0 then
					H.upd_kv_set("dup_cleaned", tostring(removed))
					local now_ts = (os and type(os.time) == "function") and os.time() or 0
					local last_ts = tonumber(H.upd_kv_get("dup_reload_at", 0)) or 0
					if now_ts == 0 or (now_ts - last_ts) >= 60 then
						shim_reload_at = ((os and type(os.clock) == "function") and os.clock() or 0) + 1.0
					elseif Render and type(Render.CenteredNotification) == "function" then
						Render.CenteredNotification(string.format(L("tnk_upd_toast_dedup"), removed, K.UPD_FILE), 7.0)
					end
				elseif locked > 0 and Render and type(Render.CenteredNotification) == "function" then
					Render.CenteredNotification(string.format(L("tnk_upd_toast_dedup_lock"), locked), 9.0)
				end
			end,
			OnUpdateEx = function()
				if not shim_reload_at then
					return
				end
				local in_game = Engine and type(Engine.IsInGame) == "function" and Engine.IsInGame()
				if in_game then
					return
				end
				local clk = (os and type(os.clock) == "function") and os.clock() or 0
				if clk >= shim_reload_at then
					shim_reload_at = nil
					local now_ts = (os and type(os.time) == "function") and os.time() or 0
					if now_ts > 0 then
						H.upd_kv_set("dup_reload_at", now_ts)
					end
					if Engine and type(Engine.ReloadScriptSystem) == "function" then
						Engine.ReloadScriptSystem()
					end
				end
			end,
		}
	end
	if _G then
		_G[inst_key] = { gen = load_gen, loaded = false, ver = K.VERSION, at = now_clk, cleanup_only = false }
	end
end

local ui = {}

do
	local tab = UI.Create("Heroes", "Hero List", K.TAB_NAME)
	tab:Image(K.HERO_ICON)

	local p_main = tab:Create("Main Settings")
	local p_dodge = tab:Create(L("tnk_tab_dodge"))
	local p_farm = tab:Create(L("tnk_tab_farm"))
	local g_farm = p_farm:Create("tnk_group_farm", Enum.GroupSide.Left)
	local g_safety = p_farm:Create("tnk_group_safety", Enum.GroupSide.Right)
	local g_visuals = p_farm:Create("tnk_group_visuals", Enum.GroupSide.Right)

	ui.enable = g_farm:Switch("tnk_enable", true, "\u{f00c}")
	ui.enable:ToolTip("tnk_enable_tip")
	local g_extra = ui.enable:Gear("tnk_gear_extra")
	ui.debug = g_extra:Switch("tnk_debug", false, "\u{f188}")
	ui.debug:ToolTip("tnk_debug_tip")
	ui.debug_dump = g_extra:Button("tnk_debug_dump", function() end)
	ui.debug_dump:Icon("\u{f0c7}")
	ui.debug_dump:ToolTip("tnk_debug_dump_tip")
	ui.pause_manual = g_extra:Switch("tnk_pause_manual", true, "\u{f04c}")
	ui.pause_manual:ToolTip("tnk_pause_manual_tip")
	ui.manual_pause_sec = g_extra:Slider("tnk_manual_pause_sec", 1.0, 6.0, 2.5, "%.1f s")
	ui.manual_pause_sec:Icon("\u{f017}")
	ui.manual_pause_sec:ToolTip("tnk_manual_pause_sec_tip")
	ui.respect_allies = g_extra:Switch("tnk_respect_allies", true, "\u{f0c0}")
	ui.respect_allies:ToolTip("tnk_respect_allies_tip")
	ui.ally_lane_policy = g_extra:Combo("tnk_ally_lane_policy", { "tnk_alp_greedy", "tnk_alp_cores", "tnk_alp_all" }, 1)
	ui.ally_lane_policy:Icon("\u{f0c0}")
	ui.ally_lane_policy:ToolTip("tnk_ally_lane_policy_tip")
	ui.ally_lane_radius = g_extra:Slider("tnk_ally_lane_radius", 700, 2600, 1600, "%d")
	ui.ally_lane_radius:Icon("\u{f1ce}")
	ui.ally_lane_radius:ToolTip("tnk_ally_lane_radius_tip")
	ui.umbrella_synergy = g_extra:Switch("tnk_umbrella_synergy", true, "\u{f1e6}")
	ui.umbrella_synergy:ToolTip("tnk_umbrella_synergy_tip")

	ui.farm_key = g_farm:Bind("tnk_farm_key", Enum.ButtonCode.KEY_6, "\u{e1c1}")
	ui.farm_key:ToolTip("tnk_farm_key_tip")
	ui.farm_key:Properties(L("tnk_bind_farm_name"), nil, true)

	ui.farm_strict_lock = g_farm:Switch("tnk_farm_strict_lock", false, "\u{f023}")
	ui.farm_strict_lock:ToolTip("tnk_farm_strict_lock_tip")

	ui.farm_stop_on_fight = g_farm:Switch("tnk_farm_stop_on_fight", true, "\u{f04d}")
	ui.farm_stop_on_fight:ToolTip("tnk_farm_stop_on_fight_tip")

	ui.farm_mode = g_farm:Combo("tnk_farm_mode", { "tnk_mode_smart", "tnk_mode_jungle", "tnk_mode_lanes" }, 0)
	ui.farm_mode:Icon("\u{f05b}")
	ui.farm_mode:ToolTip("tnk_farm_mode_tip")

	ui.farm_preset = g_farm:Combo("tnk_farm_preset", { "tnk_fp_auto", "tnk_fp_custom", "tnk_fp_split" }, 0)
	ui.farm_preset:Icon("\u{f0e4}")
	ui.farm_preset:ToolTip("tnk_farm_preset_tip")

	ui.side_lanes_auto = g_farm:Switch("tnk_side_lanes_auto", false, "\u{f017}")
	ui.side_lanes_auto:ToolTip("tnk_side_lanes_auto_tip")
	local g_sidelanes = ui.side_lanes_auto:Gear("tnk_gear_sidelanes")
	ui.side_lanes_min = g_sidelanes:Slider("tnk_side_lanes_min", 0, 30, 12, "%d min")
	ui.side_lanes_min:Icon("\u{f017}")
	ui.side_lanes_min:ToolTip("tnk_side_lanes_min_tip")

	ui.dmg_margin = g_farm:Slider("tnk_dmg_margin", -20, 60, 20, "%d%%")
	ui.dmg_margin:Icon("\u{f0e7}")
	ui.dmg_margin:ToolTip("tnk_dmg_margin_tip")

	ui.auto_stack = g_farm:Switch("tnk_auto_stack", true, "\u{f5fd}")
	ui.auto_stack:ToolTip("tnk_auto_stack_tip")
	local g_stack = ui.auto_stack:Gear("tnk_gear_stack")
	ui.max_camp_stacks = g_stack:Slider("tnk_max_camp_stacks", 1, 4, 2, "%d")
	ui.max_camp_stacks:Icon("\u{f5fd}")
	ui.max_camp_stacks:ToolTip("tnk_max_camp_stacks_tip")
	ui.stack_stop_lvl = g_stack:Slider("tnk_stack_stop_lvl", 10, 30, 16, "%d lvl")
	ui.stack_stop_lvl:Icon("\u{f05e}")
	ui.stack_stop_lvl:ToolTip("tnk_stack_stop_lvl_tip")

	ui.precast_wave = g_farm:Switch("tnk_precast_wave", true, "\u{f04e}")
	ui.precast_wave:ToolTip("tnk_precast_wave_tip")
	local g_pw = ui.precast_wave:Gear("tnk_gear_prewave")
	ui.precast_max_wait = g_pw:Slider("tnk_precast_max_wait", 3, 12, 9, "%d s")
	ui.precast_max_wait:Icon("\u{f017}")
	ui.precast_max_wait:ToolTip("tnk_precast_max_wait_tip")
	ui.wait_precast = g_pw:Switch("tnk_wait_precast", true, "\u{f0e7}")
	ui.wait_precast:ToolTip("tnk_wait_precast_tip")

	ui.chain_routing = g_farm:Switch("tnk_chain_routing", true, "\u{f0c1}")
	ui.chain_routing:ToolTip("tnk_chain_routing_tip")

	ui.grab_wisdom = g_farm:Switch("tnk_grab_wisdom", true, "\u{f02d}")
	ui.grab_wisdom:ToolTip("tnk_grab_wisdom_tip")
	local g_wis = ui.grab_wisdom:Gear("tnk_gear_wisdom")
	ui.grab_wisdom_enemy = g_wis:Switch("tnk_grab_wisdom_enemy", true, "\u{f135}")
	ui.grab_wisdom_dist = g_wis:Slider("tnk_grab_wisdom_dist", 1000, 3600, 2300, "%d")
	ui.grab_wisdom_dist:Icon("\u{f1ce}")

	ui.tower_defend = g_farm:Switch("tnk_tower_defend", true, "\u{f3ed}")
	ui.tower_defend:ToolTip("tnk_tower_defend_tip")
	local g_tdef = ui.tower_defend:Gear("tnk_gear_tower_def")
	ui.tower_defend_min = g_tdef:Slider("tnk_tower_defend_min", 4, 10, 6, "%d")
	ui.tower_defend_min:Icon("\u{f0c0}")
	ui.tower_defend_min:ToolTip("tnk_tower_defend_min_tip")
	ui.tower_defend_mult = g_tdef:Slider("tnk_tower_defend_mult", 150, 350, 260, "%d%%")
	ui.tower_defend_mult:Icon("\u{f0e7}")
	ui.tower_defend_mult:ToolTip("tnk_tower_defend_mult_tip")

	ui.use_finishers = g_farm:Switch("tnk_use_finishers", true, "\u{f140}")
	ui.use_finishers:ToolTip("tnk_use_finishers_tip")
	local g_fin = ui.use_finishers:Gear("tnk_gear_finishers")
	ui.fin_shiva = g_fin:Switch("tnk_fin_shiva", true, "\u{f2dc}")
	ui.fin_laser = g_fin:Switch("tnk_fin_laser", true, "\u{f0e7}")
	ui.fin_laser:ToolTip("tnk_fin_laser_tip")
	ui.fin_laser_min_lvl = g_fin:Slider("tnk_fin_laser_min_lvl", 7, 30, 12, "%d lvl")
	ui.fin_laser_min_lvl:Icon("\u{f0e7}")
	ui.fin_laser_min_lvl:ToolTip("tnk_fin_laser_min_lvl_tip")
	ui.fin_aa = g_fin:Switch("tnk_fin_aa", true, "\u{f05b}")
	ui.fin_aa_max_hits = g_fin:Slider("tnk_fin_aa_max_hits", 1, 6, 3, "%d")
	ui.fin_aa_max_hits:Icon("\u{f05b}")
	ui.fin_aa_max_hits:ToolTip("tnk_fin_aa_max_hits_tip")
	ui.fin_aa_max_lvl = g_fin:Slider("tnk_fin_aa_max_lvl", 7, 30, 14, "%d lvl")
	ui.fin_aa_max_lvl:Icon("\u{f05e}")
	ui.fin_aa_max_lvl:ToolTip("tnk_fin_aa_max_lvl_tip")
	ui.camp_kite_hp = g_fin:Slider("tnk_camp_kite_hp", 35, 75, 58, "%d%%")
	ui.camp_kite_hp:Icon("\u{f004}")
	ui.camp_kite_hp:ToolTip("tnk_camp_kite_hp_tip")

	ui.auto_bottle = g_farm:Switch("tnk_auto_bottle", true, "\u{f0c3}")
	ui.auto_bottle:ToolTip("tnk_auto_bottle_tip")
	local g_bot = ui.auto_bottle:Gear("tnk_gear_bottle")
	ui.bottle_channel = g_bot:Switch("tnk_bottle_channel", true, "\u{f0e7}")
	ui.bottle_channel:ToolTip("tnk_bottle_channel_tip")
	ui.bottle_fountain_tp = g_bot:Switch("tnk_bottle_fountain_tp", true, "\u{f043}")
	ui.bottle_fountain_tp:ToolTip("tnk_bottle_fountain_tp_tip")
	ui.manual_channel_items = g_bot:Switch("tnk_manual_channel_items", true, "\u{f11c}")
	ui.manual_channel_items:ToolTip("tnk_manual_channel_items_tip")

	local neutrals = {}
	for id, item in pairs(K.AUTO_NEUTRAL_ITEMS) do
		neutrals[#neutrals + 1] = { item[1], "panorama/images/items/" .. id:sub(6) .. "_png.vtex_c", true }
	end
	table.sort(neutrals, function(a, b) return a[1] < b[1] end)
	ui.auto_neutrals = g_farm:MultiSelect("tnk_auto_neutral_items", neutrals, false)
	ui.auto_neutrals:Icon("\u{f6e8}")
	ui.auto_neutrals:ToolTip("tnk_auto_neutrals_tip")

	ui.blink_travel = g_farm:Switch("tnk_blink_travel", true)
	ui.blink_travel:Image("panorama/images/items/blink_png.vtex_c")
	ui.blink_travel:ToolTip("tnk_blink_travel_tip")
	local g_blink = ui.blink_travel:Gear("tnk_gear_blink")
	ui.blink_hold_dark = g_blink:Switch("tnk_blink_hold_dark", true, "\u{f3ed}")
	ui.blink_hold_dark:ToolTip("tnk_blink_hold_dark_tip")
	ui.fountain_mana = g_blink:Slider("tnk_fountain_mana", 60, 98, 90, "%d%%")
	ui.fountain_mana:Icon("\u{f043}")
	ui.fountain_mana:ToolTip("tnk_fountain_mana_tip")
	ui.fountain_hp = g_blink:Slider("tnk_fountain_hp", 60, 98, 88, "%d%%")
	ui.fountain_hp:Icon("\u{f004}")
	ui.fountain_hp:ToolTip("tnk_fountain_hp_tip")
	ui.fountain_adaptive = g_blink:Switch("tnk_fountain_adaptive", true, "\u{f0e7}")
	ui.fountain_adaptive:ToolTip("tnk_fountain_adaptive_tip")
	ui.blink_before_tp = g_blink:Switch("tnk_blink_before_tp", true, "\u{f1bb}")
	ui.blink_before_tp:ToolTip("tnk_blink_before_tp_tip")

	ui.smart_escape = g_safety:Switch("tnk_smart_escape", true, "\u{f70c}")
	ui.smart_escape:ToolTip("tnk_smart_escape_tip")
	local g_esc = ui.smart_escape:Gear("tnk_gear_escape")
	ui.esc_blink = g_esc:Switch("tnk_esc_blink", true, "\u{f0e7}")
	ui.esc_turret_jump = g_esc:Switch("tnk_esc_turret_jump", true, "\u{f135}")
	ui.esc_warp = g_esc:Switch("tnk_esc_warp", true, "\u{f1e2}")
	ui.esc_laser = g_esc:Switch("tnk_esc_laser", true, "\u{f06e}")
	ui.esc_items = g_esc:Switch("tnk_esc_items", true, "\u{f3ed}")
	ui.esc_vis_warn = g_esc:Switch("tnk_esc_vis_warn", true, "\u{f0f3}")
	ui.esc_invis_warn = g_esc:Switch("tnk_esc_invis_warn", true, "\u{f070}")
	ui.esc_invis_warn:ToolTip("tnk_esc_invis_warn_tip")
	ui.esc_farm_only = g_esc:Switch("tnk_esc_farm_only", true, "\u{f0e7}")
	ui.esc_farm_only:ToolTip("tnk_esc_farm_only_tip")
	ui.esc_seq = g_esc:Combo("tnk_esc_seq", { "tnk_esc_seq_smart", "tnk_esc_seq_blink" }, 0)
	ui.esc_seq:Icon("\u{f0cb}")
	ui.esc_seq:ToolTip("tnk_esc_seq_tip")
	ui.esc_dir_mode = g_esc:Combo("tnk_esc_dir_mode", { "tnk_esc_dir_cursor", "tnk_esc_dir_fountain", "tnk_esc_dir_tower" }, 0)
	ui.esc_dir_mode:Icon("\u{f14e}")
	ui.esc_dir_mode:ToolTip("tnk_esc_dir_mode_tip")
	ui.esc_rearm_turrets = g_esc:Switch("tnk_esc_rearm_turrets", true, "\u{f021}")
	ui.esc_rearm_turrets:ToolTip("tnk_esc_rearm_turrets_tip")
	ui.esc_glimmer_break = g_esc:Slider("tnk_esc_glimmer_break", 0.1, 1.0, 0.4, "%.1f s")
	ui.esc_glimmer_break:Icon("\u{f017}")
	ui.esc_glimmer_break:ToolTip("tnk_esc_glimmer_break_tip")

	ui.escape_key = g_safety:Bind("tnk_escape_key", Enum.ButtonCode.KEY_NONE, "\u{e1c1}")
	ui.escape_key:ToolTip("tnk_escape_key_tip")
	ui.escape_key:Properties(L("tnk_bind_escape_name"))

	ui.caution_level = g_safety:Combo("tnk_caution_level", { "tnk_caut_greedy", "tnk_caut_balanced", "tnk_caut_safe" }, 1)
	ui.caution_level:Icon("\u{f3ed}")
	ui.caution_level:ToolTip("tnk_caution_level_tip")

	ui.enemy_mem_sec = g_safety:Slider("tnk_enemy_mem_sec", 10, 45, 28, "%d s")
	ui.enemy_mem_sec:Icon("\u{f017}")
	ui.enemy_mem_sec:ToolTip("tnk_enemy_mem_sec_tip")

	ui.danger_radius = g_safety:Slider("tnk_danger_radius", 900, 2400, 1450, "%d")
	ui.danger_radius:Icon("\u{f1ce}")
	ui.danger_radius:ToolTip("tnk_danger_radius_tip")

	ui.ward_detect = g_safety:Switch("tnk_ward_detect", true, "\u{f06e}")
	ui.ward_detect:ToolTip("tnk_ward_detect_tip")

	ui.hud_status = g_visuals:Switch("tnk_hud_status", true, "\u{f05a}")
	ui.hud_status:ToolTip("tnk_hud_status_tip")
	local g_hud_extra = ui.hud_status:Gear("tnk_gear_hud_extra")
	ui.hide_under_menu = g_hud_extra:Switch("tnk_hide_under_menu", true, "\u{f070}")
	ui.hide_under_menu:ToolTip("tnk_hide_under_menu_tip")
	ui.hud_ctrl_drag = g_hud_extra:Switch("tnk_hud_ctrl_drag", true, "\u{f256}")
	ui.hud_ctrl_drag:ToolTip("tnk_hud_ctrl_drag_tip")
	ui.hud_edge_dock = g_hud_extra:Switch("tnk_hud_edge_dock", true, "\u{f066}")
	ui.hud_edge_dock:ToolTip("tnk_hud_edge_dock_tip")
	ui.hud_map = g_visuals:Switch("tnk_hud_map", false, "\u{f279}")
	ui.hud_map:ToolTip("tnk_hud_map_tip")
	local g_map_vis = ui.hud_map:Gear("tnk_gear_map_vis")
	ui.map_visual_style = g_map_vis:Combo("tnk_map_visual_style", { "tnk_map_st_neon", "tnk_map_st_accent", "tnk_map_st_classic" }, 0)
	ui.map_visual_style:Icon("\u{f53f}")
	ui.map_visual_style:ToolTip("tnk_map_visual_style_tip")
	ui.map_show_tooltips = g_map_vis:Switch("tnk_map_show_tooltips", true, "\u{f05a}")
	ui.map_show_tooltips:ToolTip("tnk_map_show_tooltips_tip")
	ui.map_show_towers = g_map_vis:Switch("tnk_map_show_towers", true, "\u{f279}")
	ui.map_show_towers:ToolTip("tnk_map_show_towers_tip")
	ui.map_key = g_visuals:Bind("tnk_map_key", Enum.ButtonCode.KEY_NONE, "\u{e1c1}")
	ui.map_key:ToolTip("tnk_map_key_tip")
	ui.map_key:Properties(L("tnk_bind_map_name"))
	ui.hud_gpm = g_visuals:Switch("tnk_hud_gpm", true, "\u{f201}")
	ui.hud_gpm:ToolTip("tnk_hud_gpm_tip")
	local g_gpm = ui.hud_gpm:Gear("tnk_gear_gpm")
	ui.gpm_mode = g_gpm:Combo("tnk_gpm_mode", { "tnk_gpm_m_both", "tnk_gpm_m_pill", "tnk_gpm_m_card" }, 0)
	ui.gpm_mode:Icon("\u{f2d0}")
	ui.gpm_mode:ToolTip("tnk_gpm_mode_tip")
	ui.gpm_source = g_gpm:Combo("tnk_gpm_source", { "tnk_gpm_src_sess", "tnk_gpm_src_match" }, 0)
	ui.gpm_source:Icon("\u{f017}")
	ui.gpm_source:ToolTip("tnk_gpm_source_tip")
	ui.gpm_show_cs = g_gpm:Switch("tnk_gpm_show_cs", true, "\u{f05b}")
	ui.gpm_show_xpm = g_gpm:Switch("tnk_gpm_show_xpm", true, "\u{f0e7}")
	ui.gpm_show_stacks = g_gpm:Switch("tnk_gpm_show_stacks", true, "\u{f5fd}")
	ui.gpm_reset = g_gpm:Button("tnk_gpm_reset", function() end)
	ui.gpm_reset:Icon("\u{f021}")
	ui.gpm_reset:ToolTip("tnk_gpm_reset_tip")

	ui.world_visuals = g_visuals:Switch("tnk_world_visuals", true, "\u{f06e}")
	ui.world_visuals:ToolTip("tnk_world_visuals_tip")
	local g_wvis = ui.world_visuals:Gear("tnk_gear_world_vis")
	ui.vis_route = g_wvis:Switch("tnk_vis_route", true, "\u{f4d7}")
	ui.vis_march_box = g_wvis:Switch("tnk_vis_march_box", true, "\u{f0c8}")
	ui.vis_badge = g_wvis:Switch("tnk_vis_badge", true, "\u{f02b}")
	ui.vis_enemy_rings = g_wvis:Switch("tnk_vis_enemy_rings", false, "\u{f1ce}")
	ui.vis_escape_line = g_wvis:Switch("tnk_vis_escape_line", true, "\u{f70c}")
	ui.farm_assist = g_visuals:Switch("tnk_farm_assist", true, "\u{f0eb}")
	ui.farm_assist:ToolTip("tnk_farm_assist_tip")
	local g_assist = ui.farm_assist:Gear("tnk_gear_assist")
	ui.farm_assist_click = g_assist:Switch("tnk_farm_assist_click", true, "\u{f245}")
	ui.farm_assist_click:ToolTip("tnk_farm_assist_click_tip")
	ui.farm_assist_hint = g_assist:Switch("tnk_farm_assist_hint", true, "\u{f14e}")
	ui.farm_assist_hint:ToolTip("tnk_farm_assist_hint_tip")
	ui.ui_style = g_visuals:Combo("tnk_ui_style", { "tnk_style_minimal", "tnk_style_classic", "tnk_style_glow", "tnk_style_arcane" }, 1)
	ui.ui_style:Icon("\u{f53f}")
	ui.ui_style:ToolTip("tnk_ui_style_tip")
	ui.hud_toasts = g_visuals:Switch("tnk_hud_toasts", true, "\u{f0f3}")
	ui.hud_toasts:ToolTip("tnk_hud_toasts_tip")

	local g_dodge = p_dodge:Create("tnk_group_dodge", Enum.GroupSide.Left)
	local g_drules = p_dodge:Create("tnk_group_dodge_rules", Enum.GroupSide.Right)

	ui.dodge_enable = g_dodge:Switch("tnk_dodge_enable", true, "\u{f00c}")
	ui.dodge_enable:ToolTip("tnk_dodge_enable_tip")
	ui.dodge_panel_key = g_dodge:Bind("tnk_dodge_panel_key", Enum.ButtonCode.KEY_NONE, "\u{e1c1}")
	ui.dodge_panel_key:ToolTip("tnk_dodge_panel_key_tip")
	ui.dodge_panel_key:Properties(L("tnk_bind_dodge_name"))
	ui.dodge_panel_open = g_dodge:Switch("tnk_dodge_panel_open", false, "\u{f0ca}")
	ui.dodge_panel_open:ToolTip("tnk_dodge_panel_open_tip")
	ui.dodge_invis_safe = g_dodge:Switch("tnk_dodge_invis_safe", true, "\u{f070}")
	ui.dodge_invis_safe:ToolTip("tnk_dodge_invis_safe_tip")
	ui.dodge_preserve_tp = g_dodge:Switch("tnk_dodge_preserve_tp", true, "\u{f023}")
	ui.dodge_preserve_tp:ToolTip("tnk_dodge_preserve_tp_tip")
	ui.dodge_safe_dir = g_dodge:Switch("tnk_dodge_safe_dir", true, "\u{f124}")
	ui.dodge_safe_dir:ToolTip("tnk_dodge_safe_dir_tip")

	ui.dodge_blinks = g_drules:Switch("tnk_dodge_blinks", true, "\u{f0e7}")
	ui.dodge_blinks:ToolTip("tnk_dodge_blinks_tip")
	ui.dodge_ults = g_drules:Switch("tnk_dodge_ults", true, "\u{f06a}")
	ui.dodge_ults:ToolTip("tnk_dodge_ults_tip")
	ui.dodge_stuns = g_drules:Switch("tnk_dodge_stuns", true, "\u{f05b}")
	ui.dodge_stuns:ToolTip("tnk_dodge_stuns_tip")
	ui.dodge_charges = g_drules:Switch("tnk_dodge_charges", true, "\u{f70c}")
	ui.dodge_charges:ToolTip("tnk_dodge_charges_tip")
	ui.dodge_melee = g_drules:Switch("tnk_dodge_melee", true, "\u{f135}")
	ui.dodge_melee:ToolTip("tnk_dodge_melee_tip")
	local g_dmelee = ui.dodge_melee:Gear("tnk_gear_dodge_melee")
	ui.dodge_melee_min = g_dmelee:Slider("tnk_dodge_melee_min", 0, 60, 8, "%d min")
	ui.dodge_melee_min:Icon("\u{f017}")
	ui.dodge_melee_min:ToolTip("tnk_dodge_melee_min_tip")

	local g_cmb_main = p_main:Create("tnk_group_combat", Enum.GroupSide.Left)
	local g_cmb_hud = p_main:Create("tnk_group_combat_hud", Enum.GroupSide.Left)
	local g_cmb_items = p_main:Create("tnk_group_combat_items", Enum.GroupSide.Right)
	local g_cmb_help = p_main:Create("tnk_group_combat_helpers", Enum.GroupSide.Right)

	ui.combat_enable = g_cmb_main:Switch("tnk_combat_enable", true, "\u{f00c}")
	ui.combat_enable:ToolTip("tnk_combat_enable_tip")
	ui.combat_key = g_cmb_main:Bind("tnk_combat_key", Enum.ButtonCode.KEY_NONE, "\u{e1c1}")
	ui.combat_key:ToolTip("tnk_combat_key_tip")
	ui.combat_key:Properties(L("tnk_bind_combat_name"))
	ui.march_spam_key = g_cmb_main:Bind("tnk_march_spam_key", Enum.ButtonCode.KEY_NONE, "\u{e1c1}")
	ui.march_spam_key:ToolTip("tnk_march_spam_key_tip")
	ui.march_spam_key:Properties(L("tnk_bind_mspam_name"))
	local g_mspam = ui.march_spam_key:Gear("tnk_gear_mspam")
	ui.mspam_glimmer = g_mspam:Switch("tnk_mspam_glimmer", true, "\u{f070}")
	ui.mspam_glimmer:ToolTip("tnk_mspam_glimmer_tip")
	ui.mspam_blink = g_mspam:Switch("tnk_mspam_blink", false, "\u{f0e7}")
	ui.mspam_blink:ToolTip("tnk_mspam_blink_tip")
	ui.mspam_bottle = g_mspam:Switch("tnk_mspam_bottle", true, "\u{f0c3}")
	ui.mspam_bottle:ToolTip("tnk_mspam_bottle_tip")
	ui.combat_slot = g_cmb_main:Combo("tnk_combat_slot", {
		"tnk_slot_1", "tnk_slot_2", "tnk_slot_3", "tnk_slot_4",
		"tnk_slot_5", "tnk_slot_6", "tnk_slot_7",
	}, 0)
	ui.combat_slot:Icon("\u{f0e7}")
	ui.combat_slot:ToolTip("tnk_combat_slot_tip")
	ui.combat_slot_next = g_cmb_main:Bind("tnk_combat_slot_next", Enum.ButtonCode.KEY_NONE, "\u{e1c1}")
	ui.combat_slot_next:ToolTip("tnk_combat_slot_next_tip")
	ui.combat_slot_next:Properties(L("tnk_bind_slot_next"))
	ui.combat_slot_prev = g_cmb_main:Bind("tnk_combat_slot_prev", Enum.ButtonCode.KEY_NONE, "\u{e1c1}")
	ui.combat_slot_prev:ToolTip("tnk_combat_slot_prev_tip")
	ui.combat_slot_prev:Properties(L("tnk_bind_slot_prev"))
	ui.combat_target_mode = g_cmb_main:Combo("tnk_combat_target_mode", { "tnk_ctm_cursor", "tnk_ctm_lowhp", "tnk_ctm_threat" }, 0)
	ui.combat_target_mode:Icon("\u{f05b}")
	ui.combat_target_mode:ToolTip("tnk_combat_target_mode_tip")
	ui.combat_target_lock = g_cmb_main:Switch("tnk_combat_target_lock", true, "\u{f023}")
	ui.combat_target_lock:ToolTip("tnk_combat_target_lock_tip")
	ui.combat_target_radius = g_cmb_main:Slider("tnk_combat_target_radius", 400, 1800, 950, "%d")
	ui.combat_target_radius:Icon("\u{f1ce}")
	ui.combat_target_radius:ToolTip("tnk_combat_target_radius_tip")
	ui.combat_hitrun = g_cmb_main:Switch("tnk_combat_hitrun", true, "\u{f70c}")
	ui.combat_hitrun:ToolTip("tnk_combat_hitrun_tip")
	local g_hr = ui.combat_hitrun:Gear("tnk_gear_hitrun")
	ui.combat_keep_dist = g_hr:Slider("tnk_combat_keep_dist", 0, 100, 68, "%d%%")
	ui.combat_keep_dist:Icon("\u{f337}")
	ui.combat_keep_dist:ToolTip("tnk_combat_keep_dist_tip")
	ui.combat_move_cursor = g_hr:Switch("tnk_combat_move_cursor", true, "\u{f245}")
	ui.combat_move_cursor:ToolTip("tnk_combat_move_cursor_tip")
	ui.combat_move_cursor_fight = g_cmb_main:Switch("tnk_combat_move_cursor_fight", false, "\u{f245}")
	ui.combat_move_cursor_fight:ToolTip("tnk_combat_move_cursor_fight_tip")
	ui.combat_blink_mode = g_cmb_main:Combo("tnk_combat_blink_mode", { "tnk_cblk_smart", "tnk_cblk_cursor", "tnk_cblk_off" }, 0)
	ui.combat_blink_mode:Image("panorama/images/items/blink_png.vtex_c")
	ui.combat_blink_mode:ToolTip("tnk_combat_blink_mode_tip")
	ui.combat_blink_cursor = g_cmb_main:Switch("tnk_combat_blink_cursor", false, "\u{f0e7}")
	ui.combat_blink_cursor:Image("panorama/images/items/blink_png.vtex_c")
	ui.combat_blink_cursor:ToolTip("tnk_combat_blink_cursor_tip")
	local g_cblk = ui.combat_blink_mode:Gear("tnk_gear_cblink")
	ui.combat_blink_safe_dist = g_cblk:Slider("tnk_combat_blink_safe_dist", 250, 900, 520, "%d")
	ui.combat_blink_safe_dist:Icon("\u{f337}")
	ui.combat_blink_safe_dist:ToolTip("tnk_combat_blink_safe_dist_tip")
	ui.combat_blink_trees = g_cblk:Switch("tnk_combat_blink_trees", false, "\u{f1bb}")
	ui.combat_blink_trees:ToolTip("tnk_combat_blink_trees_tip")
	ui.combat_art_ratio = g_cmb_main:Slider("tnk_combat_art_ratio", 40, 100, 75, "%d%%")
	ui.combat_art_ratio:Icon("\u{f140}")
	ui.combat_art_ratio:ToolTip("tnk_combat_art_ratio_tip")
	ui.combat_march_policy = g_cmb_main:Combo("tnk_combat_march_policy", { "tnk_cmarch_auto", "tnk_cmarch_always", "tnk_cmarch_rearm2", "tnk_cmarch_off" }, 0)
	ui.combat_march_policy:Icon("\u{f188}")
	ui.combat_march_policy:ToolTip("tnk_combat_march_policy_tip")

	ui.combat_bar_show = g_cmb_hud:Switch("tnk_combat_bar_show", true, "\u{f009}")
	ui.combat_bar_show:ToolTip("tnk_combat_bar_show_tip")
	local g_cbar = ui.combat_bar_show:Gear("tnk_gear_cbar")
	ui.combat_bar_wheel = g_cbar:Switch("tnk_combat_bar_wheel", true, "\u{f8cc}")
	ui.combat_bar_wheel:ToolTip("tnk_combat_bar_wheel_tip")
	ui.combat_bar_tips = g_cbar:Switch("tnk_combat_bar_tips", true, "\u{f05a}")
	ui.combat_bar_tips:ToolTip("tnk_combat_bar_tips_tip")
	ui.combat_bar_style = g_cbar:Combo("tnk_combat_bar_style", { "tnk_cbar_cards", "tnk_cbar_pill", "tnk_cbar_mini" }, 0)
	ui.combat_bar_style:Icon("\u{f53f}")
	ui.combat_bar_style:ToolTip("tnk_combat_bar_style_tip")
	ui.combat_show_custom = g_cbar:Switch("tnk_combat_show_custom", false, "\u{f0ad}")
	ui.combat_show_custom:ToolTip("tnk_combat_show_custom_tip")
	ui.inv_item_badges = g_cmb_hud:Switch("tnk_inv_item_badges", true, "\u{f290}")
	ui.inv_item_badges:ToolTip("tnk_inv_item_badges_tip")
	local g_invb = ui.inv_item_badges:Gear("tnk_gear_inv_badges")
	ui.inv_ctrl_toggle = g_invb:Switch("tnk_inv_ctrl_toggle", false, "\u{f11c}")
	ui.inv_ctrl_toggle:ToolTip("tnk_inv_ctrl_toggle_tip")
	ui.combat_builder_open = g_cmb_hud:Switch("tnk_combat_builder_open", false, "\u{f0ad}")
	ui.combat_builder_open:ToolTip("tnk_combat_builder_open_tip")
	ui.combat_world_vis = g_cmb_hud:Switch("tnk_combat_world_vis", true, "\u{f06e}")
	ui.combat_world_vis:ToolTip("tnk_combat_world_vis_tip")

	ui.combat_linken_pop = g_cmb_items:MultiSelect("tnk_combat_linken_items", {
		{ "tnk_lnk_force", "panorama/images/items/force_staff_png.vtex_c", true },
		{ "tnk_lnk_atos", "panorama/images/items/rod_of_atos_png.vtex_c", true },
		{ "tnk_lnk_eul", "panorama/images/items/cyclone_png.vtex_c", true },
		{ "tnk_lnk_nullifier", "panorama/images/items/nullifier_png.vtex_c", true },
		{ "tnk_lnk_warp", "panorama/images/spellicons/tinker_warp_grenade_png.vtex_c", true },
		{ "tnk_lnk_eblade", "panorama/images/items/ethereal_blade_png.vtex_c", true },
		{ "tnk_lnk_orchid", "panorama/images/items/orchid_png.vtex_c", true },
		{ "tnk_lnk_laser", "panorama/images/spellicons/tinker_laser_png.vtex_c", true },
		{ "tnk_lnk_dagon", "panorama/images/items/dagon_5_png.vtex_c", false },
		{ "tnk_lnk_hex", "panorama/images/items/sheepstick_png.vtex_c", false },
	}, false)
	ui.combat_linken_pop:Image("panorama/images/items/sphere_png.vtex_c")
	ui.combat_linken_pop:DragAllowed(true)
	ui.combat_linken_pop:ToolTip("tnk_combat_linken_pop_tip")
	ui.combat_respect_bkb = g_cmb_items:Switch("tnk_combat_respect_bkb", true, "\u{f3ed}")
	ui.combat_respect_bkb:ToolTip("tnk_combat_respect_bkb_tip")
	ui.combat_respect_lotus = g_cmb_items:Switch("tnk_combat_respect_lotus", true, "\u{f079}")
	ui.combat_respect_lotus:ToolTip("tnk_combat_respect_lotus_tip")
	ui.combat_respect_bm = g_cmb_items:Switch("tnk_combat_respect_bm", true, "\u{f06a}")
	ui.combat_respect_bm:ToolTip("tnk_combat_respect_bm_tip")
	ui.cmb_use_items = g_cmb_items:MultiSelect("tnk_combat_items_list", {
		{ "tnk_ci_bkb", "panorama/images/items/black_king_bar_png.vtex_c", false },
		{ "tnk_ci_sustain", "panorama/images/items/bloodstone_png.vtex_c", true },
		{ "tnk_ci_hex", "panorama/images/items/sheepstick_png.vtex_c", true },
		{ "tnk_ci_orchid", "panorama/images/items/orchid_png.vtex_c", true },
		{ "tnk_ci_atos", "panorama/images/items/rod_of_atos_png.vtex_c", true },
		{ "tnk_ci_nullifier", "panorama/images/items/nullifier_png.vtex_c", true },
		{ "tnk_ci_eblade", "panorama/images/items/ethereal_blade_png.vtex_c", true },
		{ "tnk_ci_dagon", "panorama/images/items/dagon_5_png.vtex_c", true },
		{ "tnk_ci_shiva", "panorama/images/items/shivas_guard_png.vtex_c", true },
		{ "tnk_ci_caduceus", "panorama/images/items/caduceus_png.vtex_c", true },
		{ "tnk_ci_force", "panorama/images/items/force_staff_png.vtex_c", true },
		{ "tnk_ci_eul", "panorama/images/items/wind_waker_png.vtex_c", true },
		{ "tnk_ci_neutrals", "panorama/images/items/rippers_lash_png.vtex_c", true },
		{ "tnk_ci_starforge", "panorama/images/items/starforge_png.vtex_c", true },
	}, false)
	ui.cmb_use_items:Icon("\u{e196}")
	ui.cmb_use_items:DragAllowed(true)
	ui.cmb_use_items:ToolTip("tnk_cmb_use_items_tip")
	ui.cmb_turret_mode = g_cmb_items:Combo("tnk_cmb_turret_mode", { "tnk_ctur_style", "tnk_ctur_both", "tnk_ctur_off", "tnk_ctur_kite" }, 0)
	ui.cmb_turret_mode:Icon("\u{f135}")
	ui.cmb_turret_mode:ToolTip("tnk_cmb_turret_mode_tip")
	ui.combat_glimmer_rearm = g_cmb_items:Switch("tnk_combat_glimmer_rearm", true, "\u{f070}")
	ui.combat_glimmer_rearm:ToolTip("tnk_combat_glimmer_rearm_tip")
	ui.combat_turret_pull = g_cmb_items:Switch("tnk_combat_turret_pull", true, "\u{f060}")
	ui.combat_turret_pull:ToolTip("tnk_combat_turret_pull_tip")
	ui.combat_warp_no_cc = g_cmb_items:Switch("tnk_combat_warp_no_cc", true, "\u{f023}")
	ui.combat_warp_no_cc:ToolTip("tnk_combat_warp_no_cc_tip")

	ui.blind_enable = g_cmb_help:Switch("tnk_blind_enable", true, "\u{f070}")
	ui.blind_enable:ToolTip("tnk_blind_enable_tip")
	local g_bld = ui.blind_enable:Gear("tnk_gear_blind")
	ui.blind_self = g_bld:Switch("tnk_blind_self", true, "\u{f007}")
	ui.blind_allies = g_bld:Switch("tnk_blind_allies", true, "\u{f0c0}")
	ui.blind_ally_hp = g_bld:Slider("tnk_blind_ally_hp", 20, 90, 65, "%d%%")
	ui.blind_ally_hp:Icon("\u{f004}")
	ui.blind_ally_hp:ToolTip("tnk_blind_ally_hp_tip")

	ui.antifail_rearm = g_cmb_help:Switch("tnk_antifail_rearm", true, "\u{f023}")
	ui.antifail_rearm:ToolTip("tnk_antifail_rearm_tip")
	local g_af = ui.antifail_rearm:Gear("tnk_gear_antifail")
	ui.antifail_tp = g_af:Switch("tnk_antifail_tp", true, "\u{f135}")
	ui.antifail_tp:ToolTip("tnk_antifail_tp_tip")
	ui.antifail_queue = g_af:Switch("tnk_antifail_queue", true, "\u{f051}")
	ui.antifail_queue:ToolTip("tnk_antifail_queue_tip")
	ui.antifail_stop_mode = g_af:Combo("tnk_antifail_stop_mode", { "tnk_af_stop_dbl", "tnk_af_stop_single", "tnk_af_stop_block" }, 0)
	ui.antifail_stop_mode:Icon("\u{f256}")
	ui.antifail_stop_mode:ToolTip("tnk_antifail_stop_mode_tip")
	ui.ks_hint_lbl = g_cmb_help:Label("tnk_ks_hint", "\u{f05a}")
	ui.ks_hint_lbl:ToolTip("tnk_ks_hint_tip")
	ui.ks_hint_lbl:Visible(false)

	local g_upd = p_main:Create("tnk_group_update", Enum.GroupSide.Right)
	ui.upd_mode = g_upd:Combo("tnk_upd_mode", { "tnk_upd_m_ask", "tnk_upd_m_auto", "tnk_upd_m_off" }, 0)
	ui.upd_mode:Icon("\u{f021}")
	ui.upd_mode:ToolTip("tnk_upd_mode_tip")
	ui.upd_status = g_upd:Label("tnk_upd_status_lbl", "\u{f05a}")
	ui.upd_check = g_upd:Button("tnk_upd_check", function() end)
	ui.upd_check:Icon("\u{f019}")
	ui.upd_check:ToolTip("tnk_upd_check_tip")
	ui.upd_changelog = g_upd:Button("tnk_upd_changelog", function() end)
	ui.upd_changelog:Icon("\u{f15c}")
	ui.upd_changelog:ToolTip("tnk_upd_changelog_tip")
	ui.upd_reload = g_upd:Button("tnk_upd_reload", function() end)
	ui.upd_reload:Icon("\u{f2f1}")
	ui.upd_reload:ToolTip("tnk_upd_reload_tip")
	ui.upd_reload:Visible(false)

	local p_cfg = tab:Create("Configs")
	local g_cfg_main = p_cfg:Create("tnk_group_cfg", Enum.GroupSide.Left)
	local g_cfg_share = p_cfg:Create("tnk_group_cfg_share", Enum.GroupSide.Right)

	ui.cfg_preset = g_cfg_main:Combo("tnk_cfg_preset", { "tnk_cfg_std" }, 0)
	ui.cfg_preset:Icon("\u{f07c}")
	ui.cfg_preset:ToolTip("tnk_cfg_preset_tip")
	ui.cfg_load = g_cfg_main:Button("tnk_cfg_load", function() end)
	ui.cfg_load:Icon("\u{f07c}")
	ui.cfg_name = g_cfg_main:Input("tnk_cfg_name", "", "\u{f040}")
	ui.cfg_name:ToolTip("tnk_cfg_name_tip")
	ui.cfg_save = g_cfg_main:Button("tnk_cfg_save", function() end)
	ui.cfg_save:Icon("\u{f0c7}")
	ui.cfg_rename = g_cfg_main:Button("tnk_cfg_rename", function() end)
	ui.cfg_rename:Icon("\u{f304}")
	ui.cfg_delete = g_cfg_main:Button("tnk_cfg_delete", function() end)
	ui.cfg_delete:Icon("\u{f2ed}")
	ui.cfg_reset_std = g_cfg_main:Button("tnk_cfg_reset_std", function() end)
	ui.cfg_reset_std:Icon("\u{f021}")

	ui.cfg_code = g_cfg_share:Input("tnk_cfg_code", "", "\u{f121}")
	ui.cfg_code:ToolTip("tnk_cfg_code_tip")
	ui.cfg_export = g_cfg_share:Button("tnk_cfg_export", function() end)
	ui.cfg_export:Icon("\u{f0c5}")
	ui.cfg_import = g_cfg_share:Button("tnk_cfg_import", function() end)
	ui.cfg_import:Icon("\u{f090}")
	ui.cfg_status = g_cfg_share:Label("tnk_cfg_status", "\u{f05a}")
	ui.cfg_presets_backup = g_cfg_share:Input("tnk_cfg_backup", "")
	ui.cfg_presets_backup:Visible(false)
end

local state = {
	upd = {
		st = "idle",
		latest = nil,
		err = nil,
		start_clock = os.clock(),
		busy_since = 0,
		next_tick = 0,
		last_tick = 0,
		first = true,
		reload_at = nil,
		pending_reload = false,
		force_reload = false,
		notified = nil,
		auto_shown = nil,
		last_lang = nil,
		last_mode = nil,
		checked_latest = false,
		dup_warn = nil,
		dup_reload_at = nil,
		layout_cache = nil,
		card_open = false,
		card_mode = "whatsnew",
		card_opened_at = 0,
		card_rect = nil,
		btns = {},
		mouse_down = false,
		remote_notes = nil,
		post_checked = false,
		scroll = 0,
		max_scroll = 0,
		req_id = 0,
	},
	is_hero_active = false,
	binds_hero_sig = nil,
	last_sim_tick = nil,
	last_sim_now = nil,
	last_game_time = nil,
	last_user_input_at = -999,
	ext_cast_yield_until = 0,
	ext_move_yield_until = 0,
	ext_disable_tgt = nil,
	ext_disable_until = 0,
	ext_save_until = 0,
	last_no_target_at = 0,
	last_no_target_ab = nil,
	rearm_pending = nil,
	chan_queue = nil,
	af_stop_at = 0,
	mspam = {
		active = false,
		next_order_at = 0,
		last_blink_at = -999,
	},
	farm_active = false,
	farm = {
		fsm = "IDLE",
		camps = {},
		pairs = {},
		camp_by_id = {},
		camp_disabled = {},
		lane_disabled = { [1] = false, [2] = false, [3] = false },
		prefs_loaded = false,
		camps_init = false,
		cleared = {},
		camp_seen = {},
		active_marches = {},
		target = nil,
		target_set_at = 0,
		camp_dying_until = {},
		stack_phase = nil,
		stack_hit_at = 0,
		stack_creep = nil,
		stack_creep_origin = nil,
		keen_bad_anchors = {},
		keen_try = nil,
		farm_last_action_at = 0,
		last_neutral_dmg_at = -999,
		prev_hp_bg = nil,
		prev_hp_bg_at = 0,
		cast_dir_idx = 0,
		pair_seen_c1 = false,
		pair_seen_c2 = false,
		stack_proj_launched = false,
		kite_until = 0,
		kite_pos = nil,
		last_move_pos = nil,
		last_move_at = 0,
		finishing_aa = false,
		aa_target = nil,
		aa_last_pos = nil,
		aa_since = 0,
		committed_q1 = 0,
		committed_q2 = 0,
		lane_stand_locked = false,
		next_decide_at = 0,
		next_order_at = 0,
		cast_lock_until = 0,
		manual_pause_until = 0,
		lane_suppress = { [1] = 0, [2] = 0, [3] = 0 },
		tp_started_at = 0,
		arrived_at = 0,
		last_hp = nil,
		last_hp_at = 0,
		last_hero_dmg_at = -999,
		start_gold = nil,
		start_time = nil,
		gpm = 0,
		cs_min = 0,
		xpm = 0,
		disp_gold = 0,
		disp_lh = 0,
		disp_stacks = 0,
		disp_sec = 0,
		gpm_reset_req = false,
		sess_init = false,
		sess_active_sec = 0,
		sess_last_tick = nil,
		sess_earned0 = 0,
		sess_farm0 = 0,
		sess_prev_earned = 0,
		sess_prev_farm = 0,
		sess_clean_gold = 0,
		sess_lh0 = 0,
		sess_xp0 = 0,
		sess_stacks0 = 0,
		dbg_stat_at = -999,
		was_disabled = false,
		tp_kite_since = 0,
		camp_kite_cd = 0,
		dbg_buf = {},
		my_team = nil,
		fountain_pos = nil,
		enemy_fountain_pos = nil,
		towers_cache = {},
		outposts_cache = {},
		towers_at = -999,
		status_text = "",
		target_badge = "",
		lane_waves = {},
		pair_cast_idx = 0,
		pair_casts_done = 0,
		neutrals_exist = false,
		neutrals_chk_at = -999,
		last_dbg_msg = "",
		last_dbg_at = 0,
		halt_restore_at = nil,
		halt_set_at = 0,
		halt_saved = nil,
		ch_pending = nil,
		last_bottle_at = -999,
		retreating_home = false,
		path_cache = {},
		path_cache_n = 0,
		was_dead = false,
		casts_done = 0,
		plan_casts = 0,
		lane_scan_at = -999,
		lane_scan_cache = {},
		unseen_peek_since = 0,
		last_cleared_kind = nil,
		last_cleared_lane = 0,
		last_cleared_at = -999,
		prewave_until = 0,
		prewave_done = false,
		prewave_pos = nil,
		prewave_casts = 0,
		camp_empty_since = {},
		committed_q = 0,
		waited_respawn_min = -1,
		waited_respawn_at = 0,
		pre_spawn_cast_min = -1,
		plan_locked = false,
		ally_t1_count = 3,
		ally_t2_count = 3,
		enemy_t1_count = 3,
		ally_t1_lane = { true, true, true },
		ally_t2_lane = { true, true, true },
		last_rearm_at = -999,
		last_lane_bucket = { [1] = -1, [2] = -1, [3] = -1 },
		last_neut_at = -999,
		wisdom_cache = {},
		wisdom_at = -999,
		wisdom_claimed = {},
		wisdom_arrived_at = 0,
		tp_pre_reposition_at = -999,
		tp_dest_pos = nil,
		tp_dest_key = nil,
		tp_is_home = false,
		tp_auto_active = false,
		last_minute_reset = -1,
	},
	escape = {
		active = false,
		manual = false,
		phase = "IDLE",
		phase_time = 0,
		rearm_cast_at = 0,
		rearm_ch_started = false,
		turrets_cast_at = 0,
		status_text = "",
		last_toast_at = -999,
	},
	dodge = {
		off = {},
		off_loaded = false,
		last_cast_at = -999,
		last_key = "",
		last_key_at = -999,
		last_toast_at = -999,
		active_moves = {},
		phase_seen = {},
		melee_seen = {},
		enemy_abs = {},
		abs_at = -999,
		techies_flight = {},
		panel_pos = { x = 420, y = 140 },
		panel_rect = nil,
		panel_btns = {},
		panel_hits = {},
		panel_scroll = 0,
	},
	toasts = {},
	threat = {
		enemies = {},
		tp_alerts = {},
		suspected_wards = {},
		vis_mystery_since = 0,
		visible_alive = 0,
		total_alive = 0,
		map_state = "FREE",
		danger_now = false,
		escape_until = 0,
		escape_reason = "",
		closest_enemy = nil,
		closest_dist = 99999,
		_fog_idx = {},
		_invis_pt_idx = {},
		invis_casts = {},
		missing_invis_count = 0,
		invis_alert_until = 0,
		global_reveal_until = 0,
		global_dmg_until = 0,
		vbe_prev_vis = false,
		vbe_last_clear_pos = nil,
		vbe_last_clear_at = 0,
		vbe_unexp_since = 0,
	},
	assist = {
		active = false,
		pair = nil,
		stand_pos = nil,
		use_safe_stand = false,
		casts_done = 0,
		casts_want = 0,
		cast_idx = 0,
		next_order_at = 0,
		arrived_at = 0,
		hits = {},
		press = nil,
		best_hint = nil,
		best_hint_at = -999,
	},
	ks_hint_at = -999,
	ks_hint_w = nil,
	hud = {
		loaded = false,
		status_pos = { x = 20, y = 120 },
		status_right = false,
		status_folded = false,
		status_press = nil,
		map_pos = { x = 240, y = 95 },
		gpm_pos = { x = 320, y = 52 },
		drag_target = nil,
		drag_ox = 0,
		drag_oy = 0,
		map_btns = {},
		status_btns = {},
		gpm_btns = {},
		status_rect = nil,
		map_rect = nil,
		gpm_rect = nil,
		hover_camp = nil,
		hover_pair = nil,
		map_press = nil,
		map_paths = nil,
		map_img = nil,
		map_img_tried = false,
		mouse_down = false,
		combat_pos = { x = 440, y = 26 },
		combat_rect = nil,
		combat_btns = {},
		combat_hover_slot = nil,
		builder_pos = { x = 360, y = 160 },
		builder_rect = nil,
		builder_btns = {},
	},
	combat = {
		active = false,
		slot = 1,
		resolved_style = "dynamic",
		dyn_sub = "burst",
		target = nil,
		target_set_at = 0,
		tgt_prev_ent = nil,
		tgt_prev_x = 0,
		tgt_prev_y = 0,
		tgt_prev_t = 0,
		tgt_vel_x = 0,
		tgt_vel_y = 0,
		tgt_vel_spd = 0,
		last_cast_at = -999,
		last_blink_at = -999,
		next_order_at = 0,
		next_move_at = 0,
		last_attack_at = -999,
		last_blind_at = -999,
		last_linken_at = -999,
		last_linken_tgt = nil,
		eblade_flight_until = 0,
		eblade_tgt = nil,
		starforge_until = 0,
		last_toast_at = -999,
		monkey_side = 1,
		danger_zones = {},
		danger_traps = {},
		danger_zones_at = -999,
		art_last_pos = nil,
		custom_slots = {},
		custom_loaded = false,
		builder_slot = 5,
		custom_step = 1,
		custom_step_at = 0,
		status_text = "",
	},
	cfg = {
		loaded = false,
		presets = {},
		std_snap = nil,
	},
}

local R = {
	font_b = nil,
	font_n = nil,
	font_fa = nil,
	imgs = {},
	tsz_cache = {},
	tsz_count = 0,
	ring_cos = nil,
	ring_sin = nil,
	panel_theme = nil,
	panel_theme_at = 0,
	panel_blur = nil,
	panel_blur_strength = 0,
	panel_time = 0,
	inv_rects = {},
	inv_panels = {},
	inv_rects_at = -999,
	inv_rects_w = 0,
	inv_badge_cache = nil,
	inv_badge_cache_at = -999,
	inv_hits = {},
	lower_hud_panel = nil,
}

local function refresh_disabled()
	local on = ui.enable:Get()
	local fin_on = on and ui.use_finishers:Get()
	local bot_on = on and ui.auto_bottle:Get()
	local esc_on = on and ui.smart_escape:Get()
	local blk_on = on and ui.blink_travel:Get()
	local pm_on = on and ui.pause_manual:Get()
	local strict_on = on and ui.farm_strict_lock:Get()
	local ddg_on = ui.dodge_enable:Get()
	local ddg_m = ddg_on and ui.dodge_melee:Get()

	local pw_on = on and ui.precast_wave:Get()
	local sl_on = on and ui.side_lanes_auto:Get()
	local alp_on = on and (ui.ally_lane_policy:Get() ~= 0)
	local td_on = on and ui.tower_defend:Get()
	local wv_on = on and ui.world_visuals:Get()
	local fa_on = on and ui.farm_assist:Get()
	local gpm_on = on and ui.hud_gpm:Get()
	local aa_on = fin_on and ui.fin_aa:Get()
	local ls_on = fin_on and ui.fin_laser:Get()

	ui.debug:Disabled(false)
	ui.debug_dump:Disabled(false)
	ui.pause_manual:Disabled((not on) or strict_on)
	ui.manual_pause_sec:Disabled((not pm_on) or strict_on)
	ui.respect_allies:Disabled(not on)
	ui.ally_lane_policy:Disabled(not on)
	ui.ally_lane_radius:Disabled(not alp_on)
	ui.umbrella_synergy:Disabled(false)
	ui.farm_key:Disabled(not on)
	ui.farm_strict_lock:Disabled(not on)
	ui.farm_stop_on_fight:Disabled(not on)
	ui.farm_mode:Disabled(not on)
	ui.farm_preset:Disabled(not on)
	ui.side_lanes_auto:Disabled(not on)
	ui.side_lanes_min:Disabled(not sl_on)
	ui.dmg_margin:Disabled(not on)
	local st_on = on and ui.auto_stack:Get()
	local ws_on = on and ui.grab_wisdom:Get()
	ui.auto_stack:Disabled(not on)
	ui.max_camp_stacks:Disabled(not st_on)
	ui.stack_stop_lvl:Disabled(not st_on)
	ui.precast_wave:Disabled(not on)
	ui.precast_max_wait:Disabled(not pw_on)
	ui.wait_precast:Disabled(not on)
	ui.chain_routing:Disabled(not on)
	ui.grab_wisdom:Disabled(not on)
	ui.grab_wisdom_enemy:Disabled(not ws_on)
	ui.grab_wisdom_dist:Disabled(not ws_on)
	ui.tower_defend:Disabled(not on)
	ui.tower_defend_min:Disabled(not td_on)
	ui.tower_defend_mult:Disabled(not td_on)
	ui.use_finishers:Disabled(not on)
	ui.fin_shiva:Disabled(not fin_on)
	ui.fin_laser:Disabled(not fin_on)
	ui.fin_laser_min_lvl:Disabled(not ls_on)
	ui.fin_aa:Disabled(not fin_on)
	ui.fin_aa_max_hits:Disabled(not aa_on)
	ui.fin_aa_max_lvl:Disabled(not aa_on)
	ui.camp_kite_hp:Disabled(not on)
	ui.auto_bottle:Disabled(not on)
	ui.bottle_channel:Disabled(not bot_on)
	ui.bottle_fountain_tp:Disabled(not bot_on)
	ui.manual_channel_items:Disabled(not on)
	ui.auto_neutrals:Disabled(not on)
	ui.blink_travel:Disabled(not on)
	ui.blink_hold_dark:Disabled(not blk_on)
	ui.fountain_mana:Disabled(not blk_on)
	ui.fountain_hp:Disabled(not blk_on)
	ui.fountain_adaptive:Disabled(not blk_on)
	ui.blink_before_tp:Disabled(not blk_on)
	ui.smart_escape:Disabled(not on)
	ui.escape_key:Disabled(not on)
	ui.esc_blink:Disabled(not esc_on)
	ui.esc_turret_jump:Disabled(not esc_on)
	ui.esc_warp:Disabled(not esc_on)
	ui.esc_laser:Disabled(not esc_on)
	ui.esc_items:Disabled(not esc_on)
	ui.esc_vis_warn:Disabled(not esc_on)
	ui.esc_invis_warn:Disabled(not esc_on)
	ui.esc_farm_only:Disabled(not esc_on)
	ui.esc_seq:Disabled(not esc_on)
	ui.esc_dir_mode:Disabled(not esc_on)
	ui.esc_rearm_turrets:Disabled(not esc_on)
	ui.esc_glimmer_break:Disabled(not esc_on)
	ui.caution_level:Disabled(not on)
	ui.enemy_mem_sec:Disabled(not on)
	ui.danger_radius:Disabled(not on)
	ui.ward_detect:Disabled(not on)
	ui.hud_status:Disabled(not on)
	ui.hide_under_menu:Disabled(not on)
	ui.hud_ctrl_drag:Disabled(not on)
	ui.hud_edge_dock:Disabled(not on)
	ui.hud_gpm:Disabled(not on)
	ui.gpm_mode:Disabled(not gpm_on)
	ui.gpm_source:Disabled(not gpm_on)
	ui.gpm_show_cs:Disabled(not gpm_on)
	ui.gpm_show_xpm:Disabled(not gpm_on)
	ui.gpm_show_stacks:Disabled(not gpm_on)
	ui.gpm_reset:Disabled(not gpm_on)
	ui.hud_map:Disabled(not on)
	ui.map_visual_style:Disabled(not on)
	ui.map_show_tooltips:Disabled(not on)
	ui.map_show_towers:Disabled(not on)
	ui.map_key:Disabled(not on)
	ui.world_visuals:Disabled(not on)
	ui.vis_route:Disabled(not wv_on)
	ui.vis_march_box:Disabled(not wv_on)
	ui.vis_badge:Disabled(not wv_on)
	ui.vis_enemy_rings:Disabled(not wv_on)
	ui.vis_escape_line:Disabled(not wv_on)
	ui.farm_assist:Disabled(not on)
	ui.farm_assist_click:Disabled(not fa_on)
	ui.farm_assist_hint:Disabled(not fa_on)
	ui.ui_style:Disabled(not on)
	ui.hud_toasts:Disabled(not on)
	ui.dodge_enable:Disabled(false)
	ui.dodge_panel_key:Disabled(not ddg_on)
	ui.dodge_panel_open:Disabled(not ddg_on)
	ui.dodge_invis_safe:Disabled(not ddg_on)
	ui.dodge_preserve_tp:Disabled(not ddg_on)
	ui.dodge_safe_dir:Disabled(not ddg_on)
	ui.dodge_blinks:Disabled(not ddg_on)
	ui.dodge_ults:Disabled(not ddg_on)
	ui.dodge_stuns:Disabled(not ddg_on)
	ui.dodge_charges:Disabled(not ddg_on)
	ui.dodge_melee:Disabled(not ddg_on)
	ui.dodge_melee_min:Disabled(not ddg_m)

	local cmb_on = ui.combat_enable:Get()
	local hr_on = cmb_on and ui.combat_hitrun:Get()
	local cblk_on = cmb_on and (ui.combat_blink_mode:Get() ~= 2)
	local cbar_on = cmb_on and ui.combat_bar_show:Get()
	local invb_on = cmb_on and ui.inv_item_badges:Get()
	local bld_on = cmb_on and ui.blind_enable:Get()
	local bld_al = bld_on and ui.blind_allies:Get()

	ui.combat_enable:Disabled(false)
	ui.combat_key:Disabled(not cmb_on)
	ui.march_spam_key:Disabled(not cmb_on)
	ui.mspam_glimmer:Disabled(not cmb_on)
	ui.mspam_blink:Disabled(not cmb_on)
	ui.mspam_bottle:Disabled(not cmb_on)
	ui.combat_slot:Disabled(not cmb_on)
	ui.combat_slot_next:Disabled(not cmb_on)
	ui.combat_slot_prev:Disabled(not cmb_on)
	ui.combat_target_mode:Disabled(not cmb_on)
	ui.combat_target_lock:Disabled(not cmb_on)
	ui.combat_target_radius:Disabled(not cmb_on)
	ui.combat_hitrun:Disabled(not cmb_on)
	ui.combat_keep_dist:Disabled(not hr_on)
	ui.combat_move_cursor:Disabled(not hr_on)
	ui.combat_move_cursor_fight:Disabled(not cmb_on)
	ui.combat_blink_mode:Disabled(not cmb_on)
	ui.combat_blink_cursor:Disabled(not cblk_on)
	ui.combat_blink_safe_dist:Disabled(not cblk_on)
	ui.combat_blink_trees:Disabled(not cblk_on)
	ui.combat_art_ratio:Disabled(not cmb_on)
	ui.combat_march_policy:Disabled(not cmb_on)
	ui.combat_bar_show:Disabled(not cmb_on)
	ui.combat_bar_wheel:Disabled(not cbar_on)
	ui.combat_bar_tips:Disabled(not cbar_on)
	ui.combat_bar_style:Disabled(not cbar_on)
	ui.combat_show_custom:Disabled(not cbar_on)
	ui.inv_item_badges:Disabled(not cmb_on)
	ui.inv_ctrl_toggle:Disabled(not invb_on)
	ui.combat_builder_open:Disabled(not cmb_on)
	ui.combat_world_vis:Disabled(not cmb_on)
	ui.combat_linken_pop:Disabled(not cmb_on)
	ui.combat_respect_bkb:Disabled(not cmb_on)
	ui.combat_respect_lotus:Disabled(not cmb_on)
	ui.combat_respect_bm:Disabled(not cmb_on)
	ui.cmb_use_items:Disabled(not cmb_on)
	ui.cmb_turret_mode:Disabled(not cmb_on)
	ui.combat_glimmer_rearm:Disabled(not cmb_on)
	ui.combat_turret_pull:Disabled(not cmb_on)
	ui.combat_warp_no_cc:Disabled(not cmb_on)
	ui.blind_enable:Disabled(not cmb_on)
	ui.blind_self:Disabled(not bld_on)
	ui.blind_allies:Disabled(not bld_on)
	ui.blind_ally_hp:Disabled(not bld_al)
	local af_on = ui.antifail_rearm:Get()
	ui.antifail_rearm:Disabled(false)
	ui.antifail_tp:Disabled(not af_on)
	ui.antifail_queue:Disabled(not af_on)
	ui.antifail_stop_mode:Disabled(not af_on)
	state.binds_hero_sig = nil
end

ui.enable:SetCallback(refresh_disabled, true)
ui.use_finishers:SetCallback(refresh_disabled)
ui.fin_laser:SetCallback(refresh_disabled)
ui.fin_aa:SetCallback(refresh_disabled)
ui.precast_wave:SetCallback(refresh_disabled)
ui.tower_defend:SetCallback(refresh_disabled)
ui.world_visuals:SetCallback(refresh_disabled)
ui.farm_assist:SetCallback(refresh_disabled)
ui.hud_gpm:SetCallback(refresh_disabled)
ui.auto_bottle:SetCallback(refresh_disabled)
ui.auto_stack:SetCallback(refresh_disabled)
ui.side_lanes_auto:SetCallback(refresh_disabled)
ui.ally_lane_policy:SetCallback(refresh_disabled)
ui.grab_wisdom:SetCallback(refresh_disabled)
ui.smart_escape:SetCallback(refresh_disabled)
ui.blink_travel:SetCallback(refresh_disabled)
ui.pause_manual:SetCallback(refresh_disabled)
ui.farm_strict_lock:SetCallback(refresh_disabled)
ui.dodge_enable:SetCallback(refresh_disabled)
ui.dodge_melee:SetCallback(refresh_disabled)
ui.combat_enable:SetCallback(refresh_disabled)
ui.combat_hitrun:SetCallback(refresh_disabled)
ui.combat_move_cursor_fight:SetCallback(refresh_disabled)
ui.combat_blink_mode:SetCallback(refresh_disabled)
ui.combat_blink_cursor:SetCallback(refresh_disabled)
ui.combat_bar_show:SetCallback(refresh_disabled)
ui.inv_item_badges:SetCallback(refresh_disabled)
ui.blind_enable:SetCallback(refresh_disabled)
ui.blind_allies:SetCallback(refresh_disabled)
ui.antifail_rearm:SetCallback(refresh_disabled)


local script = {}

function H.clamp(v, lo, hi)
	if v < lo then return lo end
	if v > hi then return hi end
	return v
end

function H.dist2d(a, b)
	if not a or not b then return 999999 end
	local dx, dy = a.x - b.x, a.y - b.y
	return math.sqrt(dx * dx + dy * dy)
end

function H.dist2d_xy(x1, y1, x2, y2)
	local dx = (x1 or 0) - (x2 or 0)
	local dy = (y1 or 0) - (y2 or 0)
	return math.sqrt(dx * dx + dy * dy)
end

function H.get_xyz(ent)
	if not ent then return nil end
	if type(Entity.GetAbsOriginXYZ) == "function" then
		local x, y, z = Entity.GetAbsOriginXYZ(ent)
		if type(x) == "number" and type(y) == "number" then
			return x, y, z or 0
		end
	end
	local p = Entity.GetAbsOrigin(ent)
	if p then
		return p.x, p.y, p.z
	end
	return nil
end

function H.path_dist(a, b)
	local d2 = H.dist2d(a, b)
	if d2 < 120 then return d2 end
	if d2 > 4800 then return d2 * 1.15 end
	if not (GridNav and type(GridNav.BuildPath) == "function") then
		return d2
	end
	local f = state.farm
	local key = tostring(math.floor(a.x / 96)) .. "_" .. tostring(math.floor(a.y / 96)) .. "_" .. tostring(math.floor(b.x / 96)) .. "_" .. tostring(math.floor(b.y / 96))
	if f.path_cache and f.path_cache[key] then
		return f.path_cache[key]
	end
	if not f.path_cache or (f.path_cache_n or 0) > 1024 then
		f.path_cache = {}
		f.path_cache_n = 0
	end
	local path = GridNav.BuildPath(a, b, false, nil)
	local total = 0
	if type(path) == "table" and #path >= 2 then
		for k = 1, #path - 1 do
			total = total + H.dist2d(path[k], path[k + 1])
		end
	else
		total = d2 * 1.6
	end
	f.path_cache[key] = total
	f.path_cache_n = (f.path_cache_n or 0) + 1
	return total
end

function H.norm2d(dx, dy)
	local d = math.sqrt(dx * dx + dy * dy)
	if d < 1e-5 then return 1, 0, 0 end
	return dx / d, dy / d, d
end

function H.vec_ground(x, y, z_fb)
	local z = z_fb or 128
	if World and type(World.GetGroundZ) == "function" then
		local gz = World.GetGroundZ(x, y)
		if type(gz) == "number" and gz > -4000 and gz < 4000 then
			z = gz
		end
	end
	return Vector(x, y, z)
end

function H.dota_time(now)
	local t0 = (GameRules and type(GameRules.GetGameStartTime) == "function") and GameRules.GetGameStartTime() or 0
	if type(t0) == "number" and t0 > 0 then
		return now - t0
	end
	return now
end

function H.log_dbg(msg)
	if not (ui.debug and ui.debug:Get()) then return end
	local now_clk = os.clock()
	if msg == state.farm.last_dbg_msg and (now_clk - (state.farm.last_dbg_at or 0)) < 1.2 then
		return
	end
	state.farm.last_dbg_msg = msg
	state.farm.last_dbg_at = now_clk
	local gt = (GameRules and type(GameRules.GetGameTime) == "function") and GameRules.GetGameTime() or 0
	local dt = math.max(0, math.floor(H.dota_time(gt)))
	local stamp = string.format("[%02d:%02d] ", math.floor(dt / 60), dt % 60)
	local line = stamp .. tostring(msg)
	local buf = state.farm.dbg_buf
	if buf then
		buf[#buf + 1] = line
		if #buf > 500 then
			table.remove(buf, 1)
		end
	end
	if Log and type(Log.Write) == "function" then
		Log.Write("[Tinker Pro] " .. line)
	end
end

function H.dump_debug_log()
	local f = state.farm
	local buf = f.dbg_buf or {}
	local sdir = H.upd_scripts_dir and H.upd_scripts_dir() or nil
	local path = sdir and (sdir .. "/tinker_pro_debug.log") or "tinker_pro_debug.log"
	local me = Heroes.GetLocal()
	local dt = (GameRules and type(GameRules.GetGameTime) == "function") and math.max(0, math.floor(H.dota_time(GameRules.GetGameTime()))) or 0
	local hdr = {}
	hdr[#hdr + 1] = "=== Tinker Pro " .. tostring(K.VERSION) .. " Debug Telemetry ==="
	hdr[#hdr + 1] = string.format("Clock: %02d:%02d | FarmActive: %s | Mode: %d | Margin: %d%% | PreWave: %s (%ds) | AutoStack: %s | Chain: %s | TowerDef: %s",
		math.floor(dt / 60), dt % 60,
		tostring(state.farm_active),
		ui.farm_mode and ui.farm_mode:Get() or 0,
		ui.dmg_margin and ui.dmg_margin:Get() or 20,
		tostring(ui.precast_wave and ui.precast_wave:Get() or false),
		ui.precast_max_wait and ui.precast_max_wait:Get() or 8,
		tostring(ui.auto_stack and ui.auto_stack:Get() or false),
		tostring(ui.chain_routing and ui.chain_routing:Get() or false),
		tostring(ui.tower_defend and ui.tower_defend:Get() or false))
	if me and Entity.IsAlive(me) then
		local lv = NPC.GetCurrentLevel and NPC.GetCurrentLevel(me) or 0
		local hp = math.floor(Entity.GetHealth(me) or 0)
		local mhp = math.floor(Entity.GetMaxHealth(me) or 1)
		local mn = math.floor(NPC.GetMana(me) or 0)
		local mmn = math.floor(NPC.GetMaxMana(me) or 1)
		hdr[#hdr + 1] = string.format("Hero: Lv%d | HP %d/%d | Mana %d/%d | GPM %d | CS %d (%.1f/m) | XPM %d | Stacks %d | FarmGold +%d | Active %ds",
			lv, hp, mhp, mn, mmn,
			f.gpm or 0, f.disp_lh or 0, f.cs_min or 0, f.xpm or 0, f.disp_stacks or 0, f.disp_gold or 0, f.disp_sec or 0)
	end
	hdr[#hdr + 1] = string.format("Combat: On=%s | Key=%d | Active=%s | Slot=%d (%s) | ItemsOn=%d | BlinkMode=%d | FarmOn=%s | Dodge=%s | Escape=%s",
		tostring(ui.combat_enable and ui.combat_enable:Get() or false),
		ui.combat_key and ui.combat_key:Get() or 0,
		tostring(state.combat and state.combat.active or false),
		state.combat and state.combat.slot or 1,
		tostring(state.combat and state.combat.resolved_style or "idle"),
		#(ui.cmb_use_items and (ui.cmb_use_items:ListEnabled() or {}) or {}),
		ui.combat_blink_mode and ui.combat_blink_mode:Get() or 0,
		tostring(ui.enable and ui.enable:Get() or false),
		tostring(ui.dodge_enable and ui.dodge_enable:Get() or false),
		tostring(ui.smart_escape and ui.smart_escape:Get() or false))
	hdr[#hdr + 1] = "Buffered lines: " .. tostring(#buf)
	hdr[#hdr + 1] = "========================================"
	local out_str = table.concat(hdr, "\n") .. "\n" .. table.concat(buf, "\n") .. "\n"
	local gt_now = (GameRules and type(GameRules.GetGameTime) == "function") and GameRules.GetGameTime() or 0
	if io and type(io.open) == "function" then
		local fh = io.open(path, "wb")
		if fh then
			fh:write(out_str)
			fh:close()
			if Log and type(Log.Write) == "function" then
				Log.Write("[Tinker Pro] Saved debug telemetry to: " .. path .. " (" .. tostring(#buf) .. " lines)")
			end
			if H.push_toast then
				H.push_toast("info", L("tnk_toast_log_saved"), "tinker_pro_debug.log (" .. tostring(#buf) .. ")", nil, nil, K.HERO_ICON, 5.0, gt_now)
			end
			return true
		end
	end
	if #buf == 0 and H.push_toast then
		H.push_toast("warn", L("tnk_toast_log_empty"), "", nil, nil, K.HERO_ICON, 4.0, gt_now)
	end
	return false
end

function H.ensure_render()
	if not R.font_b then
		R.font_b = Render.LoadFont("Inter", Enum.FontCreate.FONTFLAG_ANTIALIAS, Enum.FontWeight.BOLD)
		R.font_n = Render.LoadFont("Inter", Enum.FontCreate.FONTFLAG_ANTIALIAS, Enum.FontWeight.NORMAL)
		R.font_builder = Render.LoadFont("MuseoSansEx", Enum.FontCreate.FONTFLAG_ANTIALIAS, 500)
		R.font_fa = Render.LoadFont("FontAwesomeEx", Enum.FontCreate.FONTFLAG_ANTIALIAS, Enum.FontWeight.NORMAL)
	end
	if not R.ring_cos then
		R.ring_cos = {}
		R.ring_sin = {}
		local segs = 48
		for i = 0, segs do
			local ang = (i / segs) * math.pi * 2
			R.ring_cos[i + 1] = math.cos(ang)
			R.ring_sin[i + 1] = math.sin(ang)
		end
	end
end

function H.get_map_texture()
	local h = state.hud
	if h.map_img and h.map_img ~= 0 then
		return h.map_img
	end
	if h.map_img_tried then
		return nil
	end
	h.map_img_tried = true
	for i = 1, #K.MAP_TEXTURES do
		local tex = Render.LoadImage(K.MAP_TEXTURES[i])
		if tex and tex ~= 0 then
			h.map_img = tex
			return tex
		end
	end
	return nil
end

function H.img(path)
	if not path then return nil end
	local h = R.imgs[path]
	if h == nil then
		h = Render.LoadImage(path)
		R.imgs[path] = h
	end
	return h
end

function H.text_size(font, sz, txt)
	local pfx = (font == R.font_b and "b:") or (font == R.font_fa and "fa:") or (font == R.font_builder and "builder:") or "n:"
	local k = pfx .. tostring(sz) .. ":" .. tostring(txt)
	local v = R.tsz_cache[k]
	if v then return v end
	if R.tsz_count > 512 then
		R.tsz_cache = {}
		R.tsz_count = 0
	end
	v = Render.TextSize(font, sz, txt)
	R.tsz_cache[k] = v
	R.tsz_count = R.tsz_count + 1
	return v
end

function H.primary_color()
	if Menu and Menu.Style then
		local c = Menu.Style("primary")
		if c then return c end
	end
	return Color(80, 175, 255, 255)
end

function H.panel_style()
	return (ui.ui_style and ui.ui_style:Get()) or 1
end

function H.panel_alpha(color, alpha)
	local a = H.clamp(alpha or 1, 0, 1)
	if not color then
		return Color(255, 255, 255, math.floor(255 * a + 0.5))
	end
	return Color(color.r or 255, color.g or 255, color.b or 255, math.floor((color.a or 255) * a + 0.5))
end

function H.panel_lerp_col(c1, c2, t, alpha_mul)
	local k = H.clamp(t or 0, 0, 1)
	local am = H.clamp(alpha_mul or 1, 0, 1)
	local r = math.floor((c1.r or 255) + ((c2.r or 255) - (c1.r or 255)) * k + 0.5)
	local g = math.floor((c1.g or 255) + ((c2.g or 255) - (c1.g or 255)) * k + 0.5)
	local b = math.floor((c1.b or 255) + ((c2.b or 255) - (c1.b or 255)) * k + 0.5)
	local a = math.floor(((c1.a or 255) + ((c2.a or 255) - (c1.a or 255)) * k) * am + 0.5)
	return Color(r, g, b, a)
end

function H.panel_orb_colors(t, alpha)
	local p = (t or 0) * 1.4
	local q = Color(70, 225, 255, 240)
	local w = Color(95, 145, 255, 240)
	local e = Color(255, 196, 64, 240)
	local function sample(ph)
		local m = ph % 3
		if m < 1 then
			return H.panel_lerp_col(q, w, m, alpha)
		elseif m < 2 then
			return H.panel_lerp_col(w, e, m - 1, alpha)
		else
			return H.panel_lerp_col(e, q, m - 2, alpha)
		end
	end
	return sample(p), sample(p + 0.85), sample(p + 1.70), sample(p + 2.45)
end

function H.panel_theme()
	local clk = os.clock()
	if not R.panel_theme or not R.panel_theme_at or clk >= R.panel_theme_at or (clk + 1) < R.panel_theme_at then
		local s = (Menu and Menu.Style and Menu.Style()) or {}
		local fb_ind_on = Color(98, 224, 138, 240)
		local fb_ind_off = Color(232, 92, 86, 235)
		local fb_pri = s.primary or H.primary_color()
		R.panel_theme = {
			main_background = s.main_background or Color(14, 16, 21, 236),
			left_tabs_background = s.left_tabs_background or Color(19, 22, 29, 244),
			group_background = s.group_background or Color(22, 25, 33, 215),
			button_background = s.button_background or Color(32, 36, 46, 225),
			button_active_background = s.button_active_background or Color(46, 52, 66, 235),
			input_text_bg = s.input_text_bg or Color(18, 20, 27, 230),
			outline = s.outline or Color(255, 255, 255, 34),
			primary = fb_pri,
			primary_first_tab_text = s.primary_first_tab_text or Color(242, 244, 248, 255),
			primary_widgets_text = s.primary_widgets_text or Color(172, 178, 192, 235),
			active_widgets_text = s.active_widgets_text or Color(245, 247, 252, 255),
			section_group_text = s.section_group_text or Color(148, 156, 170, 225),
			indication_active = s.indication_active or fb_ind_on,
			indication_inactive = s.indication_inactive or fb_ind_off,
		}
		if not R.panel_blur and Menu and Menu.Find then
			R.panel_blur = Menu.Find("SettingsHidden", "", "", "", "Visual", "Menu Blur Factor")
		end
		local bval = R.panel_blur and R.panel_blur:Get() or 0
		R.panel_blur_strength = H.clamp(tonumber(bval) or 0, 0, 1.5)
		R.panel_theme_at = clk + (Menu.Opened() and 0.15 or 1.50)
	end
	return R.panel_theme
end

function H.panel_fill(x, y, w, h, color, radius)
	local ix = math.floor(x + 0.5)
	local iy = math.floor(y + 0.5)
	local iw = math.max(1, math.floor(w + 0.5))
	local ih = math.max(1, math.floor(h + 0.5))
	Render.FilledRect(Vec2(ix, iy), Vec2(ix + iw, iy + ih), color, radius or 0, Enum.DrawFlags.RoundCornersAll)
end

function H.panel_frame(x, y, w, h, theme, color, radius, alpha, frameless, no_blur)
	local ix = math.floor(x + 0.5)
	local iy = math.floor(y + 0.5)
	local iw = math.max(2, math.floor(w + 0.5))
	local ih = math.max(2, math.floor(h + 0.5))
	local rad = radius or 0
	local al = H.clamp(alpha or 1, 0, 1)
	local st = H.panel_style()
	local a = Vec2(ix, iy)
	local b = Vec2(ix + iw, iy + ih)
	if st >= 1 and al >= 0.08 and iw >= 6 and ih >= 6 then
		if st == 1 then
			Render.Shadow(a, b, Color(0, 0, 0, math.floor(105 * al + 0.5)), 12, rad, Enum.DrawFlags.ShadowCutOutShapeBackground, Vec2(0, 2))
		elseif st == 2 then
			Render.Shadow(a, b, H.panel_alpha(theme.primary, 0.40 * al), 16, rad, Enum.DrawFlags.ShadowCutOutShapeBackground, Vec2(0, 0))
		elseif st == 3 then
			local o1 = H.panel_orb_colors(R.panel_time, 0.48 * al)
			Render.Shadow(a, b, o1, 18, rad, Enum.DrawFlags.ShadowCutOutShapeBackground, Vec2(0, 0))
		end
		if (not no_blur) and (R.panel_blur_strength or 0) > 0.02 and ((color and color.a or 255) * al) < 235 then
			Render.Blur(a, b, R.panel_blur_strength, al, rad, Enum.DrawFlags.RoundCornersAll)
		end
	end
	Render.FilledRect(a, b, H.panel_alpha(color, al), rad, Enum.DrawFlags.RoundCornersAll)
	if st >= 1 and iw > rad * 2 + 8 and al >= 0.15 then
		local sheen = math.floor(18 * al + 0.5)
		Render.Gradient(Vec2(ix + rad, iy + 1), Vec2(ix + iw - rad, iy + 2), Color(255, 255, 255, 0), Color(255, 255, 255, sheen), Color(255, 255, 255, 0), Color(255, 255, 255, sheen))
	end
	if st == 2 then
		local pulse = 0.48 + 0.34 * math.sin((R.panel_time or 0) * 2.4)
		local c_pri = H.panel_alpha(theme.primary, pulse * al)
		local c_out = H.panel_alpha(theme.outline, al)
		Render.OutlineGradient(a, b, c_pri, c_out, c_out, c_pri, rad, Enum.DrawFlags.RoundCornersAll, 1.2)
	elseif st == 3 then
		local o1, o2, o3, o4 = H.panel_orb_colors(R.panel_time, al * 0.88)
		Render.OutlineGradient(a, b, o1, o2, o4, o3, rad, Enum.DrawFlags.RoundCornersAll, 1.35)
	elseif not frameless then
		Render.Rect(a, b, H.panel_alpha(theme.outline, al), rad, Enum.DrawFlags.RoundCornersAll, 1)
	end
end

function H.hud_motion(key, target, duration)
	R.hud_motion = R.hud_motion or {}
	local value = R.hud_motion[key] or 0
	value = H.clamp(value + (target and 1 or -1) * R.hud_dt / duration, 0, 1)
	R.hud_motion[key] = value
	return value * value * (3 - 2 * value)
end

function H.hud_mix(a, b, t)
	return Color(math.floor(a.r + (b.r - a.r) * t + 0.5), math.floor(a.g + (b.g - a.g) * t + 0.5),
		math.floor(a.b + (b.b - a.b) * t + 0.5), math.floor(a.a + (b.a - a.a) * t + 0.5))
end

function H.push_toast(kind, title, sub, pos, hero_uname, icon_path, dur, now)
	if not (ui.hud_toasts and ui.hud_toasts:Get()) then return end
	local t_now = now or GameRules.GetGameTime()
	local list = state.toasts
	for i = #list, 1, -1 do
		local cur = list[i]
		if cur.kind == kind and cur.hero_uname == hero_uname and (t_now - cur.at) < 1.2 then
			cur.expire_at = t_now + (dur or 4.0)
			cur.sub = sub or cur.sub
			if pos then cur.pos = pos end
			return
		end
	end
	if #list >= 3 then
		table.remove(list, 1)
	end
	list[#list + 1] = {
		kind = kind,
		title = title or "",
		sub = sub or "",
		pos = pos,
		hero_uname = hero_uname,
		icon_path = icon_path,
		at = t_now,
		dur = dur or 4.0,
		expire_at = t_now + (dur or 4.0),
		rect = nil,
	}
end

function H.toasts_on_key(data)
	local list = state.toasts
	if not list or #list == 0 or not data then return true end
	if data.key ~= Enum.ButtonCode.KEY_MOUSE1 and data.key ~= Enum.ButtonCode.KEY_MOUSE2 then
		return true
	end
	if data.event ~= Enum.EKeyEvent.EKeyEvent_KEY_UP then
		if data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
			local mx, my = Input.GetCursorPos()
			for i = 1, #list do
				local r = list[i].rect
				if r and mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h then
					return false
				end
			end
		end
		return true
	end
	local mx, my = Input.GetCursorPos()
	for i = #list, 1, -1 do
		local t = list[i]
		local r = t.rect
		if r and mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h then
			if data.key == Enum.ButtonCode.KEY_MOUSE2 then
				table.remove(list, i)
			elseif t.pos and Engine and type(Engine.ExecuteCommand) == "function" then
				Engine.ExecuteCommand(string.format("dota_camera_set_lookatpos %.1f %.1f", t.pos.x, t.pos.y))
			end
			return false
		end
	end
	return true
end

function H.draw_toasts(scr, now)
	if not (ui.hud_toasts and ui.hud_toasts:Get()) then
		state.toasts = {}
		return
	end
	local list = state.toasts
	if not list or #list == 0 then return end
	for i = #list, 1, -1 do
		local t = list[i]
		if (not t) or now >= (t.expire_at or 0) or now < (t.at or 0) - 0.1 then
			table.remove(list, i)
		end
	end
	if #list == 0 then return end
	H.ensure_render()
	local theme = H.panel_theme()
	local accent = theme.primary
	local tw = 224
	local th = 48
	local base_x = math.max(12, math.floor(scr.x - tw - 16))
	local base_y = math.floor(scr.y * 0.28)
	for i = 1, #list do
		local t = list[i]
		local ty = base_y + (i - 1) * (th + 8)
		local rem = math.max(0, (t.expire_at or now) - now)
		local pct = H.clamp(rem / math.max(0.5, t.dur or 4.0), 0, 1)
		local fade = H.clamp(rem / 0.25, 0, 1)
		local hov = Input.IsCursorInRect(base_x, ty, tw, th)
		t.rect = { x = base_x, y = ty, w = tw, h = th }
		H.panel_frame(base_x, ty, tw, th, theme, theme.main_background, 6, fade * 0.94, false, true)
		if hov then
			Render.Rect(Vec2(base_x, ty), Vec2(base_x + tw, ty + th), H.panel_alpha(accent, fade * 0.95), 6, Enum.DrawFlags.RoundCornersAll, 1.5)
		end
		local a_fg = math.floor(255 * fade + 0.5)
		local cur_x = base_x + 8
		local hi = t.hero_uname and H.img("panorama/images/heroes/icons/" .. tostring(t.hero_uname) .. "_png.vtex_c") or nil
		if hi then
			Render.Image(hi, Vec2(cur_x, ty + 9), Vec2(28, 28), Color(255, 255, 255, a_fg), 4, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0)
			cur_x = cur_x + 34
		end
		local col_k = (t.kind == "escape") and Color(235, 95, 90, 255) or ((t.kind == "dodge") and Color(90, 215, 255, 255) or accent)
		Render.Text(R.font_b, 12, t.title, Vec2(cur_x, ty + 7), H.panel_alpha(theme.active_widgets_text, fade))
		Render.Text(R.font_n, 11, t.sub, Vec2(cur_x, ty + 24), H.panel_alpha(col_k, fade))
		local ab_ic = t.icon_path and H.img(t.icon_path) or nil
		if ab_ic then
			Render.Image(ab_ic, Vec2(base_x + tw - 28, ty + 11), Vec2(20, 20), Color(255, 255, 255, a_fg), 4, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0)
		end
		local bw = math.max(2, math.floor((tw - 12) * pct + 0.5))
		H.panel_fill(base_x + 6, ty + th - 4, bw, 2, H.panel_alpha(col_k, fade * 0.85), 1)
	end
end

function H.ctrl_held()
	return Input.IsKeyDown(Enum.ButtonCode.KEY_LCONTROL, true) or Input.IsKeyDown(Enum.ButtonCode.KEY_RCONTROL, true)
end

function H.can_drag_hud()
	if ui.hud_ctrl_drag and ui.hud_ctrl_drag:Get() then
		return H.ctrl_held()
	end
	return true
end

function H.sync_hero_binds(me)
	local is_hero = me ~= nil and NPC.GetUnitName(me) == K.HERO_NAME
	local on = ui.enable:Get()
	local ddg_on = (ui.dodge_enable and ui.dodge_enable:Get() == true)
	local cmb_on = (ui.combat_enable and ui.combat_enable:Get() == true)
	local show_island = is_hero and on
	local show_ddg = is_hero and ddg_on
	local show_cmb = is_hero and cmb_on
	local allow_bind = on and (me == nil or is_hero)
	local allow_ddg = ddg_on and (me == nil or is_hero)
	local allow_cmb = cmb_on and (me == nil or is_hero)
	local sig = (show_island and 1 or 0) + (allow_bind and 2 or 0) + (show_cmb and 4 or 0) + (allow_cmb and 8 or 0) + (show_ddg and 16 or 0) + (allow_ddg and 32 or 0)
	if state.binds_hero_sig == sig then return end
	state.binds_hero_sig = sig
	local binds = { ui.farm_key, ui.map_key, ui.escape_key }
	for i = 1, #binds do
		local b = binds[i]
		if b then
			b:ShowInBindIsland(show_island)
			b:Disabled(not allow_bind)
			if not is_hero and type(b.SetToggled) == "function" then
				b:SetToggled(false)
			end
		end
	end
	if ui.dodge_panel_key then
		ui.dodge_panel_key:ShowInBindIsland(show_ddg)
		ui.dodge_panel_key:Disabled(not allow_ddg)
		if not is_hero and type(ui.dodge_panel_key.SetToggled) == "function" then
			ui.dodge_panel_key:SetToggled(false)
		end
	end
	local cbinds = { ui.combat_key, ui.march_spam_key, ui.combat_slot_next, ui.combat_slot_prev }
	for i = 1, #cbinds do
		local b = cbinds[i]
		if b then
			b:ShowInBindIsland(show_cmb)
			b:Disabled(not allow_cmb)
			if not is_hero and type(b.SetToggled) == "function" then
				b:SetToggled(false)
			end
		end
	end
end

function H.refresh_multiselect_tooltips()
	local lang = localization.GetLanguage()
	if state.ms_tip_lang == lang then return end
	state.ms_tip_lang = lang
	local function apply_tips(w, keys)
		if not w or type(w.UpdateToolTips) ~= "function" or type(keys) ~= "table" then return end
		local tips = {}
		for i = 1, #keys do
			local k = keys[i]
			tips[k] = L(k)
		end
		w:UpdateToolTips(tips)
	end
	apply_tips(ui.combat_linken_pop, K.COMBAT_LINKEN_KEYS)
	apply_tips(ui.cmb_use_items, K.COMBAT_ITEM_KEYS)
end

function H.reset_gpm_session(now)
	local f = state.farm
	local pl = Players.GetLocal()
	local tp = pl and Player.GetTeamPlayer and Player.GetTeamPlayer(pl) or nil
	local e0 = tp and (tp.totalearned_gold or 0) or (pl and Player.GetTotalGold and Player.GetTotalGold(pl) or 0)
	local f0 = tp and ((tp.creep_kill_gold or 0) + (tp.neutral_kill_gold or 0)) or e0
	f.sess_earned0 = e0
	f.sess_farm0 = f0
	f.sess_prev_earned = e0
	f.sess_prev_farm = f0
	f.sess_clean_gold = 0
	f.sess_lh0 = tp and (tp.lasthit_count or 0) or 0
	f.sess_xp0 = tp and (tp.totalearned_xp or 0) or 0
	f.sess_stacks0 = tp and (tp.camps_stacked or 0) or 0
	f.sess_active_sec = 0
	f.sess_last_tick = now or GameRules.GetGameTime()
	f.sess_started = (state.farm_active == true)
	f.sess_init = true
	f.gpm_reset_req = false
	f.gpm = 0
	f.cs_min = 0
	f.xpm = 0
	f.disp_gold = 0
	f.disp_lh = 0
	f.disp_stacks = 0
	f.disp_sec = 0
end

function H.reset_match_state()
	state.is_hero_active = false
	state.last_sim_tick = nil
	state.last_sim_now = nil
	state.last_game_time = nil
	state.binds_hero_sig = nil
	state.farm_active = false
	if ui.farm_key and type(ui.farm_key.SetToggled) == "function" then
		ui.farm_key:SetToggled(false)
	end
	local f = state.farm
	if f.halt_restore_at then
		f.halt_restore_at = nil
		H.send_halt_flags(false)
	end
	f.fsm = "IDLE"
	f.camps = {}
	f.pairs = {}
	f.camp_by_id = {}
	f.camps_init = false
	f.camp_rescan_at = -999
	f.camp_rebuild_at = -999
	f.lane_creeps_chk_at = -999
	f.lane_creeps_exist = false
	f.cleared = {}
	f.camp_seen = {}
	f.active_marches = {}
	f.target = nil
	f.target_set_at = 0
	f.camp_dying_until = {}
	f.stack_phase = nil
	f.stack_hit_at = 0
	f.stack_creep = nil
	f.stack_creep_origin = nil
	f.keen_bad_anchors = {}
	f.keen_direct_ent = {}
	f.keen_try = nil
	f.hazard_zones = {}
	f.farm_last_action_at = 0
	f.last_neutral_dmg_at = -999
	f.prev_hp_bg = nil
	f.prev_hp_bg_at = 0
	f.cast_dir_idx = 0
	f.pair_seen_c1 = false
	f.pair_seen_c2 = false
	f.stack_proj_launched = false
	f.kite_until = 0
	f.kite_pos = nil
	f.last_move_pos = nil
	f.last_move_at = 0
	f.finishing_aa = false
	f.aa_target = nil
	f.aa_last_pos = nil
	f.aa_since = 0
	f.committed_q1 = 0
	f.committed_q2 = 0
	f.lane_stand_locked = false
	f.next_decide_at = 0
	f.next_order_at = 0
	f.cast_lock_until = 0
	f.manual_pause_until = 0
	f.lane_suppress = { [1] = 0, [2] = 0, [3] = 0 }
	f.tp_started_at = 0
	f.arrived_at = 0
	f.last_hp = nil
	f.last_hp_at = 0
	f.last_hero_dmg_at = -999
	f.start_gold = nil
	f.start_time = nil
	f.gpm = 0
	f.cs_min = 0
	f.xpm = 0
	f.disp_gold = 0
	f.disp_lh = 0
	f.disp_stacks = 0
	f.disp_sec = 0
	f.gpm_reset_req = false
	f.sess_init = false
	f.sess_active_sec = 0
	f.sess_last_tick = nil
	f.sess_earned0 = 0
	f.sess_farm0 = 0
	f.sess_prev_earned = 0
	f.sess_prev_farm = 0
	f.sess_clean_gold = 0
	f.sess_lh0 = 0
	f.sess_xp0 = 0
	f.sess_stacks0 = 0
	f.dbg_stat_at = -999
	f.was_disabled = false
	f.tp_kite_since = 0
	f.camp_kite_cd = 0
	f.waited_respawn_min = -1
	f.waited_respawn_at = 0
	if state.combat then
		local c = state.combat
		c.active = false
		c.target = nil
		c.target_set_at = 0
		c.last_cast_at = -999
		c.next_order_at = 0
		c.next_move_at = 0
		c.last_attack_at = -999
		c.last_blind_at = -999
		c.last_linken_at = -999
		c.last_linken_tgt = nil
		c.tgt_prev_ent = nil
		c.tgt_vel_x = 0
		c.tgt_vel_y = 0
		c.tgt_vel_spd = 0
		c.dyn_sub = "burst"
		c.eblade_flight_until = 0
		c.eblade_tgt = nil
		c.starforge_until = 0
		c.art_last_pos = nil
		c.custom_step = 1
		c.custom_step_at = 0
		c.status_text = ""
	end
	f.pre_spawn_cast_min = -1
	f.plan_locked = false
	f.ally_t1_count = 3
	f.ally_t2_count = 3
	f.enemy_t1_count = 3
	f.ally_t1_lane = { true, true, true }
	f.ally_t2_lane = { true, true, true }
	f.dbg_buf = {}
	f.my_team = nil
	f.fountain_pos = nil
	f.enemy_fountain_pos = nil
	f.towers_cache = {}
	f.outposts_cache = {}
	f.towers_at = -999
	f.status_text = ""
	f.target_badge = ""
	f.lane_waves = {}
	f.pair_cast_idx = 0
	f.pair_casts_done = 0
	f.neutrals_exist = false
	f.neutrals_chk_at = -999
	f.halt_restore_at = nil
	f.halt_set_at = 0
	f.halt_saved = nil
	f.ch_pending = nil
	f.last_bottle_at = -999
	f.retreating_home = false
	f.path_cache = {}
	f.path_cache_n = 0
	f.was_dead = false
	f.casts_done = 0
	f.plan_casts = 0
	f.lane_scan_at = -999
	f.lane_scan_cache = {}
	f.unseen_peek_since = 0
	f.last_cleared_kind = nil
	f.last_cleared_lane = 0
	f.last_cleared_at = -999
	f.prewave_until = 0
	f.prewave_done = false
	f.prewave_pos = nil
	f.prewave_casts = 0
	f.camp_empty_since = {}
	f.committed_q = 0
	f.last_rearm_at = -999
	f.last_lane_bucket = { [1] = -1, [2] = -1, [3] = -1 }
	f.prewave_cast_bucket = { [1] = -1, [2] = -1, [3] = -1 }
	f.last_neut_at = -999
	f.wisdom_cache = {}
	f.wisdom_at = -999
	f.wisdom_claimed = {}
	f.wisdom_arrived_at = 0
	f.tp_pre_reposition_at = -999
	f.tp_dest_pos = nil
	f.tp_dest_key = nil
	f.tp_is_home = false
	f.tp_auto_active = false
	f.last_minute_reset = -1
	state.last_user_input_at = -999
	state.ext_cast_yield_until = 0
	state.ext_move_yield_until = 0
	state.ext_disable_tgt = nil
	state.ext_disable_until = 0
	state.ext_save_until = 0
	state.last_no_target_at = 0
	state.last_no_target_ab = nil
	state.chan_queue = nil
	state.af_stop_at = 0
	if state.mspam then
		state.mspam.active = false
		state.mspam.next_order_at = 0
		state.mspam.last_blink_at = -999
	end
	f.mobility_lock_until = 0
	if state.escape then
		state.escape.active = false
		state.escape.manual = false
		state.escape.next_order_at = 0
		state.escape.phase = "IDLE"
		state.escape.status_text = ""
	end
	state.rearm_pending = nil
	local esc = state.escape
	esc.active = false
	esc.manual = false
	esc.phase = "IDLE"
	esc.phase_time = 0
	esc.rearm_cast_at = 0
	esc.rearm_ch_started = false
	esc.turrets_cast_at = 0
	esc.abort_sent_at = -999
	esc.rearm_abort_at = -999
	esc.status_text = ""
	esc.last_toast_at = -999
	local dg = state.dodge
	dg.last_cast_at = -999
	dg.last_key = ""
	dg.last_key_at = -999
	dg.last_toast_at = -999
	dg.active_moves = {}
	dg.phase_seen = {}
	dg.melee_seen = {}
	dg.enemy_abs = {}
	dg.abs_at = -999
	dg.techies_flight = {}
	dg.panel_rect = nil
	dg.panel_btns = {}
	dg.panel_hits = {}
	state.toasts = {}
	R.panel_theme = nil
	R.panel_theme_at = 0
	local th = state.threat
	th.enemies = {}
	th.tp_alerts = {}
	th.hotspots = {}
	th._fog_idx = {}
	th._invis_pt_idx = {}
	th.invis_casts = {}
	th.suspected_wards = {}
	th.vis_mystery_since = 0
	th.visible_alive = 0
	th.total_alive = 0
	th.map_state = "FREE"
	th.danger_now = false
	th.escape_until = 0
	th.escape_reason = ""
	th.closest_enemy = nil
	th.closest_dist = 99999
	th.missing_invis_count = 0
	th.invis_alert_until = 0
	th.global_reveal_until = 0
	th.global_dmg_until = 0
	th.vbe_prev_vis = false
	th.vbe_last_clear_pos = nil
	th.vbe_last_clear_at = -999
	th.vbe_still_pos = nil
	th.vbe_still_since = 0
	th.vbe_unexp_since = 0
	if state.assist then
		local as = state.assist
		as.active = false
		as.pair = nil
		as.stand_pos = nil
		as.use_safe_stand = false
		as.casts_done = 0
		as.casts_want = 0
		as.cast_idx = 0
		as.next_order_at = 0
		as.arrived_at = 0
		as.hits = {}
		as.press = nil
		as.best_hint = nil
		as.best_hint_at = -999
	end
	if state.combat then
		local cb = state.combat
		cb.active = false
		cb.target = nil
		cb.danger_zones = {}
		cb.danger_traps = {}
		cb.danger_zones_at = -999
		cb.next_order_at = 0
		cb.next_move_at = 0
		cb.last_blink_at = -999
		cb.eblade_flight_until = 0
		cb.eblade_tgt = nil
		cb.starforge_until = 0
	end
	R.tsz_cache = {}
	R.tsz_count = 0
	H.sync_hero_binds(nil)
end

function H.is_traversable_clean(pos)
	if not pos then return false end
	if not GridNav.IsTraversable(pos, 1, 2) then return false end
	local tr = Trees.InRadius(pos, 52, true)
	if tr and #tr > 0 then return false end
	local ttr = TempTrees.InRadius(pos, 52)
	if ttr and #ttr > 0 then return false end
	return true
end

function H.queue_len()
	if not Humanizer or type(Humanizer.GetOrderQueue) ~= "function" then return 0 end
	local q = Humanizer.GetOrderQueue()
	return type(q) == "table" and #q or 0
end

function H.humanizer_ready()
	if ui.umbrella_synergy and not ui.umbrella_synergy:Get() then return true end
	return H.queue_len() < 3
end

function H.is_ext_cast_yielding(now)
	return (ui.umbrella_synergy and ui.umbrella_synergy:Get() == true) and now < (state.ext_cast_yield_until or 0)
end

function H.is_ext_move_yielding(now)
	return (ui.umbrella_synergy and ui.umbrella_synergy:Get() == true) and now < (state.ext_move_yield_until or 0)
end

function H.is_enemy_neutralized(enemy)
	if not enemy or not Entity.IsAlive(enemy) then return true end
	if NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_STUNNED)
		or NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_HEXED)
		or NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_SILENCED)
		or NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_NIGHTMARED)
		or NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_FEARED)
		or NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_TAUNTED)
		or NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
		or NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME)
		or NPC.HasModifier(enemy, "modifier_eul_cyclone")
		or NPC.HasModifier(enemy, "modifier_wind_waker")
		or NPC.HasModifier(enemy, "modifier_brewmaster_storm_cyclone")
	then
		return true
	end
	return false
end

function H.has_ready_auto_disable(me, enemy, dist)
	if not (ui.umbrella_synergy and ui.umbrella_synergy:Get()) then return false end
	if not me or not enemy or not Entity.IsAlive(enemy) or Entity.IsDormant(enemy) then return false end
	if NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE)
		or NPC.HasState(enemy, Enum.ModifierState.MODIFIER_STATE_MAGIC_IMMUNE)
		or (NPC.IsLinkensProtected and NPC.IsLinkensProtected(enemy))
	then
		return false
	end
	local items = {
		{ nm = "item_sheepstick", r = 800 },
		{ nm = "item_wind_waker", r = 550 },
		{ nm = "item_cyclone", r = 550 },
	}
	local bonus = H.get_cast_range_bonus(me)
	for i = 1, #items do
		local it = NPC.GetItem(me, items[i].nm, true)
		if it and H.can_cast(it, me) then
			local rng = (Ability.GetCastRange(it) or 0)
			if rng <= 0 then rng = items[i].r + bonus end
			if dist <= rng + 30 then
				return true
			end
		end
	end
	return false
end

function H.draw_icon_sq(tex, x, y, sz, is_item, alpha, rad, grey)
	if not tex then return end
	local uv0 = is_item and Vec2(0.135, 0.0) or Vec2(0, 0)
	local uv1 = is_item and Vec2(0.865, 1.0) or Vec2(1, 1)
	Render.Image(tex, Vec2(x, y), Vec2(sz, sz), Color(255, 255, 255, alpha or 255), rad or 5, Enum.DrawFlags.RoundCornersAll, uv0, uv1, grey or 0)
end

function H.can_cast(ab, me)
	if not ab or not me then return false end
	if Ability.GetLevel(ab) < 1 then return false end
	if Ability.CanBeExecuted(ab) ~= -1 then return false end
	if not Ability.IsReady(ab) then return false end
	if Entity.IsAbility(ab) and Ability.GetName(ab):sub(1, 5) == "item_" then
		if Item and type(Item.IsItemEnabled) == "function" and not Item.IsItemEnabled(ab) then
			return false
		end
		if Item and type(Item.RequiresCharges) == "function" and Item.RequiresCharges(ab) and (Item.GetCurrentCharges(ab) or 0) <= 0 then
			return false
		end
	end
	local mc = Ability.GetManaCost(ab) or 0
	return (NPC.GetMana(me) or 0) >= mc
end

function H.is_channeling(me, now)
	if not me then return false end
	local t = now or GameRules.GetGameTime()
	if NPC.HasModifier(me, "modifier_teleporting") then return true end
	if NPC.HasModifier(me, "modifier_tinker_rearm") then
		if state.rearm_pending then
			if not state.rearm_pending.saw_chan then
				state.rearm_pending.chan_started_at = t
			end
			state.rearm_pending.saw_chan = true
			state.rearm_pending.chan_last_at = t
		end
		return true
	end
	if NPC.IsChannellingAbility(me) then
		local ch_ab = NPC.GetChannellingAbility(me)
		if ch_ab and Entity.IsAbility(ch_ab) and Ability.GetName(ch_ab) == "tinker_rearm" and state.rearm_pending then
			if not state.rearm_pending.saw_chan then
				state.rearm_pending.chan_started_at = t
			end
			state.rearm_pending.saw_chan = true
			state.rearm_pending.chan_last_at = t
		end
		return true
	end
	local rp = state.rearm_pending
	if rp then
		if t < rp.started_at - 0.1 or t >= rp.until_at then
			state.rearm_pending = nil
		elseif rp.ent and Entity.IsAbility(rp.ent) then
			if Ability.IsChannelling(rp.ent) then
				if not rp.saw_chan then
					rp.chan_started_at = t
				end
				rp.saw_chan = true
				rp.chan_last_at = t
				return true
			end
			if Ability.IsInAbilityPhase(rp.ent) then
				rp.saw_phase = true
				return true
			end
			local cur_cd = Ability.GetCooldown(rp.ent) or 0
			if cur_cd > rp.cd_before + 0.35 and (t - rp.started_at) >= 0.35 then
				state.rearm_pending = nil
			elseif rp.saw_chan then
				local ch_dur = (rp.chan_last_at or t) - (rp.chan_started_at or t)
				if ch_dur < 0.35 and (t - (rp.chan_last_at or 0)) < 0.08 then
					return true
				end
				state.rearm_pending = nil
			elseif rp.saw_phase and (t - rp.started_at) < 0.78 then
				return true
			elseif (t - rp.started_at) < 0.65 then
				return true
			else
				state.rearm_pending = nil
			end
		else
			state.rearm_pending = nil
		end
	end
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	if march and Ability.IsInAbilityPhase(march) then return true end
	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	if turrets and Ability.IsInAbilityPhase(turrets) then return true end
	if now and now < (state.farm.cast_lock_until or 0) then return true end
	return false
end

function H.is_disabled_self(me)
	if not me then return true end
	local invuln = NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
		and not NPC.HasModifier(me, "modifier_fountain_invulnerability")
		and not H.in_fountain(me)
	if NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_STUNNED)
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_HEXED)
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_NIGHTMARED)
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_FEARED)
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_TAUNTED)
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_COMMAND_RESTRICTED)
		or invuln
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME)
	then
		return true
	end
	return false
end

function H.issue_order(me, order, target, pos, ability, queue, exec_fast, ident)
	if not me then return false end
	local pl = Players.GetLocal()
	if not pl then return false end
	local id_s = ident or "tnk_farm"
	local guard_chan = (id_s == "tnk_cmb" or id_s == "tnk_bld" or id_s == "tnk_mspam" or id_s == "tnk_farm")
		and queue ~= true
		and order ~= Enum.UnitOrder.DOTA_UNIT_ORDER_STOP
		and order ~= Enum.UnitOrder.DOTA_UNIT_ORDER_HOLD_POSITION
	if guard_chan then
		local rearm_g = NPC.GetAbility(me, "tinker_rearm")
		local ch_now = NPC.HasModifier(me, "modifier_tinker_rearm")
			or NPC.HasModifier(me, "modifier_teleporting")
			or NPC.IsChannellingAbility(me)
			or (rearm_g and (Ability.IsChannelling(rearm_g) or Ability.IsInAbilityPhase(rearm_g)))
		if not ch_now and state.rearm_pending then
			local gt_i = GameRules.GetGameTime() or 0
			if (not state.rearm_pending.saw_chan) and (gt_i - (state.rearm_pending.started_at or 0)) < 0.72 then
				ch_now = true
			end
		end
		if ch_now then
			return false
		end
	end
	local clk = os.clock()
	if order == Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_NO_TARGET and ability then
		if state.last_no_target_ab == ability and (clk - (state.last_no_target_at or 0)) < 0.036 then
			return false
		end
		state.last_no_target_ab = ability
		state.last_no_target_at = clk
	end
	Player.PrepareUnitOrders(
		pl,
		order,
		target,
		pos or Vector(0, 0, 0),
		ability,
		Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY,
		me,
		queue == true,
		false,
		false,
		exec_fast ~= false,
		id_s,
		false
	)
	return true
end

function H.abort_channel_now(me, ident)
	if not me then return false end
	state.rearm_pending = nil
	state.chan_queue = nil
	if state.farm then
		state.farm.tp_auto_active = false
		state.farm.tp_dest_pos = nil
		state.farm.tp_dest_key = nil
	end
	local rearm = NPC.GetAbility(me, "tinker_rearm")
	local keen = NPC.GetAbility(me, "tinker_keen_teleport")
	local channeling = NPC.HasModifier(me, "modifier_tinker_rearm")
		or NPC.HasModifier(me, "modifier_teleporting")
		or NPC.IsChannellingAbility(me)
		or (rearm and (Ability.IsChannelling(rearm) or Ability.IsInAbilityPhase(rearm)))
		or (keen and (Ability.IsChannelling(keen) or Ability.IsInAbilityPhase(keen)))
	if not channeling then
		return false
	end
	return H.issue_order(me, Enum.UnitOrder.DOTA_UNIT_ORDER_STOP, nil, Vector(0, 0, 0), nil, false, true, ident or "tnk_esc")
end

function H.cast_no_target(me, ab, exec_fast, ident, queue)
	if not H.can_cast(ab, me) then return false end
	return H.issue_order(me, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_NO_TARGET, nil, Vector(0, 0, 0), ab, queue, exec_fast, ident)
end

function H.start_rearm_cast(me, rearm, now, ident)
	if not me or not rearm or not H.can_cast(rearm, me) then return false end
	local cd_b = Ability.GetCooldown(rearm) or 0
	if H.cast_no_target(me, rearm, true, ident) then
		state.farm.last_rearm_at = now
		state.rearm_pending = {
			ent = rearm,
			cd_before = cd_b,
			started_at = now,
			saw_cd = false,
			saw_phase = false,
			saw_chan = false,
			chan_started_at = 0,
			chan_last_at = 0,
			until_at = now + 0.90,
		}
		return true
	end
	return false
end

function H.cast_pos(me, ab, pos, exec_fast, ident, queue)
	if not H.can_cast(ab, me) or not pos then return false end
	return H.issue_order(me, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_POSITION, nil, pos, ab, queue, exec_fast, ident)
end

function H.cast_target(me, ab, target, exec_fast, ident, queue)
	if not H.can_cast(ab, me) or not target then return false end
	return H.issue_order(me, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, target, Entity.GetAbsOrigin(target), ab, queue, exec_fast, ident)
end

function H.move_to(me, pos, exec_fast, ident, queue)
	if not me or not pos then return false end
	NPC.MoveTo(me, pos, queue == true, false, false, exec_fast ~= false, ident or "tnk_farm", false)
	return true
end

function H.move_to_smart(me, pos, now)
	if not me or not pos then return false end
	local f = state.farm
	local t = now or GameRules.GetGameTime()
	local dst = pos
	local zones = H.combat_danger_zones(me, t)
	if zones and #zones > 0 then
		local mp = Entity.GetAbsOrigin(me)
		if mp then
			local det, blk = H.safe_detour_move_pos(me, mp, pos, zones)
			if blk then return false end
			if det then dst = det end
		end
	end
	if NPC.IsRunning(me) and f.last_move_pos and H.dist2d(f.last_move_pos, dst) <= 55 and (t - (f.last_move_at or 0)) < 0.85 then
		return true
	end
	H.move_to(me, dst)
	f.last_move_pos = dst
	f.last_move_at = t
	return true
end

function H.is_line_traversable(a, b)
	if not a or not b then return false end
	for k = 1, 4 do
		local t = k * 0.2
		local px = a.x + (b.x - a.x) * t
		local py = a.y + (b.y - a.y) * t
		local p = H.vec_ground(px, py, a.z)
		if not GridNav.IsTraversable(p, 1, 2) then return false end
		local tr = Trees.InRadius(p, 44, true)
		if tr and #tr > 0 then return false end
	end
	return true
end

function H.is_inside_any_camp_box(pos, pad)
	if not pos then return false end
	local p = pad or 0
	local camps = state.farm.camps or {}
	for i = 1, #camps do
		local b = camps[i].box
		if b and b.min and b.max then
			if pos.x >= (b.min.x - p) and pos.x <= (b.max.x + p)
				and pos.y >= (b.min.y - p) and pos.y <= (b.max.y + p)
			then
				return true
			end
		end
	end
	return false
end

function H.attack_target(me, target)
	if not me or not target then return false end
	return H.issue_order(me, Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_TARGET, target, Entity.GetAbsOrigin(target), nil)
end

function H.find_blink(me)
	if not me then return nil end
	for i = 1, #K.BLINK_ITEMS do
		local it = NPC.GetItem(me, K.BLINK_ITEMS[i], true)
		if it then return it end
	end
	return nil
end

function H.get_attack_range(me)
	if not me then return 500 end
	local base = NPC.GetAttackRange and NPC.GetAttackRange(me) or 500
	local bonus = NPC.GetAttackRangeBonus and NPC.GetAttackRangeBonus(me) or 0
	return base + bonus
end

function H.get_cast_range_bonus(me)
	if not me then return 0 end
	local b = NPC.GetCastRangeBonus and NPC.GetCastRangeBonus(me) or 0
	return (type(b) == "number" and b > 0) and b or 0
end

function H.get_spell_amp(me)
	if not me then return 0 end
	local base = NPC.GetBaseSpellAmp and NPC.GetBaseSpellAmp(me) or 0
	if type(base) ~= "number" then base = 0 end
	if base > 1 then base = base / 100 end
	local mod_amp = 0
	local mf = Enum and Enum.ModifierFunction
	if mf then
		if NPC.GetModifierProperty and mf.MODIFIER_PROPERTY_SPELL_AMPLIFY_PERCENTAGE then
			local p = NPC.GetModifierProperty(me, mf.MODIFIER_PROPERTY_SPELL_AMPLIFY_PERCENTAGE) or 0
			if type(p) == "number" and p > 0 then
				mod_amp = mod_amp + ((p > 1) and (p / 100) or p)
			end
		end
		if NPC.GetModifierPropertyHighest and mf.MODIFIER_PROPERTY_SPELL_AMPLIFY_PERCENTAGE_UNIQUE then
			local pu = NPC.GetModifierPropertyHighest(me, mf.MODIFIER_PROPERTY_SPELL_AMPLIFY_PERCENTAGE_UNIQUE) or 0
			if type(pu) == "number" and pu > 0 then
				mod_amp = mod_amp + ((pu > 1) and (pu / 100) or pu)
			end
		end
	end
	if mod_amp <= 0.001 then
		if NPC.HasItem(me, "item_kaya", true) then
			mod_amp = mod_amp + 0.08
		end
		if NPC.HasItem(me, "item_kaya_and_sange", true) or NPC.HasItem(me, "item_yasha_and_kaya", true) then
			mod_amp = mod_amp + 0.12
		end
	end
	return math.max(0, base + mod_amp)
end

function H.get_fountains(me)
	local f = state.farm
	if f.fountain_pos and f.my_team then return f.fountain_pos, f.enemy_fountain_pos end
	local my_team = Entity.GetTeamNum(me)
	f.my_team = my_team
	local lib_hd = _G and _G["LIB_HEROES_DATA"]
	if type(lib_hd) == "table" and type(lib_hd.fountains) == "table" then
		local fs = lib_hd.fountains
		if fs.my and fs.my.pos then f.fountain_pos = fs.my.pos end
		if fs.enemy and fs.enemy.pos then f.enemy_fountain_pos = fs.enemy.pos end
	end
	if not f.fountain_pos then
		if my_team == Enum.TeamNum.TEAM_RADIANT then
			f.fountain_pos = Vector(-7456, -6938, 393)
			f.enemy_fountain_pos = Vector(7408, 6848, 377)
		else
			f.fountain_pos = Vector(7408, 6848, 377)
			f.enemy_fountain_pos = Vector(-7456, -6938, 393)
		end
	end
	return f.fountain_pos, f.enemy_fountain_pos
end

function H.in_fountain(me)
	if not me then return false end
	local fpos = H.get_fountains(me)
	local p = Entity.GetAbsOrigin(me)
	if fpos and p then
		local df = H.dist2d(p, fpos)
		if df > 1350 then
			return false
		end
		if df < 880 then
			return true
		end
		return NPC.HasModifier(me, "modifier_fountain_aura_buff") or NPC.HasModifier(me, "modifier_fountain_invulnerability")
	end
	return NPC.HasModifier(me, "modifier_fountain_invulnerability")
end

function H.camp_id_from_pos(pos)
	local bx = math.floor((pos.x + 50) / 100) * 100
	local by = math.floor((pos.y + 50) / 100) * 100
	return tostring(bx) .. "_" .. tostring(by)
end

function H.load_farm_prefs()
	local f = state.farm
	if f.prefs_loaded then return end
	f.prefs_loaded = true
	local dis_str = tostring(H.upd_kv_get("camp_disabled", "") or "")
	f.camp_disabled = {}
	for cid in dis_str:gmatch("[^,]+") do
		f.camp_disabled[cid] = true
	end
	local l_str = tostring(H.upd_kv_get("lane_disabled", "") or "")
	f.lane_disabled = { [1] = false, [2] = false, [3] = false }
	for lid in l_str:gmatch("[^,]+") do
		local ln = tonumber(lid)
		if ln and ln >= 1 and ln <= 3 then
			f.lane_disabled[ln] = true
		end
	end
	local sx = tonumber(H.upd_kv_get("hud_status_x", ""))
	local sy = tonumber(H.upd_kv_get("hud_status_y", ""))
	if sx and sy then
		state.hud.status_pos = { x = sx, y = sy }
	end
	state.hud.status_right = (tostring(H.upd_kv_get("hud_status_right", "0")) == "1")
	state.hud.status_folded = (tostring(H.upd_kv_get("hud_status_folded", "0")) == "1")
	local mx = tonumber(H.upd_kv_get("hud_map_x", ""))
	local my = tonumber(H.upd_kv_get("hud_map_y", ""))
	if mx and my then
		state.hud.map_pos = { x = mx, y = my }
	end
	local gx = tonumber(H.upd_kv_get("hud_gpm_x", ""))
	local gy = tonumber(H.upd_kv_get("hud_gpm_y", ""))
	if gx and gy then
		if gx == 20 and gy == 166 then
			state.hud.gpm_pos = { x = 320, y = 52 }
		else
			state.hud.gpm_pos = { x = gx, y = gy }
		end
	end
	local dx = tonumber(H.upd_kv_get("dodge_panel_x", ""))
	local dy = tonumber(H.upd_kv_get("dodge_panel_y", ""))
	if dx and dy then
		state.dodge.panel_pos = { x = dx, y = dy }
	end
	local cx = tonumber(H.upd_kv_get("hud_combat_x", ""))
	local cy = tonumber(H.upd_kv_get("hud_combat_y", ""))
	if cx and cy then
		state.hud.combat_pos = { x = cx, y = cy }
	end
	local bx = tonumber(H.upd_kv_get("hud_builder_x", ""))
	local by = tonumber(H.upd_kv_get("hud_builder_y", ""))
	if bx and by then
		state.hud.builder_pos = { x = bx, y = by }
	end
	local dg_str = tostring(H.upd_kv_get("dodge_off", "") or "")
	state.dodge.off = {}
	for k in dg_str:gmatch("[^,]+") do
		state.dodge.off[k] = true
	end
	state.dodge.off_loaded = true
	if H.upd_kv_get("vis_esp_mig_v1", "") ~= "1" then
		H.upd_kv_set("vis_esp_mig_v1", "1")
		if ui.vis_enemy_rings then ui.vis_enemy_rings:Set(false) end
	end
end

function H.dodge_is_off(hero_name, key)
	H.load_farm_prefs()
	if not hero_name or not key then return false end
	return state.dodge.off[hero_name .. ":" .. key] == true
end

function H.dodge_set_off(hero_name, key, val)
	H.load_farm_prefs()
	if not hero_name or not key then return end
	local k = hero_name .. ":" .. key
	state.dodge.off[k] = val and true or nil
	local list = {}
	for entry, off in pairs(state.dodge.off) do
		if off then list[#list + 1] = entry end
	end
	table.sort(list)
	H.upd_kv_set("dodge_off", table.concat(list, ","))
end

function H.camp_team_from_pos(pos, raw_team)
	if pos then
		if pos.y < -3000 then
			return Enum.TeamNum.TEAM_RADIANT
		elseif pos.y > 3000 then
			return Enum.TeamNum.TEAM_DIRE
		end
	end
	if raw_team == Enum.TeamNum.TEAM_RADIANT or raw_team == Enum.TeamNum.TEAM_DIRE then
		return raw_team
	end
	if pos then
		return ((pos.x + pos.y) < 0) and Enum.TeamNum.TEAM_RADIANT or Enum.TeamNum.TEAM_DIRE
	end
	return Enum.TeamNum.TEAM_RADIANT
end

function H.camp_pref_key(team)
	return (team == Enum.TeamNum.TEAM_DIRE) and "camp_disabled_dir_v4" or "camp_disabled_rad_v4"
end

function H.is_outer_sidelane_pair(p)
	if not p or not p.pos then return false end
	return math.abs(p.pos.x - p.pos.y) >= 10500
end

function H.apply_smart_side_defaults(team)
	local f = state.farm
	local in_good = {}
	for i = 1, #f.pairs do
		local p = f.pairs[i]
		if p.team == team and not H.is_outer_sidelane_pair(p) then
			in_good[p.c1.id] = true
			in_good[p.c2.id] = true
		end
	end
	for i = 1, #f.camps do
		local c = f.camps[i]
		if c.team == team and c.pos and math.abs(c.pos.x - c.pos.y) < 8200 then
			in_good[c.id] = true
		end
	end
	f.camp_disabled = {}
	for i = 1, #f.camps do
		local c = f.camps[i]
		if not in_good[c.id] then
			f.camp_disabled[c.id] = true
		end
	end
end

function H.load_side_camp_prefs(team)
	local f = state.farm
	local key = H.camp_pref_key(team)
	local raw = H.upd_kv_get(key, nil)
	if raw == nil or raw == "" then
		H.apply_smart_side_defaults(team)
		return
	end
	f.camp_disabled = {}
	if raw ~= "__ALL_ON__" then
		for cid in tostring(raw):gmatch("[^,]+") do
			f.camp_disabled[cid] = true
		end
	end
end

function H.save_camp_disabled()
	local f = state.farm
	local list = {}
	for cid, off in pairs(f.camp_disabled) do
		if off then list[#list + 1] = cid end
	end
	table.sort(list)
	local key = H.camp_pref_key(f.my_team or Enum.TeamNum.TEAM_RADIANT)
	H.upd_kv_set(key, (#list > 0) and table.concat(list, ",") or "__ALL_ON__")
end

function H.save_lane_disabled()
	local list = {}
	for ln = 1, 3 do
		if state.farm.lane_disabled[ln] then list[#list + 1] = tostring(ln) end
	end
	H.upd_kv_set("lane_disabled", table.concat(list, ","))
end

function H.save_hud_pos()
	H.upd_kv_set("hud_status_x", math.floor(state.hud.status_pos.x))
	H.upd_kv_set("hud_status_y", math.floor(state.hud.status_pos.y))
	H.upd_kv_set("hud_status_right", state.hud.status_right and "1" or "0")
	H.upd_kv_set("hud_status_folded", state.hud.status_folded and "1" or "0")
	H.upd_kv_set("hud_map_x", math.floor(state.hud.map_pos.x))
	H.upd_kv_set("hud_map_y", math.floor(state.hud.map_pos.y))
	H.upd_kv_set("hud_gpm_x", math.floor(state.hud.gpm_pos.x))
	H.upd_kv_set("hud_gpm_y", math.floor(state.hud.gpm_pos.y))
	H.upd_kv_set("dodge_panel_x", math.floor(state.dodge.panel_pos.x))
	H.upd_kv_set("dodge_panel_y", math.floor(state.dodge.panel_pos.y))
	H.upd_kv_set("hud_combat_x", math.floor(state.hud.combat_pos.x))
	H.upd_kv_set("hud_combat_y", math.floor(state.hud.combat_pos.y))
	H.upd_kv_set("hud_builder_x", math.floor(state.hud.builder_pos.x))
	H.upd_kv_set("hud_builder_y", math.floor(state.hud.builder_pos.y))
end

function H.is_open_stand(pos)
	if not H.is_traversable_clean(pos) then return false end
	local ok = 0
	local offs = { { 55, 0 }, { -55, 0 }, { 0, 55 }, { 0, -55 } }
	for i = 1, 4 do
		local p = H.vec_ground(pos.x + offs[i][1], pos.y + offs[i][2], pos.z)
		if H.is_traversable_clean(p) then
			ok = ok + 1
		end
	end
	return ok >= 3
end

function H.compute_camp_stand_and_pull(pos, box, fpos)
	local stand = pos
	local stack_wait = pos
	local pull = pos
	local bx, by = pos.x, pos.y
	local fx, fy = fpos.x, fpos.y
	local dx, dy = H.norm2d(fx - bx, fy - by)
	local angles = { 0, 0.52, -0.52, 1.05, -1.05, 1.57, -1.57, 2.2, -2.2, 3.14 }

	local function out_of_box(px, py, pad)
		if not box or not box.min or not box.max then return true end
		return px < (box.min.x - pad) or px > (box.max.x + pad) or py < (box.min.y - pad) or py > (box.max.y + pad)
	end

	local dists = { 520, 470, 580, 420 }
	local found_stand = false
	for pass = 1, 2 do
		if found_stand then break end
		local pad = (pass == 1) and 85 or 40
		local req_open = (pass == 1)
		for di = 1, #dists do
			if found_stand then break end
			local r = dists[di]
			for ai = 1, #angles do
				local a = angles[ai]
				local ca, sa = math.cos(a), math.sin(a)
				local vx = dx * ca - dy * sa
				local vy = dx * sa + dy * ca
				local px, py = bx + vx * r, by + vy * r
				if out_of_box(px, py, pad) then
					local cand = H.vec_ground(px, py, pos.z)
					if (req_open and H.is_open_stand(cand)) or ((not req_open) and H.is_traversable_clean(cand)) then
						stand = cand
						found_stand = true
						break
					end
				end
			end
		end
	end

	local w_dists = { 430, 390, 470, 350 }
	local found_wait = false
	for pass = 1, 2 do
		if found_wait then break end
		local pad = (pass == 1) and 35 or 8
		for di = 1, #w_dists do
			if found_wait then break end
			local r = w_dists[di]
			for ai = 1, #angles do
				local a = angles[ai]
				local ca, sa = math.cos(a), math.sin(a)
				local vx = dx * ca - dy * sa
				local vy = dx * sa + dy * ca
				local px, py = bx + vx * r, by + vy * r
				if pass == 2 or out_of_box(px, py, pad) then
					local cand = H.vec_ground(px, py, pos.z)
					if H.is_traversable_clean(cand) then
						stack_wait = cand
						found_wait = true
						break
					end
				end
			end
		end
	end

	local p_dists = { 1320, 1420, 1200, 1080, 940 }
	local best_pull_d = 999999
	for pass = 1, 2 do
		if pull ~= pos then break end
		local req_line = (pass == 1)
		local b_pad = (pass == 1) and 420 or 260
		for di = 1, #p_dists do
			local r = p_dists[di]
			for ai = 0, 15 do
				local a = (ai / 16) * math.pi * 2
				local ca, sa = math.cos(a), math.sin(a)
				local vx = dx * ca - dy * sa
				local vy = dx * sa + dy * ca
				local px, py = bx + vx * r, by + vy * r
				if out_of_box(px, py, b_pad) then
					local cand = H.vec_ground(px, py, pos.z)
					if H.is_traversable_clean(cand) and (not req_line or H.is_line_traversable(pos, cand)) then
						local df = H.dist2d(cand, fpos)
						if df < best_pull_d then
							best_pull_d = df
							pull = cand
						end
					end
				end
			end
			if pull ~= pos then break end
		end
	end
	return stand, pull, stack_wait
end

function H.march_cheb_dist(pt, cast_pos, fx, fy)
	local rx = pt.x - cast_pos.x
	local ry = pt.y - cast_pos.y
	local along = math.abs(rx * fx + ry * fy)
	local perp = math.abs(-rx * fy + ry * fx)
	return math.max(along, perp)
end

function H.point_inside_march(pt, cast_pos, fx, fy, margin)
	local half = K.MARCH_HALF - (margin or 120)
	return H.march_cheb_dist(pt, cast_pos, fx, fy) <= half
end

function H.build_double_pairs()
	local f = state.farm
	local camps = f.camps
	local pairs_out = {}
	local cands = {}
	for i = 1, #camps do
		for j = i + 1, #camps do
			local c1, c2 = camps[i], camps[j]
			local d = H.dist2d(c1.pos, c2.pos)
			if d <= K.PAIR_MAX_DIST and c1.team == c2.team then
				local has_anc = (c1.tier == 3 or c2.tier == 3) and 1 or 0
				local has_lg = (c1.tier == 2 or c2.tier == 2) and 1 or 0
				cands[#cands + 1] = { c1 = c1, c2 = c2, d = d, has_anc = has_anc, has_lg = has_lg, pri = has_anc * 1000 + has_lg * 200 - d * 0.25 }
			end
		end
	end
	table.sort(cands, function(a, b) return a.pri > b.pri end)
	local inv_sq2 = 0.70710678
	local rings = { 0, 65, 130, 195, 260, 330, 410, 490 }
	local rings_anc = { 0, 100, 200, 300, 400, 500, 600, 700, 780, 860 }
	local ang_count = 24
	local fpos_rad = Vector(-7456, -6938, 393)
	local fpos_dir = Vector(7408, 6848, 377)
	local watch_towers = {}
	local all_st = NPCs.GetAll(Enum.UnitTypeFlags.TYPE_STRUCTURE) or {}
	for si = 1, #all_st do
		local st = all_st[si]
		if st and Entity.IsAlive(st) and NPC.GetUnitName(st) == "npc_dota_watch_tower" then
			local sp = Entity.GetAbsOrigin(st)
			if sp then watch_towers[#watch_towers + 1] = sp end
		end
	end
	local built_by_team = {}
	local open_cache = {}
	local trav_cache = {}
	local function nav_ok_cached(cand, req_open)
		local gk = math.floor(cand.x / 32) * 65536 + math.floor(cand.y / 32)
		if req_open then
			local v = open_cache[gk]
			if v == nil then
				v = H.is_open_stand(cand) == true
				open_cache[gk] = v
				if v then trav_cache[gk] = true end
			end
			return v
		else
			local v = trav_cache[gk]
			if v == nil then
				v = H.is_traversable_clean(cand) == true
				trav_cache[gk] = v
			end
			return v
		end
	end
	for ci = 1, #cands do
		local c1, c2 = cands[ci].c1, cands[ci].c2
		if true then
			local mx = (c1.pos.x + c2.pos.x) * 0.5
			local my = (c1.pos.y + c2.pos.y) * 0.5
			local mz = (c1.pos.z + c2.pos.z) * 0.5
			local dx_c, dy_c = H.norm2d(c2.pos.x - c1.pos.x, c2.pos.y - c1.pos.y)
			local px_c, py_c = -dy_c, dx_c
			local c22, s22 = 0.9272, 0.3746
			local base_diag = {
				{ dx_c * inv_sq2 + px_c * inv_sq2, dy_c * inv_sq2 + py_c * inv_sq2, 1, 1, false },
				{ dx_c * inv_sq2 - px_c * inv_sq2, dy_c * inv_sq2 - py_c * inv_sq2, 1, -1, false },
				{ -dx_c * inv_sq2 + px_c * inv_sq2, -dy_c * inv_sq2 + py_c * inv_sq2, -1, 1, false },
				{ -dx_c * inv_sq2 - px_c * inv_sq2, -dy_c * inv_sq2 - py_c * inv_sq2, -1, -1, false },
				{ dx_c * c22 + px_c * s22, dy_c * c22 + py_c * s22, 1, 1, true },
				{ dx_c * c22 - px_c * s22, dy_c * c22 - py_c * s22, 1, -1, true },
				{ -dx_c * c22 + px_c * s22, -dy_c * c22 + py_c * s22, -1, 1, true },
				{ -dx_c * c22 - px_c * s22, -dy_c * c22 - py_c * s22, -1, -1, true },
			}
			local anc_pos = (c1.tier == 3 and c1.pos) or (c2.tier == 3 and c2.pos) or nil
			local home_fp_p = ((mx + my) < 0) and fpos_rad or fpos_dir
			local use_rings = anc_pos and rings_anc or rings
			local best_stand = nil
			local best_dirs = nil
			local best_score = -999999
			local best_worst = 9999
			local safe_stand = nil
			local safe_dirs = nil
			local safe_score = -999999
			for pass = 1, 2 do
				if best_stand and (not anc_pos or safe_stand) then break end
				local box_pad = (pass == 1) and 85 or 45
				local disc_m = (pass == 1) and (anc_pos and 135 or 165) or (anc_pos and 85 or 95)
				local req_open = (pass == 1)
				for ri = 1, #use_rings do
					local rad = use_rings[ri]
					local steps = (rad == 0) and 1 or ang_count
					for ai = 0, steps - 1 do
						local ang = (ai / ang_count) * math.pi * 2
						local cx = mx + math.cos(ang) * rad
						local cy = my + math.sin(ang) * rad
						local cand = H.vec_ground(cx, cy, mz)
						if not H.is_inside_any_camp_box(cand, box_pad) and nav_ok_cached(cand, req_open) then
							local valid_dirs = {}
							for di = 1, #base_diag do
								local dvec = base_diag[di]
								local proj = (mx - cand.x) * dvec[1] + (my - cand.y) * dvec[2]
								local off = H.clamp(proj, 35, 290)
								local cast_p = Vector(cand.x + dvec[1] * off, cand.y + dvec[2] * off, cand.z)
								local w1 = H.march_cheb_dist(c1.pos, cast_p, dvec[1], dvec[2])
								local w2 = H.march_cheb_dist(c2.pos, cast_p, dvec[1], dvec[2])
								local wmax = (w1 > w2) and w1 or w2
								if wmax <= (K.MARCH_HALF - disc_m) then
									valid_dirs[#valid_dirs + 1] = { x = dvec[1], y = dvec[2], off = off, w1 = w1, w2 = w2, wmax = wmax, fwd = dvec[3], cr = dvec[4], acute = dvec[5] }
								end
							end
							local best_cr_sc = -999999
							local has_cross = false
							local cross_worst = 9999
							local best_single_w = 9999
							local distinct_cnt = 0
							local kept_u = {}
							for vi = 1, #valid_dirs do
								local dv = valid_dirs[vi]
								if dv.wmax < best_single_w then best_single_w = dv.wmax end
								local dup_u = false
								for ki = 1, #kept_u do
									if (dv.x * kept_u[ki].x + dv.y * kept_u[ki].y) > 0.72 then
										dup_u = true
										break
									end
								end
								if not dup_u then
									kept_u[#kept_u + 1] = dv
									distinct_cnt = distinct_cnt + 1
								end
							end
							for vi = 1, #valid_dirs do
								local d1v = valid_dirs[vi]
								for vj = vi + 1, #valid_dirs do
									local d2v = valid_dirs[vj]
									local dot = d1v.x * d2v.x + d1v.y * d2v.y
									if dot <= 0.50 then
										local pw = (d1v.wmax > d2v.wmax) and d1v.wmax or d2v.wmax
										local cb = (math.abs(dot) <= 0.28) and 520 or ((dot >= -0.50) and 280 or 160)
										local asym_p = math.abs(d1v.w1 - d1v.w2) + math.abs(d2v.w1 - d2v.w2)
										local psc = cb + (K.MARCH_HALF - pw) * 1.45 - asym_p * (anc_pos and 0.20 or 0.45)
										if psc > best_cr_sc then
											best_cr_sc = psc
											has_cross = true
											cross_worst = pw
										end
									end
								end
							end
							local cand_ok = has_cross or (pass == 2 and #valid_dirs >= 1)
							if cand_ok then
								local d1_c = H.dist2d(cand, c1.pos)
								local d2_c = H.dist2d(cand, c2.pos)
								local dist_bal = anc_pos and 0 or (math.abs(d1_c - d2_c) * 0.42)
								local base_sc = has_cross
									and (best_cr_sc + 950 + math.min(distinct_cnt, 4) * 35 - dist_bal)
									or ((K.MARCH_HALF - best_single_w) - dist_bal)
								local worst_eff = has_cross and cross_worst or best_single_w
								if d1_c < 330 or d2_c < 330 then
									base_sc = base_sc - 180
								end
								if not best_stand or pass == 1 then
									local sc = base_sc - rad * (anc_pos and 0.06 or 0.14)
									if anc_pos then
										local da = H.dist2d(cand, anc_pos)
										if da < 460 then sc = sc - 520
										elseif da < 540 then sc = sc - 150
										elseif da <= 710 then sc = sc + 280
										else sc = sc + 40 end
										sc = sc - H.dist2d(cand, home_fp_p) * 0.035
									end
									if sc > best_score then
										best_score = sc
										best_stand = cand
										best_dirs = valid_dirs
										best_worst = worst_eff
									end
								end
								if anc_pos and (not safe_stand or pass == 1) then
									local da = H.dist2d(cand, anc_pos)
									local sc_s = base_sc - rad * 0.02 - H.dist2d(cand, home_fp_p) * 0.04
									if da < 620 then sc_s = sc_s - 650
									elseif da < 740 then sc_s = sc_s - 160
									elseif da <= 980 then sc_s = sc_s + 420
									else sc_s = sc_s + 160 end
									if sc_s > safe_score then
										safe_score = sc_s
										safe_stand = cand
										safe_dirs = valid_dirs
									end
								end
							end
						end
					end
				end
			end
			if best_stand and best_dirs and #best_dirs >= 1 then
				local team = (c1.team == c2.team) and c1.team or ((mx + my < 0) and Enum.TeamNum.TEAM_RADIANT or Enum.TeamNum.TEAM_DIRE)
				local home_fp = (team == Enum.TeamNum.TEAM_RADIANT) and fpos_rad or fpos_dir
				local is_tri_pair = (c1.tier == 3 or c2.tier == 3)
				local pair_dist = H.dist2d(c1.pos, c2.pos)
				local function order_pair_dirs(st_p, d_list)
					if not d_list or #d_list == 0 then return d_list end
					local function dir_rank(dv)
						local wm = dv.wmax or 700
						local asym = (dv.w1 and dv.w2) and math.abs(dv.w1 - dv.w2) * 0.25 or 0
						local ac_b = (dv.acute and wm <= 650) and 40 or 0
						return (K.MARCH_HALF - wm) - asym + ac_b
					end
					local sorted_d = {}
					for di = 1, #d_list do sorted_d[di] = d_list[di] end
					table.sort(sorted_d, function(a, b) return dir_rank(a) > dir_rank(b) end)
					local uniq = {}
					for di = 1, #sorted_d do
						local dv = sorted_d[di]
						local dup = false
						for ui_d = 1, #uniq do
							if (dv.x * uniq[ui_d].x + dv.y * uniq[ui_d].y) > 0.72 then
								dup = true
								break
							end
						end
						if not dup then
							uniq[#uniq + 1] = dv
						end
					end
					if #uniq < 2 and st_p then
						local d0 = uniq[1]
						local perp_cands = {
							{ -d0.y, d0.x },
							{ d0.y, -d0.x },
							{ -d0.x, -d0.y },
						}
						local best_fb, best_fb_w = nil, 9999
						for pi = 1, #perp_cands do
							local vx, vy = perp_cands[pi][1], perp_cands[pi][2]
							local prj = (mx - st_p.x) * vx + (my - st_p.y) * vy
							local of = H.clamp(prj, 35, 290)
							local cp = Vector(st_p.x + vx * of, st_p.y + vy * of, st_p.z)
							local w1 = H.march_cheb_dist(c1.pos, cp, vx, vy)
							local w2 = H.march_cheb_dist(c2.pos, cp, vx, vy)
							local wm = (w1 > w2) and w1 or w2
							if wm <= (K.MARCH_HALF - 50) and wm < best_fb_w then
								best_fb_w = wm
								best_fb = { x = vx, y = vy, off = of, w1 = w1, w2 = w2, wmax = wm, fwd = -d0.fwd, cr = -d0.cr, acute = false }
							end
						end
						if best_fb then
							uniq[#uniq + 1] = best_fb
						end
					end
					if #uniq < 2 then return uniq end
					local b1, b2, best_p = uniq[1], uniq[2], -999999
					for i = 1, #uniq do
						for j = i + 1, #uniq do
							local a, b = uniq[i], uniq[j]
							local dot = a.x * b.x + a.y * b.y
							local cb = (math.abs(dot) <= 0.28) and 600 or ((dot <= 0.50) and ((dot >= -0.50) and 320 or 220) or -900)
							local psc = dir_rank(a) + dir_rank(b) + cb
							if psc > best_p then
								best_p = psc
								if dir_rank(a) >= dir_rank(b) then
									b1, b2 = a, b
								else
									b1, b2 = b, a
								end
							end
						end
					end
					local out_d = { b1, b2 }
					local used_o = { [b1] = true, [b2] = true }
					while #out_d < 4 do
						local prev = out_d[#out_d]
						local nxt_d, nxt_sc = nil, -999999
						for di = 1, #uniq do
							local dv = uniq[di]
							if not used_o[dv] then
								local dot = dv.x * prev.x + dv.y * prev.y
								if dot <= 0.55 then
									local cb = (math.abs(dot) <= 0.28) and 400 or 150
									local sc = dir_rank(dv) + cb
									if sc > nxt_sc then
										nxt_sc = sc
										nxt_d = dv
									end
								end
							end
						end
						if not nxt_d then break end
						used_o[nxt_d] = true
						out_d[#out_d + 1] = nxt_d
					end
					return out_d
				end
				best_dirs = order_pair_dirs(best_stand, best_dirs)
				local stack_stand = best_stand
				local pair_pull = best_stand
				if is_tri_pair then
					local is_rad_tri = (team == Enum.TeamNum.TEAM_RADIANT)
					local ref_tx = is_rad_tri and 0.82 or -0.82
					local ref_ty = is_rad_tri and -0.57 or 0.57
					local tx, ty = px_c, py_c
					if (tx * ref_tx + ty * ref_ty) < 0 then
						tx, ty = -tx, -ty
					end
					local op_pos = nil
					local op_best_d = 1500
					for wi = 1, #watch_towers do
						local dw = H.dist2d(watch_towers[wi], Vector(mx, my, mz))
						if dw < op_best_d then
							op_best_d = dw
							op_pos = watch_towers[wi]
						end
					end

					local tri_safe = nil
					local tri_safe_dir = nil
					local tri_safe_sc = -999999
					local safe_cands = {}
					local r_outs = { 460, 520, 580, 640, 700, 760, 820 }
					local a_outs = { 0, 0.12, -0.12, 0.24, -0.24, 0.36, -0.36, 0.50, -0.50, 0.65, -0.65 }
					for ri = 1, #r_outs do
						local ro = r_outs[ri]
						for ai = 1, #a_outs do
							local a = a_outs[ai]
							local ca, sa = math.cos(a), math.sin(a)
							local vx = tx * ca - ty * sa
							local vy = tx * sa + ty * ca
							safe_cands[#safe_cands + 1] = H.vec_ground(mx + vx * ro, my + vy * ro, mz)
						end
					end
					if op_pos then
						local r_ops = is_rad_tri and { 180, 235, 290, 345 } or { 105, 140, 180, 220 }
						for ri = 1, #r_ops do
							local ro = r_ops[ri]
							for ai = 0, 15 do
								local a = (ai / 16) * math.pi * 2
								safe_cands[#safe_cands + 1] = H.vec_ground(op_pos.x + math.cos(a) * ro, op_pos.y + math.sin(a) * ro, op_pos.z)
							end
						end
					end
					local offs_try = { 285, 255, 220 }
					for sci = 1, #safe_cands do
						local cand = safe_cands[sci]
						local clear_op = (not op_pos) or (H.dist2d(cand, op_pos) >= 82)
						if clear_op and H.is_traversable_clean(cand) and not H.is_inside_any_camp_box(cand, 40) then
							local d1_s = H.dist2d(cand, c1.pos)
							local d2_s = H.dist2d(cand, c2.pos)
							local da_s = anc_pos and H.dist2d(cand, anc_pos) or math.min(d1_s, d2_s)
							if da_s >= 640 and d1_s >= 600 and d2_s >= 600 then
								local fx_s, fy_s = H.norm2d(mx - cand.x, my - cand.y)
								local chosen_off = nil
								local chosen_wmax = 9999
								local chosen_asym = 9999
								for oi = 1, #offs_try do
									local of = offs_try[oi]
									local cp_s = Vector(cand.x + fx_s * of, cand.y + fy_s * of, cand.z)
									local w1_s = H.march_cheb_dist(c1.pos, cp_s, fx_s, fy_s)
									local w2_s = H.march_cheb_dist(c2.pos, cp_s, fx_s, fy_s)
									local wm = (w1_s > w2_s) and w1_s or w2_s
									if wm <= (K.MARCH_HALF - 40) then
										chosen_off = of
										chosen_wmax = wm
										chosen_asym = math.abs(w1_s - w2_s)
										break
									end
								end
								if chosen_off then
									local ox_n, oy_n = H.norm2d(cand.x - mx, cand.y - my)
									local dot_out = ox_n * tx + oy_n * ty
									local da_b = (da_s >= 780 and da_s <= 980) and 620 or ((da_s >= 700) and 380 or 220)
									local op_b = 0
									if op_pos then
										local d_op = H.dist2d(cand, op_pos)
										if is_rad_tri then
											if d_op >= 170 and d_op <= 360 and cand.x >= (op_pos.x + 80) then
												op_b = 540
											end
										else
											if d_op <= 220 and cand.x <= (op_pos.x + 55) then
												op_b = 540
											end
										end
									end
									local sc_tr = da_b + op_b + dot_out * 220 + (K.MARCH_HALF - chosen_wmax) * 0.9 - chosen_asym * 0.45
									if sc_tr > tri_safe_sc then
										tri_safe_sc = sc_tr
										tri_safe = cand
										tri_safe_dir = { { x = fx_s, y = fy_s, off = chosen_off } }
									end
								end
							end
						end
					end
					if tri_safe and tri_safe_dir then
						safe_stand = tri_safe
						safe_dirs = tri_safe_dir
					elseif safe_stand and safe_dirs then
						local fx_fb, fy_fb = H.norm2d(mx - safe_stand.x, my - safe_stand.y)
						safe_dirs = { { x = fx_fb, y = fy_fb, off = 260 } }
					end

					local best_st_pt = nil
					local best_st_pt_sc = -999999
					local r_sts = { 220, 280, 160, 340, 110, 400 }
					local a_sts = { 0, 0.12, -0.12, 0.24, -0.24, 0.36, -0.36 }
					for ri = 1, #r_sts do
						local rs = r_sts[ri]
						for ai = 1, #a_sts do
							local a = a_sts[ai]
							local ca, sa = math.cos(a), math.sin(a)
							local vx = tx * ca - ty * sa
							local vy = tx * sa + ty * ca
							local cand_s = H.vec_ground(mx + vx * rs, my + vy * rs, mz)
							local clr_o = (not op_pos) or (H.dist2d(cand_s, op_pos) >= 85)
							if clr_o and H.is_traversable_clean(cand_s) and not H.is_inside_any_camp_box(cand_s, 45) then
								local d1_st = H.dist2d(cand_s, c1.pos)
								local d2_st = H.dist2d(cand_s, c2.pos)
								local cp_chk = Vector(cand_s.x + tx * 260, cand_s.y + ty * 260, cand_s.z)
								local w1_st = H.march_cheb_dist(c1.pos, cp_chk, tx, ty)
								local w2_st = H.march_cheb_dist(c2.pos, cp_chk, tx, ty)
								local wm_st = (w1_st > w2_st) and w1_st or w2_st
								if wm_st <= (K.MARCH_HALF - 55) then
									local op_st_b = 0
									if op_pos and not is_rad_tri then
										local d_op_s = H.dist2d(cand_s, op_pos)
										if d_op_s >= 160 and d_op_s <= 340 and cand_s.x >= (op_pos.x + 60) and cand_s.y <= (op_pos.y - 40) then
											op_st_b = 260
										end
									end
									local sc_sp = (K.MARCH_HALF - wm_st) - math.abs(d1_st - d2_st) * 1.4 - math.abs(a) * 180 + op_st_b
									if sc_sp > best_st_pt_sc then
										best_st_pt_sc = sc_sp
										best_st_pt = cand_s
									end
								end
							end
						end
					end
					if best_st_pt then
						stack_stand = best_st_pt
					end

					local tri_dists = { 1850, 1750, 1950, 1650, 1550, 1450 }
					local tri_angs = { 0, 0.16, -0.16, 0.32, -0.32, 0.48, -0.48, 0.65, -0.65 }
					local best_tri_sc = -999999
					for pdi = 1, #tri_dists do
						local pr = tri_dists[pdi]
						for pai = 1, #tri_angs do
							local pa = tri_angs[pai]
							local ca, sa = math.cos(pa), math.sin(pa)
							local vx = tx * ca - ty * sa
							local vy = tx * sa + ty * ca
							local cand_p = H.vec_ground(stack_stand.x + vx * pr, stack_stand.y + vy * pr, stack_stand.z)
							if H.is_traversable_clean(cand_p) and not H.is_inside_any_camp_box(cand_p, 45) and H.dist2d(cand_p, c1.pos) >= 1500 and H.dist2d(cand_p, c2.pos) >= 1500 then
								local pd_walk = H.path_dist(stack_stand, cand_p)
								if pd_walk <= pr * 1.65 then
									local lg_bonus = (is_rad_tri and cand_p.z < (stack_stand.z - 50)) and 320 or 0
									local align_b = (vx * ref_tx + vy * ref_ty) * 320
									local sc_t = pr + lg_bonus + align_b - math.abs(pa) * 340 - math.max(0, pd_walk - pr) * 0.55
									if sc_t > best_tri_sc then
										best_tri_sc = sc_t
										pair_pull = cand_p
									end
								end
							end
						end
					end
				elseif safe_stand and safe_dirs then
					safe_dirs = order_pair_dirs(safe_stand, safe_dirs)
				end
				if pair_pull == best_stand then
					local pfx, pfy = H.norm2d(home_fp.x - best_stand.x, home_fp.y - best_stand.y)
					local d1x, d1y = H.norm2d(c1.pos.x - best_stand.x, c1.pos.y - best_stand.y)
					local d2x, d2y = H.norm2d(c2.pos.x - best_stand.x, c2.pos.y - best_stand.y)
					local best_p_sc = -999999
					local pdists = { 1650, 1550, 1750, 1450, 1350 }
					for pdi = 1, #pdists do
						local pr = pdists[pdi]
						for pai = 0, 15 do
							local pa = (pai / 16) * math.pi * 2
							local ca, sa = math.cos(pa), math.sin(pa)
							local vx = pfx * ca - pfy * sa
							local vy = pfx * sa + pfy * ca
							local cand_p = H.vec_ground(best_stand.x + vx * pr, best_stand.y + vy * pr, best_stand.z)
							if H.is_traversable_clean(cand_p) and not H.is_inside_any_camp_box(cand_p, 45) and H.dist2d(cand_p, c1.pos) >= 1350 and H.dist2d(cand_p, c2.pos) >= 1350 then
								local pd_walk = H.path_dist(best_stand, cand_p)
								if pd_walk <= pr * 1.65 then
									local pass_camp = (vx * d1x + vy * d1y) > 0.72 or (vx * d2x + vy * d2y) > 0.72
									local sc_p = (H.dist2d(cand_p, c1.pos) + H.dist2d(cand_p, c2.pos)) * 0.35 - H.dist2d(cand_p, home_fp) * 0.45 - (pass_camp and 900 or 0) - math.max(0, pd_walk - pr) * 0.4
									if sc_p > best_p_sc then
										best_p_sc = sc_p
										pair_pull = cand_p
									end
								end
							end
						end
					end
				end
				local pul_x, pul_y = H.norm2d(pair_pull.x - stack_stand.x, pair_pull.y - stack_stand.y)
				local sx0, sy0 = px_c, py_c
				if (sx0 * pul_x + sy0 * pul_y) < 0 then
					sx0, sy0 = -sx0, -sy0
				end
				local stack_dir = nil
				local best_st_sc = -999999
				local st_angs = { 0, 0.14, -0.14, 0.28, -0.28, 0.42, -0.42, 0.60, -0.60 }
				for ai = 1, #st_angs do
					local a = st_angs[ai]
					local ca, sa = math.cos(a), math.sin(a)
					local sx = sx0 * ca - sy0 * sa
					local sy = sx0 * sa + sy0 * ca
					local proj = (mx - stack_stand.x) * sx + (my - stack_stand.y) * sy
					local off = H.clamp(proj + 260, 140, 285)
					local cp = Vector(stack_stand.x + sx * off, stack_stand.y + sy * off, stack_stand.z)
					local wmax = math.max(H.march_cheb_dist(c1.pos, cp, sx, sy), H.march_cheb_dist(c2.pos, cp, sx, sy))
					if wmax <= (K.MARCH_HALF - 55) then
						local p1 = (c1.pos.x - cp.x) * sx + (c1.pos.y - cp.y) * sy
						local p2 = (c2.pos.x - cp.x) * sx + (c2.pos.y - cp.y) * sy
						local sync_pen = math.abs(p1 - p2) * 0.90 + math.max(p1, p2) * 0.45
						local sc_s = (sx * pul_x + sy * pul_y) * 240 + (K.MARCH_HALF - wmax) - sync_pen - math.abs(a) * 140
						if sc_s > best_st_sc then
							best_st_sc = sc_s
							stack_dir = { x = sx, y = sy, off = off }
						end
					end
				end
				if not stack_dir then
					local best_dvec = best_dirs[1]
					local best_dot = -9
					for di = 1, #best_dirs do
						local dv = best_dirs[di]
						local dt_v = dv.x * pul_x + dv.y * pul_y
						if dt_v > best_dot then
							best_dot = dt_v
							best_dvec = dv
						end
					end
					local push_off = H.clamp((best_dvec.off or 150) + 120, 120, 285)
					local cp_p = Vector(stack_stand.x + best_dvec.x * push_off, stack_stand.y + best_dvec.y * push_off, stack_stand.z)
					local w_p = math.max(H.march_cheb_dist(c1.pos, cp_p, best_dvec.x, best_dvec.y), H.march_cheb_dist(c2.pos, cp_p, best_dvec.x, best_dvec.y))
					local use_off = (w_p <= (K.MARCH_HALF - 55)) and push_off or best_dvec.off
					stack_dir = { x = best_dvec.x, y = best_dvec.y, off = use_off }
				end
				local has_cross_p = (#best_dirs >= 2 and (best_dirs[1].x * best_dirs[2].x + best_dirs[1].y * best_dirs[2].y) <= 0.50) and 1 or 0
				local edge_w = 100000
					+ (cands[ci].has_anc * 20000)
					+ (has_cross_p * 2500)
					+ (cands[ci].has_lg * 400)
					- (cands[ci].d * 0.5)
					- (best_worst * 0.3)
				local rec_p = {
					id = "pair_" .. c1.id .. "_" .. c2.id,
					c1 = c1,
					c2 = c2,
					stand_pos = best_stand,
					stand_pos_safe = (anc_pos and safe_stand and safe_dirs and #safe_dirs >= 1) and safe_stand or nil,
					dirs_safe = (anc_pos and safe_stand and safe_dirs and #safe_dirs >= 1) and safe_dirs or nil,
					cast_off_safe = (anc_pos and safe_stand and safe_dirs and safe_dirs[1]) and safe_dirs[1].off or nil,
					stack_stand_pos = stack_stand,
					pull_pos = pair_pull,
					pos = Vector(mx, my, mz),
					cast_off = best_dirs[1].off,
					dirs = best_dirs,
					stack_dir = stack_dir,
					team = team,
					margin = math.floor(K.MARCH_HALF - best_worst),
					_match_w = edge_w,
				}
				if not built_by_team[team] then built_by_team[team] = {} end
				built_by_team[team][#built_by_team[team] + 1] = rec_p
			end
		end
	end
	local camp_to_pair = {}
	for _, edges in pairs(built_by_team) do
		table.sort(edges, function(a, b) return (a._match_w or 0) > (b._match_w or 0) end)
		local n_e = #edges
		local suf_ub = {}
		local acc_ub = 0
		for i = n_e, 1, -1 do
			acc_ub = acc_ub + math.max(0, edges[i]._match_w or 0)
			suf_ub[i] = acc_ub
		end
		local best_m_sc = -1e18
		local best_sel = {}
		local cur_sel = {}
		local used_m = {}
		local steps_m = 0
		local function dfs_match(idx, cur_sc)
			steps_m = steps_m + 1
			if steps_m > 4000 then return end
			if idx > n_e then
				if cur_sc > best_m_sc then
					best_m_sc = cur_sc
					best_sel = {}
					for k = 1, #cur_sel do best_sel[k] = cur_sel[k] end
				end
				return
			end
			if (cur_sc + (suf_ub[idx] or 0)) <= best_m_sc then return end
			local e = edges[idx]
			local id1, id2 = e.c1.id, e.c2.id
			if not used_m[id1] and not used_m[id2] then
				used_m[id1] = true
				used_m[id2] = true
				cur_sel[#cur_sel + 1] = e
				dfs_match(idx + 1, cur_sc + (e._match_w or 0))
				cur_sel[#cur_sel] = nil
				used_m[id1] = nil
				used_m[id2] = nil
			end
			dfs_match(idx + 1, cur_sc)
		end
		dfs_match(1, 0)
		for i = 1, #best_sel do
			local p_ok = best_sel[i]
			pairs_out[#pairs_out + 1] = p_ok
			camp_to_pair[p_ok.c1.id] = p_ok
			camp_to_pair[p_ok.c2.id] = p_ok
		end
	end
	f.pairs = pairs_out
	f.camp_to_pair = camp_to_pair
end

function H.init_camps(me)
	local f = state.farm
	if f.camps_init then return end
	H.load_farm_prefs()
	local fpos = H.get_fountains(me)
	local raw = {}
	local function raw_has_near(pos)
		for ri = 1, #raw do
			if H.dist2d(raw[ri].pos, pos) <= 420 then
				return raw[ri]
			end
		end
		return nil
	end
	local jcm = _G and _G["JungleCampsManager"]
	if type(jcm) == "table" and type(jcm.camps) == "table" and #jcm.camps > 0 then
		for i = 1, #jcm.camps do
			local jc = jcm.camps[i]
			if jc and jc.position_ then
				raw[#raw + 1] = {
					index = jc.index_ or i,
					ref = jc.ref,
					jcm = jc,
					team = H.camp_team_from_pos(jc.position_, jc.team_),
					tier = jc.camp_type or 1,
					pos = jc.position_,
					box = jc.box,
				}
			end
		end
	end
	if Camps and type(Camps.GetAll) == "function" then
		local eng_camps = Camps.GetAll() or {}
		for i = 1, #eng_camps do
			local ec = eng_camps[i]
			if ec then
				local p = Entity.GetAbsOrigin(ec)
				local bx = Camp.GetCampBox(ec)
				local ct = Camp.GetType(ec)
				if p then
					local existing = raw_has_near(p)
					if existing then
						if not existing.ref then existing.ref = ec end
						if not existing.box and bx then existing.box = bx end
						if ct and (existing.tier == nil or existing.tier < 0) then existing.tier = ct end
					else
						raw[#raw + 1] = {
							index = #raw + 1,
							ref = ec,
							jcm = nil,
							team = H.camp_team_from_pos(p, nil),
							tier = ct or 1,
							pos = p,
							box = bx,
						}
					end
				end
			end
		end
	end
	if #raw == 0 then
		for i = 1, #K.FALLBACK_CAMPS do
			local fc = K.FALLBACK_CAMPS[i]
			local fp = Vector(fc.x, fc.y, fc.z)
			raw[#raw + 1] = {
				index = i,
				ref = nil,
				jcm = nil,
				team = H.camp_team_from_pos(fp, nil),
				tier = fc.tier,
				pos = fp,
				box = { min = Vector(fc.bmin[1], fc.bmin[2], fc.z - 64), max = Vector(fc.bmax[1], fc.bmax[2], fc.z + 64) },
			}
		end
	end
	f.camps = {}
	f.camp_by_id = {}
	for i = 1, #raw do
		local c = raw[i]
		local cid = H.camp_id_from_pos(c.pos)
		local stand, pull, stack_wait = H.compute_camp_stand_and_pull(c.pos, c.box, fpos)
		local rec = {
			num = i,
			id = cid,
			index = c.index,
			ref = c.ref,
			jcm = c.jcm,
			team = c.team,
			tier = c.tier,
			pos = c.pos,
			box = c.box,
			stand_pos = stand,
			pull_pos = pull,
			stack_wait_pos = stack_wait,
		}
		f.camps[#f.camps + 1] = rec
		f.camp_by_id[cid] = rec
	end
	local s_angles = { 0, 0.52, -0.52, 1.05, -1.05, 1.57, -1.57, 2.2, -2.2, 3.14 }
	local s_dists = { 460, 520, 580 }
	for i = 1, #f.camps do
		local rec = f.camps[i]
		if H.is_inside_any_camp_box(rec.stand_pos, 35) then
			local dx, dy = H.norm2d(fpos.x - rec.pos.x, fpos.y - rec.pos.y)
			local fixed = false
			for di = 1, #s_dists do
				if fixed then break end
				local r = s_dists[di]
				for ai = 1, #s_angles do
					local a = s_angles[ai]
					local ca, sa = math.cos(a), math.sin(a)
					local cand = H.vec_ground(rec.pos.x + (dx * ca - dy * sa) * r, rec.pos.y + (dx * sa + dy * ca) * r, rec.pos.z)
					if H.is_traversable_clean(cand) and not H.is_inside_any_camp_box(cand, 45) then
						rec.stand_pos = cand
						fixed = true
						break
					end
				end
			end
		end
	end
	H.build_double_pairs()
	f.my_team = Entity.GetTeamNum(me)
	H.load_side_camp_prefs(f.my_team)
	f.camps_init = true
	H.log_dbg("Initialized " .. tostring(#f.camps) .. " camps and " .. tostring(#f.pairs) .. " double pairs")
end

function H.refresh_jcm_links()
	local f = state.farm
	local now = GameRules.GetGameTime() or 0
	local jcm = _G and _G["JungleCampsManager"]
	local missing_new = false
	if type(jcm) == "table" and type(jcm.camps) == "table" then
		for i = 1, #jcm.camps do
			local jc = jcm.camps[i]
			if jc and jc.position_ then
				local cid = H.camp_id_from_pos(jc.position_)
				local rec = f.camp_by_id[cid]
				if not rec then
					for ci = 1, #f.camps do
						if H.dist2d(f.camps[ci].pos, jc.position_) <= 420 then
							rec = f.camps[ci]
							break
						end
					end
				end
				if rec then
					rec.jcm = jc
					if jc.ref then rec.ref = jc.ref end
					if jc.box then rec.box = jc.box end
				else
					missing_new = true
				end
			end
		end
	end
	if (not missing_new) and (now - (f.camp_rescan_at or -999)) >= 2.5 and Camps and type(Camps.GetAll) == "function" then
		f.camp_rescan_at = now
		local eng_camps = Camps.GetAll() or {}
		if #eng_camps > #f.camps then
			missing_new = true
		end
	end
	if missing_new and f.camps_init and (now - (f.camp_rebuild_at or -999)) >= 3.0 then
		f.camp_rebuild_at = now
		f.camps_init = false
		if f.target and (f.target.kind == "camp" or f.target.kind == "pair" or f.target.kind == "stack") then
			H.set_farm_target(nil, now)
		end
	end
end

function H.record_march(me, cast_pos, now)
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	if not march then return end
	local lvl = Ability.GetLevel(march)
	if lvl < 1 then return end
	local per_tbl = { 13, 22, 31, 40 }
	local per = Ability.GetLevelSpecialValueFor(march, "damage", lvl)
	if type(per) ~= "number" or per <= 0 then per = per_tbl[lvl] or 40 end
	local dur = Ability.GetLevelSpecialValueFor(march, "duration", lvl)
	if type(dur) ~= "number" or dur <= 0 then dur = 6.0 end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return end
	local dx, dy = H.norm2d(cast_pos.x - me_pos.x, cast_pos.y - me_pos.y)
	local list = state.farm.active_marches
	list[#list + 1] = {
		pos = cast_pos,
		fx = dx,
		fy = dy,
		start = now,
		spawn_end = now + dur,
		full_end = now + dur + 2.4,
		per_robot = per,
		dur = dur,
		amp = H.get_spell_amp(me),
	}
end

function H.prune_marches(now, me)
	local list = state.farm.active_marches
	local march = me and Entity.IsAlive(me) and NPC.GetAbility(me, "tinker_march_of_the_machines") or nil
	local march_ready = march and Ability.IsReady(march) or false
	local rearm_recent = (now - (state.farm.last_rearm_at or -999)) < 3.5
	for i = #list, 1, -1 do
		local m = list[i]
		local age = now - m.start
		local ghost = (not rearm_recent) and march_ready and age >= 0.65 and age < 1.15
		if now > m.full_end or ghost then
			table.remove(list, i)
		end
	end
end

function H.has_active_march_at(pt, now)
	if not pt then return false end
	local list = state.farm.active_marches
	for i = 1, #list do
		local m = list[i]
		if now < (m.full_end - 0.15) and H.point_inside_march(pt, m.pos, m.fx, m.fy, 80) then
			return true
		end
	end
	return false
end

function H.has_fresh_march_at(pt, now, max_age)
	if not pt then return false end
	local list = state.farm.active_marches
	local lim = max_age or 3.6
	for i = 1, #list do
		local m = list[i]
		if now < (m.full_end - 0.6) and (now - m.start) <= lim and H.point_inside_march(pt, m.pos, m.fx, m.fy, 80) then
			return true
		end
	end
	return false
end

function H.incoming_march_dmg_at(pt, now, hit_frac)
	local total = 0
	local list = state.farm.active_marches
	for i = 1, #list do
		local m = list[i]
		if now < m.full_end and H.point_inside_march(pt, m.pos, m.fx, m.fy, 70) then
			local age = math.max(0, now - m.start)
			local fwd_proj = (pt.x - m.pos.x) * m.fx + (pt.y - m.pos.y) * m.fy
			local d_from_spawn = H.clamp(K.MARCH_HALF + fwd_proj, 180, K.MARCH_HALF * 2)
			local t_first = d_from_spawn / K.MARCH_SPEED
			local t_last = t_first + math.max(0.5, m.dur)
			local rem_frac
			if age <= t_first then
				rem_frac = 1.0
			elseif age >= t_last then
				rem_frac = 0.0
			else
				rem_frac = H.clamp((t_last - age) / math.max(0.5, m.dur), 0, 1)
			end
			if rem_frac > 0 then
				local rx_m = pt.x - m.pos.x
				local ry_m = pt.y - m.pos.y
				local along_m = math.abs(rx_m * m.fx + ry_m * m.fy)
				local perp_m = math.abs(-rx_m * m.fy + ry_m * m.fx)
				local cheb = (along_m > perp_m) and along_m or perp_m
				local edge_f = (cheb > 520) and H.clamp(1.0 - (cheb - 520) / 860.0, 0.54, 1.0) or 1.0
				if perp_m > 580 then
					edge_f = edge_f * H.clamp(1.0 - (perp_m - 580) / 1100.0, 0.72, 1.0)
				end
				local total_raw = m.per_robot * (m.dur * K.MARCH_RATE) * hit_frac * (1 + m.amp)
				total = total + total_raw * rem_frac * edge_f
			end
		end
	end
	return total
end

function H.get_farm_phase(me)
	local p = ui.farm_preset and ui.farm_preset:Get() or 0
	if p == 1 then return "CUSTOM" end
	if p == 2 then return "LATE" end
	local lvl = (me and NPC.GetCurrentLevel and NPC.GetCurrentLevel(me)) or 1
	local rearm = me and NPC.GetAbility(me, "tinker_rearm") or nil
	local rlvl = (rearm and Ability.GetLevel(rearm)) or 0
	if lvl >= 18 or rlvl >= 3 then return "LATE" end
	if lvl >= 12 or rlvl >= 2 then return "MID" end
	return "EARLY"
end

function H.is_aa_allowed(me, lone_low)
	if not (ui.fin_aa and ui.fin_aa:Get()) then return false end
	if not me then return false end
	if H.get_farm_phase(me) == "LATE" then return false end
	local max_lvl = (ui.fin_aa_max_lvl and ui.fin_aa_max_lvl:Get()) or 14
	local cur_lvl = (NPC.GetCurrentLevel and NPC.GetCurrentLevel(me)) or 1
	if cur_lvl > max_lvl then return false end
	return true
end

function H.is_camp_cleared(c, now)
	if not c then return true end
	local f = state.farm
	local t_now = now or GameRules.GetGameTime()
	if f.cleared[c.id] and t_now < f.cleared[c.id] then return true end
	local dt = H.dota_time(t_now)
	local sec = dt % 60
	local vis = c.pos and FogOfWar.IsPointVisible(c.pos)
	local fresh_min_fog = (dt >= 60 and sec <= 14.0 and not vis)
	if c.jcm and not fresh_min_fog then
		if c.jcm.is_farmed_ == true then return true end
		local gc = c.jcm.get_gold_bounty_cache
		if type(gc) == "table" and gc.value ~= nil and gc.value <= 0 then return true end
		local sc = c.jcm.stacks_cache
		if type(sc) == "table" and sc.count ~= nil and sc.count <= 0 then return true end
	end
	if (dt < 60 or sec >= 3.0) and vis then
		if #H.get_camp_live_creeps(c) == 0 then
			return true
		end
	end
	return false
end

function H.lane_wave_bucket(me, lane, pos, dt)
	if not me or not lane or not pos or not dt or dt < 1 then return -1 end
	local arc_en = H.lane_arc_from_enemy_spawn(me, lane, pos)
	if not arc_en then return -1 end
	local spawn_t = dt - (arc_en / 325.0)
	return math.floor((spawn_t + 8.0) / 30.0)
end

function H.is_fat_neutral(u)
	if not u or not Entity.IsAlive(u) then return false end
	if (Entity.GetMaxHealth(u) or 0) >= 850 then return true end
	local nm = NPC.GetUnitName(u)
	if not nm then return false end
	return nm:find("centaur_khan", 1, true) ~= nil
		or nm:find("wildkin", 1, true) ~= nil
		or nm:find("granite_golem", 1, true) ~= nil
		or nm:find("black_dragon", 1, true) ~= nil
		or nm:find("thunder_lizard", 1, true) ~= nil
		or nm:find("frostbitten", 1, true) ~= nil
		or nm:find("ice_shaman", 1, true) ~= nil
		or nm:find("polar_furbolg", 1, true) ~= nil
		or nm:find("satyr_hellcaller", 1, true) ~= nil
		or nm:find("dark_troll_warlord", 1, true) ~= nil
		or nm:find("radigull", 1, true) ~= nil
end

function H.is_hard_pack_creep(u)
	if not u then return false end
	local nm = NPC.GetUnitName(u)
	if not nm then return false end
	return nm:find("centaur", 1, true) ~= nil
		or nm:find("wildkin", 1, true) ~= nil
		or nm:find("radigull", 1, true) ~= nil
end

function H.is_neutral_hazard_egg(u)
	if not u or not Entity.IsAlive(u) or Entity.IsHero(u) then return false end
	local nm = NPC.GetUnitName(u) or ""
	if nm:find("egg", 1, true) ~= nil and nm:find("phoenix", 1, true) == nil then
		return true
	end
	if NPC.IsNeutral(u) then
		local mhp = Entity.GetMaxHealth(u) or 0
		if mhp >= 1 and mhp <= 4 and nm:find("mud_golem", 1, true) == nil then
			return true
		end
	end
	return false
end

function H.get_nearby_egg_hazards(pos, now, rad)
	local out = {}
	if not pos then return out end
	local r = rad or 460
	local npc_eggs = {}
	local near = NPCs.InRadius(pos, r, Enum.TeamNum.TEAM_NEUTRAL, Enum.TeamType.TEAM_BOTH, false, true) or {}
	for i = 1, #near do
		local u = near[i]
		if H.is_neutral_hazard_egg(u) then
			local ep = Entity.GetAbsOrigin(u)
			if ep then
				out[#out + 1] = ep
				npc_eggs[#npc_eggs + 1] = ep
			end
		end
	end
	local me_h = Heroes.GetLocal()
	local is_sil_me = me_h and NPC.HasState(me_h, Enum.ModifierState.MODIFIER_STATE_SILENCED) or false
	local hz = state.farm.hazard_zones
	if hz and #hz > 0 then
		local keep = {}
		for i = 1, #hz do
			local rec = hz[i]
			if rec and rec.pos and now < (rec.expires or 0) then
				local age = now - (rec.created or (rec.expires - 2.35))
				local stale_pop = false
				if is_sil_me and H.dist2d(pos, rec.pos) <= 230 then
					stale_pop = true
				elseif age >= 0.38 then
					local has_npc = false
					for ni = 1, #npc_eggs do
						if H.dist2d(npc_eggs[ni], rec.pos) <= 185 then
							has_npc = true
							break
						end
					end
					if not has_npc then
						stale_pop = true
					end
				end
				if not stale_pop then
					keep[#keep + 1] = rec
					if H.dist2d(pos, rec.pos) <= r then
						local dup = false
						for j = 1, #out do
							if H.dist2d(out[j], rec.pos) <= 55 then
								dup = true
								break
							end
						end
						if not dup then
							out[#out + 1] = rec.pos
						end
					end
				end
			end
		end
		state.farm.hazard_zones = keep
	end
	return out
end

function H.step_away_from_eggs(me, me_pos, tgt, now, fpos)
	if not me or not me_pos then return false end
	local eggs = H.get_nearby_egg_hazards(me_pos, now, 380)
	if #eggs == 0 then return false end
	local min_d = 99999
	local sx, sy = 0, 0
	for i = 1, #eggs do
		local d = H.dist2d(me_pos, eggs[i])
		if d < min_d then min_d = d end
		if d <= 260 then
			local dx, dy = H.norm2d(me_pos.x - eggs[i].x, me_pos.y - eggs[i].y)
			sx = sx + dx
			sy = sy + dy
		end
	end
	if min_d > 235 then return false end
	local bx, by
	if math.abs(sx) + math.abs(sy) > 0.05 then
		bx, by = H.norm2d(sx, sy)
	elseif fpos then
		bx, by = H.norm2d(fpos.x - me_pos.x, fpos.y - me_pos.y)
	else
		bx, by = 1, 0
	end
	local sec = H.dota_time(now) % 60
	local dists = { 290, 240, 360 }
	local angs = { 0, 0.55, -0.55, 1.1, -1.1, 1.65, -1.65, 2.3, -2.3, 3.14 }
	local best_p = nil
	local best_sc = -999999
	for di = 1, #dists do
		local r = dists[di]
		for ai = 1, #angs do
			local a = angs[ai]
			local ca, sa = math.cos(a), math.sin(a)
			local cand = H.vec_ground(me_pos.x + (bx * ca - by * sa) * r, me_pos.y + (bx * sa + by * ca) * r, me_pos.z)
			if H.is_traversable_clean(cand) and (sec < 51.0 or not H.is_inside_any_camp_box(cand, 45)) then
				local md = 99999
				for ei = 1, #eggs do
					local ed = H.dist2d(cand, eggs[ei])
					if ed < md then md = ed end
				end
				if md >= 245 then
					local d_st = (tgt and tgt.stand_pos) and H.dist2d(cand, tgt.stand_pos) or 0
					if not tgt or not tgt.stand_pos or d_st <= 540 then
						local sc = md - d_st * 0.45 - math.abs(a) * 35
						if sc > best_sc then
							best_sc = sc
							best_p = cand
						end
					end
				end
			end
		end
	end
	if best_p then
		local f = state.farm
		H.move_to_smart(me, best_p, now)
		f.next_order_at = now + 0.16
		f.farm_last_action_at = now
		f.target_badge = "EGG DODGE"
		return true
	end
	return false
end

function H.has_fat_alive(creeps)
	if not creeps then return false end
	for i = 1, #creeps do
		local u = creeps[i]
		if u and Entity.IsAlive(u) then
			local hp = Entity.GetHealth(u) or 0
			if hp > 45 or (hp > 0 and H.is_fat_neutral(u)) then
				return true
			end
		end
	end
	return false
end

function H.get_camp_live_creeps(camp)
	local out = {}
	if not camp or not camp.pos then return out end
	local camps = state.farm.camps
	local scan_r = (camp.tier == 3) and 1150 or 980
	local npcs = NPCs.InRadius(camp.pos, scan_r, Enum.TeamNum.TEAM_NEUTRAL, Enum.TeamType.TEAM_BOTH, false, true) or {}
	for i = 1, #npcs do
		local u = npcs[i]
		if u and Entity.IsAlive(u) and not Entity.IsDormant(u) and NPC.IsNeutral(u) and not H.is_neutral_hazard_egg(u) then
			local up = Entity.GetAbsOrigin(u)
			if up then
				local d_own = H.dist2d(camp.pos, up)
				if d_own <= 620 then
					out[#out + 1] = u
				elseif camps then
					local closest_own = true
					for ci = 1, #camps do
						local oc = camps[ci]
						if oc.id ~= camp.id and H.dist2d(oc.pos, up) < d_own then
							closest_own = false
							break
						end
					end
					if closest_own then
						out[#out + 1] = u
					end
				end
			end
		end
	end
	return out
end

function H.is_siege_creep(u)
	if not u then return false end
	local nm = NPC.GetUnitName(u)
	if not nm then return false end
	return nm:find("siege", 1, true) ~= nil or nm:find("catapult", 1, true) ~= nil
end

function H.analyze_creeps_clear(me, creeps, now, kind)
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	local mlvl = march and Ability.GetLevel(march) or 0
	local per_tbl = { 13, 22, 31, 40 }
	local per = 0
	local dur = 6.0
	if mlvl >= 1 and march then
		per = Ability.GetLevelSpecialValueFor(march, "damage", mlvl)
		if type(per) ~= "number" or per <= 0 then per = per_tbl[mlvl] or 40 end
		local d_kv = Ability.GetLevelSpecialValueFor(march, "duration", mlvl)
		if type(d_kv) == "number" and d_kv > 0 then dur = d_kv end
	end
	local amp = H.get_spell_amp(me)
	local margin = math.max(0.5, 1.0 + ((ui.dmg_margin and ui.dmg_margin:Get() or 20) / 100.0))
	local cluster_dmg = per * (dur * K.MARCH_RATE) * K.MARCH_CLUSTER_HIT_FRAC * (1 + amp)
	local solo_dmg = per * (dur * K.MARCH_RATE) * K.MARCH_SOLO_HIT_FRAC * (1 + amp)
	local eff_cluster = cluster_dmg / margin
	local eff_solo = solo_dmg / margin

	local units = {}
	local total_hp = 0
	local est_gold = 0
	for i = 1, #creeps do
		local c = creeps[i]
		if c and Entity.IsAlive(c) and not H.is_siege_creep(c) then
			local c_pos = Entity.GetAbsOrigin(c)
			if c_pos then
				local hp = Entity.GetHealth(c) or 0
				local mult = NPC.GetMagicalArmorDamageMultiplier and NPC.GetMagicalArmorDamageMultiplier(c) or 0.75
				if type(mult) ~= "number" or mult < 0.05 then mult = 0.75 end
				local ehp = hp / mult
				local uname = NPC.GetUnitName(c)
				local max_hp_u = Entity.GetMaxHealth(c) or hp
				if uname == "npc_dota_neutral_mud_golem" then
					ehp = ehp + K.MUD_SPLIT_EHP
				elseif max_hp_u >= 1100 or (uname and (uname:find("granite_golem", 1, true) ~= nil or uname:find("black_dragon", 1, true) ~= nil or uname:find("thunder_lizard", 1, true) ~= nil or uname:find("frostbitten", 1, true) ~= nil or uname:find("ice_shaman", 1, true) ~= nil or uname:find("prowler", 1, true) ~= nil)) then
					ehp = ehp + 220
				elseif uname and (uname:find("centaur_khan", 1, true) ~= nil or uname:find("enraged_wildkin", 1, true) ~= nil or uname:find("radigull", 1, true) ~= nil) then
					ehp = ehp + 160
				end
				local gmin = NPC.GetGoldBountyMin and NPC.GetGoldBountyMin(c) or 20
				local gmax = NPC.GetGoldBountyMax and NPC.GetGoldBountyMax(c) or 25
				est_gold = est_gold + (gmin + gmax) * 0.5
				total_hp = total_hp + hp
				units[#units + 1] = { unit = c, pos = c_pos, hp = hp, ehp = ehp, mult = mult, uname = uname }
			end
		end
	end
	if #units == 0 then
		return { marches_needed = 0, finisher = nil, fin_target = nil, total_hp = 0, est_gold = 0, alive_count = 0, overkill_ratio = 0, top_unit = nil, top_rem_hp = 0, top_hp = 0, label = "0" }
	end
	table.sort(units, function(a, b) return a.ehp > b.ehp end)
	local top = units[1]
	local second_ehp = (#units >= 2) and units[2].ehp or 0
	local inc_cluster = H.incoming_march_dmg_at(top.pos, now, K.MARCH_CLUSTER_HIT_FRAC)
	local inc_solo = H.incoming_march_dmg_at(top.pos, now, K.MARCH_SOLO_HIT_FRAC)
	local eff_inc_cluster = inc_cluster / margin
	local eff_inc_solo = inc_solo / margin
	local rem_top = math.max(0, top.ehp - eff_inc_cluster)
	local overkill_ratio = eff_inc_cluster / math.max(1, top.ehp)
	if #units >= 2 then
		for ui_c = 2, #units do
			local u_c = units[ui_c]
			local ic_u = H.incoming_march_dmg_at(u_c.pos, now, K.MARCH_CLUSTER_HIT_FRAC)
			local is_u = H.incoming_march_dmg_at(u_c.pos, now, K.MARCH_SOLO_HIT_FRAC)
			local eic_u = ic_u / margin
			local rem_u = math.max(0, u_c.ehp - eic_u)
			local ovk_u = eic_u / math.max(1, u_c.ehp)
			if rem_u > rem_top + 15 or (rem_top <= 0 and rem_u <= 0 and ovk_u < overkill_ratio - 0.04) then
				second_ehp = top.ehp
				top = u_c
				inc_cluster = ic_u
				inc_solo = is_u
				eff_inc_cluster = eic_u
				eff_inc_solo = is_u / margin
				rem_top = rem_u
				overkill_ratio = ovk_u
			end
		end
	end
	local marches_needed = 0
	if eff_cluster > 1 and eff_solo > 1 then
		if top.ehp > second_ehp + 120 then
			if eff_inc_cluster >= second_ehp then
				local f_pre = (eff_inc_cluster > 0) and (second_ehp / eff_inc_cluster) or 0
				local dmg_top = second_ehp + (1.0 - f_pre) * eff_inc_solo
				rem_top = math.max(0, top.ehp - dmg_top)
				overkill_ratio = dmg_top / math.max(1, top.ehp)
				marches_needed = (rem_top > 0) and math.ceil(rem_top / eff_solo) or 0
			else
				local rem_sec = math.max(0, second_ehp - eff_inc_cluster)
				local n_pre = rem_sec / eff_cluster
				local n_post = math.max(0, rem_top - rem_sec) / eff_solo
				marches_needed = math.ceil(n_pre + n_post)
			end
		else
			marches_needed = (rem_top > 0) and math.ceil(rem_top / eff_cluster) or 0
		end
	end
	if kind == "lane" then
		local max_lane_m = (#units >= 7) and 3 or 2
		marches_needed = H.clamp(marches_needed, 0, max_lane_m)
	else
		marches_needed = H.clamp(marches_needed, 0, 5)
	end

	local top_rem_hp = rem_top * top.mult
	local finisher = nil
	local fin_target = nil
	if ui.use_finishers and ui.use_finishers:Get() and #units > 0 then
		local shiva = NPC.GetItem(me, "item_shivas_guard", true)
		local hp_pct = (Entity.GetHealth(me) or 0) / math.max(1, Entity.GetMaxHealth(me) or 1)
		local me_pos = Entity.GetAbsOrigin(me)
		if ui.fin_shiva:Get() and shiva and H.can_cast(shiva, me) and #units >= 2 and me_pos and H.dist2d(me_pos, top.pos) <= 780 then
			finisher = "shiva"
			fin_target = top.unit
		else
			local rearm = NPC.GetAbility(me, "tinker_rearm")
			local keen = NPC.GetAbility(me, "tinker_keen_teleport")
			local m_cost = march and (Ability.GetManaCost(march) or 120) or 120
			local r_cost = (rearm and Ability.GetLevel(rearm) >= 1) and (Ability.GetManaCost(rearm) or 100) or 100
			local k_cost = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0
			local keen_r_f = keen and Ability.GetLevel(keen) >= 1 and Ability.IsReady(keen) or false
			local home_res_f = (keen and Ability.GetLevel(keen) >= 1) and (keen_r_f and k_cost or (k_cost + r_cost)) or 0
			local avail_m = H.get_avail_mana(me, 2.5)
			local m_ready = march and Ability.IsReady(march) or false
			local can_more_march = (m_ready and avail_m >= (m_cost + k_cost)) or (avail_m >= (r_cost + m_cost + k_cost))
			if top_rem_hp > 0 and (#units == 1 or second_ehp <= inc_cluster) and me_pos and H.is_aa_allowed(me, #units == 1 and top.hp <= 300) then
				local aa_dmg = ((NPC.GetTrueDamage(me) or 45) + (NPC.GetTrueMaximumDamage(me) or 55)) * 0.5
				local phys_m = (top.unit and NPC.GetArmorDamageMultiplier and NPC.GetArmorDamageMultiplier(top.unit)) or 0.78
				if type(phys_m) ~= "number" or phys_m < 0.15 or phys_m > 1.2 then phys_m = 0.78 end
				local aa_phys = aa_dmg * phys_m
				local aa_cap_ui = (ui.fin_aa_max_hits and ui.fin_aa_max_hits:Get()) or 3
				local aa_mult = can_more_march and math.min(2.5, aa_cap_ui) or 5.5
				local single_ok = (not can_more_march) or (#units == 1)
				local aa_ready_gate = (not can_more_march) or (inc_cluster > 1 and top_rem_hp <= aa_phys * 2.5) or (top_rem_hp <= aa_phys * 2.0)
				if kind ~= "lane" and single_ok and hp_pct >= 0.42 and top_rem_hp <= aa_phys * aa_mult and aa_ready_gate then
					finisher = "aa"
					fin_target = top.unit
					marches_needed = 0
				end
			end
			if not finisher and kind ~= "lane" and ui.fin_laser and ui.fin_laser:Get() and marches_needed >= 1 and top_rem_hp > 0 and me_pos and (state.farm.casts_done or 0) >= 1 then
				local hero_lvl_l = (NPC.GetCurrentLevel and NPC.GetCurrentLevel(me)) or 1
				local min_lvl_l = (ui.fin_laser_min_lvl and ui.fin_laser_min_lvl:Get()) or 12
				local laser = NPC.GetAbility(me, "tinker_laser")
				local l_lvl = laser and Ability.GetLevel(laser) or 0
				if hero_lvl_l >= min_lvl_l and l_lvl >= 3 and H.can_cast(laser, me) then
					local l_cost = Ability.GetManaCost(laser) or (85 + l_lvl * 10)
					local next_m_cost = m_ready and m_cost or (r_cost + m_cost)
					local cur_mana_l = NPC.GetMana(me) or 0
					local l_base = Ability.GetLevelSpecialValueFor(laser, "laser_damage", l_lvl)
					if type(l_base) ~= "number" or l_base <= 0 then l_base = l_lvl * 75 end
					local l_dmg = l_base * (1 + amp)
					local l_splash = Ability.GetLevelSpecialValueFor(laser, "radius_explosion", l_lvl) or 0
					local laser_clears_all = false
					if top_rem_hp <= l_dmg * 1.05 then
						if #units == 1 or second_ehp <= eff_inc_cluster then
							laser_clears_all = true
						elseif type(l_splash) == "number" and l_splash >= 250 then
							laser_clears_all = true
							for ui_l = 1, #units do
								local u_l = units[ui_l]
								if u_l.unit ~= top.unit then
									local ic_ul = H.incoming_march_dmg_at(u_l.pos, now, K.MARCH_CLUSTER_HIT_FRAC) / margin
									local rem_ul = math.max(0, u_l.ehp - ic_ul) * u_l.mult
									if rem_ul > 15 and (H.dist2d(top.pos, u_l.pos) > (l_splash - 20) or rem_ul > l_dmg * 1.05) then
										laser_clears_all = false
										break
									end
								end
							end
						end
					end
					local l_rng = 600 + H.get_cast_range_bonus(me)
					if laser_clears_all and l_cost < next_m_cost and cur_mana_l >= (l_cost + home_res_f) and H.dist2d(me_pos, top.pos) <= (l_rng + 220) then
						finisher = "laser"
						fin_target = top.unit
						marches_needed = 0
					end
				end
			end
		end
	end

	local lbl = tostring(marches_needed) .. "W"
	if finisher == "shiva" then lbl = lbl .. "+Sh"
	elseif finisher == "laser" then lbl = "LSR"
	elseif finisher == "aa" then lbl = "AA"
	end

	return {
		marches_needed = marches_needed,
		finisher = finisher,
		fin_target = fin_target,
		total_hp = total_hp,
		est_gold = est_gold,
		alive_count = #units,
		overkill_ratio = overkill_ratio,
		top_unit = top.unit,
		top_rem_hp = top_rem_hp,
		top_hp = top.hp,
		label = lbl,
	}
end

function H.estimate_fog_camp_clear(me, camp, now, allow_cleared)
	local t_now = now or GameRules.GetGameTime()
	local f = state.farm
	local seen = f.camp_seen[camp.id]
	local base_gold = { [0] = 62, [1] = 88, [2] = 112, [3] = 178 }
	local base_ehp = { [0] = 640, [1] = 1000, [2] = 1400, [3] = 2480 }
	local stacks = 1
	local gold = base_gold[camp.tier] or 95
	local ehp = base_ehp[camp.tier] or 1000
	local real_m = nil
	local hard_pack = false
	local damaged = false
	if not allow_cleared and H.is_camp_cleared(camp, t_now) then
		return nil
	end
	if camp.jcm then
		local sc = camp.jcm.stacks_cache
		if type(sc) == "table" and (sc.count or 0) > 0 then stacks = sc.count end
		local gc = camp.jcm.get_gold_bounty_cache
		if type(gc) == "table" and (gc.value or 0) > 0 then gold = gc.value end
	end
	if seen and seen.at and math.floor(H.dota_time(seen.at) / 60) == math.floor(H.dota_time(t_now) / 60) then
		gold = seen.gold or gold
		ehp = math.max(ehp, seen.ehp or ehp)
		stacks = math.max(stacks, seen.stacks or 1)
		real_m = seen.real_m
		hard_pack = seen.hard_pack == true
		damaged = seen.damaged == true
	end
	if stacks >= 2 then
		gold = math.max(gold, (base_gold[camp.tier] or 95) * stacks)
	end
	if hard_pack then
		ehp = ehp + 180
	end
	if stacks > 1 then
		local st_mult = (camp.tier == 3) and (1.0 + math.min(0.65, (stacks - 1) * 0.18)) or math.min(1.22, 1.0 + (stacks - 1) * 0.08)
		ehp = math.max(ehp, (base_ehp[camp.tier] or 1020) * st_mult)
	end
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	local mlvl = march and Ability.GetLevel(march) or 1
	local per_tbl = { 13, 22, 31, 40 }
	local per = per_tbl[math.max(1, mlvl)] or 31
	local amp = H.get_spell_amp(me)
	local eff_amp = 1 + amp
	local shiva_item = NPC.GetItem(me, "item_shivas_guard", true)
	local shiva_ready = shiva_item and ui.fin_shiva and ui.fin_shiva:Get() and H.can_cast(shiva_item, me)
	local eff_ehp = shiva_ready and math.max(0, ehp - 225 * eff_amp) or ehp
	local cluster_dmg = per * 144 * K.MARCH_CLUSTER_HIT_FRAC * eff_amp
	local solo_dmg = per * 144 * K.MARCH_SOLO_HIT_FRAC * eff_amp
	local margin = math.max(0.5, 1.0 + ((ui.dmg_margin and ui.dmg_margin:Get() or 20) / 100.0))
	local eff_cluster = cluster_dmg / margin
	local eff_solo = solo_dmg / margin
	local eff_rate = (camp.tier == 3) and (0.78 * eff_cluster + 0.22 * eff_solo) or (((camp.tier or 1) >= 2) and (0.68 * eff_cluster + 0.32 * eff_solo) or eff_cluster)
	local max_cap = (camp.tier == 3 and stacks >= 2) and 8 or 5
	local raw_needed = math.max(1, math.ceil(eff_ehp / math.max(80, eff_rate)))
	if real_m and real_m > raw_needed then
		raw_needed = math.min(max_cap, real_m)
	end
	local needed = H.clamp(raw_needed, 1, max_cap)
	return { marches_needed = needed, raw_marches = raw_needed, est_gold = gold, stacks = stacks, ehp = ehp, hard_pack = hard_pack, damaged = damaged }
end

function H.can_clear_ancient_safely(me, camp, now)
	if not camp or camp.tier ~= 3 then return true end
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	local mlvl = march and Ability.GetLevel(march) or 0
	if mlvl < 3 then return false end
	local est = H.estimate_fog_camp_clear(me, camp, now, true)
	if not est then return false end
	local stacks = est.stacks or 1
	local is_dmg = (est.damaged == true)
	local max_hp = Entity.GetMaxHealth(me) or 0
	if mlvl == 3 then
		local amp = H.get_spell_amp(me)
		if (not is_dmg) and (amp < 0.08 or stacks > 2 or max_hp < 750) then
			return false
		end
	end
	local raw_m = est.raw_marches or est.marches_needed or 6
	if raw_m > 9 then
		return false
	end
	local mana_need = (stacks >= 2 or is_dmg) and H.calc_clear_mana(me, math.min(2, raw_m), false) or H.calc_clear_mana(me, raw_m, false)
	local max_mana = math.max(1, NPC.GetMaxMana(me) or 1)
	local has_bottle = NPC.GetItem(me, "item_bottle", true) ~= nil
	local max_pool = max_mana + (has_bottle and 180 or 0)
	if mana_need > max_pool then
		return false
	end
	if stacks >= 3 then
		if max_hp < 780 then
			return false
		end
	elseif stacks >= 2 then
		if max_hp < 740 then
			return false
		end
	end
	return true
end

function H.update_towers(me, now)
	local f = state.farm
	if (now - (f.towers_at or -999)) < 2.0 and #f.towers_cache > 0 then return f.towers_cache end
	f.towers_at = now
	local out = {}
	local outposts = {}
	local all_t = Towers.GetAll() or {}
	local my_team = Entity.GetTeamNum(me)
	local a_t1, a_t2, e_t1 = 0, 0, 0
	local a_t1_ln = { false, false, false }
	local a_t2_ln = { false, false, false }
	for i = 1, #all_t do
		local t = all_t[i]
		if t and Entity.IsAlive(t) then
			local is_a = (Entity.GetTeamNum(t) == my_team)
			local tpos = Entity.GetAbsOrigin(t)
			local tnm = NPC.GetUnitName(t) or ""
			local tln = 2
			if tnm:find("top", 1, true) then tln = 1
			elseif tnm:find("bot", 1, true) then tln = 3
			elseif tpos then
				if (tpos.y - tpos.x) > 2800 then tln = 1
				elseif (tpos.x - tpos.y) > 2800 then tln = 3 end
			end
			if tnm:find("tower1", 1, true) then
				if is_a then
					a_t1 = a_t1 + 1
					a_t1_ln[tln] = true
				else
					e_t1 = e_t1 + 1
				end
			elseif tnm:find("tower2", 1, true) and is_a then
				a_t2 = a_t2 + 1
				a_t2_ln[tln] = true
			end
			out[#out + 1] = {
				ent = t,
				pos = tpos,
				is_ally = is_a,
				name = tnm,
				lane = tln,
			}
		end
	end
	f.ally_t1_count = a_t1
	f.ally_t2_count = a_t2
	f.enemy_t1_count = e_t1
	f.ally_t1_lane = a_t1_ln
	f.ally_t2_lane = a_t2_ln
	local structs = NPCs.GetAll(Enum.UnitTypeFlags.TYPE_STRUCTURE) or {}
	for i = 1, #structs do
		local s = structs[i]
		if s and Entity.IsAlive(s) and NPC.GetUnitName(s) == "npc_dota_watch_tower" then
			outposts[#outposts + 1] = {
				ent = s,
				pos = Entity.GetAbsOrigin(s),
				is_ally = (Entity.GetTeamNum(s) == my_team),
			}
		end
	end
	if #outposts == 0 then
		local all_u = NPCs.GetAll() or {}
		for i = 1, #all_u do
			local s = all_u[i]
			if s and Entity.IsAlive(s) and NPC.GetUnitName(s) == "npc_dota_watch_tower" then
				outposts[#outposts + 1] = {
					ent = s,
					pos = Entity.GetAbsOrigin(s),
					is_ally = (Entity.GetTeamNum(s) == my_team),
				}
			end
		end
	end
	f.towers_cache = out
	f.outposts_cache = outposts
	return out
end

function H.is_global_fx_name(low)
	if not low or low == "" then return false end
	return low:find("thundergods_wrath", 1, true) ~= nil
		or low:find("godswrath", 1, true) ~= nil
		or low:find("zuus_cloud", 1, true) ~= nil
		or low:find("global_silence", 1, true) ~= nil
		or low:find("wrath_of_nature", 1, true) ~= nil
		or low:find("rocket_flare", 1, true) ~= nil
		or low:find("sun_strike", 1, true) ~= nil
		or low:find("ice_blast", 1, true) ~= nil
		or low:find("spectre_haunt", 1, true) ~= nil
		or low:find("haunt_", 1, true) ~= nil
		or low:find("bloodseeker_thirst", 1, true) ~= nil
		or low:find("bounty_hunter_track", 1, true) ~= nil
		or low:find("slardar_amp", 1, true) ~= nil
		or low:find("amplify_damage", 1, true) ~= nil
		or low:find("assassinate", 1, true) ~= nil
		or low:find("solar_guardian", 1, true) ~= nil
		or low:find("hand_of_god", 1, true) ~= nil
		or low:find("moonlight_shadow", 1, true) ~= nil
		or low:find("guardian_angel", 1, true) ~= nil
		or low:find("stampede", 1, true) ~= nil
		or low:find("battle_trance", 1, true) ~= nil
		or low:find("overgrowth", 1, true) ~= nil
		or low:find("dark_rift", 1, true) ~= nil
		or low:find("earth_splitter", 1, true) ~= nil
		or low:find("ghostship", 1, true) ~= nil
		or low:find("charge_of_darkness", 1, true) ~= nil
		or low:find("dust_of_appearance", 1, true) ~= nil
		or low:find("dustofappearance", 1, true) ~= nil
		or low:find("truesight", 1, true) ~= nil
		or low:find(".target", 1, true) ~= nil
		or low:find("_target", 1, true) ~= nil
		or low:find("_impact", 1, true) ~= nil
end

function H.get_global_reveal_durations(low)
	if not low or low == "" then return 0, 0 end
	if low:find("thundergods_wrath", 1, true) or low:find("godswrath", 1, true) then
		return 4.2, 3.2
	elseif low:find("zuus_cloud", 1, true) then
		return 4.2, 2.0
	elseif low:find("rocket_flare", 1, true) then
		return 6.5, 0
	elseif low:find("global_silence", 1, true) then
		return 5.0, 0
	elseif low:find("wrath_of_nature", 1, true) then
		return 2.5, 3.2
	elseif low:find("ice_blast", 1, true) then
		return 4.0, 2.5
	elseif low:find("spectre_haunt", 1, true) or low:find("haunt_", 1, true) then
		return 3.5, 0
	elseif low:find("bloodseeker_thirst", 1, true)
		or low:find("bounty_hunter_track", 1, true)
		or low:find("amplify_damage", 1, true)
		or low:find("slardar_amp", 1, true)
		or low:find("dustofappearance", 1, true)
		or low:find("dust_of_appearance", 1, true)
	then
		return 4.0, 0
	end
	return 0, 0
end

function H.has_global_reveal(me, now)
	if not me then return false end
	local th = state.threat
	local t_now = now or GameRules.GetGameTime() or 0
	if t_now < (th.global_reveal_until or 0) then
		return true
	end
	if NPC.HasModifier(me, "modifier_bounty_hunter_track")
		or NPC.HasModifier(me, "modifier_slardar_amplify_damage")
		or NPC.HasModifier(me, "modifier_spirit_breaker_charge_of_darkness_vision")
		or NPC.HasModifier(me, "modifier_item_dustofappearance")
		or NPC.HasModifier(me, "modifier_bloodseeker_thirst_vision")
		or NPC.HasModifier(me, "modifier_zuus_thundergods_wrath_vision")
		or NPC.HasModifier(me, "modifier_zuus_thundergods_wrath")
		or NPC.HasModifier(me, "modifier_rattletrap_rocket_flare_vision")
		or NPC.HasModifier(me, "modifier_silencer_global_silence")
		or NPC.HasModifier(me, "modifier_ancient_apparition_ice_blast")
		or NPC.HasModifier(me, "modifier_sniper_assassinate")
		or NPC.HasModifier(me, "modifier_spectre_spectral_dagger_path")
		or NPC.HasModifier(me, "modifier_treant_eyes_in_the_forest")
	then
		return true
	end
	local hp_f = (Entity.GetHealth(me) or 0) / math.max(1, Entity.GetMaxHealth(me) or 1)
	if hp_f <= 0.27 and th.enemies then
		for _, rec in pairs(th.enemies) do
			if rec and rec.alive and rec.uname == "npc_dota_hero_bloodseeker" then
				return true
			end
		end
	end
	return false
end

function H.record_fog_enemy_pos(me, hero_ent, pos, now)
	if not me or not hero_ent or not pos then return false end
	if not Entity.IsHero(hero_ent) or hero_ent == me or Entity.IsSameTeam(me, hero_ent) then return false end
	if not Entity.IsAlive(hero_ent) then return false end
	if NPC.IsIllusion(hero_ent) or NPC.IsMeepoClone(hero_ent) then return false end
	local px, py = pos.x or 0, pos.y or 0
	if math.abs(px) < 1 and math.abs(py) < 1 then return false end
	local mp_rf = Entity.GetAbsOrigin(me)
	local t_chk = now or GameRules.GetGameTime() or 0
	if mp_rf and H.dist2d_xy(mp_rf.x, mp_rf.y, px, py) < 42 then
		local un_rf = NPC.GetUnitName(hero_ent)
		if t_chk < (state.threat.global_reveal_until or 0) or (not K.INVIS_HEROES[un_rf]) then
			return false
		end
	end
	local pz = pos.z or 128
	local idx = Entity.GetIndex(hero_ent)
	local th = state.threat
	local rec = th.enemies and th.enemies[idx] or nil
	if not rec then
		local un = NPC.GetUnitName(hero_ent)
		rec = {
			hero = hero_ent,
			uname = un,
			pos = nil,
			x = 0,
			y = 0,
			z = 0,
			has_pos = false,
			prev_x = nil,
			prev_y = nil,
			vx = 0,
			vy = 0,
			vel_spd = 0,
			last_seen = -999,
			scan_at = -999,
			ms = 320,
			visible = false,
			alive = true,
			has_blink = false,
			blink_ready = false,
			gap_reach = 0,
			has_cc_ready = false,
			eff_reach = K.GANKERS[un] and 1250 or 900,
			threat_lvl = K.GANKERS[un] and 2 or 1,
			approaching_me = false,
			is_ganker = (K.GANKERS[un] == true),
			has_invis = (K.INVIS_HEROES[un] == true),
			mh_at = -999,
			mh_x = nil,
			mh_y = nil,
		}
		th.enemies[idx] = rec
	end
	if rec.visible then return false end
	local t_now = now or GameRules.GetGameTime()
	local dt_mh = t_now - (rec.mh_at or -999)
	if dt_mh >= 0.05 and dt_mh <= 1.5 and rec.mh_x and rec.mh_y then
		local vxr = (px - rec.mh_x) / dt_mh
		local vyr = (py - rec.mh_y) / dt_mh
		local spdr = math.sqrt(vxr * vxr + vyr * vyr)
		if spdr >= 40 and spdr <= 1800 then
			rec.vx = (rec.vx or 0) * 0.55 + vxr * 0.45
			rec.vy = (rec.vy or 0) * 0.55 + vyr * 0.45
			rec.vel_spd = math.sqrt(rec.vx * rec.vx + rec.vy * rec.vy)
		else
			rec.vx, rec.vy, rec.vel_spd = 0, 0, 0
		end
	end
	if (not rec.has_pos) or (not rec.pos) or H.dist2d_xy(px, py, rec.x, rec.y) > 16 then
		rec.pos = Vector(px, py, pz)
	end
	rec.x, rec.y, rec.z = px, py, pz
	rec.has_pos = true
	rec.last_seen = math.max(rec.last_seen or -999, t_now)
	rec.mh_at = t_now
	rec.mh_x = px
	rec.mh_y = py
	if rec.is_ganker and (rec.eff_reach or 0) < 1250 then
		rec.eff_reach = 1250
		if (rec.threat_lvl or 1) < 2 then rec.threat_lvl = 2 end
	end
	local me_x, me_y = H.get_xyz(me)
	if me_x and (rec.vel_spd or 0) >= 60 then
		local rx, ry, rd = H.norm2d(me_x - px, me_y - py)
		rec.approaching_me = (rd <= 1) or ((rec.vx * rx + rec.vy * ry) >= 85)
	end
	return true
end

function H.record_invis_cast(pos, now, hero_ent)
	if not pos then return false end
	local px, py = pos.x or 0, pos.y or 0
	if math.abs(px) < 1 and math.abs(py) < 1 then return false end
	local t_now = now or GameRules.GetGameTime()
	local th = state.threat
	th.invis_casts = th.invis_casts or {}
	local list = th.invis_casts
	local ms = (hero_ent and Entity.IsNPC(hero_ent) and math.max(320, NPC.GetMoveSpeed(hero_ent) or 380)) or 420
	for i = 1, #list do
		local ic = list[i]
		if ic and ic.pos and H.dist2d_xy(px, py, ic.pos.x, ic.pos.y) <= 320 and (t_now - (ic.at or 0)) <= 4.0 then
			ic.pos = Vector(px, py, pos.z or 128)
			ic.at = t_now
			ic.expires = t_now + 12.0
			ic.ms = ms
			th.invis_alert_until = math.max(th.invis_alert_until or 0, t_now + 14.0)
			return true
		end
	end
	list[#list + 1] = {
		pos = Vector(px, py, pos.z or 128),
		at = t_now,
		expires = t_now + 12.0,
		ms = ms,
		hero = hero_ent,
	}
	if #list > 8 then table.remove(list, 1) end
	th.invis_alert_until = math.max(th.invis_alert_until or 0, t_now + 14.0)
	return true
end

function H.update_enemy_memory(me, now)
	local th = state.threat
	local my_team = Entity.GetTeamNum(me)
	local me_x, me_y = H.get_xyz(me)
	local all_h = Heroes.GetAll() or {}
	local seen_idx = {}
	local vis = 0
	local tot = 0
	for i = 1, #all_h do
		local h = all_h[i]
		if h and h ~= me and Entity.GetTeamNum(h) ~= my_team and not NPC.IsIllusion(h) and not NPC.IsMeepoClone(h) then
			local idx = Entity.GetIndex(h)
			seen_idx[idx] = true
			local rec = th.enemies[idx]
			if not rec then
				local un = NPC.GetUnitName(h)
				rec = {
					hero = h,
					uname = un,
					pos = nil,
					x = 0,
					y = 0,
					z = 0,
					has_pos = false,
					prev_x = nil,
					prev_y = nil,
					vx = 0,
					vy = 0,
					vel_spd = 0,
					last_seen = -999,
					scan_at = -999,
					ms = 320,
					visible = false,
					alive = true,
					has_blink = false,
					blink_ready = false,
					gap_reach = 0,
					has_cc_ready = false,
					eff_reach = K.GANKERS[un] and 1250 or 900,
					threat_lvl = K.GANKERS[un] and 2 or 1,
					approaching_me = false,
					is_ganker = (K.GANKERS[un] == true),
					mh_at = -999,
					mh_x = nil,
					mh_y = nil,
				}
				th.enemies[idx] = rec
			end
			local alive = Entity.IsAlive(h)
			rec.alive = alive
			if alive then
				tot = tot + 1
				local dorm = Entity.IsDormant(h)
				if not dorm then
					vis = vis + 1
					rec.visible = true
					local hx, hy, hz = H.get_xyz(h)
					if hx then
						local dt_s = now - (rec.last_seen or -999)
						if dt_s >= 0.01 and dt_s <= 0.35 and rec.prev_x then
							local vxr = (hx - rec.prev_x) / dt_s
							local vyr = (hy - rec.prev_y) / dt_s
							local spdr = math.sqrt(vxr * vxr + vyr * vyr)
							if spdr >= 45 and spdr <= 1800 then
								rec.vx = (rec.vx or 0) * 0.55 + vxr * 0.45
								rec.vy = (rec.vy or 0) * 0.55 + vyr * 0.45
								rec.vel_spd = math.sqrt(rec.vx * rec.vx + rec.vy * rec.vy)
							else
								rec.vx, rec.vy, rec.vel_spd = 0, 0, 0
							end
						elseif dt_s > 0.35 then
							rec.vx, rec.vy, rec.vel_spd = 0, 0, 0
						end
						rec.prev_x = hx
						rec.prev_y = hy
						if (not rec.has_pos) or (not rec.pos) or H.dist2d_xy(hx, hy, rec.x, rec.y) > 16 then
							rec.pos = Vector(hx, hy, hz)
						end
						rec.x, rec.y, rec.z = hx, hy, hz
						rec.has_pos = true
						rec.last_seen = now
						rec.ms = math.max(260, NPC.GetMoveSpeed(h) or 320)
						if me_x and (rec.vel_spd or 0) >= 60 then
							local rx, ry, rd = H.norm2d(me_x - hx, me_y - hy)
							if rd > 1 then
								local vn = rec.vx * rx + rec.vy * ry
								rec.approaching_me = (vn >= 85)
							else
								rec.approaching_me = true
							end
						else
							rec.approaching_me = false
						end
					end
					if (now - (rec.scan_at or -999)) >= 0.45 then
						rec.scan_at = now
						local blk_it = H.find_blink(h)
						rec.has_blink = (blk_it ~= nil)
						rec.blink_ready = (blk_it ~= nil and (Ability.GetCooldown(blk_it) or 0) <= 2.5)
						local max_gap = 0
						local cc_rdy = false
						for ai = 0, 15 do
							local ab = NPC.GetAbilityByIndex(h, ai)
							if ab and Ability.GetLevel(ab) >= 1 then
								local aname = Ability.GetName(ab)
								if aname then
									local cd = Ability.GetCooldown(ab) or 0
									local gd = K.HERO_GAP_SPELLS[aname]
									if gd and cd <= 3.0 and gd > max_gap then
										max_gap = gd
									end
									if K.HERO_CC_SPELLS[aname] and cd <= 3.0 then
										cc_rdy = true
									end
								end
							end
						end
						rec.gap_reach = max_gap + (rec.blink_ready and 1150 or 0)
						rec.has_cc_ready = cc_rdy
						rec.eff_reach = math.max(900, 720 + rec.gap_reach + (cc_rdy and 220 or 0))
						rec.threat_lvl = (rec.gap_reach >= 700 or (cc_rdy and rec.blink_ready)) and 3 or ((cc_rdy or rec.is_ganker or K.PHYS_CORES[rec.uname] or K.HEAVY_MAGICS[rec.uname]) and 2 or 1)
						if not rec.has_invis then
							if K.INVIS_HEROES[rec.uname]
								or NPC.GetItem(h, "item_invis_sword", true)
								or NPC.GetItem(h, "item_silver_edge", true)
								or NPC.GetItem(h, "item_shadow_amulet", true)
								or NPC.GetItem(h, "item_glimmer_cape", true)
								or NPC.HasState(h, Enum.ModifierState.MODIFIER_STATE_INVISIBLE)
								or NPC.HasModifier(h, "modifier_rune_invis")
								or NPC.HasModifier(h, "modifier_smoke_of_deceit")
							then
								rec.has_invis = true
							end
						end
					end
				else
					local was_vis = (rec.visible == true)
					rec.visible = false
					if was_vis and rec.has_invis and rec.has_pos and rec.pos and me_x and H.dist2d_xy(me_x, me_y, rec.x, rec.y) <= 2400 then
						H.record_invis_cast(rec.pos, now, h)
					end
					local mhp = nil
					if Hero and type(Hero.GetLastMaphackPos) == "function" then
						mhp = Hero.GetLastMaphackPos(h)
					end
					if (not mhp or (math.abs(mhp.x) <= 1 and math.abs(mhp.y) <= 1)) then
						local xh_root = _G and _G["XHelpers"]
						local xhero = type(xh_root) == "table" and xh_root.XHero or nil
						if type(xhero) == "table" and type(xhero.GetDormantPosition) == "function" then
							mhp = xhero:GetDormantPosition(h)
						end
					end
					if mhp and (math.abs(mhp.x) > 1 or math.abs(mhp.y) > 1) then
						local moved_mh = (not rec.mh_x) or H.dist2d_xy(mhp.x, mhp.y, rec.mh_x, rec.mh_y) > 6
						local diff_cur = (not rec.has_pos) or H.dist2d_xy(mhp.x, mhp.y, rec.x, rec.y) > 18
						if moved_mh or diff_cur then
							if (not rec.has_pos) and Hero and type(Hero.GetLastVisibleTime) == "function" then
								local lv = Hero.GetLastVisibleTime(h)
								local mem_cap = ui.enemy_mem_sec and ui.enemy_mem_sec:Get() or 28
								if type(lv) == "number" and lv > 0 and (now - lv) <= mem_cap then
									rec.last_seen = math.max(rec.last_seen or -999, lv)
								end
							end
							H.record_fog_enemy_pos(me, h, mhp, now)
						end
					end
					if (now - (rec.mh_at or -999)) > 1.8 then
						rec.vx, rec.vy, rec.vel_spd = 0, 0, 0
						rec.approaching_me = false
					end
				end
			else
				rec.visible = false
				rec.vx, rec.vy, rec.vel_spd = 0, 0, 0
				rec.approaching_me = false
			end
		end
	end
	local miss_invis = 0
	for k, rec in pairs(th.enemies) do
		if not seen_idx[k] then
			th.enemies[k] = nil
			if state.dodge and state.dodge.enemy_abs then
				state.dodge.enemy_abs[k] = nil
			end
		elseif rec.alive and (not rec.visible) and rec.has_invis then
			local age_ls = now - (rec.last_seen or -999)
			local far_known = rec.has_pos and age_ls <= 3.5 and me_x and H.dist2d_xy(me_x, me_y, rec.x, rec.y) > 3800
			if not far_known then
				miss_invis = miss_invis + 1
			end
		end
	end
	th.missing_invis_count = miss_invis
	th.visible_alive = vis
	th.total_alive = tot
	if tot == 0 then
		th.map_state = "FREE"
	elseif vis == 0 then
		th.map_state = "DARK"
	elseif tot == 1 or vis >= math.max(3, tot - 1) then
		th.map_state = "FREE"
	elseif vis >= 2 then
		th.map_state = "CAUTIOUS"
	else
		th.map_state = "DARK"
	end
	for i = #th.tp_alerts, 1, -1 do
		if now > th.tp_alerts[i].until_t then
			table.remove(th.tp_alerts, i)
		end
	end
	if th.hotspots then
		for i = #th.hotspots, 1, -1 do
			if now > th.hotspots[i].expires then
				table.remove(th.hotspots, i)
			end
		end
	end
	if th.invis_casts then
		for i = #th.invis_casts, 1, -1 do
			if now > th.invis_casts[i].expires then
				table.remove(th.invis_casts, i)
			end
		end
	end
	if th._invis_pt_idx then
		for k, v in pairs(th._invis_pt_idx) do
			if not v or (now - (v.at or 0)) > 3.0 then
				th._invis_pt_idx[k] = nil
			end
		end
	end
end

function H.count_ward_threat_enemies(pos, now)
	local th = state.threat
	if (th.total_alive or 0) == 0 then return 0 end
	local cnt = 0
	for _, rec in pairs(th.enemies) do
		if rec.alive then
			local seen_recent = rec.visible or (rec.has_pos and (now - (rec.last_seen or -999)) <= 8.0)
			if not seen_recent then
				cnt = cnt + 1
			elseif rec.has_pos and H.dist2d_xy(pos.x, pos.y, rec.x, rec.y) <= 4200 then
				cnt = cnt + 1
			end
		end
	end
	return cnt
end

function H.update_ward_detector(me, now)
	local th = state.threat
	local list = th.suspected_wards
	if not list then
		list = {}
		th.suspected_wards = list
	end
	for i = #list, 1, -1 do
		if now > list[i].expires then
			table.remove(list, i)
		end
	end
	if not (ui.ward_detect and ui.ward_detect:Get()) or not me or not Entity.IsAlive(me) or H.in_fountain(me) then
		th.vis_mystery_since = 0
		return
	end
	if (th.total_alive or 0) == 0 then
		th.vis_mystery_since = 0
		return
	end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return end
	local vis = NPC.IsVisibleToEnemies(me)
	if not vis then
		th.vis_mystery_since = 0
		for i = #list, 1, -1 do
			if H.dist2d(me_pos, list[i].pos) <= 450 then
				table.remove(list, i)
			end
		end
		return
	end
	if NPC.HasModifier(me, "modifier_bounty_hunter_track")
		or NPC.HasModifier(me, "modifier_slardar_amplify_damage")
		or NPC.HasModifier(me, "modifier_spirit_breaker_charge_of_darkness_vision")
		or NPC.HasModifier(me, "modifier_item_dustofappearance")
	then
		th.vis_mystery_since = 0
		return
	end
	local my_team = Entity.GetTeamNum(me)
	local en_h = Heroes.InRadius(me_pos, 1850, my_team, Enum.TeamType.TEAM_ENEMY, true, true) or {}
	if #en_h > 0 then
		th.vis_mystery_since = 0
		return
	end
	local en_u = NPCs.InRadius(me_pos, 1050, my_team, Enum.TeamType.TEAM_ENEMY, false, true) or {}
	for i = 1, #en_u do
		local u = en_u[i]
		if u and Entity.IsAlive(u) and not Entity.IsDormant(u) then
			local un = NPC.GetUnitName(u) or ""
			if un ~= "npc_dota_observer_wards" then
				th.vis_mystery_since = 0
				return
			end
		end
	end
	local towers = H.update_towers(me, now)
	for i = 1, #towers do
		if not towers[i].is_ally and towers[i].pos and H.dist2d(me_pos, towers[i].pos) < 1950 then
			th.vis_mystery_since = 0
			return
		end
	end
	local outposts = state.farm.outposts_cache or {}
	for i = 1, #outposts do
		if not outposts[i].is_ally and outposts[i].pos and H.dist2d(me_pos, outposts[i].pos) < 1500 then
			th.vis_mystery_since = 0
			return
		end
	end
	if (th.vis_mystery_since or 0) <= 0 then
		th.vis_mystery_since = now
		return
	end
	if (now - th.vis_mystery_since) < 0.45 then return end
	for i = 1, #list do
		if H.dist2d(me_pos, list[i].pos) <= 1350 then
			list[i].at = now
			return
		end
	end
	list[#list + 1] = { pos = Vector(me_pos.x, me_pos.y, me_pos.z), at = now, expires = now + 360.0 }
	if #list > 10 then table.remove(list, 1) end
	H.push_toast("ward", L("tnk_toast_ward"), "", me_pos, nil, "panorama/images/items/ward_observer_png.vtex_c", 4.0, now)
end

function H.add_danger_hotspot(pos, now, dur, rad)
	if not pos then return end
	local th = state.threat
	th.hotspots = th.hotspots or {}
	local list = th.hotspots
	local d_exp = now + (dur or 22.0)
	local d_rad = rad or 1750
	for i = 1, #list do
		local hs = list[i]
		if hs and hs.pos and now <= hs.expires and H.dist2d_xy(hs.pos.x, hs.pos.y, pos.x, pos.y) <= 550 then
			hs.pos = Vector(pos.x, pos.y, pos.z)
			hs.at = now
			hs.expires = math.max(hs.expires, d_exp)
			hs.rad = math.max(hs.rad or d_rad, d_rad)
			return
		end
	end
	list[#list + 1] = { pos = Vector(pos.x, pos.y, pos.z), at = now, expires = d_exp, rad = d_rad }
	if #list > 8 then table.remove(list, 1) end
end

function H.eval_risk_at(pos, now, ignore_hg_relief)
	if not pos then return 999 end
	local th = state.threat
	local mem_sec = ui.enemy_mem_sec and ui.enemy_mem_sec:Get() or 28
	local safe_r = ui.danger_radius and ui.danger_radius:Get() or 1450
	local caut = ui.caution_level and ui.caution_level:Get() or 1
	local mult = (caut == 0) and 0.72 or ((caut == 2) and 1.45 or 1.0)
	local risk = 0

	for _, rec in pairs(th.enemies) do
		if rec.alive and rec.has_pos then
			local d = H.dist2d_xy(pos.x, pos.y, rec.x, rec.y)
			if rec.visible then
				local reach = math.max(safe_r, rec.eff_reach or 900)
				if d < reach then
					local k = 1 - (d / reach)
					local base_pen = ((rec.threat_lvl or 1) >= 3 and 220) or (((rec.threat_lvl or 1) == 2) and 165 or 135)
					local e_risk = (base_pen * k + 55) * mult
					if not ignore_hg_relief and (rec.gap_reach or 0) == 0 and (pos.z or 0) > ((rec.z or pos.z or 0) + 55) and d >= 950 then
						e_risk = e_risk * 0.62
					end
					risk = risk + e_risk
				end
			else
				local dt = now - rec.last_seen
				if dt >= 0 and dt <= mem_sec then
					if dt <= 5.0 then
						local fresh_reach = math.max(safe_r, rec.eff_reach or 950)
						if d < fresh_reach then
							local fresh_k = 1.0 - (d / fresh_reach)
							local fresh_fade = 1.0 - (dt / 5.0) * 0.25
							local base_pen = ((rec.threat_lvl or 1) >= 3 and 215) or (((rec.threat_lvl or 1) == 2) and 160 or 125)
							risk = risk + (base_pen * fresh_k + 50) * fresh_fade * mult
						end
					else
						local expand = math.max(safe_r * 0.85, H.clamp(rec.ms * dt, 420, 3400) + (rec.gap_reach or 0) * 0.55 + 700)
						local decay = 1.0 - (dt / mem_sec)
						local miss_pen = ((rec.threat_lvl or 1) >= 3 and 175) or (((rec.threat_lvl or 1) == 2) and 130 or 95)
						if d < expand then
							local k = 1.0 - (d / expand)
							local core_b = (dt <= 12.0 and d <= 1250) and ((1.0 - dt / 12.0) * ((rec.threat_lvl or 1) >= 2 and 55 or 30)) or 0
							risk = risk + (miss_pen * k * decay + core_b) * mult
						end
					end
				end
			end
		end
	end

	if th.hotspots and #th.hotspots > 0 then
		for i = 1, #th.hotspots do
			local hs = th.hotspots[i]
			if hs and hs.pos and now <= hs.expires then
				local hrad = hs.rad or 1750
				local d = H.dist2d_xy(pos.x, pos.y, hs.pos.x, hs.pos.y)
				if d < hrad then
					local span = math.max(1.0, hs.expires - (hs.at or (hs.expires - 22.0)))
					local decay = H.clamp((hs.expires - now) / span, 0.25, 1.0)
					risk = risk + 165 * (1.0 - d / hrad) * decay * mult
				end
			end
		end
	end

	for i = 1, #th.tp_alerts do
		local tp = th.tp_alerts[i]
		local d = H.dist2d_xy(pos.x, pos.y, tp.pos.x, tp.pos.y)
		if d < 1550 then
			risk = risk + 140 * (1 - d / 1550) * mult
		end
	end

	if ui.ward_detect and ui.ward_detect:Get() and th.suspected_wards and #th.suspected_wards > 0 then
		for i = 1, #th.suspected_wards do
			local wd = th.suspected_wards[i]
			if now <= wd.expires and H.dist2d_xy(pos.x, pos.y, wd.pos.x, wd.pos.y) < 1550 then
				local thr_cnt = H.count_ward_threat_enemies(wd.pos, now)
				if thr_cnt <= 0 then
					risk = risk + 5
				elseif thr_cnt == 1 then
					risk = risk + 18 * mult
				elseif thr_cnt == 2 then
					risk = risk + 42 * mult
				else
					risk = risk + 62 * mult
				end
				break
			end
		end
	end

	if th.invis_casts and #th.invis_casts > 0 then
		for i = 1, #th.invis_casts do
			local ic = th.invis_casts[i]
			if ic and ic.pos and now <= ic.expires then
				local age = math.max(0, now - (ic.at or now))
				local rad = math.min(1850, 720 + age * (ic.ms or 400) * 0.72)
				local d = H.dist2d_xy(pos.x, pos.y, ic.pos.x, ic.pos.y)
				if d < rad then
					local decay = H.clamp((ic.expires - now) / 12.0, 0.25, 1.0)
					risk = risk + 175 * (1.0 - d / rad) * decay * mult
				end
			end
		end
	end

	local me = Heroes.GetLocal()
	if me then
		local dzs = H.combat_danger_zones(me, now)
		if dzs and #dzs > 0 and H.pos_in_danger_zone(pos, dzs, 75, me) then
			risk = risk + 220
		end
		local has_blk = (H.find_blink(me) ~= nil)
		local hard_r = has_blk and 1040 or 1200
		local towers = H.update_towers(me, now)
		for i = 1, #towers do
			local tw = towers[i]
			if not tw.is_ally then
				local dt_w = H.dist2d_xy(pos.x, pos.y, tw.pos.x, tw.pos.y)
				if dt_w < hard_r then
					risk = risk + 500
				elseif dt_w < 1600 then
					risk = risk + ((1600 - dt_w) / 400) * 55 * mult + ((th.map_state ~= "FREE") and 35 or 0)
				end
			end
		end
		local my_team = Entity.GetTeamNum(me)
		local sign = (my_team == Enum.TeamNum.TEAM_RADIANT) and 1 or -1
		local diag = (pos.x + pos.y) * sign
		local enemy_half = (diag > 500)
		local river_edge = (diag > 200) and (not enemy_half)
		local f_st = state.farm
		local p_ln = 2
		if (pos.y - pos.x) > 2800 then p_ln = 1
		elseif (pos.x - pos.y) > 2800 then p_ln = 3 end
		local ln_t1_up = (f_st.ally_t1_lane and f_st.ally_t1_lane[p_ln] ~= false)
		local ln_t2_up = (f_st.ally_t2_lane and f_st.ally_t2_lane[p_ln] ~= false)
		if enemy_half then
			if th.map_state == "DARK" then
				risk = risk + 82 * mult
			elseif th.map_state == "CAUTIOUS" then
				risk = risk + 36 * mult
			end
			if (th.total_alive or 0) > 0 then
				local a_t1 = f_st.ally_t1_count or 3
				if (a_t1 <= 1 or (not ln_t1_up and not ln_t2_up)) and th.map_state ~= "FREE" then
					risk = risk + ((a_t1 == 0 or not ln_t2_up) and 52 or 34) * mult + (has_blk and 0 or 28)
				elseif not ln_t1_up and th.map_state ~= "FREE" then
					risk = risk + 26 * mult
				elseif diag > 1600 and not has_blk and (f_st.enemy_t1_count or 3) < 3 then
					risk = risk + 30 * mult
				end
			end
		elseif river_edge and (th.total_alive or 0) > 0 then
			if th.map_state == "DARK" then
				risk = risk + (has_blk and 36 or 52) * mult
			elseif th.map_state == "CAUTIOUS" and not has_blk then
				risk = risk + 22 * mult
			end
		elseif (th.total_alive or 0) > 0 and th.map_state ~= "FREE" then
			local fpos_r = f_st.fountain_pos
			if (f_st.ally_t1_count or 3) == 0 and (f_st.ally_t2_count or 3) == 0 then
				if fpos_r and H.dist2d(pos, fpos_r) > 4800 then
					risk = risk + 65 * mult
				end
			elseif (f_st.ally_t1_count or 3) == 0 and th.map_state == "DARK" and not has_blk then
				if fpos_r and H.dist2d(pos, fpos_r) > 5400 then
					risk = risk + 22 * mult
				end
			end
		end
	end
	return risk
end

function H.is_ethereal_self(me)
	if not me then return false end
	if NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_ATTACK_IMMUNE) then
		return true
	end
	if NPC.HasModifier(me, "modifier_ghost_state")
		or NPC.HasModifier(me, "modifier_item_ethereal_blade_ethereal")
		or NPC.HasModifier(me, "modifier_item_crellas_crozier_active")
	then
		return true
	end
	return false
end

function H.get_glimmer_mod(me, now)
	if not me then return nil, 0 end
	local mod = NPC.GetModifier(me, "modifier_item_glimmer_cape_fade")
	if not mod then return nil, 0 end
	local rem = (Modifier.GetDieTime(mod) or 0) - (now or GameRules.GetGameTime())
	return mod, rem
end

function H.get_cyclone_mod(me, now)
	if not me then return nil, 0, false end
	local t = now or GameRules.GetGameTime()
	local m_ww = NPC.GetModifier(me, "modifier_wind_waker") or NPC.GetModifier(me, "modifier_item_wind_waker")
	if m_ww then
		return m_ww, (Modifier.GetDieTime(m_ww) or 0) - t, true
	end
	local m_eul = NPC.GetModifier(me, "modifier_eul_cyclone")
	if m_eul then
		local ww_it = NPC.GetItem(me, "item_wind_waker", true)
		return m_eul, (Modifier.GetDieTime(m_eul) or 0) - t, (ww_it ~= nil)
	end
	return nil, 0, false
end

function H.is_revealed_invis(me, me_pos, now)
	if not me then return false end
	if NPC.HasModifier(me, "modifier_truesight")
		or NPC.HasModifier(me, "modifier_item_dustofappearance")
		or NPC.HasModifier(me, "modifier_bounty_hunter_track")
		or NPC.HasModifier(me, "modifier_slardar_amplify_damage")
		or NPC.HasModifier(me, "modifier_gem_true_sight")
		or NPC.HasModifier(me, "modifier_tower_truesight_aura")
	then
		return true
	end
	local pos = me_pos or Entity.GetAbsOrigin(me)
	local towers = H.update_towers(me, now)
	for i = 1, #towers do
		if not towers[i].is_ally and H.dist2d(pos, towers[i].pos) < 980 then
			return true
		end
	end
	local enemies = Heroes.InRadius(pos, 1000, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY, true, true) or {}
	for i = 1, #enemies do
		local eh = enemies[i]
		if eh and Entity.IsAlive(eh) then
			if NPC.HasItem(eh, "item_gem", true) or NPC.HasModifier(eh, "modifier_item_gem") then
				return true
			end
		end
	end
	if NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVISIBLE) and NPC.IsVisibleToEnemies(me) then
		return true
	end
	return false
end

function H.find_escape_dir_pos(me, me_pos, threat_pos, max_range, prefer_pos, now)
	local fpos = state.farm.fountain_pos or H.get_fountains(me) or Vector(-7456, -6938, 393)
	local bx, by
	if prefer_pos then
		bx, by = H.norm2d(prefer_pos.x - me_pos.x, prefer_pos.y - me_pos.y)
	else
		local ax, ay = H.norm2d(me_pos.x - threat_pos.x, me_pos.y - threat_pos.y)
		local fx, fy = H.norm2d(fpos.x - me_pos.x, fpos.y - me_pos.y)
		bx, by = H.norm2d(ax * 0.65 + fx * 0.35, ay * 0.65 + fy * 0.35)
	end
	local angles = { 0, 0.42, -0.42, 0.88, -0.88, 1.35, -1.35, 1.85, -1.85 }
	local scales = { 0.96, 0.78, 0.56, 0.36 }
	local zones = H.combat_danger_zones(me, now)
	local best_pos = nil
	local best_score = -999999
	for si = 1, #scales do
		local dist = max_range * scales[si]
		for ai = 1, #angles do
			local a = angles[ai]
			local ca, sa = math.cos(a), math.sin(a)
			local vx = bx * ca - by * sa
			local vy = bx * sa + by * ca
			local cand = H.vec_ground(me_pos.x + vx * dist, me_pos.y + vy * dist, me_pos.z)
			if H.is_traversable_clean(cand) then
				local risk = H.eval_risk_at(cand, now, true)
				local tr = Trees.InRadius(cand, 230, true)
				local tree_bonus = (tr and #tr >= 2) and 28 or 0
				local sep = prefer_pos and (0) or (H.dist2d(cand, threat_pos) * 0.05)
				local dz_pen = H.pos_in_danger_zone(cand, zones, 85) and 1800 or 0
				local sc = sep + tree_bonus - risk - dz_pen - math.abs(a) * 14
				if sc > best_score then
					best_score = sc
					best_pos = cand
				end
			end
		end
	end
	if not best_pos and prefer_pos then
		local pd = H.dist2d(me_pos, prefer_pos)
		local step = math.min(max_range, math.max(260, pd))
		best_pos = H.vec_ground(me_pos.x + bx * step, me_pos.y + by * step, me_pos.z)
	end
	return best_pos
end

function H.is_pos_vision_explained(me, check_pos, my_team, now)
	local explained = false
	local en_h = Heroes.InRadius(check_pos, 1900, my_team, Enum.TeamType.TEAM_ENEMY, true, true) or {}
	if #en_h > 0 then
		explained = true
	end
	if not explained then
		local en_u = NPCs.InRadius(check_pos, 1250, my_team, Enum.TeamType.TEAM_ENEMY, false, true) or {}
		for i = 1, #en_u do
			local u = en_u[i]
			if u and Entity.IsAlive(u) and not Entity.IsDormant(u) then
				local un = NPC.GetUnitName(u) or ""
				if un ~= "npc_dota_observer_wards" then
					explained = true
					break
				end
			end
		end
	end
	if not explained then
		local en_w = NPCs.InRadius(check_pos, 1650, my_team, Enum.TeamType.TEAM_ENEMY, false, true) or {}
		for i = 1, #en_w do
			local u = en_w[i]
			if u and Entity.IsAlive(u) and not Entity.IsDormant(u) and (NPC.GetUnitName(u) or "") == "npc_dota_observer_wards" then
				explained = true
				break
			end
		end
	end
	local near_ally_tw = false
	local towers = H.update_towers(me, now)
	for i = 1, #towers do
		local tw = towers[i]
		if tw and tw.pos then
			local td = H.dist2d(check_pos, tw.pos)
			if tw.is_ally and td < 720 then
				near_ally_tw = true
			elseif (not tw.is_ally) and td < 1950 then
				explained = true
			end
		end
	end
	if not explained then
		local outposts = state.farm.outposts_cache or {}
		for i = 1, #outposts do
			if not outposts[i].is_ally and outposts[i].pos and H.dist2d(check_pos, outposts[i].pos) < 1550 then
				explained = true
				break
			end
		end
	end
	return explained, near_ally_tw
end

function H.eval_invis_vbe_threat(me, me_pos, now)
	local th = state.threat
	if not (ui.esc_invis_warn and ui.esc_invis_warn:Get()) or (th.total_alive or 0) == 0 then
		th.vbe_unexp_since = 0
		th.vbe_prev_vis = false
		return false, nil, nil
	end

	local fog_pos = nil
	local fog_d = 99999
	local fog_reason = nil
	for _, rec in pairs(th.enemies) do
		if rec.alive and (not rec.visible) and rec.has_pos and rec.mh_at then
			local age = now - rec.mh_at
			if age >= 0 and age <= 3.0 then
				local fd = H.dist2d_xy(me_pos.x, me_pos.y, rec.x, rec.y)
				local thr_d = (rec.has_invis or rec.is_ganker or rec.has_blink) and 1150 or 950
				if fd < thr_d and fd < fog_d then
					fog_d = fd
					fog_pos = rec.pos or Vector(rec.x, rec.y, rec.z or me_pos.z)
					fog_reason = rec.has_invis and "INVIS" or "FOG"
				end
			end
		end
	end

	if not fog_pos and th.invis_casts and #th.invis_casts > 0 then
		for i = 1, #th.invis_casts do
			local ic = th.invis_casts[i]
			if ic and ic.pos and now <= ic.expires then
				local age = math.max(0, now - (ic.at or now))
				if age <= 8.0 then
					local fd = H.dist2d(me_pos, ic.pos)
					local thr_d = math.min(1350, 680 + age * (ic.ms or 400) * 0.65)
					if fd < thr_d and fd < fog_d then
						fog_d = fd
						fog_pos = ic.pos
						fog_reason = "INVIS"
					end
				end
			end
		end
	end

	local my_team = Entity.GetTeamNum(me)
	local invis_active = ((th.missing_invis_count or 0) > 0) or (now < (th.invis_alert_until or 0))
	local vis_now = (NPC.IsVisibleToEnemies(me) == true)
	if not vis_now then
		th.vbe_prev_vis = false
		th.vbe_last_clear_pos = Vector(me_pos.x, me_pos.y, me_pos.z)
		th.vbe_last_clear_at = now
		th.vbe_unexp_since = 0
		if (not th.vbe_still_pos) or H.dist2d(me_pos, th.vbe_still_pos) > 55 then
			th.vbe_still_pos = Vector(me_pos.x, me_pos.y, me_pos.z)
			th.vbe_still_since = now
		end
		if fog_pos then
			return true, fog_pos, fog_reason
		end
		if invis_active and not H.has_global_reveal(me, now) then
			local allies = NPCs.InRadius(me_pos, 950, my_team, Enum.TeamType.TEAM_FRIEND, true, true) or {}
			local creep_vbe_cnt = 0
			local creep_vbe_pos = nil
			local wards = th.suspected_wards or {}
			for i = 1, #allies do
				local au = allies[i]
				if au and au ~= me and Entity.IsAlive(au) and not Entity.IsDormant(au)
					and (Entity.IsHero(au) or (NPC.IsLaneCreep and NPC.IsLaneCreep(au)))
					and NPC.IsVisibleToEnemies(au) == true
					and not NPC.HasModifier(au, "modifier_bounty_hunter_track")
					and not NPC.HasModifier(au, "modifier_slardar_amplify_damage")
					and not NPC.HasModifier(au, "modifier_item_dustofappearance")
				then
					local aup = Entity.GetAbsOrigin(au)
					if aup then
						local near_w = false
						for wi = 1, #wards do
							if wards[wi] and now <= wards[wi].expires and H.dist2d(aup, wards[wi].pos) <= 1200 then
								near_w = true
								break
							end
						end
						if not near_w then
							local exp_a, atw_a = H.is_pos_vision_explained(me, aup, my_team, now)
							if not exp_a and not atw_a then
								if Entity.IsHero(au) and H.dist2d(me_pos, aup) <= 850 then
									return true, aup, "INVIS"
								end
								creep_vbe_cnt = creep_vbe_cnt + 1
								if not creep_vbe_pos then creep_vbe_pos = aup end
							end
						end
					end
				end
			end
			if creep_vbe_pos and (creep_vbe_cnt >= 2 or now < (th.invis_alert_until or 0)) then
				return true, creep_vbe_pos, "INVIS"
			end
		end
		return false, nil, nil
	end

	if fog_pos then
		return true, fog_pos, fog_reason
	end

	local explained = H.has_global_reveal(me, now)

	local near_ally_tw = false
	if not explained then
		explained, near_ally_tw = H.is_pos_vision_explained(me, me_pos, my_team, now)
	end

	if explained then
		th.vbe_unexp_since = 0
		th.vbe_prev_vis = true
		return false, nil, nil
	end

	if (th.vbe_unexp_since or 0) <= 0 then
		th.vbe_unexp_since = now
	end
	local unexp_dur = now - th.vbe_unexp_since
	local was_still = (th.vbe_still_pos ~= nil)
		and ((th.vbe_last_clear_at or -999) - (th.vbe_still_since or now) >= 0.35)
		and ((now - (th.vbe_last_clear_at or -999)) <= 1.8)
		and (H.dist2d(me_pos, th.vbe_still_pos) < 120)
	local sudden_flip = was_still and unexp_dur >= 0.08
	local invis_vbe = invis_active and (not near_ally_tw) and unexp_dur >= 0.14
	th.vbe_prev_vis = true

	if sudden_flip or invis_vbe then
		return true, nil, invis_active and "INVIS" or "SMOKE"
	end
	return false, nil, nil
end

function H.tick_smart_escape(me, now)
	local esc = state.escape
	local manual = (not Input.IsInputCaptured())
		and ui.escape_key
		and ui.escape_key:Get() ~= Enum.ButtonCode.KEY_NONE
		and (ui.escape_key:IsDown() == true)
	local raw_auto = (ui.smart_escape and ui.smart_escape:Get() == true)
	local farm_only = (not ui.esc_farm_only) or (ui.esc_farm_only:Get() == true)
	local auto_on = raw_auto and (not (state.combat and state.combat.active)) and ((not farm_only) or (state.farm_active == true))
	if (not manual and not auto_on) or (not manual and H.in_fountain(me)) then
		state.threat.danger_now = false
		state.threat.escape_until = 0
		esc.active = false
		esc.manual = false
		esc.phase = "IDLE"
		esc.status_text = ""
		return false
	end
	if not manual and (H.is_ext_cast_yielding(now) or now < (state.ext_save_until or 0)) then
		return false
	end
	if (esc.next_order_at or 0) > now + 2.0 then
		esc.next_order_at = 0
	end
	if (state.farm.mobility_lock_until or 0) > now + 2.5 then
		state.farm.mobility_lock_until = 0
	end

	local me_pos = Entity.GetAbsOrigin(me)
	local f = state.farm
	local th = state.threat
	local hp = Entity.GetHealth(me) or 0
	local max_hp = math.max(1, Entity.GetMaxHealth(me) or 1)
	local hp_drop = 0
	if f.last_hp and (now - (f.last_hp_at or 0)) < 0.45 then
		hp_drop = (f.last_hp - hp) / max_hp
	end
	f.last_hp = hp
	f.last_hp_at = now

	local cyc_mod, cyc_rem, is_ww = H.get_cyclone_mod(me, now)
	if cyc_mod then
		esc.active = manual or (now <= (th.escape_until or 0))
		esc.manual = manual
		if esc.active then
			esc.phase = "CYCLONE"
			esc.status_text = string.format("%s %.1fs", is_ww and "WW" or "EUL", math.max(0, cyc_rem))
			if is_ww and now >= (f.next_order_at or 0) then
				local prefer = manual and Input.GetWorldCursorPos() or H.get_fountains(me)
				local wpos = prefer or me_pos
				H.move_to(me, wpos, true, "tnk_esc")
				f.next_order_at = now + 0.14
			end
			return true
		end
	end

	if H.is_disabled_self(me) then
		state.threat.danger_now = false
		esc.active = false
		esc.manual = false
		esc.phase = "DISABLED"
		return false
	end

	local closest_enemy = nil
	local closest_dist = 99999
	local immediate_threat = false
	local has_phys_threat = false
	local has_magic_threat = false
	local phys_target = nil
	local my_team = Entity.GetTeamNum(me)
	local enemies = Heroes.InRadius(me_pos, 1550, my_team, Enum.TeamType.TEAM_ENEMY, true, true) or {}
	for i = 1, #enemies do
		local eh = enemies[i]
		local ext_dis = (not manual) and (eh == state.ext_disable_tgt) and (now < (state.ext_disable_until or 0))
		if eh and Entity.IsAlive(eh) and (manual or (not ext_dis and not H.is_enemy_neutralized(eh))) then
			local d = H.dist2d(me_pos, Entity.GetAbsOrigin(eh))
			local un = NPC.GetUnitName(eh)
			if d < closest_dist then
				closest_dist = d
				closest_enemy = eh
			end
			if d < 850 and (K.PHYS_CORES[un] or (d < 500 and NPC.IsRanged and not NPC.IsRanged(eh))) then
				has_phys_threat = true
				if not phys_target or d < H.dist2d(me_pos, Entity.GetAbsOrigin(phys_target)) then phys_target = eh end
			end
			if d < 950 and K.HEAVY_MAGICS[un] then
				has_magic_threat = true
			end
			local rec = th.enemies[Entity.GetIndex(eh)]
			local eff_r = rec and rec.eff_reach or ((H.find_blink(eh) or K.GANKERS[un]) and 1150 or 850)
			local thr = (rec and rec.approaching_me) and eff_r or math.min(1150, eff_r * 0.85)
			if d < thr or d < 880 then
				immediate_threat = true
			end
		end
	end
	if hp_drop >= 0.10 then
		local is_hero_dmg = (closest_enemy ~= nil)
		if not is_hero_dmg and (th.total_alive or 0) > 0 and now >= (th.global_dmg_until or 0) then
			local near_n = NPCs.InRadius(me_pos, 800, Enum.TeamNum.TEAM_NEUTRAL, Enum.TeamType.TEAM_BOTH, false, true) or {}
			local has_n = false
			for i = 1, #near_n do
				if near_n[i] and Entity.IsAlive(near_n[i]) and NPC.IsNeutral(near_n[i]) then
					has_n = true
					break
				end
			end
			if not has_n then
				is_hero_dmg = true
			end
		end
		if is_hero_dmg then
			f.last_hero_dmg_at = now
		end
	end
	th.closest_enemy = closest_enemy
	th.closest_dist = closest_dist

	local incoming_spell = false
	local tp_mgr = _G and _G["TargetProjectiles"]
	if type(tp_mgr) == "table" and type(tp_mgr.GetAll) == "function" then
		local projs = tp_mgr.GetAll() or {}
		for i = 1, #projs do
			local p = projs[i]
			if p and p.target == me and not p.attack and p.source and not Entity.IsSameTeam(me, p.source) and Entity.IsHero(p.source) then
				incoming_spell = true
				f.last_hero_dmg_at = now
				if not closest_enemy then
					closest_enemy = p.source
					closest_dist = H.dist2d(me_pos, Entity.GetAbsOrigin(p.source))
				end
				break
			end
		end
	end

	local dp = _G and _G["LIB_DAMAGE_PREDICTION"]
	if type(dp) == "table" and type(dp.unit_attack) == "table" then
		for att, sw in pairs(dp.unit_attack) do
			if sw and sw.target == me and att and Entity.IsHero(att) and not Entity.IsSameTeam(me, att) then
				immediate_threat = true
				if K.PHYS_CORES[NPC.GetUnitName(att)] then
					has_phys_threat = true
					if not phys_target then phys_target = att end
				end
				if not closest_enemy then
					closest_enemy = att
					closest_dist = H.dist2d(me_pos, Entity.GetAbsOrigin(att))
				end
				break
			end
		end
	end

	local vis_dark_danger = false
	if auto_on and ui.esc_vis_warn:Get() and th.map_state == "DARK" and NPC.IsVisibleToEnemies(me) and not H.has_global_reveal(me, now) then
		local near_tower = false
		local towers = H.update_towers(me, now)
		for i = 1, #towers do
			if towers[i].is_ally and H.dist2d(me_pos, towers[i].pos) < 850 then
				near_tower = true
				break
			end
		end
		if not near_tower then
			vis_dark_danger = true
		end
	end

	local invis_danger, fog_threat_pos, invis_reason = false, nil, nil
	if auto_on then
		invis_danger, fog_threat_pos, invis_reason = H.eval_invis_vbe_threat(me, me_pos, now)
	end

	local zone_exit = nil
	if auto_on then
		local dz_esc = H.combat_danger_zones(me, now)
		if dz_esc and #dz_esc > 0 then
			zone_exit = H.find_danger_exit_pos(me, me_pos, dz_esc, H.get_fountains(me), true)
		end
	end
	local zone_danger = (zone_exit ~= nil)

	local tp_near = false
	for i = 1, #th.tp_alerts do
		if H.dist2d(me_pos, th.tp_alerts[i].pos) < 1050 then
			tp_near = true
			break
		end
	end

	local auto_danger = auto_on and (immediate_threat or incoming_spell or zone_danger or invis_danger or tp_near or vis_dark_danger or ((now - f.last_hero_dmg_at) < 0.55 and closest_enemy ~= nil))
	if not manual and not auto_danger then
		if now > (th.escape_until or 0) then
			th.danger_now = false
			esc.active = false
			esc.manual = false
			esc.phase = "IDLE"
			esc.status_text = ""
			return false
		end
		if not esc.active then return false end
	else
		th.danger_now = true
		th.escape_until = now + (manual and 0.35 or 2.2)
		if not manual and (closest_enemy or incoming_spell or invis_danger or zone_danger) then
			if (now - (esc.last_hs_at or -999)) >= 3.5 then
				esc.last_hs_at = now
				local hs_p = closest_enemy and Entity.GetAbsOrigin(closest_enemy) or fog_threat_pos or me_pos
				H.add_danger_hotspot(hs_p, now, invis_danger and 18.0 or 22.0, invis_danger and 1650 or 1750)
			end
		end
	end

	esc.active = true
	esc.manual = manual
	if not manual then
		f.fsm = "ESCAPE"
	end
	if manual then th.escape_reason = "MANUAL"
	elseif zone_danger then th.escape_reason = "AOE"
	elseif incoming_spell then th.escape_reason = "PROJ"
	elseif invis_danger then th.escape_reason = invis_reason or "INVIS"
	elseif tp_near then th.escape_reason = "TP"
	elseif vis_dark_danger then th.escape_reason = "VISION"
	else th.escape_reason = "ENEMY"
	end

	if (now - (esc.last_toast_at or -999)) >= 6.0 and not manual then
		esc.last_toast_at = now
		local c_un = closest_enemy and NPC.GetUnitName(closest_enemy) or nil
		local t_lbl = invis_danger and L("tnk_toast_invis") or L("tnk_toast_escape")
		local t_ic = c_un and ("panorama/images/heroes/icons/" .. c_un .. "_png.vtex_c") or (invis_danger and "panorama/images/items/dust_png.vtex_c" or "panorama/images/spellicons/tinker_keen_teleport_png.vtex_c")
		local t_pos = closest_enemy and Entity.GetAbsOrigin(closest_enemy) or fog_threat_pos or me_pos
		H.push_toast("escape", t_lbl, th.escape_reason, t_pos, c_un, t_ic, 4.0, now)
	end

	local fpos = H.get_fountains(me)
	local dir_mode = (ui.esc_dir_mode and ui.esc_dir_mode:Get()) or 0
	local goal_pos = nil
	if dir_mode == 1 then
		goal_pos = fpos
	elseif dir_mode == 2 then
		local best_tw, best_td = nil, fpos and H.dist2d(me_pos, fpos) or 99999
		local towers = H.update_towers(me, now)
		for i = 1, #towers do
			local tw = towers[i]
			if tw and tw.is_ally and tw.pos then
				local td = H.dist2d(me_pos, tw.pos)
				if td < best_td and td > 260 then
					best_td = td
					best_tw = tw.pos
				end
			end
		end
		if best_tw and fpos then
			local btx, bty = H.norm2d(fpos.x - best_tw.x, fpos.y - best_tw.y)
			goal_pos = H.vec_ground(best_tw.x + btx * 180, best_tw.y + bty * 180, best_tw.z)
		else
			goal_pos = best_tw or fpos
		end
	elseif manual then
		goal_pos = Input.GetWorldCursorPos()
	elseif zone_exit then
		goal_pos = zone_exit
	end
	esc.goal_pos = goal_pos or fpos
	local cursor_pos = goal_pos
	local threat_pos = closest_enemy and Entity.GetAbsOrigin(closest_enemy) or fog_threat_pos or (fpos and (me_pos + (me_pos - fpos):Normalized() * 500) or me_pos + Vector(500, 500, 0))
	local esc_dir_x, esc_dir_y
	if cursor_pos and H.dist2d(me_pos, cursor_pos) > 35 then
		esc_dir_x, esc_dir_y = H.norm2d(cursor_pos.x - me_pos.x, cursor_pos.y - me_pos.y)
	elseif closest_enemy or fog_threat_pos then
		local ax, ay = H.norm2d(me_pos.x - threat_pos.x, me_pos.y - threat_pos.y)
		local fx, fy = H.norm2d((fpos and fpos.x or -7456) - me_pos.x, (fpos and fpos.y or -6938) - me_pos.y)
		esc_dir_x, esc_dir_y = H.norm2d(ax * 0.68 + fx * 0.32, ay * 0.68 + fy * 0.32)
	elseif fpos then
		esc_dir_x, esc_dir_y = H.norm2d(fpos.x - me_pos.x, fpos.y - me_pos.y)
	else
		esc_dir_x, esc_dir_y = 1, 0
	end

	local glim_mod, glim_rem = H.get_glimmer_mod(me, now)
	local glim_revealed = glim_mod and H.is_revealed_invis(me, me_pos, now) or false
	local break_win = ui.esc_glimmer_break and ui.esc_glimmer_break:Get() or 0.4
	local hold_invis = (glim_mod ~= nil) and (not glim_revealed) and (glim_rem > break_win) and not manual

	local blink = H.find_blink(me)
	local blink_ready = (manual or ui.esc_blink:Get()) and blink and H.can_cast(blink, me)
	local blink_first = manual or (ui.esc_seq and ui.esc_seq:Get() == 1)

	local rearm = NPC.GetAbility(me, "tinker_rearm")
	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	local laser_ch = NPC.GetAbility(me, "tinker_laser")
	local turrets_ready = (manual or (ui.esc_turret_jump and ui.esc_turret_jump:Get())) and turrets and H.can_cast(turrets, me) and now >= (state.farm.mobility_lock_until or 0)
	local item_esc_ready = false
	if manual or (ui.esc_items and ui.esc_items:Get()) then
		local ww_chk = NPC.GetItem(me, "item_wind_waker", true)
		local eul_chk = NPC.GetItem(me, "item_cyclone", true)
		local fs_chk = NPC.GetItem(me, "item_caduceus", true) or NPC.GetItem(me, "item_hurricane_pike", true) or NPC.GetItem(me, "item_force_staff", true)
		local glim_chk = NPC.GetItem(me, "item_glimmer_cape", true)
		local near_act = incoming_spell or invis_danger or zone_danger or closest_dist < 850
		if (fs_chk and H.can_cast(fs_chk, me))
			or (ww_chk and near_act and H.can_cast(ww_chk, me))
			or (glim_chk and near_act and (not glim_mod or glim_rem <= break_win) and H.can_cast(glim_chk, me))
			or (eul_chk and (incoming_spell or closest_dist < 560) and H.can_cast(eul_chk, me)) then
			item_esc_ready = true
		end
	end
	local has_ready_esc = blink_ready or turrets_ready or item_esc_ready

	if NPC.HasModifier(me, "modifier_tinker_rearm") or (rearm and (Ability.IsInAbilityPhase(rearm) or Ability.IsChannelling(rearm))) then
		local rearm_mod = NPC.GetModifier(me, "modifier_tinker_rearm")
		local rearm_rem = rearm_mod and ((Modifier.GetDieTime(rearm_mod) or 0) - now) or 0
		local only_dark_vis = (not manual) and vis_dark_danger and (not invis_danger) and (not zone_danger) and (not closest_enemy) and (not incoming_spell) and (not tp_near)
		local esc_self_rearm = (not invis_danger) and (not zone_danger) and (not blink_ready) and (not turrets_ready) and (not incoming_spell) and ((now - (esc.rearm_cast_at or -999)) <= 3.2) and (manual or closest_dist > 520)
		local narrow_finish = (not has_ready_esc) and (not invis_danger) and (not zone_danger) and (not incoming_spell) and rearm_rem > 0 and rearm_rem <= 0.45 and closest_dist >= 520 and (not manual or rearm_rem <= 0.25)
		if only_dark_vis or esc_self_rearm or narrow_finish then
			H.combat_glimmer_in_rearm(me, now)
			esc.phase = "REARM"
			esc.status_text = "REARMING"
			return true
		end
		esc.rearm_abort_at = now
		if H.abort_channel_now(me, "tnk_esc") then
			esc.abort_sent_at = now
			esc.next_order_at = now + 0.035
			esc.phase = "ABORT"
			esc.status_text = "ABORT REARM"
			return true
		end
	elseif NPC.IsChannellingAbility(me) or (turrets and Ability.IsInAbilityPhase(turrets)) or (laser_ch and Ability.IsInAbilityPhase(laser_ch)) then
		if turrets and Ability.IsInAbilityPhase(turrets) then
			esc.phase = "TURRETS"
			esc.status_text = "TURRETS"
			return true
		end
		if laser_ch and Ability.IsInAbilityPhase(laser_ch) then
			esc.phase = "LASER"
			esc.status_text = "LASER BLIND"
			return true
		end
	end

	local keen = NPC.GetAbility(me, "tinker_keen_teleport")
	if NPC.HasModifier(me, "modifier_teleporting") or (keen and (Ability.IsChannelling(keen) or Ability.IsInAbilityPhase(keen))) then
		local real_invis_tp = invis_danger and not H.has_global_reveal(me, now)
		local home_tp_dist = f.tp_is_home and 620 or 700
		local keep_tp = (not manual) and (not incoming_spell) and (not real_invis_tp) and (not zone_danger) and closest_dist > home_tp_dist
		if keep_tp then
			esc.phase = "TP"
			esc.status_text = "KEEN TP"
			return true
		end
		if H.abort_channel_now(me, "tnk_esc") then
			esc.abort_sent_at = now
			esc.next_order_at = now + 0.035
			esc.phase = "ABORT"
			esc.status_text = "ABORT TP"
			return true
		end
	end
	if now < (esc.next_order_at or 0) or (state.rearm_pending and H.is_channeling(me, now) and (now - (esc.rearm_abort_at or -999)) > 0.25) then
		return true
	end

	if blink_ready and blink_first and not hold_invis and (closest_dist < 1050 or manual or incoming_spell or invis_danger or zone_danger) then
		local b_max = (Ability.GetCastRange(blink) or 1200)
		local b_range = math.min(1150, math.max(950, b_max > 0 and b_max or 1150))
		local esc_pos = H.find_escape_dir_pos(me, me_pos, threat_pos, b_range, cursor_pos, now)
		if esc_pos and H.cast_pos(me, blink, esc_pos, true, "tnk_esc") then
			esc.next_order_at = now + 0.08
			esc.phase = "BLINK"
			esc.status_text = "BLINK OUT"
			return true
		end
	end

	if manual or ui.esc_items:Get() then
		local ww = NPC.GetItem(me, "item_wind_waker", true)
		local glim = NPC.GetItem(me, "item_glimmer_cape", true)
		local eul = NPC.GetItem(me, "item_cyclone", true)
		if (not blink_first or not blink_ready) and (incoming_spell or invis_danger or closest_dist < 850 or (manual and closest_enemy ~= nil)) then
			if ww and H.can_cast(ww, me) and not hold_invis then
				if H.cast_target(me, ww, me, true, "tnk_esc") then
					esc.next_order_at = now + 0.07
					esc.phase = "WW"
					esc.status_text = "WIND WAKER"
					return true
				end
			end
			if glim and (not glim_mod or glim_rem <= break_win) and H.can_cast(glim, me) then
				if H.cast_target(me, glim, me, true, "tnk_esc") then
					esc.next_order_at = now + 0.07
					esc.phase = "GLIMMER"
					esc.status_text = "GLIMMER"
					return true
				end
			end
		end

		if not hold_invis and not H.is_ethereal_self(me) and not NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_MAGIC_IMMUNE) then
			if has_phys_threat and (not has_magic_threat or hp < max_hp * 0.65) then
				local eb = NPC.GetItem(me, "item_ethereal_blade", true)
				if eb and H.can_cast(eb, me) then
					local eb_tgt = (phys_target and not NPC.HasState(phys_target, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE) and H.dist2d(me_pos, Entity.GetAbsOrigin(phys_target)) <= 790) and phys_target or me
					if H.cast_target(me, eb, eb_tgt, true, "tnk_esc") then
						esc.next_order_at = now + 0.07
						esc.phase = "ETHEREAL"
						esc.status_text = "ETHEREAL"
						return true
					end
				end
				local crella = NPC.GetItem(me, "item_crellas_crozier", true)
				if crella and H.can_cast(crella, me) then
					if H.cast_no_target(me, crella, true, "tnk_esc") then
						esc.next_order_at = now + 0.07
						esc.phase = "CRELLA"
						esc.status_text = "CROZIER"
						return true
					end
				end
				local ghost = NPC.GetItem(me, "item_ghost", true)
				if ghost and H.can_cast(ghost, me) then
					if H.cast_no_target(me, ghost, true, "tnk_esc") then
						esc.next_order_at = now + 0.07
						esc.phase = "GHOST"
						esc.status_text = "GHOST"
						return true
					end
				end
			end
		end

		local blink_cd_e = blink and (Ability.GetCooldown(blink) or 0) or 0
		local eul_for_blink = (blink ~= nil and blink_cd_e > 0.35 and blink_cd_e <= 3.15 and closest_dist < 880)
		if not hold_invis and (incoming_spell or closest_dist < 560 or eul_for_blink) and eul and H.can_cast(eul, me) then
			if H.cast_target(me, eul, me, true, "tnk_esc") then
				esc.next_order_at = now + 0.07
				esc.phase = "EUL"
				esc.status_text = eul_for_blink and "EUL -> BLINK" or "EUL SAFE"
				return true
			end
		end

		if H.try_neutral_escape(me, me_pos, threat_pos, closest_enemy, closest_dist, esc_dir_x, esc_dir_y, hold_invis, incoming_spell, has_phys_threat, has_magic_threat, now) then
			return true
		end

		local fs = NPC.GetItem(me, "item_caduceus", true) or NPC.GetItem(me, "item_hurricane_pike", true) or NPC.GetItem(me, "item_force_staff", true)
		if not hold_invis and fs and H.can_cast(fs, me) then
			local fs_nm = Ability.GetName(fs) or ""
			if fs_nm == "item_hurricane_pike" and closest_enemy and closest_dist <= 420 and not (NPC.IsLinkensProtected and NPC.IsLinkensProtected(closest_enemy)) and not NPC.HasState(closest_enemy, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE) then
				if H.cast_target(me, fs, closest_enemy, true, "tnk_esc") then
					esc.next_order_at = now + 0.08
					esc.phase = "FORCE"
					esc.status_text = "PIKE OUT"
					return true
				end
			end
			local fwd = Entity.GetRotation(me):GetForward()
			local dot_f = fwd.x * esc_dir_x + fwd.y * esc_dir_y
			if dot_f > 0.62 then
				if H.cast_target(me, fs, me, true, "tnk_esc") then
					esc.next_order_at = now + 0.08
					esc.phase = "FORCE"
					esc.status_text = (fs_nm == "item_caduceus") and "CADUCEUS" or "FORCE STAFF"
					return true
				end
			elseif manual or invis_danger or zone_danger or closest_dist < 900 then
				local turn_p = H.vec_ground(me_pos.x + esc_dir_x * 240, me_pos.y + esc_dir_y * 240, me_pos.z)
				H.move_to(me, turn_p, true, "tnk_esc")
				esc.next_order_at = now + 0.09
				esc.phase = "FORCE"
				esc.status_text = (fs_nm == "item_caduceus") and "CADUCEUS" or "FORCE STAFF"
				return true
			end
		end

		local phase_b = NPC.GetItem(me, "item_phase_boots", true)
		if phase_b and H.can_cast(phase_b, me) then
			H.cast_no_target(me, phase_b, true, "tnk_esc")
		end

		local need_bkb_dispel = NPC.IsSilenced(me)
			or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_ROOTED)
			or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_TETHERED)
		local enemy_casting_near = false
		if NPC.HasModifier(me, "modifier_teleporting") or NPC.HasModifier(me, "modifier_tinker_rearm") then
			for i = 1, #enemies do
				local eh = enemies[i]
				if eh and Entity.IsAlive(eh) and H.dist2d(me_pos, Entity.GetAbsOrigin(eh)) < 1050 then
					local eabs = H.dodge_get_cached_ab(eh, now)
					for j = 1, #eabs do
						if Ability.IsInAbilityPhase(eabs[j].ab) then
							enemy_casting_near = true
							break
						end
					end
					if enemy_casting_near then break end
				end
			end
		end
		local heavy_burst = (hp < max_hp * 0.45) and ((now - (f.last_hero_dmg_at or -999)) < 0.40) and (closest_dist < 850)
		if not hold_invis and (incoming_spell or need_bkb_dispel or enemy_casting_near or heavy_burst) then
			local bkb = NPC.GetItem(me, "item_black_king_bar", true)
			if bkb and H.can_cast(bkb, me) and not NPC.HasModifier(me, "modifier_black_king_bar_immune") then
				if H.cast_no_target(me, bkb, true, "tnk_esc") then
					esc.next_order_at = now + 0.07
					esc.phase = "BKB"
					esc.status_text = "BKB"
					return true
				end
			end
		end
	end

	if blink_ready and not hold_invis and (closest_dist < 1150 or manual or incoming_spell or invis_danger or zone_danger or (glim_mod and (glim_revealed or glim_rem <= break_win))) then
		local b_max = (Ability.GetCastRange(blink) or 1200)
		local b_range = math.min(1150, math.max(950, b_max > 0 and b_max or 1150))
		local esc_pos = H.find_escape_dir_pos(me, me_pos, threat_pos, b_range, cursor_pos, now)
		if esc_pos and H.cast_pos(me, blink, esc_pos, true, "tnk_esc") then
			esc.next_order_at = now + 0.08
			esc.phase = "BLINK"
			esc.status_text = "BLINK OUT"
			return true
		end
	end

	if (manual or ui.esc_turret_jump:Get()) and not hold_invis and turrets and H.can_cast(turrets, me) and now >= (state.farm.mobility_lock_until or 0) and (manual or invis_danger or zone_danger or (closest_enemy and closest_dist < 950) or (glim_mod and (glim_revealed or glim_rem <= break_win))) then
		local jump_cast = H.vec_ground(me_pos.x - esc_dir_x * 105, me_pos.y - esc_dir_y * 105, me_pos.z)
		if H.cast_pos(me, turrets, jump_cast, true, "tnk_esc") then
			state.farm.mobility_lock_until = now + (manual and 0.56 or 1.15)
			esc.turrets_cast_at = now
			esc.next_order_at = now + 0.09
			esc.phase = "TURRETS"
			esc.status_text = "TURRET PUSH"
			return true
		end
	end

	local rlvl_esc = (rearm and Ability.GetLevel(rearm)) or 0
	local auto_rearm_t = (not manual and rlvl_esc >= 2 and (not blink_ready) and (closest_dist > 520 or (closest_enemy and (NPC.HasModifier(closest_enemy, "modifier_tinker_laser_blind") or NPC.HasModifier(closest_enemy, "modifier_tinker_warp_grenade") or H.is_ethereal_self(me)))))
	if (manual or auto_rearm_t) and (manual or (ui.esc_rearm_turrets and ui.esc_rearm_turrets:Get())) and rearm and turrets and Ability.GetLevel(turrets) >= 1 and Ability.GetCooldown(turrets) > 0.6 and (now - (esc.rearm_abort_at or -999)) > 1.2 and H.can_cast(rearm, me) then
		if H.start_rearm_cast(me, rearm, now, "tnk_esc") then
			esc.rearm_cast_at = now
			esc.next_order_at = now + 0.25
			esc.phase = "REARM"
			esc.status_text = "REARM -> TURRET"
			return true
		end
	end

	local warp = NPC.GetAbility(me, "tinker_warp_grenade")
	if not hold_invis and not blink_ready and ui.esc_warp:Get() and warp and closest_enemy and closest_dist <= 720 and not NPC.HasState(closest_enemy, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE) and H.can_cast(warp, me) then
		if H.cast_target(me, warp, closest_enemy, true, "tnk_esc") then
			esc.next_order_at = now + 0.14
			esc.phase = "WARP"
			esc.status_text = "WARP FLARE"
			return true
		end
	end

	local laser = NPC.GetAbility(me, "tinker_laser")
	local pt_pos = (phys_target and Entity.IsAlive(phys_target)) and Entity.GetAbsOrigin(phys_target) or nil
	local l_tgt = (pt_pos and H.dist2d(me_pos, pt_pos) <= 650) and phys_target or ((closest_enemy and closest_dist <= 620) and closest_enemy or nil)
	if not hold_invis and not blink_ready and ui.esc_laser:Get() and laser and l_tgt and not NPC.HasState(l_tgt, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE) and not NPC.HasModifier(l_tgt, "modifier_tinker_laser_blind") and H.can_cast(laser, me) then
		if H.cast_target(me, laser, l_tgt, true, "tnk_esc") then
			esc.next_order_at = now + 0.18
			esc.phase = "LASER"
			esc.status_text = "LASER BLIND"
			return true
		end
	end

	if not manual then
		local tr = Trees.InRadius(me_pos, 260, true)
		local hidden_in_trees = (not NPC.IsVisibleToEnemies(me)) and tr and #tr >= 2
		if (not zone_danger) and ((((not invis_danger) and closest_dist > 1050) or hidden_in_trees or vis_dark_danger or hold_invis)) and fpos then
			if keen and H.can_cast(keen, me) then
				if H.cast_pos(me, keen, fpos, true, "tnk_esc") then
					f.tp_started_at = now
					f.tp_auto_active = true
					f.tp_is_home = true
					f.tp_dest_pos = fpos
					f.tp_dest_key = nil
					esc.next_order_at = now + 0.25
					esc.phase = "TP"
					esc.status_text = "KEEN HOME"
					return true
				end
			elseif rearm and keen and Ability.GetCooldown(keen) > 3.0 and (now - (esc.rearm_abort_at or -999)) > 1.2 and H.can_cast(rearm, me) then
				if H.start_rearm_cast(me, rearm, now, "tnk_esc") then
					esc.next_order_at = now + 0.25
					esc.phase = "REARM"
					esc.status_text = "REARM -> TP"
					return true
				end
			end
		end
	end

	local safe_walk = cursor_pos or H.find_escape_dir_pos(me, me_pos, threat_pos, 680, nil, now) or fpos
	if safe_walk then
		H.move_to(me, safe_walk, true, "tnk_esc")
		esc.next_order_at = now + 0.10
		esc.phase = "MOVE"
		esc.status_text = manual and "ESCAPE MOVE" or (hold_invis and string.format("GLIM %.1fs", glim_rem) or "RETREAT")
	end
	return true
end

function H.has_behavior(flags, bit)
	return (math.floor(tonumber(flags) or 0) // bit) % 2 == 1
end

function H.read_halt_defaults()
	local saved = {}
	for i = 1, #K.HALT_MSGS do
		local entry = K.HALT_MSGS[i]
		local val = true
		if ConVar and type(ConVar.Find) == "function" then
			local cv = ConVar.Find(entry.cvar)
			if cv and type(ConVar.GetBool) == "function" then
				val = ConVar.GetBool(cv) == true
			end
		end
		saved[i] = val
	end
	return saved
end

function H.send_halt_flags(disable_all)
	if not NetChannel or type(NetChannel.SendNetMessage) ~= "function" then return end
	local f = state.farm
	if disable_all then
		if not f.halt_saved then
			f.halt_saved = H.read_halt_defaults()
		end
		for i = 1, #K.HALT_MSGS do
			NetChannel.SendNetMessage(K.HALT_MSGS[i].msg, '{"enabled":false}')
		end
	else
		local saved = f.halt_saved
		f.halt_saved = nil
		for i = 1, #K.HALT_MSGS do
			local v = (saved and saved[i] ~= nil) and saved[i] or true
			NetChannel.SendNetMessage(K.HALT_MSGS[i].msg, v and '{"enabled":true}' or '{"enabled":false}')
		end
	end
end

function H.tick_channel_halt_restore(now)
	local f = state.farm
	if not f.halt_restore_at then return end
	if now >= f.halt_restore_at or now < (f.halt_set_at or 0) - 0.1 then
		f.halt_restore_at = nil
		H.send_halt_flags(false)
	end
end

function H.cast_during_channel(me, ability, order, target, now)
	if not me or not ability then return false end
	local f = state.farm
	H.send_halt_flags(true)
	local ok = H.issue_order(me, order, target, Vector(0, 0, 0), ability, false, true, "tnk_ch")
	local lat = (NetChannel and type(NetChannel.GetLatency) == "function") and (NetChannel.GetLatency() or 0.05) or 0.05
	f.halt_set_at = now
	f.halt_restore_at = now + lat * 2.0 + 0.15
	return ok
end

function H.get_active_channel_ability(me)
	if not me then return nil end
	if NPC.IsChannellingAbility(me) then
		return NPC.GetChannellingAbility(me) or true
	end
	for i = 0, 5 do
		local it = NPC.GetItemByIndex(me, i)
		if it and Ability.IsChannelling(it) then return it end
	end
	local tp = NPC.GetItemByIndex(me, 16)
	if tp and Ability.IsChannelling(tp) then return tp end
	for i = 0, 10 do
		local ab = NPC.GetAbilityByIndex(me, i)
		if ab and Ability.IsChannelling(ab) then return ab end
	end
	return nil
end

function H.tick_bottle(me, now)
	if not (ui.auto_bottle and ui.auto_bottle:Get()) then return end
	if H.is_disabled_self(me) then return end
	local f = state.farm
	if (now - (f.last_bottle_at or -999)) < 0.25 then return end

	local bottle = NPC.GetItem(me, "item_bottle", true)
	if not bottle or Ability.CanBeExecuted(bottle) ~= -1 then return end
	if Item.GetCurrentCharges(bottle) <= 0 then return end
	if NPC.HasModifier(me, "modifier_bottle_regeneration") then return end

	local hp = Entity.GetHealth(me) or 0
	local max_hp = math.max(1, Entity.GetMaxHealth(me) or 1)
	local mana = NPC.GetMana(me) or 0
	local max_mana = math.max(1, NPC.GetMaxMana(me) or 1)
	local hp_frac = hp / max_hp
	local mana_frac = mana / max_mana
	local miss_hp = max_hp - hp
	local miss_mana = max_mana - mana
	local has_fnt = NPC.HasModifier(me, "modifier_fountain_aura_buff")
	local in_fnt = H.in_fountain(me)
	local is_tp = NPC.HasModifier(me, "modifier_teleporting")
	local live_ch = NPC.IsChannellingAbility(me) or is_tp

	if live_ch then
		if not (ui.bottle_channel and ui.bottle_channel:Get()) then return end
		if in_fnt and is_tp and ui.bottle_fountain_tp and ui.bottle_fountain_tp:Get() then
			if hp_frac < 0.99 or mana_frac < 0.99 then
				if H.cast_during_channel(me, bottle, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, me, now) then
					f.last_bottle_at = now
					H.log_dbg("Bottle sip during Fountain TP")
				end
			end
			return
		end
		if has_fnt and not in_fnt and hp_frac >= 0.65 and mana_frac >= 0.65 then return end
		if (now - (f.last_hero_dmg_at or -999)) < 2.2 then return end
		if (hp_frac <= 0.80 or mana_frac <= 0.80) and (miss_hp >= 100 or miss_mana >= 55) then
			if H.cast_during_channel(me, bottle, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, me, now) then
				f.last_bottle_at = now
				H.log_dbg("Bottle sip during channel")
			end
		end
		return
	end

	if H.is_channeling(me, now) then return end

	if in_fnt then
		if (hp_frac < 0.85 or mana_frac < 0.85) and not H.fountain_ready_to_leave(me, 3.0) then
			if H.cast_no_target(me, bottle) then
				f.last_bottle_at = now
			end
		end
		return
	end
	if has_fnt and hp_frac >= 0.65 and mana_frac >= 0.65 then return end
	if not state.farm_active then return end
	if (now - (f.last_hero_dmg_at or -999)) < 2.2 then return end
	if (hp_frac <= 0.80 or mana_frac <= 0.80) and (miss_hp >= 110 or miss_mana >= 60) then
		if H.cast_no_target(me, bottle) then
			f.last_bottle_at = now
		end
	end
end

function H.get_neutral_item(me)
	if not me then return nil, nil end
	local slots = { 16, 17 }
	for i = 1, #slots do
		local it = NPC.GetItemByIndex(me, slots[i])
		if it then
			local nm = Ability.GetName(it)
			if nm and nm ~= "" and nm ~= "item_tpscroll" then
				return it, nm
			end
		end
	end
	if K.AUTO_NEUTRAL_ITEMS then
		for nm in pairs(K.AUTO_NEUTRAL_ITEMS) do
			local it = NPC.GetItem(me, nm, true)
			if it then return it, nm end
		end
	end
	local cmb_n = { "item_rippers_lash", "item_crippling_crossbow", "item_psychic_headband", "item_jidi_pollen_bag", "item_havoc_hammer", "item_ex_machina" }
	for i = 1, #cmb_n do
		local it = NPC.GetItem(me, cmb_n[i], true)
		if it then return it, cmb_n[i] end
	end
	return nil, nil
end

function H.auto_neutral_selected(name)
	local item = name and K.AUTO_NEUTRAL_ITEMS[name]
	if not item and name and name:find("stonefeather", 1, true) then item = K.AUTO_NEUTRAL_ITEMS.item_stonefeather_satchel end
	return item and ui.auto_neutrals:Get(item[1])
end

function H.tick_neutrals(me, now)
	if H.is_disabled_self(me) then return end
	if state.combat and state.combat.laser_pending then return end
	local f = state.farm
	if (now - (f.last_neut_at or -999)) < 0.35 then return end
	local it, nm = H.get_neutral_item(me)
	if not it or not H.auto_neutral_selected(nm) or Ability.CanBeExecuted(it) ~= -1 then return end

	local hp = Entity.GetHealth(me) or 0
	local max_hp = math.max(1, Entity.GetMaxHealth(me) or 1)
	local mana = NPC.GetMana(me) or 0
	local max_mana = math.max(1, NPC.GetMaxMana(me) or 1)
	local hp_frac = hp / max_hp
	local mana_frac = mana / max_mana
	local miss_hp = max_hp - hp
	local miss_mana = max_mana - mana
	local me_pos = Entity.GetAbsOrigin(me)
	local in_fnt = H.in_fountain(me)
	local is_tp = NPC.HasModifier(me, "modifier_teleporting")
	local live_ch = NPC.IsChannellingAbility(me) or is_tp

	if nm == "item_mana_draught" then
		if in_fnt and mana_frac >= 0.90 then return end
		local in_water = me_pos and (me_pos.z or 128) < 42
		local thr = in_water and 0.88 or 0.78
		if mana_frac <= thr and miss_mana >= 55 then
			if live_ch then
				if ui.bottle_channel and ui.bottle_channel:Get() and H.cast_during_channel(me, it, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_NO_TARGET, nil, now) then
					f.last_neut_at = now
				end
			elseif not H.is_channeling(me, now) and H.cast_no_target(me, it) then
				f.last_neut_at = now
			end
		end
		return
	end

	if live_ch or H.is_channeling(me, now) or in_fnt then return end

	if nm == "item_arcane_ring" then
		if miss_mana >= 75 and H.cast_no_target(me, it) then
			f.last_neut_at = now
		end
	elseif nm == "item_essence_ring" then
		if hp_frac <= 0.65 and H.cast_no_target(me, it) then
			f.last_neut_at = now
		end
	elseif nm == "item_polliwog_charm" then
		if hp_frac <= 0.78 and miss_hp >= 140 and H.cast_target(me, it, me) then
			f.last_neut_at = now
		end
	elseif nm == "item_seeds_of_serenity" then
		if hp_frac <= 0.72 and miss_hp >= 180 and me_pos and H.cast_pos(me, it, me_pos) then
			f.last_neut_at = now
		end
	elseif nm == "item_gale_guard" or nm == "item_ash_legion_shield" then
		if (now - (f.last_neutral_dmg_at or -999)) < 1.5 and hp_frac <= 0.72 and H.cast_no_target(me, it) then
			f.last_neut_at = now
		end
	elseif nm == "item_trusty_shovel" then
		if state.farm_active and f.fsm == "IDLE" and hp_frac >= 0.70 and me_pos and H.eval_risk_at(me_pos, now) < 25 then
			if H.cast_pos(me, it, me_pos) then
				f.last_neut_at = now
				f.cast_lock_until = now + 0.35
				f.next_order_at = now + 1.25
			end
		end
	elseif nm == "item_stonefeather_satchel" or nm:find("stonefeather", 1, true) then
		local is_stones = (Ability.GetToggleState and Ability.GetToggleState(it)) == true
		local want_stones = (f.fsm == "FARM") and (hp_frac < 0.72) and ((now - (f.last_neutral_dmg_at or -999)) < 1.5)
		local want_feathers = (not want_stones) and (f.fsm ~= "FARM" or hp_frac >= 0.78)
		if (want_stones and not is_stones) or (want_feathers and is_stones) then
			local pl_st = Players.GetLocal()
			if pl_st then
				Player.PrepareUnitOrders(pl_st, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TOGGLE, nil, Vector(0, 0, 0), it, Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY, me, false, false, false, false, "tnk_farm")
				f.last_neut_at = now
			end
		end
	end
end

function H.get_turret_jump_dist(me)
	local base = 400
	local it, nm = H.get_neutral_item(me)
	if it and nm and (nm == "item_stonefeather_satchel" or nm:find("stonefeather", 1, true)) then
		local is_stones = (Ability.GetToggleState and Ability.GetToggleState(it)) == true
		return is_stones and 280 or 520
	end
	return base
end

function H.try_neutral_mobility(me, me_pos, dest_pos, d_dest, now)
	if not me or not me_pos or not dest_pos then return false end
	local f = state.farm
	if now < (f.mobility_lock_until or 0) then return false end
	local it, nm = H.get_neutral_item(me)
	if not it or not H.auto_neutral_selected(nm) or not H.can_cast(it, me) then return false end
	local sec = H.dota_time(now) % 60
	if nm == "item_kobold_cup" then
		if d_dest >= 550 and H.cast_no_target(me, it, true, "tnk_farm") then
			f.last_neut_at = now
			return true
		end
	elseif nm == "item_pogo_stick" then
		if d_dest >= 360 then
			local dx, dy = H.norm2d(dest_pos.x - me_pos.x, dest_pos.y - me_pos.y)
			local rot = Entity.GetRotation(me)
			local fwd = rot and rot:GetForward() or nil
			local dot_f = fwd and (fwd.x * dx + fwd.y * dy) or 0
			if dot_f > 0.86 then
				local land = me_pos:Extend2D(dest_pos, 300)
				local box_blk = (sec >= 53.0 or sec <= 0.6) and H.is_inside_any_camp_box(land, 35)
				if H.is_traversable_clean(land) and not box_blk and H.eval_risk_at(land, now) < 75 then
					if H.cast_no_target(me, it, true, "tnk_farm") then
						f.last_neut_at = now
						f.mobility_lock_until = now + 1.15
						f.cast_lock_until = now + 0.24
						f.next_order_at = now + 0.28
						f.farm_last_action_at = now
						return true
					end
				end
			end
		end
	elseif nm == "item_force_boots" then
		if d_dest >= 780 then
			local dx, dy = H.norm2d(dest_pos.x - me_pos.x, dest_pos.y - me_pos.y)
			local rot = Entity.GetRotation(me)
			local fwd = rot and rot:GetForward() or nil
			if fwd and (fwd.x * dx + fwd.y * dy) > 0.88 then
				local land = me_pos:Extend2D(dest_pos, 750)
				local box_blk = (sec >= 53.0 or sec <= 0.6) and H.is_inside_any_camp_box(land, 45)
				if H.is_traversable_clean(land) and not box_blk and H.eval_risk_at(land, now) < 70 then
					if H.cast_no_target(me, it, true, "tnk_farm") then
						f.last_neut_at = now
						f.mobility_lock_until = now + 1.15
						f.cast_lock_until = now + 0.22
						f.next_order_at = now + 0.26
						f.farm_last_action_at = now
						return true
					end
				end
			end
		end
	elseif nm == "item_fallen_sky" then
		if d_dest >= 650 then
			local bpos = (d_dest <= 1500) and dest_pos or me_pos:Extend2D(dest_pos, 1450)
			local box_blk = (sec >= 53.0 or sec <= 0.6) and H.is_inside_any_camp_box(bpos, 45)
			if H.is_traversable_clean(bpos) and not box_blk and H.eval_risk_at(bpos, now) < 65 then
				if H.cast_pos(me, it, bpos, true, "tnk_farm") then
					f.last_neut_at = now
					f.mobility_lock_until = now + 0.65
					f.next_order_at = now + 0.24
					f.farm_last_action_at = now
					return true
				end
			end
		end
	end
	return false
end

function H.try_neutral_farm(me, me_pos, tgt, live_creeps, top_unit, now)
	if not me or not me_pos or not tgt or tgt.kind == "lane" then return false end
	local f = state.farm
	local it, nm = H.get_neutral_item(me)
	if not it or not H.auto_neutral_selected(nm) or not H.can_cast(it, me) then return false end
	if nm == "item_jidi_pollen_bag" or nm == "item_havoc_hammer" then
		if live_creeps and #live_creeps >= 2 and top_unit and Entity.IsAlive(top_unit) then
			local tp = Entity.GetAbsOrigin(top_unit)
			local max_r = (nm == "item_havoc_hammer") and 380 or 650
			if tp and H.dist2d(me_pos, tp) <= max_r then
				if H.cast_no_target(me, it, true, "tnk_farm") then
					f.last_neut_at = now
					f.next_order_at = now + 0.16
					return true
				end
			end
		end
	elseif nm == "item_rippers_lash" or nm == "item_crippling_crossbow" then
		if top_unit and Entity.IsAlive(top_unit) and (Entity.GetHealth(top_unit) or 0) >= 480 then
			local tp = Entity.GetAbsOrigin(top_unit)
			if tp and H.dist2d(me_pos, tp) <= 750 then
				if H.cast_target(me, it, top_unit, true, "tnk_farm") then
					f.last_neut_at = now
					f.next_order_at = now + 0.16
					return true
				end
			end
		end
	elseif nm == "item_ex_machina" then
		local shiva = NPC.GetItem(me, "item_shivas_guard", true)
		local blink = H.find_blink(me)
		if (shiva and (Ability.GetCooldown(shiva) or 0) > 6) or (blink and (Ability.GetCooldown(blink) or 0) > 4) then
			if H.cast_no_target(me, it, true, "tnk_farm") then
				f.last_neut_at = now
				f.next_order_at = now + 0.14
				return true
			end
		end
	end
	return false
end

function H.try_neutral_escape(me, me_pos, threat_pos, closest_enemy, closest_dist, esc_dir_x, esc_dir_y, hold_invis, incoming_spell, has_phys_threat, has_magic_threat, now)
	if not me or not me_pos or hold_invis then return false end
	local f = state.farm
	local esc = state.escape
	local it, nm = H.get_neutral_item(me)
	if not it or not H.auto_neutral_selected(nm) or not H.can_cast(it, me) then return false end

	if nm == "item_gale_guard" or nm == "item_ash_legion_shield" or nm == "item_sisters_shroud" or nm == "item_pyrrhic_cloak" then
		if closest_dist < 900 or incoming_spell then
			if H.cast_no_target(me, it, true, "tnk_esc") then
				f.last_neut_at = now
				esc.next_order_at = now + 0.08
				esc.phase = "NEUTRAL"
				esc.status_text = "SHIELD"
				return true
			end
		end
	elseif nm == "item_minotaur_horn" then
		if incoming_spell or has_magic_threat or closest_dist < 700 then
			if H.cast_no_target(me, it, true, "tnk_esc") then
				f.last_neut_at = now
				esc.next_order_at = now + 0.08
				esc.phase = "NEUTRAL"
				esc.status_text = "MINOTAUR"
				return true
			end
		end
	elseif nm == "item_outworld_staff" then
		if incoming_spell or closest_dist < 480 then
			if H.cast_no_target(me, it, true, "tnk_esc") then
				f.last_neut_at = now
				esc.next_order_at = now + 0.08
				esc.phase = "NEUTRAL"
				esc.status_text = "OUTWORLD"
				return true
			end
		end
	elseif nm == "item_book_of_shadows" then
		if (incoming_spell or closest_dist < 620) and H.cast_target(me, it, me, true, "tnk_esc") then
			f.last_neut_at = now
			esc.next_order_at = now + 0.08
			esc.phase = "NEUTRAL"
			esc.status_text = "SHADOWS"
			return true
		end
	elseif nm == "item_trickster_cloak" or nm == "item_ninja_gear" then
		if not H.is_revealed_invis(me, me_pos, now) and (closest_dist < 950 or incoming_spell) then
			if H.cast_no_target(me, it, true, "tnk_esc") then
				f.last_neut_at = now
				esc.next_order_at = now + 0.08
				esc.phase = "NEUTRAL"
				esc.status_text = "CLOAK"
				return true
			end
		end
	elseif nm == "item_flicker" then
		if closest_dist < 650 or incoming_spell then
			if H.cast_no_target(me, it, true, "tnk_esc") then
				f.last_neut_at = now
				esc.next_order_at = now + 0.08
				esc.phase = "NEUTRAL"
				esc.status_text = "FLICKER"
				return true
			end
		end
	elseif nm == "item_pogo_stick" or nm == "item_force_boots" then
		if now >= (f.mobility_lock_until or 0) then
			local rot_e = Entity.GetRotation(me)
			local fwd = rot_e and rot_e:GetForward() or nil
			if fwd and (fwd.x * esc_dir_x + fwd.y * esc_dir_y) > 0.72 then
				if H.cast_no_target(me, it, true, "tnk_esc") then
					f.last_neut_at = now
					f.mobility_lock_until = now + 1.15
					esc.next_order_at = now + 0.08
					esc.phase = "NEUTRAL"
					esc.status_text = (nm == "item_force_boots") and "FORCE BOOTS" or "TUMBLER"
					return true
				end
			end
		end
	elseif nm == "item_fallen_sky" then
		local esc_p = H.find_escape_dir_pos(me, me_pos, threat_pos, 1450, nil, now)
		if esc_p and H.cast_pos(me, it, esc_p, true, "tnk_esc") then
			f.last_neut_at = now
			esc.next_order_at = now + 0.09
			esc.phase = "NEUTRAL"
			esc.status_text = "FALLEN SKY"
			return true
		end
	elseif nm == "item_psychic_headband" then
		if closest_enemy and closest_dist <= 580 and not NPC.HasState(closest_enemy, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE) then
			if H.cast_target(me, it, closest_enemy, true, "tnk_esc") then
				f.last_neut_at = now
				esc.next_order_at = now + 0.08
				esc.phase = "NEUTRAL"
				esc.status_text = "HEADBAND"
				return true
			end
		end
	elseif nm == "item_kobold_cup" then
		if H.cast_no_target(me, it, true, "tnk_esc") then
			f.last_neut_at = now
			return true
		end
	elseif nm == "item_ex_machina" then
		local blk = H.find_blink(me)
		if blk and (Ability.GetCooldown(blk) or 0) > 1.0 then
			if H.cast_no_target(me, it, true, "tnk_esc") then
				f.last_neut_at = now
				f.next_order_at = now + 0.10
				esc.phase = "NEUTRAL"
				esc.status_text = "EX MACHINA"
				return true
			end
		end
	end
	return false
end

function H.channel_mod_held()
	for i = 1, #K.CHANNEL_KEY_MODS do
		if Input.IsKeyDown(K.CHANNEL_KEY_MODS[i]) then return true end
	end
	return false
end

function H.find_channel_item_by_key(me, key)
	for i = 0, 5 do
		local it = NPC.GetItemByIndex(me, i)
		if it then
			local bind = Ability.GetKeybind(it)
			if type(bind) == "string" and bind ~= "" then
				local kcode = Enum.ButtonCode["KEY_" .. bind:upper()]
				if kcode and kcode == key then return it end
			end
		end
	end
	local nd = NPC.GetItem(me, "item_mana_draught", true)
	if nd then
		local bind = Ability.GetKeybind(nd)
		if type(bind) == "string" and bind ~= "" then
			local kcode = Enum.ButtonCode["KEY_" .. bind:upper()]
			if kcode and kcode == key then return nd end
		end
	end
	return nil
end

function H.channel_items_on_key(data)
	if not state.is_hero_active or not data then return true end
	if not (ui.manual_channel_items and ui.manual_channel_items:Get()) then return true end
	if Input.IsInputCaptured() or data.event ~= Enum.EKeyEvent.EKeyEvent_KEY_DOWN then return true end

	local me = Heroes.GetLocal()
	if not me or not Entity.IsAlive(me) then return true end
	local f = state.farm
	local cur_ch = H.get_active_channel_ability(me)
	local is_tp = NPC.HasModifier(me, "modifier_teleporting")
	if not cur_ch and not is_tp then
		f.ch_pending = nil
		return true
	end
	if H.channel_mod_held() then return true end

	local it = H.find_channel_item_by_key(me, data.key)
	if not it or it == cur_ch or not Ability.IsCastable(it, NPC.GetMana(me)) then
		return true
	end

	local flags = Ability.GetBehavior(it)
	local b_imm = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_IMMEDIATE
	local b_opt = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_OPTIONAL_UNIT_TARGET
	local b_ut = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_UNIT_TARGET
	local b_nt = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_NO_TARGET
	local b_ign = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_IGNORE_CHANNEL
	local b_dcc = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_DONT_CANCEL_CHANNEL

	local native = H.has_behavior(flags, b_ign) or H.has_behavior(flags, b_dcc)
	if not native and not H.has_behavior(flags, b_imm) then
		return true
	end

	local now = GameRules.GetGameTime()
	if H.has_behavior(flags, b_opt) then
		H.cast_during_channel(me, it, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, me, now)
		return false
	end

	if H.has_behavior(flags, b_ut) then
		if f.ch_pending and f.ch_pending.item == it and (now - f.ch_pending.at) <= 0.4 then
			f.ch_pending = nil
			H.cast_during_channel(me, it, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, me, now)
			return false
		end
		f.ch_pending = { item = it, at = now }
		return false
	end

	if native and H.has_behavior(flags, b_nt) then
		H.cast_during_channel(me, it, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_NO_TARGET, nil, now)
		return false
	end

	return true
end

function H.mana_reserve_for_home(me)
	local keen = NPC.GetAbility(me, "tinker_keen_teleport")
	local rearm = NPC.GetAbility(me, "tinker_rearm")
	local k_cost = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0
	if keen and Ability.GetLevel(keen) >= 1 and not Ability.IsReady(keen) and rearm and Ability.GetLevel(rearm) >= 1 then
		return k_cost + (Ability.GetManaCost(rearm) or 150)
	end
	return k_cost
end

function H.get_avail_mana(me, extra_sec, plan_mode)
	if not me then return 0, 0 end
	local now_m = GameRules.GetGameTime() or 0
	local mana = NPC.GetMana(me) or 0
	local max_mana = math.max(1, NPC.GetMaxMana(me) or 1)
	local sec_w = math.max(0, extra_sec or 0)
	local bottle = NPC.GetItem(me, "item_bottle", true)
	local charges = bottle and Item.GetCurrentCharges(bottle) or 0
	local active_b_mana = 0
	local active_b_rem = 0
	local bmod = NPC.GetModifier(me, "modifier_bottle_regeneration")
	if bmod then
		active_b_rem = H.clamp((Modifier.GetDieTime(bmod) or 0) - now_m, 0, 2.7)
		active_b_mana = (math.min(active_b_rem, math.max(sec_w, 1.5)) / 2.7) * 60
	end
	local bottle_gain = 0
	local auto_bot = (ui.auto_bottle and ui.auto_bottle:Get() == true)
	local recent_hdmg = (now_m - (state.farm.last_hero_dmg_at or -999)) < 2.2
	if auto_bot and charges > 0 and not recent_hdmg then
		if plan_mode then
			local plan_sips = math.min(charges, math.max(1, math.floor((math.max(sec_w, 6.0)) / 2.6)))
			bottle_gain = plan_sips * 60
		else
			local rem_win = math.max(0, sec_w - active_b_rem)
			bottle_gain = math.min(charges * 60, (rem_win / 2.7) * 60)
		end
	end
	local neut_gain = 0
	local nit, nnm = H.get_neutral_item(me)
	if nit and nnm and H.auto_neutral_selected(nnm) and Ability.CanBeExecuted(nit) == -1 then
		if nnm == "item_arcane_ring" then
			neut_gain = 75
		elseif nnm == "item_mana_draught" then
			local md_tot = 90 + max_mana * 0.03
			neut_gain = plan_mode and md_tot or (md_tot * math.min(1.0, math.max(sec_w, 1.5) / 6.0))
		end
	end
	local regen_gain = (sec_w > 0) and ((NPC.GetManaRegen(me) or 2.5) * sec_w) or 0
	return mana + active_b_mana + bottle_gain + neut_gain + regen_gain, charges
end

function H.get_fountain_leave_mana(me)
	local min_mn = ui.fountain_mana and ui.fountain_mana:Get() or 90
	if ui.fountain_adaptive and ui.fountain_adaptive:Get() and me then
		local max_mana = math.max(1, NPC.GetMaxMana(me) or 1)
		if max_mana > 1050 then
			local t_ad = H.clamp((max_mana - 1050) / 700.0, 0, 1)
			min_mn = math.max(76, min_mn - math.floor(t_ad * 10 + 0.5))
		end
	end
	return min_mn
end

function H.fountain_ready_to_leave(me, chan_t)
	if not me then return false end
	local hp = Entity.GetHealth(me) or 0
	local max_hp = math.max(1, Entity.GetMaxHealth(me) or 1)
	local mana = NPC.GetMana(me) or 0
	local max_mana = math.max(1, NPC.GetMaxMana(me) or 1)
	local hp_pct = (hp / max_hp) * 100
	local mana_pct = (mana / max_mana) * 100
	local min_hp = ui.fountain_hp and ui.fountain_hp:Get() or 88
	local min_mn = H.get_fountain_leave_mana(me)
	if hp_pct >= min_hp and mana_pct >= min_mn then
		return true
	end
	if hp_pct < 44 or mana_pct < 42 then
		return false
	end
	local keen = NPC.GetAbility(me, "tinker_keen_teleport")
	local k_cost = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0
	local eff_t = (chan_t or 3.0) + 2.6
	local hp_gain = eff_t * (max_hp * 0.05)
	local mn_gain = eff_t * (max_mana * 0.06 + 14) - k_cost
	if ui.auto_bottle and ui.auto_bottle:Get() and ui.bottle_fountain_tp and ui.bottle_fountain_tp:Get() then
		if NPC.GetItem(me, "item_bottle", true) then
			hp_gain = hp_gain + 110
			mn_gain = mn_gain + 60
		end
	end
	return (hp + hp_gain) >= (max_hp * min_hp / 100) and (mana + mn_gain) >= (max_mana * min_mn / 100)
end

function H.calc_clear_mana(me, m_req, need_tp_first)
	m_req = math.max(1, m_req or 1)
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	local rearm = NPC.GetAbility(me, "tinker_rearm")
	local keen = NPC.GetAbility(me, "tinker_keen_teleport")
	local mlvl_cm = march and Ability.GetLevel(march) or 1
	local rlvl_cm0 = rearm and Ability.GetLevel(rearm) or 1
	local m_def = ({ 100, 120, 140, 160 })[mlvl_cm] or 140
	local r_def = ({ 100, 150, 200 })[rlvl_cm0] or 150
	local m_cost = march and (Ability.GetManaCost(march) or m_def) or m_def
	local r_cost = (rlvl_cm0 >= 1) and (Ability.GetManaCost(rearm) or r_def) or r_def
	local k_cost = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0
	local keen_ready = keen and Ability.GetLevel(keen) >= 1 and Ability.IsReady(keen) or false
	local march_ready = march and Ability.GetLevel(march) >= 1 and Ability.IsReady(march) or false
	local in_fnt = H.in_fountain(me)

	local travel_m = 0
	local k_after_tr = keen_ready
	local m_ready_arr = march_ready
	if need_tp_first and keen and Ability.GetLevel(keen) >= 1 then
		if keen_ready then
			travel_m = in_fnt and 0 or k_cost
			k_after_tr = false
			m_ready_arr = march_ready
		else
			travel_m = in_fnt and 0 or (r_cost + k_cost)
			k_after_tr = false
			m_ready_arr = true
		end
	end

	local rearms_clear = (m_ready_arr and 0 or 1) + math.max(0, m_req - 1)
	local clear_m = m_req * m_cost + rearms_clear * r_cost
	local k_ready_end = k_after_tr or (rearms_clear >= 1)
	local home_res = (keen and Ability.GetLevel(keen) >= 1) and (k_ready_end and k_cost or (k_cost + r_cost)) or 0
	local reg_gain = 0
	if not need_tp_first then
		local rlvl_cm = (rearm and Ability.GetLevel(rearm)) or 1
		local rch_cm = (rlvl_cm == 3) and 1.25 or ((rlvl_cm == 2) and 2.0 or 2.75)
		local clear_sec = math.max(0, (rearms_clear * rch_cm + m_req * 0.5) - 2.5)
		reg_gain = math.min(75, (NPC.GetManaRegen(me) or 2.5) * clear_sec * 0.65)
	end
	local tp_buf = need_tp_first and 20 or 0
	return math.max(0, travel_m + clear_m + home_res + tp_buf - reg_gain), travel_m, clear_m, home_res
end

function H.needs_fountain(me, now)
	if H.in_fountain(me) then return false end
	local keen = NPC.GetAbility(me, "tinker_keen_teleport")
	if not keen or Ability.GetLevel(keen) < 1 then return false end
	local hp = Entity.GetHealth(me) or 0
	local max_hp = math.max(1, Entity.GetMaxHealth(me) or 1)
	local hp_frac = hp / max_hp
	local mana = NPC.GetMana(me) or 0
	local max_mana = math.max(1, NPC.GetMaxMana(me) or 1)
	local avail_m, charges = H.get_avail_mana(me, 3.0)

	if state.farm.fsm == "STACK" then
		return hp_frac < 0.30
	end
	local keep_aa_kill = false
	if hp >= 180 and hp_frac >= 0.18 and state.farm.fsm == "FARM" and state.farm.target and state.farm.target.kind ~= "lane" and H.is_aa_allowed(me) then
		local t_k = state.farm.target
		local lc_k = {}
		if t_k.kind == "pair" and t_k.pair then
			local a1 = H.get_camp_live_creeps(t_k.pair.c1)
			local a2 = H.get_camp_live_creeps(t_k.pair.c2)
			for i = 1, #a1 do lc_k[#lc_k + 1] = a1[i] end
			for i = 1, #a2 do lc_k[#lc_k + 1] = a2[i] end
		elseif t_k.camp then
			lc_k = H.get_camp_live_creeps(t_k.camp)
		end
		if #lc_k >= 1 then
			local aa_d_k = ((NPC.GetTrueDamage(me) or 45) + (NPC.GetTrueMaximumDamage(me) or 55)) * 0.5
			local arng_k = H.get_attack_range(me)
			local m_pos_k = Entity.GetAbsOrigin(me)
			if hp_frac >= 0.36 and m_pos_k then
				local lone_k = (#lc_k == 1)
				for ci = 1, #lc_k do
					local u = lc_k[ci]
					if u and Entity.IsAlive(u) then
						local uhp = Entity.GetHealth(u) or 0
						local pm_k = (NPC.GetArmorDamageMultiplier and NPC.GetArmorDamageMultiplier(u)) or 0.78
						if type(pm_k) ~= "number" or pm_k < 0.15 or pm_k > 1.2 then pm_k = 0.78 end
						local up = Entity.GetAbsOrigin(u)
						local mult_k = lone_k and 3.5 or 2.35
						local rng_k = lone_k and (arng_k + 420) or (arng_k + 65)
						if uhp > 0 and uhp <= (aa_d_k * pm_k * mult_k) and up and H.dist2d(m_pos_k, up) <= rng_k and (lone_k or hp_frac >= 0.40) then
							keep_aa_kill = true
							break
						end
					end
				end
			end
			if not keep_aa_kill and #lc_k <= 2 then
				local tot_hp_k = 0
				local closest_d_k = 99999
				for ci = 1, #lc_k do
					local u = lc_k[ci]
					if u and Entity.IsAlive(u) then
						tot_hp_k = tot_hp_k + (Entity.GetHealth(u) or 0)
						local up = Entity.GetAbsOrigin(u)
						if up and m_pos_k then
							local d = H.dist2d(m_pos_k, up)
							if d < closest_d_k then closest_d_k = d end
						end
					end
				end
				local cov_k = H.pair_is_covered(t_k, now)
				if #lc_k == 1 and tot_hp_k > 0 and closest_d_k <= (arng_k + 360) then
					local max_hits_k = cov_k and 9.0 or ((hp_frac >= 0.48) and 7.5 or 5.5)
					if tot_hp_k <= aa_d_k * max_hits_k then
						keep_aa_kill = true
					end
				elseif #lc_k == 2 and hp_frac >= 0.36 and tot_hp_k > 0 and closest_d_k <= (arng_k + 260) then
					if tot_hp_k <= aa_d_k * (cov_k and 6.5 or 4.5) then
						keep_aa_kill = true
					end
				end
			end
		end
	end
	if keep_aa_kill then
		return false
	end
	if hp_frac < 0.35 or hp < 330 then return true end
	if hp_frac < 0.44 and charges == 0 and now and (now - (state.farm.last_neutral_dmg_at or -999)) < 2.5 then
		return true
	end

	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	local rearm = NPC.GetAbility(me, "tinker_rearm")
	local m_cost = march and (Ability.GetManaCost(march) or 120) or 120
	local r_cost = (rearm and Ability.GetLevel(rearm) >= 1) and (Ability.GetManaCost(rearm) or 100) or 100
	local k_cost = Ability.GetManaCost(keen) or 75
	local keen_ready = Ability.IsReady(keen)
	local march_ready = march and Ability.IsReady(march) or false
	local home_res = keen_ready and k_cost or (k_cost + r_cost)

	if state.farm.fsm == "FARM" and state.farm.target then
		local tgt_nf = state.farm.target
		local fpos_nf = H.get_fountains(me)
		local mp_nf0 = Entity.GetAbsOrigin(me)
		local near_base_nf = (fpos_nf and mp_nf0 and H.dist2d(mp_nf0, fpos_nf) <= 2500) or false
		if tgt_nf.kind ~= "lane" and (state.farm.casts_done or 0) >= 1 and hp_frac >= 0.40 then
			local rlvl_nf = (rearm and Ability.GetLevel(rearm)) or 1
			local rch_nf = (rlvl_nf == 3) and 1.25 or ((rlvl_nf == 2) and 2.0 or 2.75)
			local fin_av = H.get_avail_mana(me, march_ready and 2.0 or (rch_nf + 1.5))
			local tp_keep = near_base_nf and 0 or k_cost
			local finish_m = march_ready and (m_cost + tp_keep) or (r_cost + m_cost + tp_keep)
			if fin_av >= finish_m then
				return false
			end
			if ui.use_finishers and ui.use_finishers:Get() and ui.fin_laser and ui.fin_laser:Get() then
				local l_nf = NPC.GetAbility(me, "tinker_laser")
				local ll_nf = l_nf and Ability.GetLevel(l_nf) or 0
				local hl_nf = (NPC.GetCurrentLevel and NPC.GetCurrentLevel(me)) or 1
				local ml_nf = (ui.fin_laser_min_lvl and ui.fin_laser_min_lvl:Get()) or 12
				if hl_nf >= ml_nf and ll_nf >= 3 and H.can_cast(l_nf, me) and mana >= ((Ability.GetManaCost(l_nf) or 125) + home_res) then
					return false
				end
			end
			if hp_frac >= 0.42 and H.pair_is_covered(tgt_nf, now) then
				return false
			end
		end
		if avail_m < home_res then return true end
		if tgt_nf.kind ~= "lane" and (hp_frac >= 0.44 or keep_aa_kill) then
			if keep_aa_kill or state.farm.finishing_aa then
				return false
			end
			if (state.farm.casts_done or 0) > 0 then
				if H.pair_is_covered(tgt_nf, now) then
					return false
				end
				if ui.fin_aa and ui.fin_aa:Get() then
					local lc_nf = {}
					if tgt_nf.kind == "pair" and tgt_nf.pair then
						local a1 = H.get_camp_live_creeps(tgt_nf.pair.c1)
						local a2 = H.get_camp_live_creeps(tgt_nf.pair.c2)
						for i = 1, #a1 do lc_nf[#lc_nf + 1] = a1[i] end
						for i = 1, #a2 do lc_nf[#lc_nf + 1] = a2[i] end
					elseif tgt_nf.camp then
						lc_nf = H.get_camp_live_creeps(tgt_nf.camp)
					end
					if #lc_nf > 0 and #lc_nf <= 2 then
						local aa_dmg_nf = ((NPC.GetTrueDamage(me) or 45) + (NPC.GetTrueMaximumDamage(me) or 55)) * 0.5
						local tot_hp_nf = 0
						for i = 1, #lc_nf do
							tot_hp_nf = tot_hp_nf + (Entity.GetHealth(lc_nf[i]) or 0)
						end
						if tot_hp_nf <= aa_dmg_nf * 4.5 then
							return false
						end
					end
				end
			end
		end
		local min_next = march_ready and (m_cost + home_res) or (r_cost + m_cost + k_cost)
		if avail_m < min_next then return true end
	else
		local real_m = H.get_avail_mana(me, 3.0)
		if hp_frac >= 0.36 and march_ready and avail_m >= (m_cost + home_res) then
			local mp_nf = Entity.GetAbsOrigin(me)
			if mp_nf then
				local near_lc_nf = NPCs.InRadius(mp_nf, 900, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY, false, true) or {}
				local lc_nf_cnt = 0
				for li = 1, #near_lc_nf do
					local lu = near_lc_nf[li]
					if lu and Entity.IsAlive(lu) and not Entity.IsDormant(lu) and NPC.IsLaneCreep(lu) and not H.is_siege_creep(lu) then
						lc_nf_cnt = lc_nf_cnt + 1
						if lc_nf_cnt >= 2 then return false end
					end
				end
				for ci = 1, #(state.farm.camps or {}) do
					local c_nf = state.farm.camps[ci]
					local sn_nf = c_nf and state.farm.camp_seen[c_nf.id]
					if c_nf and sn_nf and sn_nf.damaged and not H.is_camp_cleared(c_nf, now) and H.dist2d(mp_nf, c_nf.pos) <= 900 then
						return false
					end
				end
			end
		end
		local min_one = march_ready and (m_cost + home_res + 15) or (r_cost + m_cost + k_cost + 15)
		if real_m < min_one then return true end
		if charges == 0 and (mana / max_mana) < 0.28 and mana < (m_cost + r_cost + k_cost) then return true end
	end
	return false
end

function H.resolve_keen_landing(apos, dest_pos)
	local d_ad = H.dist2d(apos, dest_pos)
	if d_ad <= 150 then
		local near_p = apos:Extend2D(dest_pos, math.max(45, d_ad - 35))
		if H.is_traversable_clean(near_p) then return near_p end
	end
	local off = H.clamp(d_ad - 60, 80, 420)
	local cand = apos:Extend2D(dest_pos, off)
	if H.is_traversable_clean(cand) then return cand end
	local dx, dy = H.norm2d(dest_pos.x - apos.x, dest_pos.y - apos.y)
	local try_angs = { 0.45, -0.45, 0.9, -0.9, 1.4, -1.4 }
	local try_offs = { off, 300, 160 }
	for oi = 1, #try_offs do
		local r = try_offs[oi]
		for ai = 1, #try_angs do
			local a = try_angs[ai]
			local ca, sa = math.cos(a), math.sin(a)
			local vx = dx * ca - dy * sa
			local vy = dx * sa + dy * ca
			local p = H.vec_ground(apos.x + vx * r, apos.y + vy * r, apos.z)
			if H.is_traversable_clean(p) then return p end
		end
	end
	return apos:Extend2D(dest_pos, 140)
end

function H.cast_keen_smart(me, keen, anchor_pos, anchor_key, anchor_ent, now)
	if not me or not keen or not anchor_pos or not H.can_cast(keen, me) then return false end
	local f = state.farm
	local dir_map = f.keen_direct_ent or {}
	local use_ent = false
	if anchor_ent and Entity.IsAlive(anchor_ent) then
		if anchor_key and dir_map[anchor_key] and now < dir_map[anchor_key] then
			use_ent = true
		else
			local ep = Entity.GetAbsOrigin(anchor_ent)
			if ep and H.dist2d(anchor_pos, ep) <= 95 then
				use_ent = true
			end
		end
	end
	local ok_tp
	if use_ent then
		ok_tp = H.cast_target(me, keen, anchor_ent, true, "tnk_farm")
	else
		ok_tp = H.cast_pos(me, keen, anchor_pos, true, "tnk_farm")
	end
	if ok_tp then
		f.tp_auto_active = true
		f.tp_is_home = false
		f.tp_dest_pos = Vector(anchor_pos.x, anchor_pos.y, anchor_pos.z or 128)
		f.tp_dest_key = anchor_key
	end
	return ok_tp
end

function H.is_tp_dest_safe(me, pos, now, is_fountain_tp)
	if is_fountain_tp or not pos then return true end
	if not me then return false end
	local fpos = H.get_fountains(me)
	if fpos and H.dist2d(pos, fpos) <= 1250 then return true end
	local caut = ui.caution_level and ui.caution_level:Get() or 1
	local safe_r = ui.danger_radius and ui.danger_radius:Get() or 1450
	local th = state.threat
	local near_cluster = 0
	local very_near = 0
	for _, rec in pairs(th.enemies) do
		if rec.alive and rec.has_pos then
			local d = H.dist2d_xy(pos.x, pos.y, rec.x, rec.y)
			local dt = rec.visible and 0 or (now - (rec.last_seen or -999))
			if dt >= 0 and dt <= 16.0 then
				local jump_r = math.max(safe_r, rec.eff_reach or 1000) + ((rec.has_blink or rec.is_ganker) and 380 or 180)
				if (rec.visible or dt <= 6.5) and d < math.min(2250, jump_r) then
					return false, "enemy_near"
				end
				if d <= 2400 and (rec.visible or dt <= 12.0) then
					near_cluster = near_cluster + 1
				end
				if (rec.visible or dt <= 8.0 or ((rec.has_blink or rec.is_ganker) and dt <= 13.0)) and d <= 1650 then
					very_near = very_near + 1
				end
			end
		end
	end
	if near_cluster >= 2 then
		return false, "teamfight"
	end
	if very_near >= 1 then
		return false, "enemy_close"
	end
	local my_team = Entity.GetTeamNum(me)
	local global_dmg_now = now < (th.global_dmg_until or 0)
	local allies = Heroes.InRadius(pos, 1850, my_team, Enum.TeamType.TEAM_FRIEND, true, true) or {}
	for i = 1, #allies do
		local ah = allies[i]
		if ah and ah ~= me and Entity.IsAlive(ah) and not NPC.IsIllusion(ah) then
			local rec_dmg = (Hero and Hero.GetRecentDamage and Hero.GetRecentDamage(ah)) or 0
			local hurt_t = (Hero and Hero.GetLastHurtTime and Hero.GetLastHurtTime(ah)) or -999
			local ah_hp = Entity.GetHealth(ah) or 0
			local ah_max = math.max(1, Entity.GetMaxHealth(ah) or 1)
			local ah_hp_f = ah_hp / ah_max
			if not (global_dmg_now and near_cluster == 0) then
				if (rec_dmg >= 140) or ((rec_dmg >= 80 or (now - hurt_t) <= 2.5 or ah_hp_f < 0.55) and (near_cluster >= 1 or th.map_state ~= "FREE")) then
					return false, "ally_fight"
				end
			end
		end
	end
	if caut >= 1 and (th.total_alive or 0) > 0 and th.map_state ~= "FREE" then
		local sign_s = (my_team == Enum.TeamNum.TEAM_RADIANT) and 1 or -1
		local diag_s = (pos.x + pos.y) * sign_s
		if diag_s > 350 then
			local near_al_tw = false
			local tws_s = H.update_towers(me, now)
			for ti = 1, #tws_s do
				if tws_s[ti].is_ally and tws_s[ti].pos and H.dist2d(pos, tws_s[ti].pos) < 1550 then
					near_al_tw = true
					break
				end
			end
			if not near_al_tw then
				if th.map_state == "DARK" then
					return false, "dark_enemy_half"
				elseif caut >= 2 or (not H.find_blink(me)) then
					return false, "cautious_deep"
				end
			end
		end
	end
	for i = 1, #(th.tp_alerts or {}) do
		local tp = th.tp_alerts[i]
		if tp and tp.pos and now <= (tp.until_t or 0) and H.dist2d(pos, tp.pos) < 1900 then
			return false, "enemy_tp"
		end
	end
	if th.hotspots then
		for i = 1, #th.hotspots do
			local hs = th.hotspots[i]
			if hs and hs.pos and now <= (hs.expires or 0) and H.dist2d(pos, hs.pos) < 1600 then
				return false, "hotspot"
			end
		end
	end
	local max_tp_r = (caut == 0) and 58 or ((caut == 2) and 28 or 42)
	if H.eval_risk_at(pos, now, true) >= max_tp_r then
		return false, "high_risk"
	end
	return true
end

function H.check_tp_channel_safety(me, now)
	local f = state.farm
	if not state.farm_active or not f.tp_auto_active or f.tp_is_home or not f.tp_dest_pos then
		return false
	end
	local keen = NPC.GetAbility(me, "tinker_keen_teleport")
	local is_tping = NPC.HasModifier(me, "modifier_teleporting") or (keen and (Ability.IsChannelling(keen) or Ability.IsInAbilityPhase(keen)))
	if is_tping then
		local ok_s, why_s = H.is_tp_dest_safe(me, f.tp_dest_pos, now, false)
		if not ok_s then
			H.abort_channel_now(me, "tnk_tpcancel")
			if f.tp_dest_key then
				f.keen_bad_anchors = f.keen_bad_anchors or {}
				f.keen_bad_anchors[f.tp_dest_key] = now + 14.0
			end
			H.add_danger_hotspot(f.tp_dest_pos, now, 18.0, 1800)
			H.push_toast("escape", L("tnk_toast_tp_abort"), tostring(why_s or ""), f.tp_dest_pos, nil, "panorama/images/spellicons/tinker_keen_teleport_png.vtex_c", 4.0, now)
			f.tp_auto_active = false
			f.tp_dest_pos = nil
			f.tp_dest_key = nil
			H.set_farm_target(nil, now)
			f.next_decide_at = 0
			f.cast_lock_until = 0
			f.next_order_at = now + 0.12
			return true
		end
	elseif (now - (f.tp_started_at or -999)) > 0.75 then
		f.tp_auto_active = false
		f.tp_dest_pos = nil
		f.tp_dest_key = nil
	end
	return false
end

function H.select_keen_anchor(me, dest_pos, now, allow_rearm)
	if not H.is_tp_dest_safe(me, dest_pos, now, false) then return nil end
	local keen = NPC.GetAbility(me, "tinker_keen_teleport")
	if not keen or Ability.GetLevel(keen) < 1 then return nil end
	local klvl = Ability.GetLevel(keen)
	local keen_ready = Ability.IsReady(keen)
	local rearm_extra = 0
	local needs_rearm = false
	if not keen_ready then
		if not allow_rearm then return nil end
		local rearm = NPC.GetAbility(me, "tinker_rearm")
		if not rearm or Ability.GetLevel(rearm) < 1 then return nil end
		local rlvl = Ability.GetLevel(rearm)
		local rch = (rlvl == 3) and 1.25 or ((rlvl == 2) and 2.0 or 2.75)
		local rcd = Ability.GetCooldown(rearm) or 0
		rearm_extra = rcd + rch
		needs_rearm = true
	end

	local me_pos = Entity.GetAbsOrigin(me)
	local ms = math.max(280, NPC.GetMoveSpeed(me) or 310)
	local d_walk = H.path_dist(me_pos, dest_pos)
	local blink = H.find_blink(me)
	local blink_up = (ui.blink_travel and ui.blink_travel:Get()) and blink and Ability.IsReady(blink)
	local hold_dark_tp = ui.blink_hold_dark and ui.blink_hold_dark:Get() and state.threat.map_state == "DARK"
	local blink_walk_save = (blink_up and not hold_dark_tp and d_walk > 550) and math.min(2.2, (d_walk - 400) / ms) or 0
	local walk_eta = math.max(0, d_walk / ms - blink_walk_save)
	local bad = state.farm.keen_bad_anchors or {}

	local best_pos = nil
	local best_eta = walk_eta - 1.2
	local best_score = best_eta
	local best_key = nil
	local best_ent = nil
	local best_tw_d_land = 999999

	local towers = H.update_towers(me, now)
	for i = 1, #towers do
		local tw = towers[i]
		local key = "tw_" .. tostring(Entity.GetIndex(tw.ent) or i)
		if tw.is_ally and tw.pos then
			local skip_far_tier = false
			local is_back_tier = tw.name and (tw.name:find("tower2", 1, true) ~= nil or tw.name:find("tower3", 1, true) ~= nil or tw.name:find("tower4", 1, true) ~= nil)
			if is_back_tier then
				local d_cur_raw = H.dist2d(tw.pos, dest_pos)
				for oi = 1, #towers do
					local otw = towers[oi]
					if oi ~= i and otw.is_ally and otw.pos and otw.lane == tw.lane then
						local d_o_raw = H.dist2d(otw.pos, dest_pos)
						if (d_o_raw + 400) < d_cur_raw and H.dist2d(me_pos, otw.pos) > 950 and H.eval_risk_at(otw.pos, now) < 75 then
							skip_far_tier = true
							break
						end
					end
				end
			end
			if not skip_far_tier then
				local land = H.resolve_keen_landing(tw.pos, dest_pos)
				if land then
					local d_tw_raw = H.dist2d(land, dest_pos)
					local d_tw_dest = H.path_dist(land, dest_pos)
					if d_tw_raw <= 1500 and d_tw_dest > d_tw_raw * 1.35 then
						d_tw_dest = d_tw_raw * 1.20
					end
					if H.eval_risk_at(land, now) < 75 and d_tw_dest < best_tw_d_land then
						best_tw_d_land = d_tw_dest
					end
					if H.dist2d(me_pos, land) > 950 and H.eval_risk_at(land, now) < 75 and H.is_tp_dest_safe(me, land, now, false) then
						if (d_tw_dest + 850) < d_walk then
							local tw_blk = (blink_up and not hold_dark_tp and d_tw_dest > 550) and math.min(2.2, (d_tw_dest - 400) / ms) or 0
							local eta = rearm_extra + 3.0 + math.max(0, d_tw_dest / ms - tw_blk)
							if eta < best_eta and eta < best_score then
								best_eta = eta
								best_score = eta
								best_pos = land
								best_key = key
								best_ent = tw.ent
							end
						end
					end
				end
			end
		end
	end

	local outposts = state.farm.outposts_cache or {}
	for i = 1, #outposts do
		local op = outposts[i]
		local key = "op_" .. tostring(Entity.GetIndex(op.ent) or i)
		if op.is_ally and op.pos then
			local land = H.resolve_keen_landing(op.pos, dest_pos)
			if land and H.dist2d(me_pos, land) > 950 and H.eval_risk_at(land, now) < 75 and H.is_tp_dest_safe(me, land, now, false) then
				local d_land = H.path_dist(land, dest_pos)
				if (d_land + 850) < d_walk then
					local op_blk = (blink_up and not hold_dark_tp and d_land > 550) and math.min(2.2, (d_land - 400) / ms) or 0
					local eta = rearm_extra + 4.0 + math.max(0, d_land / ms - op_blk)
					if eta < best_eta and eta < best_score then
						best_eta = eta
						best_score = eta
						best_pos = land
						best_key = key
						best_ent = op.ent
					end
				end
			end
		end
	end

	if klvl >= 2 then
		local my_team = Entity.GetTeamNum(me)
		local caut_tp = ui.caution_level and ui.caution_level:Get() or 1
		local mst_tp = state.threat.map_state or "FREE"
		local sign_tp = (my_team == Enum.TeamNum.TEAM_RADIANT) and 1 or -1
		local max_cr_risk = (mst_tp == "FREE" or caut_tp == 0) and 65 or ((mst_tp == "CAUTIOUS") and 45 or 30)
		local fpos_c = H.get_fountains(me)
		local creeps = NPCs.InRadius(dest_pos, 2200, my_team, Enum.TeamType.TEAM_FRIEND, false, true) or {}
		local tw_pen = (best_tw_d_land <= 1600 and best_pos ~= nil) and 2.2 or 0
		local back_c = nil
		local melee_c = nil
		local melee_cbt = nil
		for i = 1, #creeps do
			local cr = creeps[i]
			local key = cr and ("cr_" .. tostring(Entity.GetIndex(cr))) or ""
			if cr and Entity.IsAlive(cr) and NPC.IsLaneCreep(cr) and (not bad[key] or now >= bad[key]) then
				local hp_c = Entity.GetHealth(cr) or 0
				local max_hp_c = math.max(1, Entity.GetMaxHealth(cr) or 1)
				local hp_f = hp_c / max_hp_c
				local cnm = NPC.GetUnitName(cr) or ""
				local is_sg = H.is_siege_creep(cr)
				local is_rng = (not is_sg) and (((NPC.IsRanged and NPC.IsRanged(cr)) == true) or (cnm:find("ranged", 1, true) ~= nil))
				local is_back = is_sg or is_rng
				local hp_ok = is_sg and (hp_f >= 0.55 and hp_c >= 480) or (is_rng and (hp_f >= 0.65 and hp_c >= 200) or (hp_f >= 0.72 and hp_c >= 360))
				if hp_ok then
					local cpos = Entity.GetAbsOrigin(cr)
					local land = cpos and H.resolve_keen_landing(cpos, dest_pos) or nil
					local mid_river = land and ((math.min(land.z or 128, cpos.z or 128) < 70) and math.abs(land.x - land.y) < 2200) or false
					local land_diag = land and ((land.x + land.y) * sign_tp) or 9999
					local near_al_tw_tp = false
					if land then
						for ti = 1, #towers do
							if towers[ti].is_ally and towers[ti].pos and H.dist2d(land, towers[ti].pos) < 1450 then
								near_al_tw_tp = true
								break
							end
						end
					end
					local has_blk_tp = (blink ~= nil)
					local side_ok = (mst_tp == "FREE" or caut_tp == 0 or near_al_tw_tp)
						or (mst_tp == "CAUTIOUS" and ((has_blk_tp and caut_tp == 1 and land_diag <= 200 and H.eval_risk_at(land, now) < 25) or (land_diag <= -150)))
						or (mst_tp == "DARK" and land_diag <= -350 and H.eval_risk_at(land, now) < 22)
					if land and side_ok and not mid_river and H.dist2d(me_pos, land) > 950 and H.eval_risk_at(land, now) < max_cr_risk and H.is_tp_dest_safe(me, land, now, false) then
						local near_etw = false
						for ti = 1, #towers do
							local etw = towers[ti]
							if not etw.is_ally and etw.pos and (H.dist2d(land, etw.pos) < 1400 or H.dist2d(cpos, etw.pos) < 880) then
								near_etw = true
								break
							end
						end
						local under_fire = false
						local is_cbt_melee = false
						local combat_pen = 0
						if not near_etw then
							local en_c = NPCs.InRadius(cpos, 640, my_team, Enum.TeamType.TEAM_ENEMY, false, true) or {}
							local en_cnt = 0
							for ei = 1, #en_c do
								local eu = en_c[ei]
								if eu and Entity.IsAlive(eu) and (NPC.IsLaneCreep(eu) or Entity.IsHero(eu)) then
									en_cnt = en_cnt + 1
								end
							end
							if en_cnt >= 1 then
								local ally_front = 0
								if fpos_c then
									local d_cr_f = H.dist2d(cpos, fpos_c)
									local al_near_c = NPCs.InRadius(cpos, 460, my_team, Enum.TeamType.TEAM_FRIEND, false, true) or {}
									for ai = 1, #al_near_c do
										local au = al_near_c[ai]
										if au and au ~= cr and Entity.IsAlive(au) and NPC.IsLaneCreep(au) then
											local ap = Entity.GetAbsOrigin(au)
											if ap and H.dist2d(ap, fpos_c) > (d_cr_f + 45) then
												ally_front = ally_front + 1
											end
										end
									end
								end
								if is_back then
									if (is_rng and ally_front == 0) or (en_cnt >= 2 and hp_f < 0.78) then
										under_fire = true
									else
										combat_pen = 1.8
									end
								else
									if hp_f < 0.72 or hp_c < 360 or en_cnt >= 5 then
										under_fire = true
									else
										is_cbt_melee = true
										combat_pen = 2.4
									end
								end
							end
						end
						if not near_etw and not under_fire then
							local d_land = H.path_dist(land, dest_pos)
							if (d_land + 850) < d_walk then
								local cr_blk = (blink_up and not hold_dark_tp and d_land > 550) and math.min(2.2, (d_land - 400) / ms) or 0
								local real_eta = rearm_extra + 3.0 + math.max(0, d_land / ms - cr_blk)
								local sg_bonus = is_sg and -0.6 or 0
								local home_bias = (fpos_c and cpos) and ((H.dist2d(cpos, fpos_c) - H.dist2d(dest_pos, fpos_c)) * (is_back and 0.0004 or 0.0014)) or 0
								local rank_sc = real_eta + tw_pen + sg_bonus + home_bias + combat_pen
								if is_back then
									if not back_c or rank_sc < back_c.rank then
										back_c = { eta = real_eta, rank = rank_sc, pos = land, key = key, ent = cr }
									end
								elseif not is_cbt_melee then
									if not melee_c or rank_sc < melee_c.rank then
										melee_c = { eta = real_eta, rank = rank_sc, pos = land, key = key, ent = cr }
									end
								else
									if not melee_cbt or rank_sc < melee_cbt.rank then
										melee_cbt = { eta = real_eta, rank = rank_sc, pos = land, key = key, ent = cr }
									end
								end
							end
						end
					end
				end
			end
		end
		local chosen_cr = back_c or melee_c or melee_cbt
		local cr_beats_walk = chosen_cr and (chosen_cr.eta < (walk_eta - 1.2))
		local cr_beats_prev = chosen_cr and ((best_pos == nil) or (chosen_cr.rank < best_score))
		if cr_beats_walk and cr_beats_prev then
			best_eta = chosen_cr.eta
			best_score = chosen_cr.rank
			best_pos = chosen_cr.pos
			best_key = chosen_cr.key
			best_ent = chosen_cr.ent
		end
	end

	return best_pos, best_eta, best_key, needs_rearm, best_ent
end

function H.has_any_live_neutrals(now)
	local f = state.farm
	local dt = H.dota_time(now)
	if dt >= 60 then
		f.neutrals_exist = true
		return true
	end
	if (now - (f.neutrals_chk_at or -999)) < 0.8 then
		return f.neutrals_exist
	end
	f.neutrals_chk_at = now
	local jcm = _G and _G["JungleCampsManager"]
	if type(jcm) == "table" and type(jcm.camps) == "table" then
		for i = 1, #jcm.camps do
			local jc = jcm.camps[i]
			if jc and not jc.is_farmed_ and jc.creeps_alive and #jc.creeps_alive > 0 then
				f.neutrals_exist = true
				return true
			end
		end
	end
	local creeps = NPCs.GetAll(Enum.UnitTypeFlags.TYPE_CREEP) or {}
	for i = 1, #creeps do
		local u = creeps[i]
		if u and Entity.IsAlive(u) and not Entity.IsDormant(u) and NPC.IsNeutral(u) and not H.is_neutral_hazard_egg(u) then
			f.neutrals_exist = true
			return true
		end
	end
	f.neutrals_exist = false
	return false
end

function H.count_tree_los_block(cand, view_pos)
	if not cand or not view_pos then return 0, 0 end
	local tr = Trees.InRadius(cand, 320, true)
	if not tr or #tr == 0 then return 0, 0 end
	local vx, vy, vd = H.norm2d(view_pos.x - cand.x, view_pos.y - cand.y)
	if vd < 80 then return 0, #tr end
	local front_cnt = 0
	for i = 1, #tr do
		local tp = Entity.GetAbsOrigin(tr[i])
		if tp then
			local rx = tp.x - cand.x
			local ry = tp.y - cand.y
			local proj = rx * vx + ry * vy
			if proj >= 25 and proj <= math.min(340, vd - 55) then
				local perp = math.abs(rx * (-vy) + ry * vx)
				if perp <= 125 then
					front_cnt = front_cnt + 1
				end
			end
		end
	end
	return front_cnt, #tr
end

function H.find_stealth_lane_stand(me, wpos, fpos, max_risk, now, wave_creeps, prev_stand)
	if not wpos or not fpos then return nil end
	local fx, fy = H.norm2d(fpos.x - wpos.x, fpos.y - wpos.y)
	local has_blink = (me and H.find_blink(me) ~= nil)
	local me_x, me_y = H.get_xyz(me)
	local cast_b = me and H.get_cast_range_bonus(me) or 0
	local is_mid_river = (math.abs(wpos.x - wpos.y) < 2000 and math.abs(wpos.x + wpos.y) < 2600)
	local radii = { 560, 660, 440, 760, 340 }
	local min_cd_req = 260
	local angs = { 0, 0.35, -0.35, 0.70, -0.70, 1.05, -1.05, 1.38, -1.38 }
	local creep_x, creep_y = {}, {}
	if type(wave_creeps) == "table" then
		for ci = 1, #wave_creeps do
			local cu = wave_creeps[ci]
			if cu and Entity.IsAlive(cu) and not H.is_siege_creep(cu) then
				local cx, cy = H.get_xyz(cu)
				if cx then
					creep_x[#creep_x + 1] = cx
					creep_y[#creep_y + 1] = cy
				end
			end
		end
	end
	local best = nil
	local best_sc = -999999
	for ri = 1, #radii do
		local r = radii[ri]
		for ai = 1, #angs do
			local a = angs[ai]
			local ca, sa = math.cos(a), math.sin(a)
			local vx = fx * ca - fy * sa
			local vy = fx * sa + fy * ca
			local cand = H.vec_ground(wpos.x + vx * r, wpos.y + vy * r, wpos.z)
			if H.is_traversable_clean(cand) then
				local risk = H.eval_risk_at(cand, now)
				if risk <= max_risk then
					local d_w = H.dist2d(cand, wpos)
					local min_cd = d_w
					for pi = 1, #creep_x do
						local dc = H.dist2d_xy(cand.x, cand.y, creep_x[pi], creep_y[pi])
						if dc < min_cd then min_cd = dc end
					end
					if min_cd >= min_cd_req then
						local sc = -risk * 2.8 - math.abs(d_w - (has_blink and 680 or 540)) * 0.25
						if prev_stand and H.dist2d(cand, prev_stand) <= 260 then
							sc = sc + 120
						end
						if is_mid_river then
							if cand.z < 75 then
								sc = sc - 950
							elseif cand.z >= 95 then
								sc = sc + 340
							end
						elseif cand.z < 55 and wpos.z < 90 then
							sc = sc - 320
						end
						if me_x then
							sc = sc - H.dist2d_xy(me_x, me_y, cand.x, cand.y) * 0.22
						end
						if not is_mid_river and cand.z >= (wpos.z + 35) then
							sc = sc + 260
						end
						if sc > best_sc then
							best_sc = sc
							best = cand
						end
					end
				end
			end
		end
	end
	return best
end

function H.lane_point_at_arc(lane, arc, from_dire)
	local pts = K.LANE_PATHS and K.LANE_PATHS[lane]
	if not pts or #pts < 2 then return nil end
	local rem = math.max(0, arc or 0)
	if not from_dire then
		for i = 1, #pts - 1 do
			local x1, y1 = pts[i][1], pts[i][2]
			local x2, y2 = pts[i + 1][1], pts[i + 1][2]
			local seg = H.dist2d_xy(x1, y1, x2, y2)
			if rem <= seg and seg > 1 then
				local t = rem / seg
				return Vector(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t, 128)
			end
			rem = rem - seg
		end
		local last = pts[#pts]
		return Vector(last[1], last[2], 128)
	else
		for i = #pts, 2, -1 do
			local x1, y1 = pts[i][1], pts[i][2]
			local x2, y2 = pts[i - 1][1], pts[i - 1][2]
			local seg = H.dist2d_xy(x1, y1, x2, y2)
			if rem <= seg and seg > 1 then
				local t = rem / seg
				return Vector(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t, 128)
			end
			rem = rem - seg
		end
		local first = pts[1]
		return Vector(first[1], first[2], 128)
	end
end

function H.lane_arc_from_enemy_spawn(me, lane, pos)
	local pts = K.LANE_PATHS and K.LANE_PATHS[lane]
	if not pts or #pts < 2 or not pos then return nil, 0, 0 end
	local my_team = Entity.GetTeamNum(me)
	local enemy_is_dire = (my_team == Enum.TeamNum.TEAM_RADIANT)
	local best_d2 = 9e18
	local best_arc_rad = 0
	local best_ux, best_uy = 0, 0
	local acc = 0
	for i = 1, #pts - 1 do
		local x1, y1 = pts[i][1], pts[i][2]
		local x2, y2 = pts[i + 1][1], pts[i + 1][2]
		local dx, dy = x2 - x1, y2 - y1
		local seg2 = dx * dx + dy * dy
		local seg = math.sqrt(seg2)
		if seg > 1 then
			local t = H.clamp(((pos.x - x1) * dx + (pos.y - y1) * dy) / seg2, 0, 1)
			local px, py = x1 + dx * t, y1 + dy * t
			local ex, ey = pos.x - px, pos.y - py
			local d2 = ex * ex + ey * ey
			if d2 < best_d2 then
				best_d2 = d2
				best_arc_rad = acc + seg * t
				if enemy_is_dire then
					best_ux, best_uy = dx / seg, dy / seg
				else
					best_ux, best_uy = -dx / seg, -dy / seg
				end
			end
		end
		acc = acc + seg
	end
	local arc_enemy = enemy_is_dire and math.max(0, acc - best_arc_rad) or best_arc_rad
	return arc_enemy, best_ux, best_uy, acc, math.sqrt(best_d2)
end

function H.has_any_lane_creeps(now)
	local f = state.farm
	local t_now = now or GameRules.GetGameTime() or 0
	if (t_now - (f.lane_creeps_chk_at or -999)) < 1.0 then
		return f.lane_creeps_exist == true
	end
	f.lane_creeps_chk_at = t_now
	local all_cr = NPCs.GetAll(Enum.UnitTypeFlags.TYPE_CREEP) or {}
	for i = 1, #all_cr do
		local u = all_cr[i]
		if u and Entity.IsAlive(u) and not Entity.IsDormant(u) and NPC.IsLaneCreep(u) then
			f.lane_creeps_exist = true
			return true
		end
	end
	f.lane_creeps_exist = false
	return false
end

function H.get_predicted_enemy_waves(me, now)
	local out = {}
	local dt = H.dota_time(now)
	if dt < 1 or not H.has_any_lane_creeps(now) then return out end
	local my_team = Entity.GetTeamNum(me)
	local enemy_is_dire = (my_team == Enum.TeamNum.TEAM_RADIANT)
	local fpos = H.get_fountains(me)
	local towers = H.update_towers(me, now)
	local mod30 = dt % 30

	local lane_total = {}
	local front_arc = {}
	for ln = 1, 3 do
		local pts = K.LANE_PATHS and K.LANE_PATHS[ln]
		local acc = 0
		if pts and #pts >= 2 then
			for i = 1, #pts - 1 do
				acc = acc + H.dist2d_xy(pts[i][1], pts[i][2], pts[i + 1][1], pts[i + 1][2])
			end
		end
		lane_total[ln] = acc
		front_arc[ln] = math.max(0, acc - 1100)
	end

	for ti = 1, #towers do
		local tw = towers[ti]
		if tw and tw.is_ally and tw.pos and tw.lane and front_arc[tw.lane] then
			local arc_tw, _, _, _, perp_tw = H.lane_arc_from_enemy_spawn(me, tw.lane, tw.pos)
			if arc_tw and perp_tw and perp_tw <= 1150 and arc_tw < front_arc[tw.lane] then
				front_arc[tw.lane] = arc_tw
			end
		end
	end

	local all_cr = NPCs.GetAll(Enum.UnitTypeFlags.TYPE_CREEP) or {}
	for ci = 1, #all_cr do
		local u = all_cr[ci]
		if u and Entity.IsAlive(u) and not Entity.IsDormant(u) and Entity.IsSameTeam(me, u) and NPC.IsLaneCreep(u) then
			local up = Entity.GetAbsOrigin(u)
			if up and (not fpos or H.dist2d(up, fpos) >= 3200) then
				local aln = 2
				if (up.y - up.x) > 2800 then aln = 1
				elseif (up.x - up.y) > 2800 then aln = 3 end
				local arc_cr, _, _, _, perp_cr = H.lane_arc_from_enemy_spawn(me, aln, up)
				if arc_cr and perp_cr and perp_cr <= 950 and arc_cr < front_arc[aln] then
					front_arc[aln] = arc_cr
				end
			end
		end
	end

	for ln = 1, 3 do
		local max_arc = math.min(math.max(0, (lane_total[ln] or 0) - 1100), (front_arc[ln] or 0) + 350)
		for k = 0, 1 do
			local age = mod30 + k * 30
			local arc = age * 325.0
			if age >= 1 and age <= 54 and arc <= max_arc then
				local p = H.lane_point_at_arc(ln, arc, enemy_is_dire)
				if p and (not fpos or H.dist2d(p, fpos) >= 3400) then
					local vis_empty = false
					if FogOfWar.IsPointVisible(p) then
						local e_near = NPCs.InRadius(p, 800, my_team, Enum.TeamType.TEAM_ENEMY, false, true) or {}
						local found_e = false
						for ei = 1, #e_near do
							if e_near[ei] and Entity.IsAlive(e_near[ei]) and NPC.IsLaneCreep(e_near[ei]) then
								found_e = true
								break
							end
						end
						if not found_e then vis_empty = true end
					end
					if not vis_empty then
						out[#out + 1] = { lane = ln, pos = p, age = age }
					end
				end
			end
		end
	end
	return out
end

function H.is_side_lane_locked(ln, wave_pos, towers, now, creep_cnt)
	if ln == 2 or not (ui.side_lanes_auto and ui.side_lanes_auto:Get()) then
		return false
	end
	local min_req = (ui.side_lanes_min and ui.side_lanes_min:Get() or 12) * 60
	if H.dota_time(now) >= min_req then
		return false
	end
	if ui.tower_defend and ui.tower_defend:Get() and wave_pos and (creep_cnt or 0) >= (ui.tower_defend_min and ui.tower_defend_min:Get() or 6) then
		for ti = 1, #towers do
			local tw = towers[ti]
			if tw.is_ally and H.dist2d_xy(wave_pos.x, wave_pos.y, tw.pos.x, tw.pos.y) < 1650 then
				return false
			end
		end
	end
	return true
end

function H.ally_lane_blocked(me, wave_pos)
	local pol = ui.ally_lane_policy and ui.ally_lane_policy:Get() or 1
	if pol == 0 or not wave_pos then return false end
	local rad = ui.ally_lane_radius and ui.ally_lane_radius:Get() or 1600
	local my_team = Entity.GetTeamNum(me)
	local all_h = Heroes.GetAll() or {}
	local allies = {}
	for i = 1, #all_h do
		local h = all_h[i]
		if h and h ~= me and Entity.IsAlive(h) and Entity.GetTeamNum(h) == my_team and not NPC.IsIllusion(h) then
			local hp_pos = Entity.GetAbsOrigin(h)
			if hp_pos then
				local score = (NPC.GetCurrentLevel and NPC.GetCurrentLevel(h) or 1) * 100
				local pl_id = Hero.GetPlayerID and Hero.GetPlayerID(h) or -1
				if pl_id and pl_id >= 0 and Players.Get then
					local pl = Players.Get(pl_id)
					local tp = pl and Player.GetTeamPlayer and Player.GetTeamPlayer(pl) or nil
					if tp then
						score = (tp.net_worth or 0) + (tp.lasthit_count or 0) * 45
					end
				end
				allies[#allies + 1] = { hero = h, pos = hp_pos, score = score, dist = H.dist2d(wave_pos, hp_pos) }
			end
		end
	end
	if #allies == 0 then return false end
	if pol == 2 then
		for i = 1, #allies do
			if allies[i].dist <= rad then return true end
		end
		return false
	end
	table.sort(allies, function(a, b) return a.score > b.score end)
	local core_cnt = math.min(2, #allies)
	for i = 1, core_cnt do
		if allies[i].dist <= rad then
			return true
		end
	end
	return false
end

function H.is_lane_wave_safe(me, wp, stand, towers, now)
	if not me or not wp then return false end
	local tws = towers or H.update_towers(me, now)
	local near_al_tw = false
	for ti = 1, #tws do
		local tw = tws[ti]
		if tw and tw.pos then
			if not tw.is_ally then
				if H.dist2d_xy(wp.x, wp.y, tw.pos.x, tw.pos.y) < 1050 then
					return false
				end
				if stand and H.dist2d_xy(stand.x, stand.y, tw.pos.x, tw.pos.y) < 1150 then
					return false
				end
			elseif H.dist2d_xy(wp.x, wp.y, tw.pos.x, tw.pos.y) < 1650 then
				near_al_tw = true
			end
		end
	end
	local en_tf = 0
	for _, rec in pairs(state.threat.enemies) do
		if rec.alive and rec.has_pos then
			local dt_w = rec.visible and 0 or (now - (rec.last_seen or -999))
			if dt_w >= 0 and dt_w <= 12.0 and H.dist2d_xy(wp.x, wp.y, rec.x, rec.y) <= 2200 then
				en_tf = en_tf + 1
				if en_tf >= 2 then return false end
			end
		end
	end
	local caut = ui.caution_level and ui.caution_level:Get() or 1
	local th = state.threat
	local chk_p = stand or wp
	if caut >= 1 and (th.total_alive or 0) > 0 and not near_al_tw then
		local sign = (Entity.GetTeamNum(me) == Enum.TeamNum.TEAM_RADIANT) and 1 or -1
		local diag = (chk_p.x + chk_p.y) * sign
		local has_blk = (H.find_blink(me) ~= nil)
		if diag > 350 then
			if th.map_state == "DARK" then
				return false
			elseif th.map_state == "CAUTIOUS" then
				if (not has_blk) or caut >= 2 or diag > 1300 then
					return false
				end
			end
		elseif diag > -100 and th.map_state == "DARK" and (not has_blk or caut >= 2) then
			return false
		end
		if not H.is_tp_dest_safe(me, chk_p, now, false) then
			return false
		end
	end
	return true
end

function H.collect_lane_waves(me, now)
	local f = state.farm
	local out = {}
	if ui.farm_mode and ui.farm_mode:Get() == 1 then
		f.lane_waves = out
		return out
	end
	local fpos = H.get_fountains(me)
	local towers = H.update_towers(me, now)
	local caut = ui.caution_level and ui.caution_level:Get() or 1
	local max_risk = (caut == 0) and 105 or ((caut == 2) and 40 or 70)
	local lgm = _G and _G["LaneGroupsManager"]
	local seen_lanes = {}

	if type(lgm) == "table" and type(lgm.visible_enemy) == "table" then
		for i = 1, #lgm.visible_enemy do
			local grp = lgm.visible_enemy[i]
			if grp and grp.position_ and grp.lane and grp.creeps_refs and #grp.creeps_refs >= 3 then
				local ln = grp.lane
				if not f.lane_disabled[ln] and now >= (f.lane_suppress[ln] or 0) and not H.is_side_lane_locked(ln, grp.position_, towers, now, #grp.creeps_refs) and not H.ally_lane_blocked(me, grp.position_) then
					local live = {}
					for ci = 1, #grp.creeps_refs do
						local cu = grp.creeps_refs[ci]
						if cu and Entity.IsAlive(cu) and not H.is_siege_creep(cu) then live[#live + 1] = cu end
					end
					if #live >= 3 then
						local stand = H.find_stealth_lane_stand(me, grp.position_, fpos, max_risk, now, live)
						if stand and H.is_lane_wave_safe(me, grp.position_, stand, towers, now) then
							local risk = H.eval_risk_at(stand, now)
							if risk <= max_risk then
								local gold = (grp.get_gold_bounty_cache and grp.get_gold_bounty_cache.value) or (#live * 42)
								seen_lanes[ln] = true
								out[#out + 1] = {
									kind = "lane",
									id = "lane_" .. tostring(ln),
									lane = ln,
									pos = grp.position_,
									stand_pos = stand,
									creeps = live,
									gold = gold,
									risk = risk,
								}
							end
						end
					end
				end
			end
		end
	end

	if (now - (f.lane_scan_at or -999)) >= 0.35 then
		f.lane_scan_at = now
		local scan = {}
		local all_cr = NPCs.GetAll(Enum.UnitTypeFlags.TYPE_CREEP) or {}
		for i = 1, #all_cr do
			local u = all_cr[i]
			if u and Entity.IsAlive(u) and not Entity.IsDormant(u) and not Entity.IsSameTeam(me, u) and NPC.IsLaneCreep(u) and not H.is_siege_creep(u) then
				local px, py, pz = H.get_xyz(u)
				if px then
					local ln = 2
					if (py - px) > 2800 then ln = 1
					elseif (px - py) > 2800 then ln = 3 end
					local cl_list = scan[ln]
					if not cl_list then
						cl_list = {}
						scan[ln] = cl_list
					end
					local placed = false
					for ci = 1, #cl_list do
						local cl = cl_list[ci]
						if H.dist2d_xy(px, py, cl.center.x, cl.center.y) <= 1050 then
							cl.creeps[#cl.creeps + 1] = u
							cl.sx = cl.sx + px
							cl.sy = cl.sy + py
							cl.sz = cl.sz + pz
							local n = #cl.creeps
							cl.center = Vector(cl.sx / n, cl.sy / n, cl.sz / n)
							placed = true
							break
						end
					end
					if not placed then
						cl_list[#cl_list + 1] = { creeps = { u }, sx = px, sy = py, sz = pz, center = Vector(px, py, pz) }
					end
				end
			end
		end
		local best_per_lane = {}
		for ln = 1, 3 do
			local cl_list = scan[ln]
			if cl_list then
				local chosen = nil
				local best_f_dist = 999999
				for ci = 1, #cl_list do
					local cl = cl_list[ci]
					if #cl.creeps >= 3 then
						local df = H.dist2d(cl.center, fpos)
						if df < best_f_dist then
							best_f_dist = df
							chosen = cl
						end
					end
				end
				if chosen then
					best_per_lane[ln] = chosen
				end
			end
		end
		f.lane_scan_cache = best_per_lane
	end

	for ln = 1, 3 do
		if not seen_lanes[ln] and not f.lane_disabled[ln] and now >= (f.lane_suppress[ln] or 0) then
			local cl = f.lane_scan_cache and f.lane_scan_cache[ln]
			if cl then
				local live = {}
				local sx, sy, sz = 0, 0, 0
				for ci = 1, #cl.creeps do
					local u = cl.creeps[ci]
					if u and Entity.IsAlive(u) and not Entity.IsDormant(u) and not H.is_siege_creep(u) then
						local ux, uy, uz = H.get_xyz(u)
						if ux then
							live[#live + 1] = u
							sx = sx + ux
							sy = sy + uy
							sz = sz + uz
						end
					end
				end
				if #live >= 3 then
					local cp = Vector(sx / #live, sy / #live, sz / #live)
					if not H.is_side_lane_locked(ln, cp, towers, now, #live) and not H.ally_lane_blocked(me, cp) then
						local stand = H.find_stealth_lane_stand(me, cp, fpos, max_risk, now, live)
						if stand and H.is_lane_wave_safe(me, cp, stand, towers, now) then
							local risk = H.eval_risk_at(stand, now)
							if risk <= max_risk then
								seen_lanes[ln] = true
								out[#out + 1] = {
									kind = "lane",
									id = "lane_" .. tostring(ln),
									lane = ln,
									pos = cp,
									stand_pos = stand,
									creeps = live,
									gold = #live * 42,
									risk = risk,
								}
							end
						end
					end
				end
			end
		end
	end

	f.lane_waves = out
	return out
end

function H.ally_farming_camp(me, camp)
	if not (ui.respect_allies and ui.respect_allies:Get()) then return false end
	local my_team = Entity.GetTeamNum(me)
	local allies = Heroes.InRadius(camp.pos, 600, my_team, Enum.TeamType.TEAM_FRIEND, true, true) or {}
	for i = 1, #allies do
		local ah = allies[i]
		if ah and ah ~= me and Entity.IsAlive(ah) then
			if NPC.IsAttacking(ah) or H.dist2d(Entity.GetAbsOrigin(ah), camp.pos) < 420 then
				return true
			end
		end
	end
	return false
end

function H.mark_camp_cleared(cid, now, dying_sec)
	if not cid then return end
	local f = state.farm
	local dt = H.dota_time(now)
	local sec = dt % 60
	local next_min_at = (dt >= 60) and (now + (60 - sec) + ((sec >= 59.2) and 0.05 or 0.15)) or (now + 45.0)
	f.cleared[cid] = next_min_at
	if dying_sec and dying_sec > 0 then
		local cap = (dt >= 60) and (now + (60 - sec) - 0.05) or (next_min_at - 0.15)
		f.camp_dying_until[cid] = math.min(now + dying_sec, cap)
	end
end

function H.update_camp_visibility(me, now)
	local f = state.farm
	local me_pos = Entity.GetAbsOrigin(me)
	local cur_hp = Entity.GetHealth(me) or 0
	if f.prev_hp_bg and (now - (f.prev_hp_bg_at or 0)) < 0.5 and (f.prev_hp_bg - cur_hp) >= 25 then
		local near_n = NPCs.InRadius(me_pos, 780, Enum.TeamNum.TEAM_NEUTRAL, Enum.TeamType.TEAM_BOTH, false, true) or {}
		local has_n = false
		for i = 1, #near_n do
			if near_n[i] and Entity.IsAlive(near_n[i]) and NPC.IsNeutral(near_n[i]) then
				has_n = true
				break
			end
		end
		if has_n then
			local my_team = Entity.GetTeamNum(me)
			local near_eh = Heroes.InRadius(me_pos, 950, my_team, Enum.TeamType.TEAM_ENEMY, true, true) or {}
			if #near_eh == 0 then
				f.last_neutral_dmg_at = now
			end
		end
	end
	f.prev_hp_bg = cur_hp
	f.prev_hp_bg_at = now

	local dt = H.dota_time(now)
	local sec = dt % 60
	if not H.has_any_live_neutrals(now) then return end
	if not f.camp_empty_since then f.camp_empty_since = {} end
	for i = 1, #f.camps do
		local c = f.camps[i]
		local vis = FogOfWar.IsPointVisible(c.pos)
		local jcm_empty = false
		if c.jcm and (dt < 60 or sec >= 14.0 or vis) then
			if c.jcm.is_farmed_ == true then
				jcm_empty = true
			else
				local gc_v = c.jcm.get_gold_bounty_cache
				if type(gc_v) == "table" and gc_v.value ~= nil and gc_v.value <= 0 then jcm_empty = true end
				local sc_v = c.jcm.stacks_cache
				if type(sc_v) == "table" and sc_v.count ~= nil and sc_v.count <= 0 then jcm_empty = true end
			end
		end
		if jcm_empty and (dt < 60 or sec >= 3.0) then
			H.mark_camp_cleared(c.id, now, 0)
			f.camp_empty_since[c.id] = nil
		else
			if vis then
				local creeps = H.get_camp_live_creeps(c)
				if #creeps > 0 then
					f.camp_empty_since[c.id] = nil
					local m_act = H.has_active_march_at(c.pos, now)
					if now >= (f.camp_dying_until[c.id] or 0) and not m_act then
						f.cleared[c.id] = nil
					end
					local res = H.analyze_creeps_clear(me, creeps, now)
					local max_e = 0
					local has_hard = false
					local any_dmg = false
					for ci = 1, #creeps do
						local cu = creeps[ci]
						local mult = (cu and NPC.GetMagicalArmorDamageMultiplier and NPC.GetMagicalArmorDamageMultiplier(cu)) or 0.75
						if type(mult) ~= "number" or mult < 0.05 then mult = 0.75 end
						local chp = Entity.GetHealth(cu) or 0
						local cmhp = math.max(1, Entity.GetMaxHealth(cu) or 1)
						local ce = chp / mult
						if ce > max_e then max_e = ce end
						if chp < cmhp * 0.88 then any_dmg = true end
						if H.is_hard_pack_creep(cu) then has_hard = true end
					end
					f.camp_seen[c.id] = { gold = res.est_gold, ehp = max_e, real_m = (not m_act) and res.marches_needed or nil, stacks = math.max(1, math.floor(#creeps / 3)), hard_pack = has_hard, damaged = any_dmg, at = now }
				elseif (dt < 60 or sec >= 3.0) and H.dist2d(me_pos, c.pos) < 2600 then
					if not f.camp_empty_since[c.id] then
						f.camp_empty_since[c.id] = now
					elseif (now - f.camp_empty_since[c.id]) >= 0.35 then
						H.mark_camp_cleared(c.id, now, 0)
					end
				else
					f.camp_empty_since[c.id] = nil
				end
			else
				f.camp_empty_since[c.id] = nil
			end
		end
	end
end

function H.update_wisdom_shrines(me, now)
	local f = state.farm
	if (now - (f.wisdom_at or -999)) < 2.5 and #f.wisdom_cache > 0 then
		return f.wisdom_cache
	end
	f.wisdom_at = now
	local out = {}
	local all_u = NPCs.GetAll() or {}
	for i = 1, #all_u do
		local u = all_u[i]
		if u and Entity.IsAlive(u) then
			local nm = NPC.GetUnitName(u) or ""
			if nm == "npc_dota_xp_fountain" or nm:find("xp_fountain", 1, true) then
				local p = Entity.GetAbsOrigin(u)
				if p then
					local tm = (p.x + p.y < 0) and Enum.TeamNum.TEAM_RADIANT or Enum.TeamNum.TEAM_DIRE
					out[#out + 1] = { ent = u, pos = p, team = tm, id = "wis_" .. tostring(tm) }
				end
			end
		end
	end
	if #out == 0 and K.WISDOM_FALLBACK then
		for i = 1, #K.WISDOM_FALLBACK do
			local wf = K.WISDOM_FALLBACK[i]
			out[#out + 1] = { ent = nil, pos = H.vec_ground(wf.x, wf.y, 128), team = wf.team, id = "wis_" .. tostring(wf.team) }
		end
	end
	f.wisdom_cache = out
	return out
end

function H.eval_chain_bonus(me, stand_pos, kind, cur_id, rem_mana, now, max_risk)
	if not (ui.chain_routing and ui.chain_routing:Get()) then return 1.0 end
	if rem_mana < H.calc_clear_mana(me, 2, false) then return 1.0 end
	local f = state.farm
	for i = 1, #f.pairs do
		local p = f.pairs[i]
		if p.id ~= cur_id then
			local c1, c2 = p.c1, p.c2
			if not f.camp_disabled[c1.id] and not f.camp_disabled[c2.id] and H.can_clear_ancient_safely(me, c1, now) and H.can_clear_ancient_safely(me, c2, now) then
				local cl1 = H.is_camp_cleared(c1, now)
				local cl2 = H.is_camp_cleared(c2, now)
				if (not cl1 or not cl2) and H.dist2d(stand_pos, p.stand_pos) <= 2350 and H.eval_risk_at(p.stand_pos, now) <= max_risk then
					return 1.24
				end
			end
		end
	end
	if kind == "lane" then
		for i = 1, #f.camps do
			local c = f.camps[i]
			if c.id ~= cur_id and not f.camp_disabled[c.id] and H.can_clear_ancient_safely(me, c, now) then
				local cl = H.is_camp_cleared(c, now)
				if not cl and H.dist2d(stand_pos, c.stand_pos) <= 1300 and H.eval_risk_at(c.stand_pos, now) <= max_risk then
					return 1.14
				end
			end
		end
	end
	return 1.0
end

function H.pick_best_target(me, now)
	local f = state.farm
	local me_pos = Entity.GetAbsOrigin(me)
	local dt = H.dota_time(now)
	local sec = dt % 60
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	local mlvl = march and Ability.GetLevel(march) or 0
	local rearm = NPC.GetAbility(me, "tinker_rearm")
	local rlvl = rearm and Ability.GetLevel(rearm) or 0
	local rearm_ch = (rlvl == 3) and 1.25 or ((rlvl == 2) and 2.0 or 2.75)
	local m_cost = march and (Ability.GetManaCost(march) or 120) or 120
	local r_cost = (rlvl >= 1) and (Ability.GetManaCost(rearm) or 100) or 100
	local keen = NPC.GetAbility(me, "tinker_keen_teleport")
	local has_keen = keen and Ability.GetLevel(keen) >= 1
	local k_cost = has_keen and (Ability.GetManaCost(keen) or 75) or 0
	local keen_ready = has_keen and Ability.IsReady(keen) or false
	local home_res = has_keen and (keen_ready and k_cost or (k_cost + r_cost)) or 0
	local blink = H.find_blink(me)
	local ms = math.max(280, NPC.GetMoveSpeed(me) or 310)
	local mana = NPC.GetMana(me) or 0
	local max_mana = math.max(1, NPC.GetMaxMana(me) or 1)
	local mana_pct = mana / max_mana * 100
	local hp_pct = (Entity.GetHealth(me) or 0) / math.max(1, Entity.GetMaxHealth(me) or 1) * 100
	local min_mn = H.get_fountain_leave_mana(me)
	local in_fnt = H.in_fountain(me)
	local is_full_mana = (mana_pct >= (min_mn - 6)) or in_fnt
	local avail_m = H.get_avail_mana(me, 8.0, true)
	local has_bottle = NPC.GetItem(me, "item_bottle", true) ~= nil
	local bot_fnt_m = (has_bottle and ui.auto_bottle and ui.auto_bottle:Get()) and 180 or 0
	local eff_avail = in_fnt and math.max(avail_m, max_mana + bot_fnt_m) or avail_m
	local my_team = f.my_team or Entity.GetTeamNum(me)
	local mode = ui.farm_mode and ui.farm_mode:Get() or 0
	local caut = ui.caution_level and ui.caution_level:Get() or 1
	local max_risk = (caut == 0) and 125 or ((caut == 2) and 48 or 80)

	local best = nil
	local best_gps = -999

	local active_pair_busy = (f.target and f.target.kind == "pair" and (f.pair_casts_done or 0) > 0)
	local max_st_cap = (ui.max_camp_stacks and ui.max_camp_stacks:Get()) or 2
	local hero_lvl_p = (NPC.GetCurrentLevel and NPC.GetCurrentLevel(me)) or 1
	local stack_stop_l = (ui.stack_stop_lvl and ui.stack_stop_lvl:Get()) or 16
	local f_phase = H.get_farm_phase(me)
	local allow_stack_p = (f_phase ~= "LATE") and (hero_lvl_p < stack_stop_l)
	if ui.auto_stack and ui.auto_stack:Get() and allow_stack_p and hp_pct >= 46 and dt >= 90 and sec >= 42.0 and sec <= 53.8 and not active_pair_busy then
		if mlvl >= 1 then
			for i = 1, #f.pairs do
				local p = f.pairs[i]
				local c1, c2 = p.c1, p.c2
				local stackable_pair = (c1.tier >= 1 or c2.tier >= 1)
				local is_own_tri = ((c1.tier == 3 or c2.tier == 3) and p.team == my_team)
				if stackable_pair and not f.camp_disabled[c1.id] and not f.camp_disabled[c2.id] and not H.has_active_march_at(p.pos, now) then
					local cl1 = H.is_camp_cleared(c1, now)
					local cl2 = H.is_camp_cleared(c2, now)
					local st1_c = (c1.jcm and c1.jcm.stacks_cache and c1.jcm.stacks_cache.count) or 1
					local st2_c = (c2.jcm and c2.jcm.stacks_cache and c2.jcm.stacks_cache.count) or 1
					if (not cl1 or not cl2) and math.max(st1_c, st2_c) < max_st_cap then
						local st_pos = p.stack_stand_pos or p.stand_pos
						local d = H.dist2d(me_pos, st_pos)
						local walk_eta = d / ms
						if blink and d > 480 and d <= 1600 then
							walk_eta = math.max(0.4, (d - 1100) / ms)
						end
						local anc, tp_eta, _, tp_rearm = nil, 999, nil, false
						local tp_stack_ok = is_own_tri or (p.team == my_team and (c1.tier >= 2 or c2.tier >= 2))
						if has_keen and tp_stack_ok and sec >= 42.0 and sec <= 49.4 and (d > 1750 or (sec + walk_eta) > 51.8) then
							anc, tp_eta, _, tp_rearm = H.select_keen_anchor(me, st_pos, now, true)
						end
						local use_tp = (anc ~= nil)
						local eta = use_tp and tp_eta or walk_eta
						local st_max_p = math.max(st1_c, st2_c)
						local target_cast_sec = (st_max_p >= 3) and 51.2 or ((st_max_p == 2) and 51.7 or 52.2)
						local march_ready_s = march and Ability.IsReady(march) or false
						local extra_rearm_m = (not march_ready_s and not tp_rearm) and (rearm_ch + 0.35) or 0
						local arr_sec = sec + eta + extra_rearm_m
						local max_walk_st = blink and 2800 or 2450
						local tp_win = use_tp and (arr_sec >= 45.5 and arr_sec <= (target_cast_sec - 0.25))
						local walk_win = (not use_tp) and sec >= 45.0 and d <= max_walk_st and arr_sec <= (target_cast_sec - 0.15)
						local need_m = use_tp and H.calc_clear_mana(me, 1, true) or ((march_ready_s and m_cost or (m_cost + r_cost)) + home_res)
						if (tp_win or walk_win) and avail_m >= need_m and H.eval_risk_at(p.pull_pos, now) <= max_risk then
							local est1 = (not cl1) and H.estimate_fog_camp_clear(me, c1, now) or nil
							local est2 = (not cl2) and H.estimate_fog_camp_clear(me, c2, now) or nil
							local m_both = math.max(est1 and est1.marches_needed or 0, est2 and est2.marches_needed or 0)
							local clear_eta = m_both * 0.6 + math.max(0, m_both - 1) * rearm_ch + 5.2
							local cannot_clear_anc = (not H.can_clear_ancient_safely(me, c1, now)) or (not H.can_clear_ancient_safely(me, c2, now))
							local cannot_afford_clear = (eff_avail < H.calc_clear_mana(me, math.max(1, m_both), use_tp))
							if cannot_clear_anc or cannot_afford_clear or (sec + eta + clear_eta) > 58.4 then
								local main_c = (c1.tier >= c2.tier) and c1 or c2
								local stack_val = ((c1.tier == 3 or c2.tier == 3) and 190 or 135) + ((c1.tier >= 2 and c2.tier >= 2) and 125 or 95)
								local gps = stack_val * 2.25 / math.max(3.5, 59.5 - sec)
								if gps > best_gps then
									best_gps = gps
									best = {
										kind = "stack",
										id = "stack_" .. p.id,
										pair = p,
										camp = main_c,
										pos = p.pos,
										stand_pos = st_pos,
										pull_pos = p.pull_pos,
										keen_pos = anc,
										use_tp = use_tp,
										marches_needed = 1,
										gps = gps,
										label = use_tp and "TP STACK" or "STACK x2",
									}
								end
							end
						end
					end
				end
			end
		end
		if not best and sec >= 47.5 and sec <= 53.6 and avail_m >= home_res then
			for i = 1, #f.camps do
				local c = f.camps[i]
				if not f.camp_disabled[c.id] and c.tier >= 1 and not (f.cleared[c.id] and now < f.cleared[c.id]) and not H.has_active_march_at(c.pos, now) then
					local d = H.dist2d(me_pos, c.pos)
					local est = H.estimate_fog_camp_clear(me, c, now)
					local clear_eta_est = est and (math.max(1, est.marches_needed) * 0.6 + math.max(0, est.marches_needed - 1) * rearm_ch + 4.8) or 10.0
					local clear_mana_est = est and H.calc_clear_mana(me, est.marches_needed, false) or 9999
					local unsafe_anc = (c.tier == 3 and not H.can_clear_ancient_safely(me, c, now))
					local need_stack = unsafe_anc or (mlvl < 3) or (clear_eta_est > (58.2 - sec)) or (avail_m < clear_mana_est)
					local c_st = (c.jcm and c.jcm.stacks_cache and c.jcm.stacks_cache.count) or 1
					local stacks_ok = (c_st < max_st_cap)
					local solo_pull_t = ((c.tier == 3) and 53.6 or 54.2) - math.min(1.0, math.max(0, c_st - 1) * 0.5)
					if d <= 1850 and need_stack and stacks_ok and H.eval_risk_at(c.pull_pos, now) <= max_risk then
						local eta = math.max(0, d - 420) / ms
						if sec + eta <= (solo_pull_t - 0.35) then
							local gps = (c.tier == 3 and 165 or (c.tier == 2 and 125 or 95)) * 1.45 / math.max(3.5, 59.5 - sec)
							if gps > best_gps then
								best_gps = gps
								best = {
									kind = "stack",
									id = "stack_" .. c.id,
									camp = c,
									pos = c.pos,
									stand_pos = c.stack_wait_pos or c.stand_pos,
									pull_pos = c.pull_pos,
									marches_needed = 0,
									gps = gps,
									label = "STACK",
								}
							end
						end
					end
				end
			end
		end
	end

	if mode ~= 2 and (H.has_any_live_neutrals(now) or (dt >= 52 and dt < 60)) then
		local pair_covered = {}
		local auto_st_on = (ui.auto_stack and ui.auto_stack:Get() and dt >= 90 and sec >= 48.0)
		for i = 1, #f.pairs do
			local p = f.pairs[i]
			local c1, c2 = p.c1, p.c2
			local cl1_r = H.is_camp_cleared(c1, now)
			local cl2_r = H.is_camp_cleared(c2, now)
			local is_tri_pair = (c1.tier == 3 or c2.tier == 3)
			local safe_pair = H.can_clear_ancient_safely(me, c1, now) and H.can_clear_ancient_safely(me, c2, now)
			if not f.camp_disabled[c1.id] and not f.camp_disabled[c2.id] then
				if (not cl1_r and not cl2_r) or (dt >= 52 and sec >= 50.5) then
					pair_covered[c1.id] = true
					pair_covered[c2.id] = true
				end
			end
			if auto_st_on and (c1.tier >= 1 or c2.tier >= 1) and not f.camp_disabled[c1.id] and not f.camp_disabled[c2.id] and (not cl1_r or not cl2_r) then
				local e1_g = (not cl1_r) and H.estimate_fog_camp_clear(me, c1, now) or nil
				local e2_g = (not cl2_r) and H.estimate_fog_camp_clear(me, c2, now) or nil
				local m_g = math.max(e1_g and e1_g.marches_needed or 0, e2_g and e2_g.marches_needed or 0)
				local clr_g = (H.dist2d(me_pos, p.stand_pos) / ms) + m_g * 0.56 + math.max(0, m_g - 1) * rearm_ch + 1.4
				if (not safe_pair) or (sec + clr_g) > 58.6 then
					pair_covered[c1.id] = true
					pair_covered[c2.id] = true
				end
			end
			if not f.camp_disabled[c1.id] and not f.camp_disabled[c2.id] and safe_pair then
				local st1_s = (c1.jcm and c1.jcm.stacks_cache and c1.jcm.stacks_cache.count) or (f.camp_seen[c1.id] and f.camp_seen[c1.id].stacks) or 1
				local st2_s = (c2.jcm and c2.jcm.stacks_cache and c2.jcm.stacks_cache.count) or (f.camp_seen[c2.id] and f.camp_seen[c2.id].stacks) or 1
				local use_safe_tri = is_tri_pair and p.stand_pos_safe ~= nil and (hero_lvl_p < 16 or hp_pct < 75 or (math.max(st1_s, st2_s) >= 2 and (hero_lvl_p < 22 or hp_pct < 85)))
				local p_stand = use_safe_tri and p.stand_pos_safe or p.stand_pos
				local risk = H.eval_risk_at(p_stand, now)
				if risk <= max_risk and not H.ally_farming_camp(me, c1) and not H.ally_farming_camp(me, c2) then
					local d = H.dist2d(me_pos, p_stand)
					local anc, tp_eta = nil, 999
					if has_keen then
						anc, tp_eta = H.select_keen_anchor(me, p_stand, now, true)
					end
					local use_tp = (anc ~= nil)
					local walk_risk_ok = true
					local eff_risk = risk
					if not use_tp and d >= 600 then
						local mid_p = Vector((me_pos.x + p_stand.x) * 0.5, (me_pos.y + p_stand.y) * 0.5, me_pos.z)
						local mr = H.eval_risk_at(mid_p, now) * 0.90
						if mr > max_risk then walk_risk_ok = false end
						if mr > eff_risk then eff_risk = mr end
					end
					if walk_risk_ok then
					local walk_t = d / ms
					if blink and d > 550 and d <= 1600 then walk_t = math.max(0.4, (d - 1100) / ms) end
					local travel_t = use_tp and tp_eta or walk_t
					local pre_respawn = (dt >= 50 and sec >= 50.5 and (sec + travel_t) >= 56.8 and (not use_tp or is_full_mana))
					local pre_stage = (dt >= 52 and sec >= 53.5 and not use_tp and d <= 1550)
					local cl1_raw = cl1_r
					local cl2_raw = cl2_r
					local allow_future = (pre_respawn or pre_stage) and ((dt < 60) or (cl1_raw and cl2_raw))
					local cl1 = cl1_raw and not allow_future
					local cl2 = cl2_raw and not allow_future
					local anc_c = (c1.tier == 3) and c1 or ((c2.tier == 3) and c2 or nil)
					local anc_cl = anc_c and ((anc_c == c1) and cl1 or cl2) or true
					local anc_st = (anc_c == c1) and st1_s or ((anc_c == c2) and st2_s or 1)
					local anc_dmg = (anc_c and f.camp_seen[anc_c.id] and f.camp_seen[anc_c.id].damaged == true) or false
					local tri_solo_big = is_tri_pair and (not anc_cl) and (anc_st >= 2 or anc_dmg)
					local pair_alive_ok = is_tri_pair and ((not cl1 and not cl2) or tri_solo_big) or (not cl1 or not cl2)
					if pair_alive_ok then
						if (not cl1 and not cl2) or tri_solo_big then
							pair_covered[c1.id] = true
							pair_covered[c2.id] = true
						end
						local est1 = (not cl1) and H.estimate_fog_camp_clear(me, c1, now, allow_future) or { marches_needed = 0, est_gold = 0, stacks = 0, hard_pack = false, damaged = false }
						local est2 = (not cl2) and H.estimate_fog_camp_clear(me, c2, now, allow_future) or { marches_needed = 0, est_gold = 0, stacks = 0, hard_pack = false, damaged = false }
						local gold = est1.est_gold + est2.est_gold
						local m_req = math.max((not cl1 and not cl2) and 2 or 1, math.max(est1.marches_needed, est2.marches_needed))
						local has_hard_p = (est1.hard_pack == true) or (est2.hard_pack == true)
						local max_st_p = math.max(est1.stacks or 0, est2.stacks or 0)
						local has_dmg_p = (est1.damaged == true) or (est2.damaged == true)
						local mana_req = H.calc_clear_mana(me, m_req, use_tp)
						local multi_trip = (max_st_p >= 2 or has_dmg_p) and (eff_avail < mana_req) and (eff_avail >= H.calc_clear_mana(me, math.min(m_req, 2), use_tp))
						local early_walk_ok = (f_phase == "EARLY") and (not use_tp) and (d <= 1650) and (eff_avail < mana_req) and (eff_avail >= H.calc_clear_mana(me, math.min(m_req, 2), false))
						local can_afford = (eff_avail >= mana_req) or multi_trip or early_walk_ok
						if gold > 0 and can_afford then
							local clear_t = travel_t + m_req * 0.56 + math.max(0, m_req - 1) * rearm_ch + (is_tri_pair and 4.8 or (has_hard_p and 4.0 or 3.0))
							local arr_sec = sec + travel_t
							local bad_late_tp = (dt >= 60 and use_tp and (not allow_future) and arr_sec >= 51.0 and arr_sec < 56.8)
							local hard_late = (dt >= 60 and has_hard_p and (not allow_future) and (sec >= 42.0 or (sec + clear_t) > 56.5))
							local big_stack_go = (max_st_p >= 3) or has_dmg_p
							local ok_min = big_stack_go or ((not bad_late_tp) and (not hard_late) and ((dt < 60) or allow_future or ((sec + clear_t) <= 58.2)))
							if ok_min then
								local full_mult = (eff_avail >= mana_req) and 1.28 or 0.92
								local both_mult = (not cl1 and not cl2) and 1.80 or (tri_solo_big and 1.45 or 1.0)
								local tri_mult = (is_tri_pair and p.team == my_team) and 1.42 or 1.0
								local lg_mult = ((not is_tri_pair) and (c1.tier == 2 or c2.tier == 2) and p.team == my_team) and 1.16 or 1.0
								local stack_mult = (max_st_p >= 3) and (2.45 + math.min(1.5, (max_st_p - 3) * 0.60))
									or ((max_st_p >= max_st_cap) and 1.95 or (((est1.stacks or 0) + (est2.stacks or 0) >= 3) and 1.32 or 1.0))
								if has_dmg_p then
									stack_mult = stack_mult * 1.35
								end
								local mix_lane_ok = (f.last_cleared_kind == "lane" and (now - (f.last_cleared_at or -999)) < 16)
								local near_mult = (not use_tp and d <= 1950) and (mix_lane_ok and 1.45 or 1.28) or 1.0
								local chain_m = H.eval_chain_bonus(me, p_stand, "pair", p.id, eff_avail - (mana_req - home_res), now, max_risk)
								local gps = (gold * both_mult * full_mult * tri_mult * lg_mult * stack_mult * near_mult * chain_m / clear_t) - eff_risk * 0.14
								if gps > best_gps then
									best_gps = gps
									best = {
										kind = "pair",
										id = p.id,
										pair = p,
										camp = c1,
										pos = p.pos,
										stand_pos = p_stand,
										use_safe_stand = use_safe_tri,
										keen_pos = anc,
										use_tp = use_tp,
										pre_respawn = allow_future,
										multi_trip = multi_trip or early_walk_ok,
										marches_needed = m_req,
										gps = gps,
										label = tostring(m_req) .. "W x2",
									}
								end
							end
						end
					end
					end
				end
			end
		end

		for i = 1, #f.camps do
			local c = f.camps[i]
			if not f.camp_disabled[c.id] and not pair_covered[c.id] and H.can_clear_ancient_safely(me, c, now) then
				local risk = H.eval_risk_at(c.stand_pos, now)
				if risk <= max_risk and not H.ally_farming_camp(me, c) then
					local d = H.dist2d(me_pos, c.stand_pos)
					local anc, tp_eta = nil, 999
					if has_keen then
						anc, tp_eta = H.select_keen_anchor(me, c.stand_pos, now, true)
					end
					local use_tp = (anc ~= nil)
					local walk_risk_ok = true
					local eff_risk = risk
					if not use_tp and d >= 600 then
						local mid_p = Vector((me_pos.x + c.stand_pos.x) * 0.5, (me_pos.y + c.stand_pos.y) * 0.5, me_pos.z)
						local mr = H.eval_risk_at(mid_p, now) * 0.90
						if mr > max_risk then walk_risk_ok = false end
						if mr > eff_risk then eff_risk = mr end
					end
					if walk_risk_ok then
					local walk_t = d / ms
					if blink and d > 550 and d <= 1600 then walk_t = math.max(0.4, (d - 1100) / ms) end
					local travel_t = use_tp and tp_eta or walk_t
					local pre_respawn = (dt >= 50 and sec >= 50.5 and (sec + travel_t) >= 56.8 and (not use_tp or is_full_mana))
					local pre_stage = (dt >= 52 and sec >= 53.5 and not use_tp and d <= 1550)
					local cl_raw = H.is_camp_cleared(c, now)
					local allow_future = (pre_respawn or pre_stage) and ((dt < 60) or cl_raw)
					local cl = cl_raw and not allow_future
					if not cl then
						local est = H.estimate_fog_camp_clear(me, c, now, allow_future)
						if est and est.est_gold > 0 then
							local m_req = math.max(1, est.marches_needed)
							local has_hard_c = (est.hard_pack == true)
							local st_c = est.stacks or 1
							local has_dmg_c = (est.damaged == true)
							local mana_req = H.calc_clear_mana(me, m_req, use_tp)
							local multi_trip_c = (st_c >= 2 or has_dmg_c) and (eff_avail < mana_req) and (eff_avail >= H.calc_clear_mana(me, math.min(m_req, 2), use_tp))
							local early_walk_c = (f_phase == "EARLY") and (not use_tp) and (d <= 1650) and (eff_avail < mana_req) and (eff_avail >= H.calc_clear_mana(me, math.min(m_req, 2), false))
							local can_afford = (eff_avail >= mana_req) or multi_trip_c or early_walk_c
							if can_afford then
								local clear_t = travel_t + m_req * 0.56 + math.max(0, m_req - 1) * rearm_ch + (has_hard_c and 3.8 or 2.8)
								local arr_sec = sec + travel_t
								local bad_late_tp = (dt >= 60 and use_tp and (not allow_future) and arr_sec >= 51.0 and arr_sec < 56.8)
								local hard_late = (dt >= 60 and has_hard_c and (not allow_future) and (sec >= 42.0 or (sec + clear_t) > 56.5))
								local big_stack_c = (st_c >= 3) or has_dmg_c
								local ok_min = big_stack_c or ((not bad_late_tp) and (not hard_late) and ((dt < 60) or allow_future or ((sec + clear_t) <= 58.2)))
								if ok_min then
									local full_mult = (eff_avail >= mana_req) and 1.25 or 0.90
									local stack_mult_c = (st_c >= 3) and (2.25 + math.min(1.4, (st_c - 3) * 0.55)) or ((st_c >= 2) and 1.55 or 1.0)
									if has_dmg_c then stack_mult_c = stack_mult_c * 1.35 end
									local mix_lane_ok = (f.last_cleared_kind == "lane" and (now - (f.last_cleared_at or -999)) < 16)
									local near_mult = (not use_tp and d <= 1950) and (mix_lane_ok and 1.45 or 1.28) or 1.0
									local chain_m = H.eval_chain_bonus(me, c.stand_pos, "camp", c.id, eff_avail - (mana_req - home_res), now, max_risk)
									local gps = (est.est_gold * full_mult * stack_mult_c * near_mult * chain_m / clear_t) - eff_risk * 0.14
									if gps > best_gps then
										best_gps = gps
										best = {
											kind = "camp",
											id = c.id,
											camp = c,
											pos = c.pos,
											stand_pos = c.stand_pos,
											keen_pos = anc,
											use_tp = use_tp,
											pre_respawn = allow_future,
											multi_trip = multi_trip_c or early_walk_c,
											marches_needed = est.marches_needed,
											gps = gps,
											label = tostring(est.marches_needed) .. "W",
										}
									end
								end
							end
						end
					end
					end
				end
			end
		end
	end

	local towers_w = H.update_towers(me, now)
	local waves = H.collect_lane_waves(me, now)
	for i = 1, #waves do
		local w = waves[i]
		local res = H.analyze_creeps_clear(me, w.creeps, now, "lane")
		if res.alive_count >= 3 then
			local m_req = math.max(1, res.marches_needed)
			local d = H.dist2d(me_pos, w.stand_pos)
			local anc, tp_eta = nil, 999
			if has_keen then
				anc, tp_eta = H.select_keen_anchor(me, w.stand_pos, now, true)
			end
			local use_tp = (anc ~= nil)
			local eff_w_risk = w.risk
			local w_walk_ok = true
			if not use_tp and d >= 600 then
				local mid_w = Vector((me_pos.x + w.stand_pos.x) * 0.5, (me_pos.y + w.stand_pos.y) * 0.5, me_pos.z)
				local mw_r = H.eval_risk_at(mid_w, now) * 0.90
				if mw_r > max_risk then w_walk_ok = false end
				if mw_r > eff_w_risk then eff_w_risk = mw_r end
			end
			local near_ally_tw = false
			for ti = 1, #towers_w do
				local tw = towers_w[ti]
				if tw.is_ally and H.dist2d_xy(w.pos.x, w.pos.y, tw.pos.x, tw.pos.y) < 1700 then
					near_ally_tw = true
					break
				end
			end
			local healthy_c = 0
			for ci = 1, #w.creeps do
				local cu = w.creeps[ci]
				if cu and Entity.IsAlive(cu) and (Entity.GetHealth(cu) or 0) >= 220 then
					healthy_c = healthy_c + 1
				end
			end
			local al_clash = NPCs.InRadius(w.pos, 700, my_team, Enum.TeamType.TEAM_FRIEND, false, true) or {}
			local al_clash_n = 0
			for ai = 1, #al_clash do
				if al_clash[ai] and Entity.IsAlive(al_clash[ai]) and NPC.IsLaneCreep(al_clash[ai]) then
					al_clash_n = al_clash_n + 1
				end
			end
			local min_hp_tp = (al_clash_n >= 3) and 1350 or 1050
			local max_lane_walk = near_ally_tw and 3100 or (blink and 2650 or 2150)
			local walk_dist_ok = w_walk_ok and (use_tp or (d <= max_lane_walk))
			local enough_creeps = walk_dist_ok and ((not use_tp)
				or (res.alive_count >= 4 and healthy_c >= 3 and (res.total_hp or 0) >= min_hp_tp)
				or (near_ally_tw and res.alive_count >= 3 and healthy_c >= 3 and (res.total_hp or 0) >= 900))
			local mana_req = H.calc_clear_mana(me, m_req, use_tp)
			local one_m_mana = H.calc_clear_mana(me, 1, use_tp)
			local partial_lane_ok = (not use_tp) and d <= 1950 and (eff_avail >= (one_m_mana + 15))
			local can_afford = enough_creeps and ((eff_avail >= mana_req) or partial_lane_ok)
			if can_afford then
				local walk_t = d / ms
				if blink and d > 550 and d <= 1600 then walk_t = math.max(0.4, (d - 1100) / ms) end
				local travel_t = use_tp and tp_eta or walk_t
				local clear_t = travel_t + m_req * 0.56 + math.max(0, m_req - 1) * rearm_ch + 1.2
				local full_mult = (eff_avail >= mana_req) and 1.28 or 0.96
				local lane_bonus
				if res.alive_count >= 9 or near_ally_tw then
					lane_bonus = (mode == 2) and 3.15 or 2.90
				elseif res.alive_count >= 6 then
					lane_bonus = (mode == 2) and 2.85 or 2.55
				else
					lane_bonus = (mode == 2) and 2.50 or 2.10
				end
				local near_lane_mult = (not use_tp and d <= 2100) and 1.32 or 1.0
				local late_min_mult = (mode == 0 and dt >= 60 and sec >= 47.0 and res.alive_count < 6 and not near_ally_tw) and 0.85 or 1.0
				local tempo_mult = 1.0
				if f_phase == "LATE" then
					tempo_mult = (w.lane ~= (f.last_cleared_lane or 0)) and 1.48 or 1.18
				elseif mode == 0 and use_tp and res.alive_count < 6 and f.last_cleared_kind == "lane" and (now - (f.last_cleared_at or -999)) < 14 then
					tempo_mult = 0.88
				end
				local tw_def_tag = nil
				if ui.tower_defend and ui.tower_defend:Get() and near_ally_tw then
					local min_c = ui.tower_defend_min and ui.tower_defend_min:Get() or 6
					if res.alive_count >= min_c then
						local ally_def = false
						if ui.respect_allies and ui.respect_allies:Get() then
							local ah_near = Heroes.InRadius(w.pos, 900, my_team, Enum.TeamType.TEAM_FRIEND, true, true) or {}
							for ai = 1, #ah_near do
								if ah_near[ai] and ah_near[ai] ~= me and Entity.IsAlive(ah_near[ai]) then
									ally_def = true
									break
								end
							end
						end
						if not ally_def then
							local def_mult = (ui.tower_defend_mult and ui.tower_defend_mult:Get() or 260) / 100.0
							lane_bonus = lane_bonus * def_mult
							tw_def_tag = "DEF " .. tostring(res.alive_count) .. "c"
						end
					end
				end
				local chain_m = H.eval_chain_bonus(me, w.stand_pos, "lane", w.id, eff_avail - (mana_req - home_res), now, max_risk)
				local risk_damp = (eff_w_risk >= 22) and math.max(0.52, 1.0 - (eff_w_risk - 20) * 0.014) or 1.0
				local gps = (w.gold * lane_bonus * full_mult * near_lane_mult * late_min_mult * tempo_mult * chain_m * risk_damp / clear_t) - eff_w_risk * 0.65
				if gps > best_gps then
					best_gps = gps
					best = {
						kind = "lane",
						id = w.id,
						lane = w.lane,
						pos = w.pos,
						stand_pos = w.stand_pos,
						keen_pos = anc,
						use_tp = use_tp,
						marches_needed = res.marches_needed,
						gps = gps,
						label = tw_def_tag or res.label,
					}
				end
			end
		end
	end

	if mode ~= 1 and ui.precast_wave and ui.precast_wave:Get() and dt >= 30 and H.has_any_lane_creeps(now) and avail_m >= H.calc_clear_mana(me, 1, false) then
		local fpos_pw = H.get_fountains(me)
		local had_best = (best ~= nil)
		local max_w_pw = (ui.precast_max_wait and ui.precast_max_wait:Get()) or 8.0
		local max_d_wave = math.min(3600, math.floor(math.max(max_w_pw, 7.5) * 325) + 650)
		local p_waves = {}
		local lgm_pw = _G and _G["LaneGroupsManager"]
		if type(lgm_pw) == "table" then
			local lgs_pw = { lgm_pw.hidden_enemy, lgm_pw.invisible_enemy, lgm_pw.predicted_enemy }
			for li = 1, #lgs_pw do
				local lst = lgs_pw[li]
				if type(lst) == "table" then
					for gi = 1, #lst do
						local grp = lst[gi]
						if grp and grp.lane and grp.position_ then
							local gp = Vector(grp.position_.x, grp.position_.y, grp.position_.z or me_pos.z)
							local stale_p = (fpos_pw and H.dist2d(gp, fpos_pw) < 3400) or false
							if (not stale_p) and FogOfWar.IsPointVisible(gp) then
								local chk = NPCs.InRadius(gp, 700, my_team, Enum.TeamType.TEAM_ENEMY, false, true) or {}
								local has_c = false
								for ci = 1, #chk do
									if chk[ci] and Entity.IsAlive(chk[ci]) and NPC.IsLaneCreep(chk[ci]) then
										has_c = true
										break
									end
								end
								if not has_c then stale_p = true end
							end
							if not stale_p then
								p_waves[#p_waves + 1] = { lane = grp.lane, pos = gp }
							end
						end
					end
				end
			end
		end
		local pred_ws = H.get_predicted_enemy_waves(me, now)
		for pi = 1, #pred_ws do
			local pw_i = pred_ws[pi]
			local dup_pw = false
			for ei = 1, #p_waves do
				if p_waves[ei].lane == pw_i.lane and H.dist2d(p_waves[ei].pos, pw_i.pos) <= 650 then
					dup_pw = true
					break
				end
			end
			if not dup_pw then
				p_waves[#p_waves + 1] = pw_i
			end
		end
		for i = 1, #p_waves do
			local pw = p_waves[i]
			local pb_chk = H.lane_wave_bucket(me, pw.lane, pw.pos, dt)
			local lb_done = (f.last_lane_bucket and f.last_lane_bucket[pw.lane]) or -1
			local pwb_done = (f.prewave_cast_bucket and f.prewave_cast_bucket[pw.lane]) or -1
			local already_bkt = (pb_chk >= 0) and ((lb_done >= 0 and pb_chk <= lb_done) or (pwb_done >= 0 and pb_chk <= pwb_done))
			if not already_bkt and not f.lane_disabled[pw.lane] and now >= (f.lane_suppress[pw.lane] or 0) and not H.is_side_lane_locked(pw.lane, pw.pos, towers_w, now, 4) then
				local d_pw_f = fpos_pw and H.dist2d(pw.pos, fpos_pw) or 99999
				local ally_near = NPCs.InRadius(pw.pos, 2200, my_team, Enum.TeamType.TEAM_FRIEND, false, true) or {}
				local clash_p = nil
				local best_cd = 99999
				for ai = 1, #ally_near do
					local au = ally_near[ai]
					if au and Entity.IsAlive(au) and NPC.IsLaneCreep(au) then
						local ap = Entity.GetAbsOrigin(au)
						if ap and (not fpos_pw or H.dist2d(ap, fpos_pw) >= 3400) then
							local d_ap_f = fpos_pw and H.dist2d(ap, fpos_pw) or 0
							local _, _, _, _, ap_perp = H.lane_arc_from_enemy_spawn(me, pw.lane, ap)
							if ap_perp and ap_perp <= 900 and d_ap_f < (d_pw_f - 200) then
								local cd = H.dist2d(pw.pos, ap)
								if cd < best_cd then
									best_cd = cd
									clash_p = ap
								end
							end
						end
					end
				end
				if not clash_p then
					local best_tw_d = 2200
					for ti = 1, #towers_w do
						local tw = towers_w[ti]
						local is_base_tw = tw and tw.name and (tw.name:find("tower3", 1, true) ~= nil or tw.name:find("tower4", 1, true) ~= nil)
						if tw and tw.is_ally and tw.lane == pw.lane and not is_base_tw and tw.pos and (not fpos_pw or H.dist2d(tw.pos, fpos_pw) >= 3600) then
							local dtw = H.dist2d(pw.pos, tw.pos)
							if dtw < best_tw_d and d_pw_f > H.dist2d(tw.pos, fpos_pw) then
								best_tw_d = dtw
								clash_p = tw.pos:Extend2D(pw.pos, 380)
							end
						end
					end
				end
				if clash_p and (not fpos_pw or H.dist2d(clash_p, fpos_pw) >= 3300) and not H.ally_lane_blocked(me, clash_p) then
					local near_e_tw = false
					for ti = 1, #towers_w do
						if not towers_w[ti].is_ally and H.dist2d(clash_p, towers_w[ti].pos) < 1150 then
							near_e_tw = true
							break
						end
					end
					local d_wave = H.dist2d(pw.pos, clash_p)
					if not near_e_tw and d_wave >= 420 and d_wave <= max_d_wave then
						local stand_pw = H.find_stealth_lane_stand(me, clash_p, fpos_pw, max_risk, now, nil)
						if stand_pw and (not fpos_pw or H.dist2d(stand_pw, fpos_pw) >= 3200) then
							local d_pw = H.dist2d(me_pos, stand_pw)
							local eta_pw = math.max(0.1, (d_wave - 520) / 325.0)
							local imm_ok = (d_pw <= 1550 and eta_pw <= max_w_pw)
							local fb_ok = (not had_best) and (d_pw <= 2400 and eta_pw <= max_w_pw)
							if imm_ok or fb_ok then
								local gps_pw = imm_ok and (195 / math.max(2.8, eta_pw + 1.8)) or (18 - d_pw * 0.001)
								if gps_pw > best_gps then
									best_gps = gps_pw
									best = {
										kind = "lane",
										id = "lane_" .. tostring(pw.lane),
										lane = pw.lane,
										pos = clash_p,
										stand_pos = stand_pw,
										keen_pos = nil,
										use_tp = false,
										marches_needed = 2,
										gps = gps_pw,
										label = "PRE-WAVE",
									}
								end
							end
						end
					end
				end
			end
		end
	end

	if ui.grab_wisdom and ui.grab_wisdom:Get() and dt >= 418 and not in_fnt and hp_pct >= 55 then
		local wis_bkt = math.floor((dt + 2) / 420)
		local wis_mod = dt % 420
		if wis_bkt >= 1 and (wis_mod <= 115 or wis_mod >= 417) then
			local max_wd = (ui.grab_wisdom_dist and ui.grab_wisdom_dist:Get()) or 2300
			local allow_en_w = ui.grab_wisdom_enemy and ui.grab_wisdom_enemy:Get() or false
			local shrines = H.update_wisdom_shrines(me, now)
			for si = 1, #shrines do
				local sh = shrines[si]
				local is_own_w = (sh.team == my_team)
				if (is_own_w or (allow_en_w and (state.threat.map_state == "FREE" or caut == 0))) and (f.wisdom_claimed[sh.id] or 0) < wis_bkt then
					local dw = H.dist2d(me_pos, sh.pos)
					if dw <= max_wd then
						local wrisk = H.eval_risk_at(sh.pos, now)
						if wrisk <= (is_own_w and 38 or 24) then
							local w_gps = (is_own_w and 48 or 55) - dw * 0.008 - wrisk * 0.3
							if w_gps > best_gps then
								best_gps = w_gps
								best = {
									kind = "wisdom",
									id = sh.id,
									shrine = sh,
									wis_bkt = wis_bkt,
									pos = sh.pos,
									stand_pos = sh.pos,
									keen_pos = nil,
									use_tp = false,
									marches_needed = 0,
									gps = w_gps,
									label = "7:00 XP",
								}
							end
						end
					end
				end
			end
		end
	end

	return best
end

function H.step_out_of_spawn_boxes(me, now)
	if not (ui.auto_stack and ui.auto_stack:Get()) then return false end
	local f = state.farm
	if f.fsm == "STACK" then return false end
	local dt = H.dota_time(now)
	local sec = dt % 60
	if dt < 60 or (sec < 56.5 and sec > 0.5) then return false end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end
	local fpos = H.get_fountains(me)
	for i = 1, #f.camps do
		local c = f.camps[i]
		if c.box and c.box.min and c.box.max then
			if me_pos.x >= (c.box.min.x - 40) and me_pos.x <= (c.box.max.x + 40)
				and me_pos.y >= (c.box.min.y - 40) and me_pos.y <= (c.box.max.y + 40)
			then
				local dx, dy = H.norm2d((fpos and fpos.x or c.pos.x) - me_pos.x, (fpos and fpos.y or c.pos.y) - me_pos.y)
				local best_exit = nil
				local best_d = 999999
				local radii = { 180, 280, 380, 500 }
				local angs = { 0, 0.52, -0.52, 1.05, -1.05, 1.57, -1.57, 2.2, -2.2, 3.14 }
				for ri = 1, #radii do
					if best_exit then break end
					local r = radii[ri]
					for ai = 1, #angs do
						local a = angs[ai]
						local ca, sa = math.cos(a), math.sin(a)
						local vx = dx * ca - dy * sa
						local vy = dx * sa + dy * ca
						local cand = H.vec_ground(me_pos.x + vx * r, me_pos.y + vy * r, me_pos.z)
						if H.is_traversable_clean(cand) and not H.is_inside_any_camp_box(cand, 65) then
							local dc = H.dist2d(me_pos, cand)
							if dc < best_d then
								best_d = dc
								best_exit = cand
							end
						end
					end
				end
				H.move_to_smart(me, best_exit or c.stand_pos or c.pull_pos, now)
				f.next_order_at = now + 0.25
				return true
			end
		end
	end
	return false
end

function H.set_farm_target(nxt, now)
	local f = state.farm
	local prev_id = f.target and f.target.id or nil
	local next_id = nxt and nxt.id or nil
	local t_now = now or GameRules.GetGameTime()
	if prev_id ~= next_id then
		f.target = nxt
		f.target_set_at = t_now
		f.arrived_at = 0
		f.pair_cast_idx = 0
		f.pair_casts_done = 0
		f.cast_dir_idx = 0
		f.pair_seen_c1 = false
		f.pair_seen_c2 = false
		f.pair_seen_cnt1 = 0
		f.pair_seen_cnt2 = 0
		f.pair_lh_start = 0
		f.pair_deaggro_peek = 0
		f.stack_phase = nxt and (nxt.kind == "stack") and "WAIT" or nil
		f.stack_hit_at = 0
		f.stack_creep = nil
		f.stack_creep_origin = nil
		f.stack_proj_launched = false
		f.kite_until = 0
		f.kite_pos = nil
		f.finishing_aa = false
		f.aa_target = nil
		f.aa_last_pos = nil
		f.aa_since = 0
		f.committed_q1 = 0
		f.committed_q2 = 0
		f.committed_q = 0
		f.lane_stand_locked = false
		f.casts_done = 0
		f.plan_casts = nxt and (nxt.marches_needed or 0) or 0
		f.unseen_peek_since = 0
		f.pair_march_at = 0
		f.prewave_until = 0
		f.prewave_done = false
		f.prewave_pos = nil
		f.prewave_casts = 0
		f.prewave_want = 0
		f.waited_respawn_min = -1
		f.waited_respawn_at = 0
		f.plan_locked = false
		f.farm_last_action_at = t_now
		if ui.debug and ui.debug:Get() then
			if nxt then
				H.log_dbg(string.format("[TARGET] %s %s | gps=%.1f | m=%d | tp=%s | lbl=%s",
					tostring(nxt.kind), tostring(nxt.id), nxt.gps or 0, nxt.marches_needed or 0, tostring(nxt.use_tp == true), tostring(nxt.label or "")))
			elseif prev_id then
				H.log_dbg("[TARGET] cleared -> nil (prev=" .. tostring(prev_id) .. ")")
			end
		end
	elseif nxt then
		f.target = nxt
	end
end

function H.is_target_valid(me, tgt, now)
	if not tgt then return false end
	local f = state.farm
	local caut = ui.caution_level and ui.caution_level:Get() or 1
	local max_r_c = (caut == 0) and 125 or ((caut == 2) and 48 or 80)
	local max_r_l = (caut == 0) and 105 or ((caut == 2) and 40 or 70)
	if tgt.kind == "camp" then
		local c = tgt.camp
		if f.camp_disabled[c.id] then return false end
		if f.fsm ~= "FARM" and H.eval_risk_at(tgt.stand_pos, now) > (max_r_c + 15) then return false end
		if f.fsm ~= "FARM" and not NPC.HasModifier(me, "modifier_teleporting") and not tgt.use_tp and tgt.stand_pos then
			local mp_v = Entity.GetAbsOrigin(me)
			if mp_v and H.dist2d(mp_v, tgt.stand_pos) >= 600 then
				local mid_v = Vector((mp_v.x + tgt.stand_pos.x) * 0.5, (mp_v.y + tgt.stand_pos.y) * 0.5, mp_v.z)
				if H.eval_risk_at(mid_v, now) * 0.90 > max_r_c then return false end
			end
		end
		local p_own = f.camp_to_pair and f.camp_to_pair[c.id] or nil
		if f.fsm ~= "FARM" and p_own and not f.camp_disabled[p_own.c1.id] and not f.camp_disabled[p_own.c2.id] then
			local other = (p_own.c1.id == c.id) and p_own.c2 or p_own.c1
			if other and not H.is_camp_cleared(other, now) and H.can_clear_ancient_safely(me, p_own.c1, now) and H.can_clear_ancient_safely(me, p_own.c2, now) then
				return false
			end
		end
		local sec = H.dota_time(now) % 60
		local waited_ok = (f.waited_respawn_at and (now - f.waited_respawn_at) <= 2.5 and (sec >= 46.0 or sec <= 1.8))
		if (tgt.pre_respawn or waited_ok) and (sec >= 46.0 or sec <= 1.8) then return true end
		if H.is_camp_cleared(c, now) then return false end
		return true
	elseif tgt.kind == "pair" then
		local c1, c2 = tgt.pair.c1, tgt.pair.c2
		if f.camp_disabled[c1.id] or f.camp_disabled[c2.id] then return false end
		if f.fsm ~= "FARM" and H.eval_risk_at(tgt.stand_pos, now) > (max_r_c + 15) then return false end
		if f.fsm ~= "FARM" and not NPC.HasModifier(me, "modifier_teleporting") and not tgt.use_tp and tgt.stand_pos then
			local mp_vp = Entity.GetAbsOrigin(me)
			if mp_vp and H.dist2d(mp_vp, tgt.stand_pos) >= 600 then
				local mid_vp = Vector((mp_vp.x + tgt.stand_pos.x) * 0.5, (mp_vp.y + tgt.stand_pos.y) * 0.5, mp_vp.z)
				if H.eval_risk_at(mid_vp, now) * 0.90 > max_r_c then return false end
			end
		end
		local sec = H.dota_time(now) % 60
		local waited_ok = (f.waited_respawn_at and (now - f.waited_respawn_at) <= 2.5 and (sec >= 46.0 or sec <= 1.8))
		if (tgt.pre_respawn or waited_ok) and (sec >= 46.0 or sec <= 1.8) then return true end
		local cl1 = H.is_camp_cleared(c1, now)
		local cl2 = H.is_camp_cleared(c2, now)
		return not (cl1 and cl2)
	elseif tgt.kind == "wisdom" then
		if not (ui.grab_wisdom and ui.grab_wisdom:Get()) then return false end
		if (f.wisdom_claimed[tgt.id] or 0) >= (tgt.wis_bkt or 1) then return false end
		if H.eval_risk_at(tgt.pos, now) > 42 then return false end
		return true
	elseif tgt.kind == "lane" then
		if f.lane_disabled[tgt.lane] or now < (f.lane_suppress[tgt.lane] or 0) then return false end
		if tgt.stand_pos and H.eval_risk_at(tgt.stand_pos, now) > max_r_l then return false end
		if tgt.pos and not H.is_lane_wave_safe(me, tgt.pos, tgt.stand_pos, H.update_towers(me, now), now) then
			return false
		end
		local me_pos = Entity.GetAbsOrigin(me)
		if f.fsm ~= "FARM" and not NPC.HasModifier(me, "modifier_teleporting") and not tgt.use_tp and tgt.stand_pos and me_pos and H.dist2d(me_pos, tgt.stand_pos) >= 600 then
			local mid_vl = Vector((me_pos.x + tgt.stand_pos.x) * 0.5, (me_pos.y + tgt.stand_pos.y) * 0.5, me_pos.z)
			if H.eval_risk_at(mid_vl, now) * 0.90 > max_r_l then return false end
		end
		local waves = H.collect_lane_waves(me, now)
		for i = 1, #waves do
			if waves[i].lane == tgt.lane then
				local d_ws = tgt.stand_pos and H.dist2d(tgt.stand_pos, waves[i].pos) or 9999
				if d_ws > 1350 then
					return false
				end
				tgt.pos = waves[i].pos
				local d_me_st = H.dist2d(me_pos, tgt.stand_pos)
				if d_me_st <= 880 or f.fsm == "FARM" then
					f.lane_stand_locked = true
				end
				if (not f.lane_stand_locked) and d_ws > 850 and d_me_st > 880 and (now - (f.target_set_at or 0)) >= 1.5 then
					local fpos_l = H.get_fountains(me)
					local ns = H.find_stealth_lane_stand(me, tgt.pos, fpos_l, max_r_l, now, waves[i].creeps, tgt.stand_pos)
					if ns then
						tgt.stand_pos = ns
						f.lane_stand_locked = true
					end
				end
				return tgt.stand_pos ~= nil
			end
		end
		if tgt.pre_wave_tp and (tgt.pre_wave_until or 0) > now then
			return true
		end
		if f.fsm == "FARM" and (f.prewave_until or 0) > now then
			return true
		end
		if tgt.pos and H.dist2d(me_pos, tgt.pos) <= 1250 then
			local ec_v = NPCs.InRadius(tgt.pos, 950, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY, false, true) or {}
			local live_n, live_hp = 0, 0
			for ei = 1, #ec_v do
				local eu = ec_v[ei]
				if eu and Entity.IsAlive(eu) and not Entity.IsDormant(eu) and NPC.IsLaneCreep(eu) and not H.is_siege_creep(eu) then
					live_n = live_n + 1
					live_hp = live_hp + (Entity.GetHealth(eu) or 0)
				end
			end
			if live_n >= 2 and live_hp >= 320 then
				return true
			end
			if f.fsm ~= "FARM" and live_n == 0 then
				return false
			end
		end
		return (f.fsm == "FARM") and (H.dist2d(me_pos, tgt.stand_pos) <= 950)
	elseif tgt.kind == "stack" then
		local hp_pct = (Entity.GetHealth(me) or 0) / math.max(1, Entity.GetMaxHealth(me) or 1) * 100
		if hp_pct < 30 then return false end
		if not tgt.pair and f.cleared[tgt.camp.id] and now < f.cleared[tgt.camp.id] then return false end
		local sec = H.dota_time(now) % 60
		if f.stack_phase == "AGGRO" or f.stack_phase == "PULL" then
			return (sec >= 41.5) or (sec <= 4.8)
		end
		return (sec >= 41.5) and (sec <= 53.8)
	end
	return false
end

function H.try_safe_tp_reposition(me, now)
	if not (ui.blink_before_tp and ui.blink_before_tp:Get()) then return false end
	if not me or H.in_fountain(me) then return false end
	local f = state.farm
	if (now - (f.tp_pre_reposition_at or -999)) < 3.8 then return false end
	local me_pos = Entity.GetAbsOrigin(me)
	local fpos = H.get_fountains(me)
	if not me_pos or not fpos then return false end

	local my_team = Entity.GetTeamNum(me)
	local sign = (my_team == Enum.TeamNum.TEAM_RADIANT) and 1 or -1
	local diag = (me_pos.x + me_pos.y) * sign
	local on_enemy_half = (diag > 850)
	local vis_en = NPC.IsVisibleToEnemies(me)
	local near_ec = false
	local ec_list = NPCs.InRadius(me_pos, 720, my_team, Enum.TeamType.TEAM_ENEMY, false, true) or {}
	for i = 1, #ec_list do
		local u = ec_list[i]
		if u and Entity.IsAlive(u) and not Entity.IsDormant(u) and (NPC.IsLaneCreep(u) or Entity.IsHero(u)) then
			near_ec = true
			break
		end
	end
	local near_etw = false
	local towers = H.update_towers(me, now)
	for i = 1, #towers do
		if not towers[i].is_ally and towers[i].pos and diag > 250 and H.dist2d(me_pos, towers[i].pos) < 1350 then
			near_etw = true
			break
		end
	end
	local under_hot_ward = false
	if ui.ward_detect and ui.ward_detect:Get() and state.threat.suspected_wards then
		for i = 1, #state.threat.suspected_wards do
			local wd = state.threat.suspected_wards[i]
			if now <= wd.expires and H.dist2d(me_pos, wd.pos) < 1500 and H.count_ward_threat_enemies(wd.pos, now) >= 2 then
				under_hot_ward = true
				break
			end
		end
	end
	local exposed_lane = near_ec and (diag > 250)
	local deep_unsafe = on_enemy_half or near_etw or exposed_lane or under_hot_ward
	if not deep_unsafe then return false end

	local front_now, tot_now = H.count_tree_los_block(me_pos, Vector(me_pos.x - (fpos.x - me_pos.x), me_pos.y - (fpos.y - me_pos.y), me_pos.z))
	if not vis_en and front_now >= 2 and tot_now >= 3 and not near_etw and not under_hot_ward then
		return false
	end

	local blink = H.find_blink(me)
	if blink and H.can_cast(blink, me) then
		local fx, fy = H.norm2d(fpos.x - me_pos.x, fpos.y - me_pos.y)
		local angs = { 0, 0.42, -0.42, 0.85, -0.85, 1.30, -1.30 }
		local dists = { 1080, 900, 740 }
		local best_p = nil
		local best_sc = -999999
		for di = 1, #dists do
			local r = dists[di]
			for ai = 1, #angs do
				local a = angs[ai]
				local ca, sa = math.cos(a), math.sin(a)
				local vx = fx * ca - fy * sa
				local vy = fx * sa + fy * ca
				local cand = H.vec_ground(me_pos.x + vx * r, me_pos.y + vy * r, me_pos.z)
				if H.is_traversable_clean(cand) and not H.is_inside_any_camp_box(cand, 35) then
					local rk = H.eval_risk_at(cand, now)
					if rk < 65 then
						local ft, tt = H.count_tree_los_block(cand, me_pos)
						local sc = ft * 220 + math.min(tt, 5) * 45 - rk * 2.5 - math.abs(a) * 35
						if sc > best_sc then
							best_sc = sc
							best_p = cand
						end
					end
				end
			end
		end
		if best_p and H.cast_pos(me, blink, best_p, true, "tnk_farm") then
			f.tp_pre_reposition_at = now
			f.cast_lock_until = now + 0.16
			f.next_order_at = now + 0.20
			f.farm_last_action_at = now
			f.target_badge = "BLINK->TP"
			return true
		end
	end

	local real_turret_danger = ((state.threat.total_alive or 0) > 0) and (near_etw or under_hot_ward or on_enemy_half or (state.threat.map_state ~= "FREE" and exposed_lane))
	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	local keen = NPC.GetAbility(me, "tinker_keen_teleport")
	local t_cost = turrets and (Ability.GetManaCost(turrets) or 100) or 100
	local k_cost = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0
	if real_turret_danger and turrets and H.can_cast(turrets, me) and now >= (f.mobility_lock_until or 0) and (NPC.GetMana(me) or 0) >= (t_cost + k_cost) then
		local jd_tp = H.get_turret_jump_dist(me)
		local land_400 = me_pos:Extend2D(fpos, jd_tp)
		if H.is_traversable_clean(land_400) and H.is_line_traversable(me_pos, land_400) and not H.is_inside_any_camp_box(land_400, 35) and H.eval_risk_at(land_400, now) < 70 then
			local dx_t, dy_t = H.norm2d(fpos.x - me_pos.x, fpos.y - me_pos.y)
			local cast_pt = H.vec_ground(me_pos.x - dx_t * 105, me_pos.y - dy_t * 105, me_pos.z)
			if H.cast_pos(me, turrets, cast_pt, true, "tnk_farm") then
				f.tp_pre_reposition_at = now
				f.mobility_lock_until = now + 1.15
				f.cast_lock_until = now + 0.54
				f.next_order_at = now + 0.58
				f.farm_last_action_at = now
				f.target_badge = "JUMP->TP"
				return true
			end
		end
	end

	return false
end

function H.try_neutral_emergency_escape(me, me_pos, now, force_escape)
	if not me or not me_pos or H.in_fountain(me) then return false end
	local f = state.farm
	local hp = Entity.GetHealth(me) or 0
	local max_hp = math.max(1, Entity.GetMaxHealth(me) or 1)
	local hp_frac = hp / max_hp
	local near = NPCs.InRadius(me_pos, 560, Enum.TeamNum.TEAM_NEUTRAL, Enum.TeamType.TEAM_BOTH, false, true) or {}
	local n_cnt, anc_cnt = 0, 0
	local n_pos = {}
	for i = 1, #near do
		local u = near[i]
		if u and Entity.IsAlive(u) and NPC.IsNeutral(u) and not H.is_neutral_hazard_egg(u) then
			local up = Entity.GetAbsOrigin(u)
			if up then
				local d = H.dist2d(me_pos, up)
				if d <= 520 then
					n_cnt = n_cnt + 1
					n_pos[#n_pos + 1] = up
					if (Entity.GetMaxHealth(u) or 0) >= 1200 or (NPC.IsAncient and NPC.IsAncient(u)) then
						anc_cnt = anc_cnt + 1
					end
				end
			end
		end
	end
	if n_cnt == 0 then return false end
	local urgent = force_escape or (hp_frac < 0.46) or (hp < 430) or (hp_frac < 0.60 and (anc_cnt >= 2 or n_cnt >= 4))
	if not urgent then return false end

	local fpos = H.get_fountains(me)
	local fx, fy = H.norm2d((fpos and fpos.x or me_pos.x) - me_pos.x, (fpos and fpos.y or me_pos.y) - me_pos.y)
	if not fpos then
		fx, fy = H.norm2d(me_pos.x - n_pos[1].x, me_pos.y - n_pos[1].y)
	end
	local sec = H.dota_time(now) % 60
	local guard_b = (sec >= 51.0 or sec <= 0.8)

	local blink = H.find_blink(me)
	if blink and H.can_cast(blink, me) then
		local try_r = { 980, 760, 560 }
		local try_a = { 0, 0.35, -0.35, 0.70, -0.70, 1.05, -1.05, 1.45, -1.45, 2.0, -2.0, 2.6, -2.6, 3.14 }
		local best_b = nil
		local best_sc = -999999
		for ri = 1, #try_r do
			local r = try_r[ri]
			for ai = 1, #try_a do
				local a = try_a[ai]
				local ca, sa = math.cos(a), math.sin(a)
				local cand = H.vec_ground(me_pos.x + (fx * ca - fy * sa) * r, me_pos.y + (fx * sa + fy * ca) * r, me_pos.z)
				if H.is_traversable_clean(cand) and (not guard_b or not H.is_inside_any_camp_box(cand, 45)) and H.eval_risk_at(cand, now) < 75 then
					local min_d = 99999
					for ni = 1, #n_pos do
						local nd = H.dist2d(cand, n_pos[ni])
						if nd < min_d then min_d = nd end
					end
					if min_d >= 520 then
						local sc = min_d * 2.2 - math.abs(a) * 65
						if sc > best_sc then
							best_sc = sc
							best_b = cand
						end
					end
				end
			end
		end
		if best_b and H.cast_pos(me, blink, best_b, true, "tnk_farm") then
			f.kite_until = now + 0.30
			f.kite_pos = best_b
			f.mobility_lock_until = now + 0.55
			f.cast_lock_until = now + 0.14
			f.next_order_at = now + 0.18
			f.farm_last_action_at = now
			if hp_frac < 0.48 then
				f.retreating_home = true
				H.set_farm_target(nil, now)
			end
			f.target_badge = "SAFE BLINK"
			return true
		end
	end

	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	if (hp_frac < 0.48 or hp < 450) and turrets and H.can_cast(turrets, me) and now >= (f.mobility_lock_until or 0) then
		local jd_em = H.get_turret_jump_dist(me)
		local t_angs = { 0, 0.35, -0.35, 0.70, -0.70, 1.15, -1.15, 1.60, -1.60 }
		for ai = 1, #t_angs do
			local a = t_angs[ai]
			local ca, sa = math.cos(a), math.sin(a)
			local vx = fx * ca - fy * sa
			local vy = fx * sa + fy * ca
			local land = H.vec_ground(me_pos.x + vx * jd_em, me_pos.y + vy * jd_em, me_pos.z)
			if H.is_traversable_clean(land) and H.is_line_traversable(me_pos, land) and (not guard_b or not H.is_inside_any_camp_box(land, 35)) and H.eval_risk_at(land, now) < 75 then
				local cast_pt = H.vec_ground(me_pos.x - vx * 105, me_pos.y - vy * 105, me_pos.z)
				if H.cast_pos(me, turrets, cast_pt, true, "tnk_farm") then
					f.mobility_lock_until = now + 1.15
					f.cast_lock_until = now + 0.54
					f.next_order_at = now + 0.58
					f.farm_last_action_at = now
					if hp_frac < 0.48 then
						f.retreating_home = true
						H.set_farm_target(nil, now)
					end
					f.target_badge = "SAFE JUMP"
					return true
				end
			end
		end
	end

	if hp_frac < 0.46 and fpos then
		if H.try_neutral_mobility(me, me_pos, fpos, H.dist2d(me_pos, fpos), now) then
			f.retreating_home = true
			H.set_farm_target(nil, now)
			return true
		end
	end
	return false
end

function H.step_safe_for_tp(me, now)
	local f = state.farm
	if H.try_safe_tp_reposition(me, now) then return true end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end
	if now < (f.kite_until or 0) and f.kite_pos then
		if H.dist2d(me_pos, f.kite_pos) > 85 then
			H.move_to_smart(me, f.kite_pos, now)
			f.farm_last_action_at = now
			return true
		end
		f.kite_until = 0
		f.kite_pos = nil
	end

	local hp_frac = (Entity.GetHealth(me) or 0) / math.max(1, Entity.GetMaxHealth(me) or 1)
	local near = NPCs.InRadius(me_pos, 820, Enum.TeamNum.TEAM_NEUTRAL, Enum.TeamType.TEAM_BOTH, false, true) or {}
	local neutrals = {}
	local closest = nil
	local cd = 99999
	local threat_hit = false
	local egg_urgent = false
	local eggs_tp = H.get_nearby_egg_hazards(me_pos, now, 420)
	for ei = 1, #eggs_tp do
		local ep = eggs_tp[ei]
		local ed = H.dist2d(me_pos, ep)
		neutrals[#neutrals + 1] = { pos = ep, is_egg = true }
		if ed <= 255 then
			threat_hit = true
			egg_urgent = true
			if ed < cd then cd = ed end
		end
	end
	for i = 1, #near do
		local u = near[i]
		if u and Entity.IsAlive(u) and NPC.IsNeutral(u) and not H.is_neutral_hazard_egg(u) then
			local upos = Entity.GetAbsOrigin(u)
			if upos then
				local d = H.dist2d(me_pos, upos)
				local uname = NPC.GetUnitName(u)
				local is_mud = (uname == "npc_dota_neutral_mud_golem" or uname == "npc_dota_neutral_mud_golem_split")
				local is_gull = (uname and uname:find("radigull", 1, true) ~= nil) or false
				neutrals[#neutrals + 1] = { pos = upos, is_mud = is_mud, is_radigull = is_gull }
				if d < cd then
					cd = d
					closest = u
				end
				if is_mud and d <= 760 then
					threat_hit = true
				elseif is_gull and d <= 360 then
					threat_hit = true
				elseif d <= 290 and uname == "npc_dota_neutral_centaur_khan" then
					threat_hit = true
				elseif d <= 540 and uname == "npc_dota_neutral_dark_troll_warlord" then
					threat_hit = true
				elseif d <= 480 and uname and uname:find("prowler", 1, true) then
					threat_hit = true
				elseif hp_frac < 0.55 and d <= 380 and uname and (uname:find("granite_golem", 1, true) or uname:find("black_dragon", 1, true) or uname:find("thunder_lizard", 1, true) or uname:find("frostbitten", 1, true) or uname:find("ice_shaman", 1, true)) then
					threat_hit = true
				end
			end
		end
	end
	local dt_tp = H.dota_time(now)
	local sec_tp = dt_tp % 60
	local in_box_near_min = (dt_tp >= 60 and (sec_tp >= 51.0 or sec_tp <= 0.6) and H.is_inside_any_camp_box(me_pos, 25))
	if not closest and not egg_urgent and not in_box_near_min then
		f.tp_kite_since = 0
		return false
	end
	local lethal_melee = (hp_frac < 0.30 and cd < 260)
	if not in_box_near_min and not threat_hit and not lethal_melee then
		f.tp_kite_since = 0
		return false
	end
	if not threat_hit and not in_box_near_min and (f.tp_kite_since or 0) > 0 and (now - f.tp_kite_since) >= 1.25 then
		return false
	end

	local fpos = H.get_fountains(me)
	local blink_tp = H.find_blink(me)
	local blink_tp_ready = blink_tp and H.can_cast(blink_tp, me) or false
	if (hp_frac < 0.48 or (threat_hit and blink_tp_ready)) and fpos then
		if H.try_neutral_emergency_escape(me, me_pos, now, (threat_hit and blink_tp_ready) or hp_frac < 0.48) then
			return true
		end
	end
	if (f.tp_kite_since or 0) <= 0 then
		f.tp_kite_since = now
	elseif not egg_urgent and (now - f.tp_kite_since) >= 1.85 then
		return false
	end
	local cp = closest and Entity.GetAbsOrigin(closest) or (eggs_tp[1] or nil)
	local fx, fy = H.norm2d((fpos and fpos.x or me_pos.x) - me_pos.x, (fpos and fpos.y or me_pos.y) - me_pos.y)
	if not fpos and cp then
		fx, fy = H.norm2d(me_pos.x - cp.x, me_pos.y - cp.y)
	end
	local dists = egg_urgent and { 320, 260, 440 } or (threat_hit and { 440, 320 } or { 340, 240 })
	local angles = { 0, 0.45, -0.45, 0.9, -0.9, 1.35, -1.35, 2.0, -2.0 }
	local best_safe = nil
	local fallback_cand = nil
	local fallback_min_d = -1
	for di = 1, #dists do
		if best_safe then break end
		local dist = dists[di]
		for ai = 1, #angles do
			local a = angles[ai]
			local ca, sa = math.cos(a), math.sin(a)
			local vx = fx * ca - fy * sa
			local vy = fx * sa + fy * ca
			local cand = H.vec_ground(me_pos.x + vx * dist, me_pos.y + vy * dist, me_pos.z)
			if H.is_traversable_clean(cand) and not H.is_inside_any_camp_box(cand, 55) then
				local ok_all = true
				local min_nd = 99999
				for ni = 1, #neutrals do
					local nd = H.dist2d(cand, neutrals[ni].pos)
					if nd < min_nd then min_nd = nd end
					local req_d = neutrals[ni].is_mud and 770 or (neutrals[ni].is_radigull and 460 or (neutrals[ni].is_egg and 265 or 320))
					if nd < req_d then
						ok_all = false
					end
				end
				if ok_all then
					best_safe = cand
					break
				end
				if min_nd > fallback_min_d then
					fallback_min_d = min_nd
					fallback_cand = cand
				end
			end
		end
	end

	local dest = best_safe or fallback_cand or fpos
	if dest then
		f.kite_until = now + 0.85
		f.kite_pos = dest
		H.move_to_smart(me, dest, now)
		f.next_order_at = now + 0.24
		f.farm_last_action_at = now
		return true
	end
	return false
end

function H.tick_fountain(me, now)
	local f = state.farm
	f.fsm = "FOUNTAIN"
	f.status_text = L("tnk_pill_fountain")
	f.target_badge = ""
	if H.is_channeling(me, now) or now < (f.next_order_at or 0) then return end

	local keen = NPC.GetAbility(me, "tinker_keen_teleport")
	local rearm = NPC.GetAbility(me, "tinker_rearm")
	if keen and Ability.GetLevel(keen) >= 1 and not Ability.IsReady(keen) and rearm and H.can_cast(rearm, me) then
		if H.start_rearm_cast(me, rearm, now, "tnk_farm") then
			f.cast_lock_until = now + 0.35
			f.next_order_at = now + 0.45
			return
		end
	end

	if H.fountain_ready_to_leave(me, 3.0) then
		local nxt = H.pick_best_target(me, now)
		if nxt then
			H.set_farm_target(nxt, now)
			local dest, _, akey, _, aent = H.select_keen_anchor(me, nxt.stand_pos, now, true)
			if dest and keen and H.can_cast(keen, me) then
				if H.cast_keen_smart(me, keen, dest, akey, aent, now) then
					f.keen_try = { key = akey, at = now }
					f.fsm = "TRAVEL"
					f.tp_started_at = now
					f.cast_lock_until = now + 0.35
					f.next_order_at = now + 0.5
					return
				end
			end
			f.fsm = "TRAVEL"
		end
	end
end

function H.is_in_cast_zone(me_pos, tgt, d_stand, arrive_tol, me, now)
	if (tgt.kind == "pair" or tgt.kind == "camp") and d_stand > 80 and H.is_inside_any_camp_box(me_pos, 25) then
		return false
	end
	if d_stand <= arrive_tol then
		return true
	end
	if tgt.kind == "lane" and tgt.pos and me and now then
		local dw = H.dist2d(me_pos, tgt.pos)
		if dw <= 880 then
			local caut = ui.caution_level and ui.caution_level:Get() or 1
			local max_r = (caut == 0) and 105 or ((caut == 2) and 40 or 70)
			if H.eval_risk_at(me_pos, now) <= max_r then
				return true
			end
		end
	end
	return false
end

function H.try_turret_travel_jump(me, me_pos, tgt, d_stand, avail_m, now)
	if not (ui.blink_travel and ui.blink_travel:Get()) or d_stand < 780 then
		return false
	end
	if now < (state.farm.mobility_lock_until or 0) then
		return false
	end
	local blk_t = H.find_blink(me)
	if blk_t and (Ability.IsReady(blk_t) or (Ability.GetCooldown(blk_t) or 99) <= 2.5) then
		return false
	end
	local my_sign_t = (Entity.GetTeamNum(me) == Enum.TeamNum.TEAM_RADIANT) and 1 or -1
	local own_safe_j = (tgt and tgt.kind ~= "lane") and ((me_pos.x + me_pos.y) * my_sign_t < 200) and (H.eval_risk_at(me_pos, now) < 20)
	if ui.blink_hold_dark and ui.blink_hold_dark:Get() and state.threat.map_state == "DARK" and not own_safe_j then
		return false
	end
	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	if not turrets or not H.can_cast(turrets, me) then
		return false
	end
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	local keen = NPC.GetAbility(me, "tinker_keen_teleport")
	local t_cost = Ability.GetManaCost(turrets) or 100
	local m_cost = march and (Ability.GetManaCost(march) or 120) or 120
	local k_cost = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0
	if avail_m < (t_cost + m_cost + k_cost) then
		return false
	end
	local jump_d = H.get_turret_jump_dist(me)
	local land_400 = me_pos:Extend2D(tgt.stand_pos, jump_d)
	if tgt and tgt.kind == "lane" then
		if ((land_400.x + land_400.y) * my_sign_t) > 250 or not H.is_tp_dest_safe(me, land_400, now, false) then
			return false
		end
		local blink = H.find_blink(me)
		local has_ready_blink = blink and Ability.IsReady(blink) or false
		if not blink or not has_ready_blink then
			if state.threat.map_state ~= "FREE" then
				return false
			end
			local min_d = (tgt.lane == 2) and 1150 or 950
			if d_stand < min_d then
				return false
			end
			if H.eval_risk_at(me_pos, now) >= 15 or H.eval_risk_at(land_400, now) >= 15 then
				return false
			end
			for _, rec in pairs(state.threat.enemies) do
				if rec.alive and rec.has_pos and rec.pos and (rec.visible or (now - (rec.last_seen or -999)) <= 20) then
					if H.dist2d(me_pos, rec.pos) < 2200 or H.dist2d(land_400, rec.pos) < 2200 then
						return false
					end
				end
			end
		end
	end
	local sec = H.dota_time(now) % 60
	local box_block = (sec >= 53.0 or sec <= 0.6) and H.is_inside_any_camp_box(land_400, 35)
	if not H.is_traversable_clean(land_400) or not H.is_line_traversable(me_pos, land_400) or H.eval_risk_at(land_400, now) >= 75 or box_block then
		return false
	end
	local cur_pd = H.path_dist(me_pos, tgt.stand_pos)
	local new_pd = H.path_dist(land_400, tgt.stand_pos)
	if new_pd > (cur_pd - 260) then
		return false
	end
	local dx, dy = H.norm2d(tgt.stand_pos.x - me_pos.x, tgt.stand_pos.y - me_pos.y)
	local cast_pt = H.vec_ground(me_pos.x - dx * 105, me_pos.y - dy * 105, me_pos.z)
	if H.cast_pos(me, turrets, cast_pt, true, "tnk_farm") then
		state.farm.mobility_lock_until = now + 1.15
		state.farm.cast_lock_until = now + 0.54
		state.farm.next_order_at = now + 0.58
		state.farm.farm_last_action_at = now
		return true
	end
	return false
end

function H.detect_ally_mirror_wave(me, lane, ref_pos, now)
	if not me or not lane or not ref_pos then return nil, 999, nil end
	local my_team = Entity.GetTeamNum(me)
	local enemy_is_dire = (my_team == Enum.TeamNum.TEAM_RADIANT)
	local ally_cr = NPCs.InRadius(ref_pos, 2800, my_team, Enum.TeamType.TEAM_FRIEND, false, true) or {}
	local best_eta = 999
	local best_ep = nil
	local best_clash = nil
	for i = 1, #ally_cr do
		local au = ally_cr[i]
		if au and Entity.IsAlive(au) and not Entity.IsDormant(au) and NPC.IsLaneCreep(au) and not H.is_siege_creep(au) then
			local ap = Entity.GetAbsOrigin(au)
			if ap then
				local aln = 2
				if (ap.y - ap.x) > 2800 then aln = 1
				elseif (ap.x - ap.y) > 2800 then aln = 3 end
				if aln == lane then
					local arc_en_ally, _, _, total_len = H.lane_arc_from_enemy_spawn(me, lane, ap)
					if arc_en_ally and total_len and total_len > 2000 then
						local arc_ally = math.max(0, total_len - arc_en_ally)
						if arc_ally >= 1400 and arc_ally <= (total_len * 0.51) then
							local d_between = math.max(0, total_len - arc_ally * 2)
							local eta = math.max(0.8, (d_between - 620) / 650.0)
							if eta <= 7.5 and eta < best_eta then
								local ep = H.lane_point_at_arc(lane, arc_ally, enemy_is_dire)
								local clash = H.lane_point_at_arc(lane, total_len * 0.5, enemy_is_dire)
								local fpos_m = H.get_fountains(me)
								if ep and clash and (not fpos_m or H.dist2d(clash, fpos_m) >= 3200) then
									local dead_confirmed = false
									if FogOfWar.IsPointVisible(ep) then
										local e_near = NPCs.InRadius(ep, 750, my_team, Enum.TeamType.TEAM_ENEMY, false, true) or {}
										local has_el = false
										for ei = 1, #e_near do
											local eu = e_near[ei]
											if eu and Entity.IsAlive(eu) and not Entity.IsDormant(eu) and NPC.IsLaneCreep(eu) then
												has_el = true
												break
											end
										end
										if not has_el then dead_confirmed = true end
									end
									if not dead_confirmed then
										best_eta = eta
										best_ep = ep
										best_clash = clash
									end
								end
							end
						end
					end
				end
			end
		end
	end
	return best_ep, best_eta, best_clash
end

function H.check_incoming_lane_wave(me, tgt, me_pos, now)
	local f = state.farm
	if not (ui.precast_wave and ui.precast_wave:Get()) or not tgt or tgt.kind ~= "lane" or f.prewave_done or H.in_fountain(me) or not H.has_any_lane_creeps(now) then
		return false
	end
	if not tgt.pos or not me_pos then
		return false
	end
	if H.eval_risk_at(me_pos, now) >= 58 then
		return false
	end
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	if not march or Ability.GetLevel(march) < 1 then
		return false
	end
	local fpos = H.get_fountains(me)
	local d_me_f = fpos and H.dist2d_xy(me_pos.x, me_pos.y, fpos.x, fpos.y) or 99999
	local arc_en_chk, _, _, _, lane_perp_d = H.lane_arc_from_enemy_spawn(me, tgt.lane, tgt.pos)
	if not arc_en_chk or (lane_perp_d and lane_perp_d > 980) then
		return false
	end
	if d_me_f < 2850 then
		local base_cr = NPCs.InRadius(me_pos, 2200, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY, false, true) or {}
		local base_under_attack = false
		for bi = 1, #base_cr do
			local bu = base_cr[bi]
			if bu and Entity.IsAlive(bu) and not Entity.IsDormant(bu) and NPC.IsLaneCreep(bu) then
				base_under_attack = true
				break
			end
		end
		if not base_under_attack then
			return false
		end
	end
	local tower_blocks_pred = false
	if fpos and tgt.lane and tgt.pos then
		local d_tp_f = H.dist2d_xy(tgt.pos.x, tgt.pos.y, fpos.x, fpos.y)
		local towers = H.update_towers(me, now)
		for ti = 1, #towers do
			local tw = towers[ti]
			if tw and tw.is_ally and tw.pos then
				local _, _, _, _, tw_perp = H.lane_arc_from_enemy_spawn(me, tgt.lane, tw.pos)
				if tw_perp and tw_perp <= 1050 and H.dist2d_xy(tw.pos.x, tw.pos.y, fpos.x, fpos.y) > (d_tp_f + 450) then
					tower_blocks_pred = true
					break
				end
			end
		end
		if tower_blocks_pred then
			local vis_c = NPCs.InRadius(tgt.pos, 1500, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY, false, true) or {}
			for ci = 1, #vis_c do
				local cu = vis_c[ci]
				if cu and Entity.IsAlive(cu) and not Entity.IsDormant(cu) and NPC.IsLaneCreep(cu) then
					tower_blocks_pred = false
					break
				end
			end
		end
	end
	local max_w = (ui.precast_max_wait and ui.precast_max_wait:Get()) or 8.0
	local m_cost = Ability.GetManaCost(march) or 120
	local rearm_c = NPC.GetAbility(me, "tinker_rearm")
	local r_cost = (rearm_c and Ability.GetLevel(rearm_c) >= 1) and (Ability.GetManaCost(rearm_c) or 100) or 100
	local req_pw = (Ability.IsReady(march) and m_cost or (m_cost + r_cost)) + H.mana_reserve_for_home(me)
	local avail_m = H.get_avail_mana(me, 3.0)
	if avail_m < req_pw then
		return false
	end
	local dt_min_pw = H.dota_time(now)
	local sec_min_pw = dt_min_pw % 60
	if dt_min_pw >= 60 and sec_min_pw >= 47.0 and sec_min_pw < 59.0 then
		local mp_pw = (NPC.GetMana(me) or 0) / math.max(1, NPC.GetMaxMana(me) or 1) * 100
		local two_w_home = (Ability.IsReady(march) and (m_cost * 2 + r_cost) or (m_cost * 2 + r_cost * 2)) + H.mana_reserve_for_home(me)
		if mp_pw < 58 or avail_m < two_w_home then
			max_w = math.min(max_w, 2.5)
		elseif sec_min_pw >= 48.0 and sec_min_pw < 58.0 then
			max_w = math.min(max_w, 3.8)
		end
	end
	local scan_r = math.max(2850, math.floor(max_w * 360) + 400)
	local max_d_t = math.max(2750, math.floor(max_w * 350) + 300)
	local d_t_f = fpos and H.dist2d_xy(tgt.pos.x, tgt.pos.y, fpos.x, fpos.y) or 99999
	local best_eta = 999
	local best_pos = nil
	local near_all = NPCs.InRadius(tgt.pos, scan_r, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY, false, true) or {}
	for i = 1, #near_all do
		local u = near_all[i]
		if u and Entity.IsAlive(u) and not Entity.IsDormant(u) and NPC.IsLaneCreep(u) and not H.is_siege_creep(u) then
			local ux, uy, uz = H.get_xyz(u)
			if ux then
				local d_t = H.dist2d_xy(ux, uy, tgt.pos.x, tgt.pos.y)
				if d_t >= 450 and d_t <= max_d_t then
					local d_u_f = H.dist2d_xy(ux, uy, fpos.x, fpos.y)
					if d_u_f > d_t_f + 180 then
						local eta = math.max(0.1, (d_t - 340) / 325.0)
						if eta < best_eta then
							best_eta = eta
							best_pos = Vector(ux, uy, uz)
						end
					end
				end
			end
		end
	end
	local dt_pw = H.dota_time(now)
	local pw_done_bkt = (f.prewave_cast_bucket and f.prewave_cast_bucket[tgt.lane]) or -1
	local lgm = _G and _G["LaneGroupsManager"]
	if type(lgm) == "table" then
		local lg_lists = { lgm.visible_enemy, lgm.invisible_enemy, lgm.hidden_enemy, lgm.predicted_enemy }
		local lg_max_li = tower_blocks_pred and 1 or #lg_lists
		for li = 1, lg_max_li do
			local lst = lg_lists[li]
			if type(lst) == "table" then
				for gi = 1, #lst do
					local grp = lst[gi]
					if grp and grp.lane == tgt.lane and grp.position_ then
						local gp = grp.position_
						local gp_v = Vector(gp.x, gp.y, gp.z or tgt.pos.z)
						local stale_g = false
						if li >= 2 and FogOfWar.IsPointVisible(gp_v) then
							local chk_e = NPCs.InRadius(gp_v, 700, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY, false, true) or {}
							local has_ec = false
							for ci = 1, #chk_e do
								if chk_e[ci] and Entity.IsAlive(chk_e[ci]) and NPC.IsLaneCreep(chk_e[ci]) then
									has_ec = true
									break
								end
							end
							if not has_ec then stale_g = true end
						end
						if not stale_g and pw_done_bkt >= 0 then
							local gbkt = H.lane_wave_bucket(me, tgt.lane, gp_v, dt_pw)
							if gbkt >= 0 and gbkt <= pw_done_bkt then stale_g = true end
						end
						if not stale_g then
							local d_t = H.dist2d_xy(gp.x, gp.y, tgt.pos.x, tgt.pos.y)
							local min_dt = (li == 1) and 680 or 450
							local min_df = (li == 1) and 260 or 180
							if d_t >= min_dt and d_t <= max_d_t then
								local d_u_f = H.dist2d_xy(gp.x, gp.y, fpos.x, fpos.y)
								if d_u_f > d_t_f + min_df then
									local eta = math.max(0.2, (d_t - 420) / 325.0)
									if eta >= 0.15 and eta < best_eta then
										best_eta = eta
										best_pos = gp_v
									end
								end
							end
						end
					end
				end
			end
		end
	end
	if not tower_blocks_pred and dt_pw >= 20 and tgt.lane and tgt.pos then
		local p_ws = H.get_predicted_enemy_waves(me, now)
		for pi = 1, #p_ws do
			local pw = p_ws[pi]
			if pw.lane == tgt.lane and pw.pos then
				local p_bkt = H.lane_wave_bucket(me, tgt.lane, pw.pos, dt_pw)
				if pw_done_bkt < 0 or p_bkt < 0 or p_bkt > pw_done_bkt then
					local d_t = H.dist2d_xy(pw.pos.x, pw.pos.y, tgt.pos.x, tgt.pos.y)
					local d_u_f = H.dist2d_xy(pw.pos.x, pw.pos.y, fpos.x, fpos.y)
					if d_t >= 360 and d_t <= max_d_t and d_u_f > (d_t_f + 220) then
						local vis_dead = false
						if FogOfWar.IsPointVisible(pw.pos) then
							local chk_p = NPCs.InRadius(pw.pos, 750, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY, false, true) or {}
							local has_p = false
							for ci = 1, #chk_p do
								if chk_p[ci] and Entity.IsAlive(chk_p[ci]) and NPC.IsLaneCreep(chk_p[ci]) then
									has_p = true
									break
								end
							end
							if not has_p then vis_dead = true end
						end
						if not vis_dead then
							local eta = math.max(0.2, (d_t - 420) / 325.0)
							if eta >= 0.15 and eta < best_eta then
								best_eta = eta
								best_pos = pw.pos
							end
						end
					end
				end
			end
		end
	end
	if best_pos and best_eta >= 0.15 and best_eta <= max_w then
		return true, best_eta, best_pos
	end
	if not tower_blocks_pred and tgt.lane and tgt.pos then
		local m_ep, m_eta = H.detect_ally_mirror_wave(me, tgt.lane, tgt.pos, now)
		if m_ep and m_eta >= 0.15 and m_eta <= max_w and H.eval_risk_at(me_pos, now) < 60 then
			local mbkt = H.lane_wave_bucket(me, tgt.lane, m_ep, dt_pw)
			if pw_done_bkt < 0 or mbkt < 0 or mbkt > pw_done_bkt then
				return true, m_eta, m_ep
			end
		end
	end
	if not tower_blocks_pred and not tgt.is_fake and d_t_f >= 2900 and ((f.casts_done or 0) >= 1 or tgt.pre_wave_tp == true) and dt_pw >= 30 and tgt.lane and tgt.pos then
		local arc_en, ux, uy = H.lane_arc_from_enemy_spawn(me, tgt.lane, tgt.pos)
		if arc_en then
			local eff_arc = math.max(0, arc_en - 520)
			local travel_30 = (eff_arc / 325.0) % 30
			local est_eta = (travel_30 - (dt_pw % 30)) % 30
			if est_eta >= 0.5 and est_eta <= math.min(6.0, max_w) then
				local ap = Vector(tgt.pos.x + ux * 540, tgt.pos.y + uy * 540, tgt.pos.z)
				local cbkt = H.lane_wave_bucket(me, tgt.lane, ap, dt_pw)
				if (pw_done_bkt < 0 or cbkt < 0 or cbkt > pw_done_bkt) and H.eval_risk_at(ap, now) < 60 then
					return true, est_eta, ap
				end
			end
		end
	end
	return false
end

function H.analyze_pair_creeps(me, tgt, me_pos, now)
	local f = state.farm
	local c1, c2 = tgt.pair.c1, tgt.pair.c2
	local v1 = FogOfWar.IsPointVisible(c1.pos)
	local v2 = FogOfWar.IsPointVisible(c2.pos)
	local both_visible = v1 and v2
	local unseen_pos = (not v1 and c1.pos) or (not v2 and c2.pos) or nil
	local l1 = H.get_camp_live_creeps(c1)
	local l2 = H.get_camp_live_creeps(c2)
	if me_pos then
		local seen_u = {}
		for i = 1, #l1 do seen_u[l1[i]] = true end
		for i = 1, #l2 do seen_u[l2[i]] = true end
		local near_me_n = NPCs.InRadius(me_pos, 720, Enum.TeamNum.TEAM_NEUTRAL, Enum.TeamType.TEAM_BOTH, false, true) or {}
		for i = 1, #near_me_n do
			local u = near_me_n[i]
			if u and not seen_u[u] and Entity.IsAlive(u) and not Entity.IsDormant(u) and NPC.IsNeutral(u) and not H.is_neutral_hazard_egg(u) then
				local up = Entity.GetAbsOrigin(u)
				if up then
					local d1_u = H.dist2d(c1.pos, up)
					local d2_u = H.dist2d(c2.pos, up)
					if math.min(d1_u, d2_u) <= 1350 then
						seen_u[u] = true
						if d1_u <= d2_u then
							l1[#l1 + 1] = u
						else
							l2[#l2 + 1] = u
						end
					end
				end
			end
		end
	end
	if #l1 > 0 then
		f.pair_seen_c1 = true
		if #l1 > (f.pair_seen_cnt1 or 0) then f.pair_seen_cnt1 = #l1 end
	end
	if #l2 > 0 then
		f.pair_seen_c2 = true
		if #l2 > (f.pair_seen_cnt2 or 0) then f.pair_seen_cnt2 = #l2 end
	end

	local live_creeps = {}
	for i = 1, #l1 do live_creeps[#live_creeps + 1] = l1[i] end
	for i = 1, #l2 do live_creeps[#live_creeps + 1] = l2[i] end

	local dt_ap = H.dota_time(now)
	local sec_ap = dt_ap % 60
	local c1_conf_empty = v1 and (#l1 == 0)
	local c2_conf_empty = v2 and (#l2 == 0)
	if not tgt.pre_respawn and (dt_ap < 60 or sec_ap >= 3.0) then
		if c1_conf_empty and not H.is_camp_cleared(c1, now) then
			H.mark_camp_cleared(c1.id, now, 0)
		end
		if c2_conf_empty and not H.is_camp_cleared(c2, now) then
			H.mark_camp_cleared(c2.id, now, 0)
		end
	end
	local cl1 = c1_conf_empty or H.is_camp_cleared(c1, now)
	local cl2 = c2_conf_empty or H.is_camp_cleared(c2, now)

	local function camp_jcm_alive(c)
		if not c or not c.jcm or c.jcm.is_farmed_ == true then return false end
		local gc = c.jcm.get_gold_bounty_cache
		if type(gc) == "table" and gc.value ~= nil then return gc.value > 0 end
		local sc = c.jcm.stacks_cache
		if type(sc) == "table" and sc.count ~= nil then return sc.count > 0 end
		return false
	end

	local fog1 = 0
	local fog2 = 0
	if not v1 and not cl1 then
		fog1 = math.max(0, (f.committed_q1 or 0) - (f.pair_casts_done or 0))
		if fog1 == 0 and (f.pair_casts_done or 0) < 6 and camp_jcm_alive(c1) and (f.pair_march_at or 0) > 0 and (now - f.pair_march_at) >= 4.0 then
			f.committed_q1 = (f.pair_casts_done or 0) + 1
			fog1 = 1
		end
	end
	if not v2 and not cl2 then
		fog2 = math.max(0, (f.committed_q2 or 0) - (f.pair_casts_done or 0))
		if fog2 == 0 and (f.pair_casts_done or 0) < 6 and camp_jcm_alive(c2) and (f.pair_march_at or 0) > 0 and (now - f.pair_march_at) >= 4.0 then
			f.committed_q2 = (f.pair_casts_done or 0) + 1
			fog2 = 1
		end
	end
	local is_anc_p = (c1.tier == 3 or c2.tier == 3)
	if (not tgt.use_safe_stand) and (not is_anc_p) and (not tgt.pre_respawn) and #live_creeps == 0 and (not f.pair_seen_c1) and (not f.pair_seen_c2) and (f.pair_casts_done or 0) >= 1 and (f.pair_march_at or 0) > 0 and (now - f.pair_march_at) >= 1.60 then
		local pl_ap = Players.GetLocal()
		local tp_ap = pl_ap and Player.GetTeamPlayer and Player.GetTeamPlayer(pl_ap) or nil
		local lh_ap = tp_ap and (tp_ap.lasthit_count or 0) or 0
		if lh_ap <= (f.pair_lh_start or lh_ap) then
			fog1 = 0
			fog2 = 0
		end
	end
	local pair_fog_needed = math.max(fog1, fog2)

	local r1 = (#l1 > 0) and H.analyze_creeps_clear(me, l1, now, "pair") or nil
	local r2 = (#l2 > 0) and H.analyze_creeps_clear(me, l2, now, "pair") or nil
	local r1_m = r1 and r1.marches_needed or 0
	local r2_m = r2 and r2.marches_needed or 0
	local total_needed = math.max(r1_m, r2_m, pair_fog_needed)

	local pair_overkill = 9.0
	if r1 then pair_overkill = math.min(pair_overkill, r1.overkill_ratio or 0) end
	if r2 then pair_overkill = math.min(pair_overkill, r2.overkill_ratio or 0) end
	if not r1 and not r2 then pair_overkill = 0 end

	local fin = nil
	local fin_t = nil
	local top_u = nil
	if total_needed == 0 then
		if r1 and r1.finisher then
			fin, fin_t = r1.finisher, r1.fin_target
		elseif r2 and r2.finisher then
			fin, fin_t = r2.finisher, r2.fin_target
		end
	end
	if r1 and r2 then
		local r1_rem, r2_rem = r1.top_rem_hp or 0, r2.top_rem_hp or 0
		local r1_hp, r2_hp = r1.top_hp or 0, r2.top_hp or 0
		if r1_rem > r2_rem or (r1_rem == r2_rem and r1_hp >= r2_hp) then
			top_u = r1.top_unit
		else
			top_u = r2.top_unit
		end
	elseif r1 then
		top_u = r1.top_unit
	elseif r2 then
		top_u = r2.top_unit
	end

	local res = {
		marches_needed = total_needed,
		finisher = fin,
		fin_target = fin_t,
		total_hp = (r1 and r1.total_hp or 0) + (r2 and r2.total_hp or 0),
		est_gold = (r1 and r1.est_gold or 0) + (r2 and r2.est_gold or 0),
		alive_count = #live_creeps,
		overkill_ratio = pair_overkill,
		top_unit = top_u,
		top_hp = math.max(r1 and r1.top_hp or 0, r2 and r2.top_hp or 0),
		top_rem_hp = math.max(r1 and r1.top_rem_hp or 0, r2 and r2.top_rem_hp or 0),
		label = tostring(total_needed) .. "W x2",
	}
	if fin == "aa" and total_needed == 0 then
		res.label = "AA"
	end
	return live_creeps, res, pair_fog_needed, both_visible, unseen_pos
end

function H.pair_is_covered(tgt, now)
	if not tgt then return false end
	if tgt.kind == "pair" and tgt.pair then
		local c1, c2 = tgt.pair.c1, tgt.pair.c2
		local cl1 = H.is_camp_cleared(c1, now)
		local cl2 = H.is_camp_cleared(c2, now)
		if cl1 and cl2 then return true end
		local ok1 = cl1 or H.has_active_march_at(c1.pos, now)
		local ok2 = cl2 or H.has_active_march_at(c2.pos, now)
		return ok1 and ok2
	end
	return tgt.pos and H.has_active_march_at(tgt.pos, now) or false
end

function H.try_camp_aa(me, me_pos, tgt, target_u, live_creeps, now, hp_frac, set_badge)
	local lone_low_aa = (live_creeps and #live_creeps == 1 and target_u and Entity.IsAlive(target_u) and (Entity.GetHealth(target_u) or 999) <= 300)
	if not me or not me_pos or not tgt or tgt.kind == "lane" or not H.is_aa_allowed(me, lone_low_aa) then return false end
	local f = state.farm
	local u = target_u
	if f.aa_target and Entity.IsAlive(f.aa_target) then
		local cur_p = Entity.GetAbsOrigin(f.aa_target)
		local arng_c = H.get_attack_range(me)
		if cur_p and H.dist2d(me_pos, cur_p) <= (arng_c + 45) then
			u = f.aa_target
		end
	end
	if not u or not Entity.IsAlive(u) then
		f.finishing_aa = false
		f.aa_target = nil
		return false
	end
	local tpos = Entity.GetAbsOrigin(u)
	if not tpos then return false end
	local arng = H.get_attack_range(me)
	local d_cr = H.dist2d(me_pos, tpos)
	if d_cr <= (arng + 35) then
		f.finishing_aa = true
		f.aa_target = u
		f.aa_last_pos = tpos
		f.aa_since = now
		f.farm_last_action_at = now
		if set_badge then f.target_badge = "AA" end
		H.attack_target(me, u)
		f.next_order_at = now + 0.30
		return true
	end
	local lone_last = (live_creeps and #live_creeps == 1)
	if hp_frac >= (lone_last and 0.28 or 0.40) then
		local step_pt = tpos:Extend2D(me_pos, arng - 35)
		local d_step_stand = tgt.stand_pos and H.dist2d(step_pt, tgt.stand_pos) or 0
		local max_leash = lone_last and 720 or 230
		local max_d_cr = lone_last and 1080 or (arng + 250)
		if d_step_stand <= max_leash and d_cr <= max_d_cr and H.is_traversable_clean(step_pt) then
			f.finishing_aa = true
			f.aa_target = u
			f.aa_last_pos = tpos
			f.aa_since = now
			f.farm_last_action_at = now
			if set_badge then f.target_badge = "AA" end
			H.move_to_smart(me, step_pt, now)
			f.next_order_at = now + 0.24
			return true
		end
	end
	f.finishing_aa = false
	f.aa_target = nil
	return false
end

function H.try_prewave_lane(me, tgt, me_pos, now)
	local f = state.farm
	if H.in_fountain(me) or not tgt or not tgt.pos or not me_pos or H.dist2d(me_pos, tgt.pos) > 1350 then
		f.prewave_done = true
		return false
	end
	local pw_wait, pw_eta, pw_pos = H.check_incoming_lane_wave(me, tgt, me_pos, now)
	if not pw_wait or not pw_eta or pw_eta < 0.15 then
		return false
	end
	local max_w = math.min(6.0, (ui.precast_max_wait and ui.precast_max_wait:Get()) or 6.0)
	local dt_tpw = H.dota_time(now)
	local sec_tpw = dt_tpw % 60
	if dt_tpw >= 60 and sec_tpw >= 47.0 and sec_tpw < 59.0 then
		local mp_tpw = (NPC.GetMana(me) or 0) / math.max(1, NPC.GetMaxMana(me) or 1) * 100
		if mp_tpw < 58 then
			max_w = math.min(max_w, 2.5)
		elseif sec_tpw >= 48.0 and sec_tpw < 58.0 then
			max_w = math.min(max_w, 3.8)
		end
	end
	if pw_eta > max_w then
		return false
	end
	if (f.prewave_until or 0) <= 0 then
		f.prewave_until = now + H.clamp(pw_eta + 2.0, 2.8, max_w + 2.0)
	end
	if now >= f.prewave_until then
		f.prewave_done = true
		return false
	end
	f.farm_last_action_at = now
	f.status_text = L("tnk_pill_prewave")
	f.target_badge = string.format("WAVE %.1fs", math.max(0, pw_eta))
	local march_pw = NPC.GetAbility(me, "tinker_march_of_the_machines")
	local rearm_pw = NPC.GetAbility(me, "tinker_rearm")
	if march_pw and pw_pos then
		if (f.prewave_want or 0) <= 0 then
			local has_fresh_pw = H.has_fresh_march_at(pw_pos, now, 3.8) or (tgt.pos and H.has_fresh_march_at(tgt.pos, now, 3.4))
			local inc_pw = H.incoming_march_dmg_at(pw_pos, now, K.MARCH_CLUSTER_HIT_FRAC)
			if (f.casts_done or 0) >= 2 and (has_fresh_pw or inc_pw >= 220) then
				f.prewave_done = true
				return false
			elseif (f.casts_done or 0) >= 1 or has_fresh_pw or inc_pw >= 180 then
				f.prewave_want = 1
			else
				f.prewave_want = 2
			end
		end
		local want_pw = f.prewave_want or 1
		if (f.prewave_casts or 0) >= want_pw then
			f.prewave_done = true
			return false
		end
		if pw_eta <= 4.3 and H.can_cast(march_pw, me) then
			local tx_pw, ty_pw = pw_pos.x, pw_pos.y
			if tgt.lane then
				local _, ux_e, uy_e = H.lane_arc_from_enemy_spawn(me, tgt.lane, pw_pos)
				if ux_e and uy_e then
					tx_pw = tx_pw + ux_e * 160
					ty_pw = ty_pw + uy_e * 160
				end
			end
			local bx, by = H.norm2d(tx_pw - me_pos.x, ty_pw - me_pos.y)
			local ang = ((f.prewave_casts or 0) % 2 == 0) and 0.12 or -0.12
			local ca, sa = math.cos(ang), math.sin(ang)
			local dx = bx * ca - by * sa
			local dy = bx * sa + by * ca
			local cb = H.get_cast_range_bonus(me)
			local off = math.min(295 + cb, 540)
			local aim_p = Vector(me_pos.x + dx * off, me_pos.y + dy * off, me_pos.z)
			if H.cast_pos(me, march_pw, aim_p, true, "tnk_farm") then
				H.record_march(me, aim_p, now)
				f.prewave_casts = (f.prewave_casts or 0) + 1
				f.casts_done = (f.casts_done or 0) + 1
				f.cast_lock_until = now + 0.54
				f.next_order_at = now + 0.54
				if f.prewave_casts >= want_pw then
					f.prewave_done = true
					local pb_d = H.lane_wave_bucket(me, tgt.lane, pw_pos, H.dota_time(now))
					if pb_d >= 0 and f.prewave_cast_bucket then
						f.prewave_cast_bucket[tgt.lane] = pb_d
					end
				end
				return true
			end
		elseif not Ability.IsReady(march_pw) and (f.prewave_casts or 0) < want_pw and rearm_pw and H.can_cast(rearm_pw, me) then
			local m_c = Ability.GetManaCost(march_pw) or 120
			local r_c = Ability.GetManaCost(rearm_pw) or 100
			if H.get_avail_mana(me, 2.5) >= (m_c + r_c + H.mana_reserve_for_home(me)) then
				if H.start_rearm_cast(me, rearm_pw, now, "tnk_farm") then
					f.cast_lock_until = now + 0.30
					f.next_order_at = now + 0.35
					return true
				end
			else
				f.prewave_done = true
				return false
			end
		end
	end
	return true
end

function H.try_pull_early_transition(me, me_pos, tgt, pull_dest, d_pull, camp_ref_pos, sec, avail_m, rearm, keen, now)
	if sec < 58.2 or sec >= 60.0 then return false end
	if H.is_inside_any_camp_box(me_pos, 45) then return false end
	local f = state.farm
	if (d_pull <= 260 or sec >= 59.1) and (not ui.farm_mode or ui.farm_mode:Get() ~= 1) and avail_m >= H.calc_clear_mana(me, 1, false) then
		local near_ws = H.collect_lane_waves(me, now)
		for wi = 1, #near_ws do
			local w = near_ws[wi]
			if w.stand_pos and H.dist2d(me_pos, w.stand_pos) <= 1650 and not H.is_inside_any_camp_box(w.stand_pos, 45) then
				local away_ok = (not camp_ref_pos) or (H.dist2d(w.stand_pos, camp_ref_pos) >= H.dist2d(me_pos, camp_ref_pos) - 120) or (sec >= 59.4)
				if away_ok then
					H.set_farm_target({
						kind = "lane",
						id = w.id,
						lane = w.lane,
						pos = w.pos,
						stand_pos = w.stand_pos,
						keen_pos = nil,
						use_tp = false,
						marches_needed = 2,
						gps = 999,
						label = "2W",
					}, now)
					f.next_order_at = now + 0.06
					return true
				end
			end
		end
	end
	if d_pull <= 165 then
		local march_pe = NPC.GetAbility(me, "tinker_march_of_the_machines")
		if march_pe and not Ability.IsReady(march_pe) and rearm and Ability.GetLevel(rearm) >= 1 and H.can_cast(rearm, me) then
			local m_c = Ability.GetManaCost(march_pe) or 120
			local r_c = Ability.GetManaCost(rearm) or 100
			local k_c = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0
			if avail_m >= (r_c + m_c + k_c) and H.eval_risk_at(me_pos, now) < 55 and H.start_rearm_cast(me, rearm, now, "tnk_farm") then
				f.target_badge = "PULL->REARM"
				f.cast_lock_until = now + 0.30
				f.next_order_at = now + 0.35
				return true
			end
		end
	end
	return false
end

function H.try_march_before_home_tp(me, me_pos, now)
	if not me or not me_pos or H.in_fountain(me) then return false end
	if ui.farm_mode and ui.farm_mode:Get() == 1 then return false end
	local hp_f = (Entity.GetHealth(me) or 0) / math.max(1, Entity.GetMaxHealth(me) or 1)
	if hp_f < 0.48 or H.eval_risk_at(me_pos, now) >= 55 then return false end
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	local keen = NPC.GetAbility(me, "tinker_keen_teleport")
	if not march or not H.can_cast(march, me) then return false end
	local m_cost = Ability.GetManaCost(march) or 120
	local k_cost = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0
	if (NPC.GetMana(me) or 0) < (m_cost + k_cost) then return false end
	local near_lc = NPCs.InRadius(me_pos, 950, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY, false, true) or {}
	local lc_n, lc_hp, sx_l, sy_l = 0, 0, 0, 0
	for li = 1, #near_lc do
		local lu = near_lc[li]
		if lu and Entity.IsAlive(lu) and not Entity.IsDormant(lu) and NPC.IsLaneCreep(lu) and not H.is_siege_creep(lu) then
			local lp = Entity.GetAbsOrigin(lu)
			if lp then
				lc_n = lc_n + 1
				lc_hp = lc_hp + (Entity.GetHealth(lu) or 0)
				sx_l = sx_l + lp.x
				sy_l = sy_l + lp.y
			end
		end
	end
	if lc_n >= 3 and lc_hp >= 480 then
		local w_ctr = Vector(sx_l / lc_n, sy_l / lc_n, me_pos.z)
		if not H.has_fresh_march_at(w_ctr, now, 4.0) then
			local bx_l, by_l = H.norm2d(w_ctr.x - me_pos.x, w_ctr.y - me_pos.y)
			local aim_l = Vector(me_pos.x + bx_l * 240, me_pos.y + by_l * 240, me_pos.z)
			if H.cast_pos(me, march, aim_l, true, "tnk_farm") then
				H.record_march(me, aim_l, now)
				local f = state.farm
				f.cast_lock_until = now + 0.50
				f.next_order_at = now + 0.50
				f.farm_last_action_at = now
				f.target_badge = "1W->HOME"
				return true
			end
		end
	end
	return false
end

function H.disable_autofarm(now)
	if not state.farm_active then return false end
	local f = state.farm
	state.farm_active = false
	f.retreating_home = false
	f.manual_pause_until = 0
	f.tp_auto_active = false
	f.tp_is_home = false
	f.tp_dest_pos = nil
	f.tp_dest_key = nil
	f.fsm = "IDLE"
	f.status_text = L("tnk_pill_off")
	f.target_badge = ""
	H.set_farm_target(nil, now or GameRules.GetGameTime())
	if ui.farm_key and type(ui.farm_key.SetToggled) == "function" then
		ui.farm_key:SetToggled(false)
	end
	return true
end

function H.tick_autofarm(me, now)
	local f = state.farm
	if not state.farm_active then
		if f.target ~= nil then
			H.set_farm_target(nil, now)
		end
		f.retreating_home = false
		f.fsm = "IDLE"
		f.status_text = L("tnk_pill_off")
		f.target_badge = ""
		return
	end
	local strict_lock = (ui.farm_strict_lock and ui.farm_strict_lock:Get() == true)
	if strict_lock then
		f.manual_pause_until = 0
	elseif now < (f.manual_pause_until or 0) then
		f.fsm = "IDLE"
		f.status_text = L("tnk_pill_pause")
		return
	end
	if H.is_disabled_self(me) then
		f.was_disabled = true
		return
	end
	if f.was_disabled then
		f.was_disabled = false
		f.kite_until = 0
		f.kite_pos = nil
		f.tp_kite_since = 0
		f.next_order_at = 0
		if ui.debug and ui.debug:Get() then
			H.log_dbg(string.format("[STUN] recovered | hp=%d/%d | mana=%d/%d",
				math.floor(Entity.GetHealth(me) or 0), math.floor(Entity.GetMaxHealth(me) or 1),
				math.floor(NPC.GetMana(me) or 0), math.floor(NPC.GetMaxMana(me) or 1)))
		end
	end
	if state.threat.danger_now then return end
	if (not strict_lock) and (H.is_ext_cast_yielding(now) or H.is_ext_move_yielding(now)) then return end
	if not H.humanizer_ready() then return end

	H.init_camps(me)
	local dt_mr = H.dota_time(now)
	local cur_min_r = (dt_mr >= 60) and math.floor(dt_mr / 60) or -1
	if cur_min_r >= 1 then
		if (f.last_minute_reset or -1) < 0 then
			f.last_minute_reset = cur_min_r
		elseif cur_min_r > f.last_minute_reset then
			f.last_minute_reset = cur_min_r
			f.cleared = {}
			f.camp_dying_until = {}
			f.camp_empty_since = {}
			f.next_decide_at = 0
		end
	end
	if H.is_channeling(me, now) then
		if H.check_tp_channel_safety(me, now) then
			return
		end
		f.farm_last_action_at = now
		return
	end
	if f.tp_auto_active and (now - (f.tp_started_at or -999)) > 0.75 and not NPC.HasModifier(me, "modifier_teleporting") then
		f.tp_auto_active = false
		f.tp_dest_pos = nil
		f.tp_dest_key = nil
	end

	local keen = NPC.GetAbility(me, "tinker_keen_teleport")
	if f.keen_try and (now - (f.keen_try.at or 0)) >= 1.15 then
		if not NPC.HasModifier(me, "modifier_teleporting") and not NPC.IsChannellingAbility(me) and keen and Ability.IsReady(keen) and not Ability.IsInAbilityPhase(keen) and f.keen_try.key then
			local k_tr = f.keen_try.key
			if k_tr:sub(1, 3) == "tw_" or k_tr:sub(1, 3) == "op_" then
				f.keen_direct_ent = f.keen_direct_ent or {}
				f.keen_direct_ent[k_tr] = now + 5.0
			else
				f.keen_bad_anchors[k_tr] = now + 5.0
			end
		end
		f.keen_try = nil
	end

	if H.step_out_of_spawn_boxes(me, now) then return end

	local hp_frac = (Entity.GetHealth(me) or 0) / math.max(1, Entity.GetMaxHealth(me) or 1)
	local mana = NPC.GetMana(me) or 0
	local max_mana = math.max(1, NPC.GetMaxMana(me) or 1)
	local hp_pct = hp_frac * 100
	local mana_pct = mana / max_mana * 100

	local rearm = NPC.GetAbility(me, "tinker_rearm")
	if H.in_fountain(me) then
		f.retreating_home = false
		f.tp_kite_since = 0
		if f.fsm == "ESCAPE" or f.fsm == "IDLE" then
			f.fsm = "FOUNTAIN"
			f.status_text = L("tnk_pill_fountain")
			f.target_badge = ""
		end
		if NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE) and now >= (f.next_order_at or 0) then
			local mp_f = Entity.GetAbsOrigin(me)
			if mp_f then
				H.move_to(me, mp_f:Extend2D(Vector(0, 0, mp_f.z), 45), true, "tnk_farm")
				f.next_order_at = now + 0.14
				return
			end
		end
		if keen and Ability.GetLevel(keen) >= 1 and not Ability.IsReady(keen) and rearm and H.can_cast(rearm, me) and now >= (f.next_order_at or 0) then
			if H.start_rearm_cast(me, rearm, now, "tnk_farm") then
				f.fsm = "FOUNTAIN"
				f.status_text = L("tnk_pill_fountain")
				f.target_badge = ""
				f.cast_lock_until = now + 0.30
				f.next_order_at = now + 0.38
				f.farm_last_action_at = now
				return
			end
		end
		if f.fsm ~= "TRAVEL" and not H.fountain_ready_to_leave(me, 3.0) then
			H.tick_fountain(me, now)
			return
		end
	end

	local fpos = H.get_fountains(me)
	local avail_m, b_charges = H.get_avail_mana(me, 2.5)
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return end

	if f.fsm == "FARM" and f.target and (f.target.kind == "camp" or f.target.kind == "pair") and (f.casts_done or 0) > 0 then
		local t_cur = f.target
		local done_pair = (t_cur.kind == "pair") and ((f.pair_casts_done or 0) >= math.max(f.committed_q1 or 0, f.committed_q2 or 0))
		local done_camp = (t_cur.kind == "camp") and ((f.casts_done or 0) >= math.max(1, f.committed_q or 1))
		local cov = H.pair_is_covered(t_cur, now)
		if cov and (done_pair or done_camp) then
			local l_chk, r_chk, r_fog_el = nil, nil, 0
			if t_cur.kind == "pair" then
				local lc_el, r_el, pf_el = H.analyze_pair_creeps(me, t_cur, me_pos, now)
				l_chk = lc_el
				r_chk = (#lc_el > 0) and r_el or nil
				r_fog_el = pf_el or 0
			else
				l_chk = H.get_camp_live_creeps(t_cur.camp)
				r_chk = (#l_chk > 0) and H.analyze_creeps_clear(me, l_chk, now, t_cur.kind) or nil
			end
			local aa_ok_el = H.is_aa_allowed(me, r_chk and r_chk.alive_count == 1 and (r_chk.top_hp or 999) <= 300)
			local fat_alive_el = aa_ok_el and H.has_fat_alive(l_chk) or false
			local is_anc_el = (t_cur.kind == "pair" and t_cur.pair and (t_cur.pair.c1.tier == 3 or t_cur.pair.c2.tier == 3))
				or (t_cur.kind == "camp" and t_cur.camp and t_cur.camp.tier == 3)
			local is_hard_el = is_anc_el or (r_chk and r_chk.top_unit and H.is_fat_neutral(r_chk.top_unit))
			local is_late_el = (H.get_farm_phase(me) == "LATE")
			local need_ovk = is_anc_el and 1.65 or (is_late_el and (is_hard_el and 1.55 or 1.38) or ((not aa_ok_el) and (is_hard_el and 1.50 or 1.32) or ((r_chk and r_chk.alive_count == 1) and 1.75 or ((r_chk and (r_chk.top_hp or 0) > 160) and 1.55 or 1.35))))
			local pair_min_ok = true
			if t_cur.kind == "pair" and t_cur.pair and (f.pair_casts_done or 0) < 2 then
				if is_anc_el then
					pair_min_ok = false
				elseif (not H.is_camp_cleared(t_cur.pair.c1, now)) and (not H.is_camp_cleared(t_cur.pair.c2, now)) then
					if (not r_chk) or (r_chk.overkill_ratio or 0) < 1.85 then
						pair_min_ok = false
					end
				end
			end
			local aa_dmg_el = ((NPC.GetTrueDamage(me) or 45) + (NPC.GetTrueMaximumDamage(me) or 55)) * 0.5
			local aa_cap_el = aa_ok_el and (ui.fin_aa_max_hits and ui.fin_aa_max_hits:Get() or 3) or 0
			local aa_finish_el = fat_alive_el
			if (not aa_finish_el) and r_chk and aa_cap_el > 0 and hp_frac >= 0.34 and r_chk.top_unit and Entity.IsAlive(r_chk.top_unit) then
				local thp_el = Entity.GetHealth(r_chk.top_unit) or 0
				local tpos_el = Entity.GetAbsOrigin(r_chk.top_unit)
				local rng_el = (r_chk.alive_count == 1) and (H.get_attack_range(me) + 560) or (H.get_attack_range(me) + 220)
				if thp_el > 0 and thp_el <= aa_dmg_el * aa_cap_el and tpos_el and H.dist2d(me_pos, tpos_el) <= rng_el then
					aa_finish_el = true
				end
			end
			if pair_min_ok and r_fog_el == 0 and (not aa_finish_el) and ((not r_chk) or (r_chk.marches_needed == 0 and not r_chk.finisher and (r_chk.overkill_ratio or 0) >= need_ovk)) then
				local dt_early = H.dota_time(now)
				local sec_early = dt_early % 60
				local m_early = NPC.GetAbility(me, "tinker_march_of_the_machines")
				local mc_early = m_early and (Ability.GetManaCost(m_early) or 120) or 120
				local rc_early = (rearm and Ability.GetLevel(rearm) >= 1) and (Ability.GetManaCost(rearm) or 100) or 100
				local kc_early = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0
				local mr_early = m_early and Ability.IsReady(m_early) or false
				local cur_min_el = math.floor(dt_early / 60)
				local post_grace_el = (sec_early <= 1.6 and f.waited_respawn_min and f.waited_respawn_min >= 0 and cur_min_el == (f.waited_respawn_min + 1))
				if dt_early >= 60 and (post_grace_el or (sec_early >= 57.5 and sec_early <= 59.99 and hp_frac >= 0.45 and avail_m >= (mc_early * 2 + (mr_early and 0 or rc_early) + kc_early))) then
					if not post_grace_el then
						f.waited_respawn_min = cur_min_el
						f.waited_respawn_at = now
					end
					f.farm_last_action_at = now
					f.target_badge = "WAIT :00"
				else
					if t_cur.kind == "camp" then
						H.mark_camp_cleared(t_cur.camp.id, now, 12.5)
					else
						H.mark_camp_cleared(t_cur.pair.c1.id, now, 12.5)
						H.mark_camp_cleared(t_cur.pair.c2.id, now, 12.5)
					end
					f.last_cleared_kind = t_cur.kind
					f.last_cleared_lane = 0
					f.last_cleared_at = now
					H.set_farm_target(nil, now)
					f.next_decide_at = 0
				end
			end
		end
	end

	if f.retreating_home or H.needs_fountain(me, now) then
		if not f.retreating_home and ui.debug and ui.debug:Get() then
			H.log_dbg(string.format("[FOUNTAIN] retreat | hp=%d%% | mana=%d%% | avail=%d | bottle=%d",
				math.floor(hp_pct), math.floor(mana_pct), math.floor(avail_m), b_charges or 0))
		end
		f.retreating_home = true
		if f.target then
			if (f.target.kind == "camp" or f.target.kind == "pair") and (f.casts_done or 0) >= 1 then
				local chk_list = {}
				if f.target.kind == "camp" and f.target.camp then
					chk_list[1] = f.target.camp
				elseif f.target.kind == "pair" and f.target.pair then
					chk_list[1] = f.target.pair.c1
					chk_list[2] = f.target.pair.c2
				end
				local cov_ret = H.pair_is_covered(f.target, now)
				for ci = 1, #chk_list do
					local cc = chk_list[ci]
					if cc then
						local lc_r = H.get_camp_live_creeps(cc)
						if #lc_r > 0 then
							local res_r = H.analyze_creeps_clear(me, lc_r, now, f.target.kind)
							if res_r.marches_needed == 0 and (res_r.overkill_ratio or 0) >= 1.20 then
								H.mark_camp_cleared(cc.id, now, 11.0)
							else
								f.cleared[cc.id] = nil
								local max_er = 0
								local has_hr = false
								for ui_c = 1, #lc_r do
									local cu = lc_r[ui_c]
									local mr = (cu and NPC.GetMagicalArmorDamageMultiplier and NPC.GetMagicalArmorDamageMultiplier(cu)) or 0.75
									if type(mr) ~= "number" or mr < 0.05 then mr = 0.75 end
									local ce = (Entity.GetHealth(cu) or 0) / mr
									if ce > max_er then max_er = ce end
									if H.is_hard_pack_creep(cu) then has_hr = true end
								end
								f.camp_seen[cc.id] = { gold = res_r.est_gold, ehp = max_er, real_m = res_r.marches_needed, stacks = math.max(1, math.floor(#lc_r / 3)), hard_pack = has_hr, damaged = true, at = now }
							end
						elseif FogOfWar.IsPointVisible(cc.pos) or ((f.casts_done or 0) >= 2 and cov_ret and not f.target.multi_trip) then
							H.mark_camp_cleared(cc.id, now, 11.0)
						end
					end
				end
			end
			H.set_farm_target(nil, now)
		end
		f.fsm = "FOUNTAIN"
		f.status_text = L("tnk_pill_fountain")
		f.target_badge = ""
		if now < (f.next_order_at or 0) then return end
		if H.try_march_before_home_tp(me, me_pos, now) then return end
		if H.step_safe_for_tp(me, now) then return end
		if keen and Ability.GetLevel(keen) >= 1 and fpos then
			local k_cost_f = Ability.GetManaCost(keen) or 75
			local r_cost_f = (rearm and Ability.GetLevel(rearm) >= 1) and (Ability.GetManaCost(rearm) or 100) or 100
			local keen_ok_f = Ability.IsReady(keen)
			local tp_miss_f = keen_ok_f and math.max(0, k_cost_f - mana) or math.max(0, (r_cost_f + k_cost_f) - mana)
			local rlvl_f = (rearm and Ability.GetLevel(rearm)) or 1
			local rch_f = (rlvl_f == 3) and 1.25 or ((rlvl_f == 2) and 2.0 or 2.75)
			local m_reg_f = math.max(2.0, NPC.GetManaRegen(me) or 4.0)
			local wait_tp_t = (tp_miss_f / m_reg_f) + (keen_ok_f and 3.0 or (rch_f + 3.0))
			local walk_home_t = H.dist2d(me_pos, fpos) / math.max(280, NPC.GetMoveSpeed(me) or 310)
			if H.can_cast(keen, me) then
				if H.cast_pos(me, keen, fpos) then
					f.tp_started_at = now
					f.tp_auto_active = true
					f.tp_is_home = true
					f.tp_dest_pos = fpos
					f.tp_dest_key = nil
					f.cast_lock_until = now + 0.30
					f.next_order_at = now + 0.42
					f.farm_last_action_at = now
					return
				end
			elseif not keen_ok_f and rearm and Ability.GetLevel(rearm) >= 1 and walk_home_t > (wait_tp_t + 0.6) then
				local av_rearm_f = H.get_avail_mana(me, rch_f + 1.0)
				if H.can_cast(rearm, me) and av_rearm_f >= (r_cost_f + k_cost_f) then
					if H.start_rearm_cast(me, rearm, now, "tnk_farm") then
						f.cast_lock_until = now + 0.30
						f.next_order_at = now + 0.42
						f.farm_last_action_at = now
						return
					end
				elseif Ability.GetCooldown(rearm) > 0 and Ability.GetCooldown(rearm) <= 5.5 and av_rearm_f >= (r_cost_f + k_cost_f) then
					return
				end
			end
			if tp_miss_f > 0 and wait_tp_t < walk_home_t then
				f.target_badge = "WALK->TP"
				H.move_to(me, fpos)
				f.next_order_at = now + 0.25
				return
			end
		end
		if fpos then
			H.move_to(me, fpos)
			f.next_order_at = now + 0.25
		end
		return
	end

	if now >= (f.next_decide_at or 0) then
		f.next_decide_at = now + 0.18
		if not f.target or not H.is_target_valid(me, f.target, now) then
			H.set_farm_target(H.pick_best_target(me, now), now)
		elseif f.fsm == "TRAVEL" and (now - (f.tp_started_at or -999)) >= 10.0 and (now - (f.target_set_at or 0)) >= 2.2 and H.dist2d(me_pos, f.target.stand_pos) > 1100 then
			local cand = H.pick_best_target(me, now)
			if cand and cand.id ~= f.target.id and not cand.use_tp and H.dist2d(me_pos, cand.stand_pos) <= H.dist2d(me_pos, f.target.stand_pos) and (cand.gps or 0) > (f.target.gps or 0) * 1.30 then
				H.set_farm_target(cand, now)
			end
		end
	end

	local tgt = f.target
	if not tgt then
		local dt_wait = H.dota_time(now)
		local sec_wait = dt_wait % 60
		local has_bottle = NPC.GetItem(me, "item_bottle", true) ~= nil
		local has_live_any = H.has_any_live_neutrals(now) and sec_wait < 50.0
		local keen_cd_blk = keen and Ability.GetLevel(keen) >= 1 and not Ability.IsReady(keen)
		local near_respawn = (dt_wait >= 60 and sec_wait >= 48.0)
		local low_hp_idle = (hp_pct < 72)
		local low_mana_idle = (mana_pct < 62) or (mana_pct < 74 and b_charges == 0)
		local refill_bottle = (has_bottle and b_charges == 0 and mana_pct < 82 and not near_respawn)
		local need_tp_reset = (has_live_any and keen_cd_blk and mana_pct < 78)
		local need_home_wait = low_hp_idle or low_mana_idle or refill_bottle or need_tp_reset
		if (not fpos or H.dist2d(me_pos, fpos) >= 2850) and not H.in_fountain(me) and need_home_wait and hp_pct >= 50 and ui.precast_wave and ui.precast_wave:Get() and (not ui.farm_mode or ui.farm_mode:Get() ~= 1) then
			local m_iw = NPC.GetAbility(me, "tinker_march_of_the_machines")
			local mc_iw = m_iw and (Ability.GetManaCost(m_iw) or 120) or 120
			local rc_iw = (rearm and Ability.GetLevel(rearm) >= 1) and (Ability.GetManaCost(rearm) or 100) or 100
			local req_iw = (m_iw and Ability.IsReady(m_iw) and mc_iw or (mc_iw + rc_iw)) + H.mana_reserve_for_home(me)
			if H.get_avail_mana(me, 3.0) >= req_iw and H.eval_risk_at(me_pos, now) < 55 then
				local cur_ln_w = 2
				if (me_pos.y - me_pos.x) > 2800 then cur_ln_w = 1
				elseif (me_pos.x - me_pos.y) > 2800 then cur_ln_w = 3 end
				if not f.lane_disabled[cur_ln_w] and not (f.lane_suppress and f.lane_suppress[cur_ln_w] and now < f.lane_suppress[cur_ln_w]) and not H.has_fresh_march_at(me_pos, now, 3.5) then
					local _, _, _, _, lp_d = H.lane_arc_from_enemy_spawn(me, cur_ln_w, me_pos)
					if lp_d and lp_d <= 850 then
						local fake_t = { kind = "lane", lane = cur_ln_w, pos = me_pos, stand_pos = me_pos, is_fake = true }
						local pw_ok, pw_eta_w, pw_pos_w = H.check_incoming_lane_wave(me, fake_t, me_pos, now)
						local max_pw_home = (dt_wait >= 60 and sec_wait >= 47.0) and 2.4 or 4.5
						if pw_ok and pw_eta_w and pw_eta_w <= max_pw_home and pw_pos_w then
							H.set_farm_target({
								kind = "lane",
								id = "lane_" .. tostring(cur_ln_w),
								lane = cur_ln_w,
								pos = me_pos,
								stand_pos = me_pos,
								keen_pos = nil,
								use_tp = false,
								marches_needed = 2,
								gps = 999,
								label = "PRE-WAVE",
							}, now)
							f.next_order_at = now + 0.08
							return
						end
					end
				end
			end
		end
		if not H.in_fountain(me) and need_home_wait and keen and Ability.GetLevel(keen) >= 1 and fpos then
			f.retreating_home = true
			f.fsm = "FOUNTAIN"
			f.status_text = L("tnk_pill_fountain")
			f.target_badge = ""
			if now < (f.next_order_at or 0) then return end
			if H.try_march_before_home_tp(me, me_pos, now) then return end
			if H.step_safe_for_tp(me, now) then return end
			if H.can_cast(keen, me) and H.cast_pos(me, keen, fpos) then
				f.tp_started_at = now
				f.tp_auto_active = true
				f.tp_is_home = true
				f.tp_dest_pos = fpos
				f.tp_dest_key = nil
				f.cast_lock_until = now + 0.30
				f.next_order_at = now + 0.42
				return
			elseif rearm and not Ability.IsReady(keen) and H.can_cast(rearm, me) then
				if H.start_rearm_cast(me, rearm, now, "tnk_farm") then
					f.cast_lock_until = now + 0.30
					f.next_order_at = now + 0.42
					return
				end
			end
		end
		if H.in_fountain(me) and H.fountain_ready_to_leave(me, 3.0) and sec_wait >= 46.5 and (not ui.farm_mode or ui.farm_mode:Get() ~= 2) and keen and H.can_cast(keen, me) and now >= (f.next_order_at or 0) then
			local my_tm_f = f.my_team or Entity.GetTeamNum(me)
			local best_pr_f, best_pr_sc = nil, -1
			local best_anc_f, best_akey_f, best_aent_f, best_st_f = nil, nil, nil, nil
			for pi = 1, #f.pairs do
				local pr = f.pairs[pi]
				local c1_p, c2_p = pr.c1, pr.c2
				if pr.team == my_tm_f and not f.camp_disabled[c1_p.id] and not f.camp_disabled[c2_p.id] and H.can_clear_ancient_safely(me, c1_p, now) and H.can_clear_ancient_safely(me, c2_p, now) then
					local is_tri_f = (c1_p.tier == 3 or c2_p.tier == 3)
					local st_p = (is_tri_f and pr.stand_pos_safe) and pr.stand_pos_safe or pr.stand_pos
					if H.eval_risk_at(st_p, now) < 55 then
						local a_f, _, ak_f, _, ae_f = H.select_keen_anchor(me, st_p, now, false)
						if a_f then
							local sc_f = (is_tri_f and 300 or 180) + (c1_p.tier + c2_p.tier) * 20
							if sc_f > best_pr_sc then
								best_pr_sc = sc_f
								best_pr_f = pr
								best_anc_f = a_f
								best_akey_f = ak_f
								best_aent_f = ae_f
								best_st_f = st_p
							end
						end
					end
				end
			end
			if best_pr_f and best_anc_f then
				H.set_farm_target({
					kind = "pair",
					id = best_pr_f.id,
					pair = best_pr_f,
					camp = best_pr_f.c1,
					pos = best_pr_f.pos,
					stand_pos = best_st_f,
					use_safe_stand = (best_st_f == best_pr_f.stand_pos_safe),
					keen_pos = best_anc_f,
					use_tp = true,
					pre_respawn = true,
					marches_needed = 3,
					gps = 999,
					label = "PRE :00",
				}, now)
				if H.cast_keen_smart(me, keen, best_anc_f, best_akey_f, best_aent_f, now) then
					f.keen_try = { key = best_akey_f, at = now }
					f.tp_started_at = now
					f.cast_lock_until = now + 0.30
					f.next_order_at = now + 0.42
					f.fsm = "TRAVEL"
					f.status_text = L("tnk_pill_travel")
					f.target_badge = "TP :00"
					return
				end
			end
		end
		if sec_wait >= 47.0 and now >= (f.next_order_at or 0) then
			local best_stage = nil
			local best_sd = 99999
			for pi = 1, #f.pairs do
				local pr = f.pairs[pi]
				if not f.camp_disabled[pr.c1.id] and not f.camp_disabled[pr.c2.id] and H.eval_risk_at(pr.stand_pos, now) < 60 then
					local sd = H.dist2d(me_pos, pr.stand_pos)
					if sd < best_sd then
						best_sd = sd
						best_stage = pr.stand_pos
					end
				end
			end
			if best_stage and best_sd > 140 and best_sd < 2800 then
				f.fsm = "TRAVEL"
				f.status_text = L("tnk_pill_travel")
				f.target_badge = "STAGE :00"
				H.move_to_smart(me, best_stage, now)
				f.next_order_at = now + 0.25
				return
			elseif best_stage and best_sd <= 250 then
				local march_st0 = NPC.GetAbility(me, "tinker_march_of_the_machines")
				local mc0 = march_st0 and (Ability.GetManaCost(march_st0) or 120) or 120
				local rc0 = (rearm and Ability.GetLevel(rearm) >= 1) and (Ability.GetManaCost(rearm) or 100) or 100
				local kc0 = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0
				if march_st0 and not Ability.IsReady(march_st0) and rearm and H.can_cast(rearm, me) and avail_m >= (mc0 + rc0 + kc0) then
					if H.start_rearm_cast(me, rearm, now, "tnk_farm") then
						f.fsm = "IDLE"
						f.status_text = L("tnk_pill_wait")
						f.target_badge = "Rearm :00"
						f.cast_lock_until = now + 0.30
						f.next_order_at = now + 0.36
						return
					end
				end
			end
		end
		f.fsm = "IDLE"
		f.status_text = L("tnk_pill_wait")
		f.target_badge = ""
		return
	end

	local d_stand = H.dist2d(me_pos, tgt.stand_pos)
	local arrive_tol = (tgt.kind == "pair") and 125 or ((tgt.kind == "camp") and 135 or 160)
	if now < (f.next_order_at or 0) then return end

	if tgt.kind == "wisdom" then
		f.fsm = "TRAVEL"
		f.status_text = L("tnk_pill_wisdom")
		f.farm_last_action_at = now
		if d_stand <= 240 then
			if (f.wisdom_arrived_at or 0) <= 0 then
				f.wisdom_arrived_at = now
			end
			local el_w = now - f.wisdom_arrived_at
			f.target_badge = string.format("XP %.1fs", math.max(0, 3.3 - el_w))
			if el_w >= 3.35 then
				f.wisdom_claimed[tgt.id] = tgt.wis_bkt or math.floor((H.dota_time(now) + 2) / 420)
				f.wisdom_arrived_at = 0
				H.set_farm_target(nil, now)
				f.next_decide_at = 0
				return
			end
			local march_w = NPC.GetAbility(me, "tinker_march_of_the_machines")
			local need_r_w = (keen and Ability.GetLevel(keen) >= 1 and not Ability.IsReady(keen)) or (march_w and not Ability.IsReady(march_w))
			if need_r_w and el_w < 1.2 and rearm and H.can_cast(rearm, me) and avail_m >= 280 then
				if H.start_rearm_cast(me, rearm, now, "tnk_farm") then
					f.cast_lock_until = now + 0.30
					f.next_order_at = now + 0.36
					return
				end
			end
			return
		end
		f.wisdom_arrived_at = 0
		f.target_badge = "7:00 XP"
		local blink_w = H.find_blink(me)
		if ui.blink_travel and ui.blink_travel:Get() and blink_w and H.can_cast(blink_w, me) and d_stand >= 380 then
			local bpos = (d_stand <= 1150) and tgt.stand_pos or me_pos:Extend2D(tgt.stand_pos, 1120)
			if H.is_traversable_clean(bpos) and H.eval_risk_at(bpos, now) < 42 and H.cast_pos(me, blink_w, bpos) then
				f.next_order_at = now + 0.14
				return
			end
		end
		if H.try_turret_travel_jump(me, me_pos, tgt, d_stand, avail_m, now) then return end
		if H.try_neutral_mobility(me, me_pos, tgt.stand_pos, d_stand, now) then return end
		H.move_to_smart(me, tgt.stand_pos, now)
		f.next_order_at = now + 0.18
		return
	end

	if tgt.kind == "stack" then
		f.fsm = "STACK"
		f.status_text = L("tnk_pill_stack")
		f.farm_last_action_at = now
		local dt = H.dota_time(now)
		local sec = dt % 60
		if f.stack_phase == "PULL" and sec < 5.0 and sec >= 0.08 then
			H.set_farm_target(nil, now)
			f.next_decide_at = 0
			return
		end
		if tgt.pair then
			local pr = tgt.pair
			if not f.stack_phase or f.stack_phase == "WAIT" then
				f.stack_phase = "WAIT"
				if sec > 53.8 or sec < 38.0 then
					H.set_farm_target(nil, now)
					f.next_decide_at = 0
					return
				end
				f.target_badge = "STACK :51"
				if d_stand > 125 then
					local can_tp_st = false
					if (tgt.use_tp or d_stand > 1750) and sec < 50.2 and keen and Ability.GetLevel(keen) >= 1 then
						local march_st_i = NPC.GetAbility(me, "tinker_march_of_the_machines")
						if sec <= 47.2 and march_st_i and H.can_cast(march_st_i, me) and avail_m >= H.calc_clear_mana(me, 2, true) and (not ui.farm_mode or ui.farm_mode:Get() ~= 1) then
							local aim_wave_p = nil
							local near_ws = H.collect_lane_waves(me, now)
							for wi = 1, #near_ws do
								local w = near_ws[wi]
								if H.dist2d(me_pos, w.pos) <= 1350 and H.eval_risk_at(me_pos, now) < 55 then
									aim_wave_p = w.pos
									break
								end
							end
							if not aim_wave_p and sec <= 45.8 and (not fpos or H.dist2d(me_pos, fpos) >= 2850) and ui.precast_wave and ui.precast_wave:Get() and H.eval_risk_at(me_pos, now) < 55 then
								local cur_ln_s = 2
								if (me_pos.y - me_pos.x) > 2800 then cur_ln_s = 1
								elseif (me_pos.x - me_pos.y) > 2800 then cur_ln_s = 3 end
								if not f.lane_disabled[cur_ln_s] then
									local _, _, _, _, lp_ds = H.lane_arc_from_enemy_spawn(me, cur_ln_s, me_pos)
									if lp_ds and lp_ds <= 850 then
										local pw_s, eta_s, pos_s = H.check_incoming_lane_wave(me, { kind = "lane", lane = cur_ln_s, pos = me_pos, is_fake = true }, me_pos, now)
										if pw_s and eta_s and eta_s <= 3.6 and pos_s then
											aim_wave_p = pos_s
										end
									end
								end
							end
							if aim_wave_p then
								local bx_s, by_s = H.norm2d(aim_wave_p.x - me_pos.x, aim_wave_p.y - me_pos.y)
								local aim_s = Vector(me_pos.x + bx_s * 240, me_pos.y + by_s * 240, me_pos.z)
								if H.cast_pos(me, march_st_i, aim_s, true, "tnk_farm") then
									H.record_march(me, aim_s, now)
									f.cast_lock_until = now + 0.50
									f.next_order_at = now + 0.50
									f.target_badge = "WAVE->STACK"
									return
								end
							end
						end
						local anchor, _, anchor_key, need_rearm, anchor_ent = H.select_keen_anchor(me, tgt.stand_pos, now, true)
						if anchor then
							can_tp_st = true
							local mana_req_s = H.calc_clear_mana(me, 1, true)
							local r_cost_s = (rearm and Ability.GetLevel(rearm) >= 1) and (Ability.GetManaCost(rearm) or 100) or 100
							local k_cost_s = Ability.GetManaCost(keen) or 75
							if avail_m < mana_req_s and not H.in_fountain(me) and fpos then
								f.retreating_home = true
								H.set_farm_target(nil, now)
								return
							elseif H.can_cast(keen, me) then
								if H.step_safe_for_tp(me, now) then return end
								if H.cast_keen_smart(me, keen, anchor, anchor_key, anchor_ent, now) then
									f.keen_try = { key = anchor_key, at = now }
									f.tp_started_at = now
									f.cast_lock_until = now + 0.30
									f.next_order_at = now + 0.42
									f.target_badge = "TP STACK"
									return
								end
							elseif need_rearm and rearm and H.can_cast(rearm, me) then
								local rlvl_sr = Ability.GetLevel(rearm) or 1
								local rch_sr = (rlvl_sr == 3) and 1.25 or ((rlvl_sr == 2) and 2.0 or 2.75)
								if H.get_avail_mana(me, rch_sr + 0.8) >= (r_cost_s + k_cost_s) then
									if H.step_safe_for_tp(me, now) then return end
									if H.start_rearm_cast(me, rearm, now, "tnk_farm") then
										f.cast_lock_until = now + 0.30
										f.next_order_at = now + 0.42
										f.target_badge = "Rearm->TP"
										return
									end
								end
							end
						end
					end
					local blink_s = H.find_blink(me)
					local ms_st = math.max(280, NPC.GetMoveSpeed(me) or 310)
					local blk_save_st = (blink_s and H.can_cast(blink_s, me)) and 1100 or 0
					local walk_eta_st = math.max(0, d_stand - blk_save_st) / ms_st
					if (not can_tp_st) and (sec + walk_eta_st) > 53.4 then
						H.set_farm_target(nil, now)
						f.next_decide_at = 0
						return
					end
					if ui.blink_travel and ui.blink_travel:Get() and blink_s and H.can_cast(blink_s, me) and d_stand >= 480 and sec >= 49.5 then
						local bpos = (d_stand <= 1150) and tgt.stand_pos or me_pos:Extend2D(tgt.stand_pos, 1120)
						if H.is_traversable_clean(bpos) and H.eval_risk_at(bpos, now) < 85 and H.cast_pos(me, blink_s, bpos) then
							f.next_order_at = now + 0.14
							return
						end
					end
					H.move_to_smart(me, tgt.stand_pos, now)
					f.next_order_at = now + 0.18
					return
				end
				local c1_s, c2_s = pr.c1, pr.c2
				local st1 = (c1_s and c1_s.jcm and c1_s.jcm.stacks_cache and c1_s.jcm.stacks_cache.count) or 1
				local st2 = (c2_s and c2_s.jcm and c2_s.jcm.stacks_cache and c2_s.jcm.stacks_cache.count) or 1
				local max_st = math.max(st1, st2)
				local cast_sec = (max_st >= 3) and 51.2 or ((max_st == 2) and 51.7 or 52.2)
				f.target_badge = "STACK :" .. tostring(math.floor(cast_sec))
				local march_st = NPC.GetAbility(me, "tinker_march_of_the_machines")
				if march_st and not Ability.IsReady(march_st) and rearm and Ability.GetLevel(rearm) >= 1 and H.can_cast(rearm, me) and sec < (cast_sec - 0.5) then
					local rlvl_s = Ability.GetLevel(rearm)
					local rch_s = (rlvl_s == 3) and 1.25 or ((rlvl_s == 2) and 2.0 or 2.75)
					if (sec + rch_s + 0.35) <= 53.6 and H.start_rearm_cast(me, rearm, now, "tnk_farm") then
						f.cast_lock_until = now + 0.30
						f.next_order_at = now + 0.34
						return
					end
				end
				if sec > 53.9 then
					H.set_farm_target(nil, now)
					f.next_decide_at = 0
					return
				end
				if sec >= cast_sec and sec <= 53.9 then
					if march_st and H.can_cast(march_st, me) then
						local dvec = pr.stack_dir or pr.dirs[1]
						local off = dvec.off or pr.cast_off or K.MARCH_PAIR_CAST_OFFSET
						local cp = Vector(me_pos.x + dvec.x * off, me_pos.y + dvec.y * off, me_pos.z)
						if H.cast_pos(me, march_st, cp, true, "tnk_farm") then
							H.record_march(me, cp, now)
							f.stack_phase = "PULL"
							f.cast_lock_until = now + 0.48
							f.next_order_at = now + 0.48
							return
						end
					elseif sec >= 53.6 then
						f.stack_phase = "AGGRO"
					end
				end
				return
			end
			if f.stack_phase == "PULL" then
				f.target_badge = "PULL x2"
				local pull_dest = tgt.pull_pos or pr.pull_pos or fpos
				local d_pull = pull_dest and H.dist2d(me_pos, pull_dest) or 0
				if pull_dest and d_pull >= 420 and now >= (f.mobility_lock_until or 0) and (sec >= 52.5 or sec < 0.2) and H.eval_risk_at(me_pos, now) < 55 then
					local turrets_s = NPC.GetAbility(me, "tinker_deploy_turrets")
					local t_cost_s = turrets_s and (Ability.GetManaCost(turrets_s) or 100) or 100
					local k_cost_p = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0
					if turrets_s and H.can_cast(turrets_s, me) and avail_m >= (t_cost_s + k_cost_p) then
						local jd_st = H.get_turret_jump_dist(me)
						local land_400 = me_pos:Extend2D(pull_dest, jd_st)
						if H.is_traversable_clean(land_400) and H.is_line_traversable(me_pos, land_400) and not H.is_inside_any_camp_box(land_400, 50) then
							local px, py = H.norm2d(pull_dest.x - me_pos.x, pull_dest.y - me_pos.y)
							local cast_pt = H.vec_ground(me_pos.x - px * 105, me_pos.y - py * 105, me_pos.z)
							if H.cast_pos(me, turrets_s, cast_pt, true, "tnk_farm") then
								f.mobility_lock_until = now + 1.15
								f.cast_lock_until = now + 0.54
								f.next_order_at = now + 0.58
								return
							end
						end
					end
				end
				local camp_ref_st = (pr.c1 and pr.c2) and Vector((pr.c1.pos.x + pr.c2.pos.x) * 0.5, (pr.c1.pos.y + pr.c2.pos.y) * 0.5, me_pos.z) or nil
				if H.try_pull_early_transition(me, me_pos, tgt, pull_dest, d_pull, camp_ref_st, sec, avail_m, rearm, keen, now) then return end
				if H.try_neutral_mobility(me, me_pos, pull_dest, d_pull, now) then return end
				H.move_to_smart(me, pull_dest, now)
				f.next_order_at = now + 0.18
				return
			end
		end

		local creeps = H.get_camp_live_creeps(tgt.camp)
		local vis = FogOfWar.IsPointVisible(tgt.camp.pos)
		local stacks = (tgt.camp.jcm and tgt.camp.jcm.stacks_cache and tgt.camp.jcm.stacks_cache.count) or math.max(1, math.floor(#creeps / 3))
		local pull_sec = ((tgt.camp.tier == 3) and 53.6 or 54.2) - math.min(1.0, math.max(0, stacks - 1) * 0.5)

		if not f.stack_phase or f.stack_phase == "WAIT" then
			f.stack_phase = "WAIT"
			f.target_badge = "WAIT :" .. tostring(math.floor(pull_sec))
			if vis and #creeps == 0 and (not tgt.camp.jcm or tgt.camp.jcm.is_farmed_) then
				H.mark_camp_cleared(tgt.camp.id, now, 0)
				H.set_farm_target(nil, now)
				return
			end
			if sec >= pull_sec and sec <= 55.4 then
				f.stack_phase = "AGGRO"
			else
				if d_stand > 115 then
					H.move_to_smart(me, tgt.stand_pos, now)
					f.next_order_at = now + 0.20
				end
				return
			end
		end

		if f.stack_phase == "AGGRO" then
			f.target_badge = "AGGRO"
			if #creeps == 0 then
				if sec < 54.5 then
					H.move_to_smart(me, tgt.camp.pos:Extend2D(me_pos, 320), now)
					f.next_order_at = now + 0.20
				else
					H.set_farm_target(nil, now)
				end
				return
			end
			if f.stack_hit_at == 0 then
				local cr = nil
				local cr_pos = nil
				local best_cd = 99999
				for ci = 1, #creeps do
					local u = creeps[ci]
					local up = u and Entity.GetAbsOrigin(u) or nil
					if up then
						local dcr = H.dist2d(me_pos, up)
						if dcr < best_cd then
							best_cd = dcr
							cr = u
							cr_pos = up
						end
					end
				end
				if cr and cr_pos then
					local my_arng = H.get_attack_range(me)
					if H.dist2d(me_pos, cr_pos) <= (my_arng - 10) then
						f.stack_proj_launched = false
						H.attack_target(me, cr)
						f.stack_hit_at = now
						f.stack_creep = cr
						f.stack_creep_origin = cr_pos
						f.next_order_at = now + 0.12
					else
						H.move_to_smart(me, cr_pos:Extend2D(me_pos, my_arng - 35), now)
						f.next_order_at = now + 0.12
					end
				end
				return
			else
				local sc_pos = (f.stack_creep and Entity.IsAlive(f.stack_creep)) and Entity.GetAbsOrigin(f.stack_creep) or nil
				local moved = (sc_pos and f.stack_creep_origin) and (H.dist2d(sc_pos, f.stack_creep_origin) >= 18) or false
				if f.stack_proj_launched or moved or (now - f.stack_hit_at) >= 0.55 or sec >= 54.8 then
					f.stack_phase = "PULL"
				else
					return
				end
			end
		end

		f.stack_phase = "PULL"
		f.target_badge = "PULL"
		local pull_sg = tgt.pull_pos or fpos
		local d_pull_sg = pull_sg and H.dist2d(me_pos, pull_sg) or 0
		if H.try_pull_early_transition(me, me_pos, tgt, pull_sg, d_pull_sg, tgt.camp and tgt.camp.pos or nil, sec, avail_m, rearm, keen, now) then return end
		H.move_to_smart(me, pull_sg, now)
		f.next_order_at = now + 0.18
		return
	end

	local aa_locked = f.finishing_aa and ((f.aa_target and Entity.IsAlive(f.aa_target)) or (f.aa_last_pos and (now - (f.aa_since or 0)) < 2.2)) and H.dist2d(me_pos, tgt.stand_pos) <= 900
	local eff_tol = (f.fsm == "FARM" and (f.arrived_at or 0) > 0) and (arrive_tol + 95) or arrive_tol
	local arrived = aa_locked or H.is_in_cast_zone(me_pos, tgt, d_stand, eff_tol, me, now)

	if not arrived then
		f.fsm = "TRAVEL"
		f.status_text = L("tnk_pill_travel")
		f.target_badge = "~" .. (tgt.label or "")
		local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
		local m_cost = march and (Ability.GetManaCost(march) or 120) or 120
		local r_cost = (rearm and Ability.GetLevel(rearm) >= 1) and (Ability.GetManaCost(rearm) or 100) or 100
		local k_cost = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0

		local real_m_tr = H.get_avail_mana(me, 8.0, true)
		if tgt.kind ~= "lane" and d_stand > 650 and now >= (f.lane_hijack_cd or 0) and (not ui.farm_mode or ui.farm_mode:Get() ~= 1) and real_m_tr >= (H.calc_clear_mana(me, 1, false) + 15) and not H.in_fountain(me) then
			local fpos_i = H.get_fountains(me)
			local caut_i = ui.caution_level and ui.caution_level:Get() or 1
			local max_r_i = (caut_i == 0) and 65 or ((caut_i == 2) and 24 or 40)
			local tws_i0 = H.update_towers(me, now)
			local near_w = H.collect_lane_waves(me, now)
			for wi = 1, #near_w do
				local w = near_w[wi]
				if H.dist2d(me_pos, w.pos) <= 1750 and w.stand_pos and H.dist2d(me_pos, w.stand_pos) <= 1200 and (w.risk or 999) <= max_r_i and H.is_lane_wave_safe(me, w.pos, w.stand_pos, tws_i0, now) and H.is_tp_dest_safe(me, w.stand_pos, now, false) then
					local w_hp, w_cnt = 0, 0
					if w.creeps then
						for ci = 1, #w.creeps do
							local cu = w.creeps[ci]
							if cu and Entity.IsAlive(cu) then
								w_cnt = w_cnt + 1
								w_hp = w_hp + (Entity.GetHealth(cu) or 0)
							end
						end
					end
					if w_cnt >= 3 and w_hp >= 750 then
						f.lane_hijack_cd = now + 4.0
						H.set_farm_target({
							kind = "lane",
							id = w.id,
							lane = w.lane,
							pos = w.pos,
							stand_pos = w.stand_pos,
							keen_pos = nil,
							use_tp = false,
							marches_needed = 2,
							gps = 999,
							label = "2W",
						}, now)
						f.next_order_at = now + 0.08
						return
					end
				end
			end
			if ui.precast_wave and ui.precast_wave:Get() and H.dota_time(now) >= 30 then
				local tws_i = H.update_towers(me, now)
				local cur_ln = 2
				if (me_pos.y - me_pos.x) > 2800 then cur_ln = 1
				elseif (me_pos.x - me_pos.y) > 2800 then cur_ln = 3 end
				if not f.lane_disabled[cur_ln] and not (f.lane_suppress and f.lane_suppress[cur_ln] and now < f.lane_suppress[cur_ln]) and not H.is_side_lane_locked(cur_ln, me_pos, tws_i, now, 4) and not H.ally_lane_blocked(me, me_pos) then
					local m_ep, m_eta, m_clash = H.detect_ally_mirror_wave(me, cur_ln, me_pos, now)
					local max_w_i = (ui.precast_max_wait and ui.precast_max_wait:Get()) or 9.0
					if m_ep and m_clash and m_eta <= math.min(6.5, max_w_i) and H.dist2d(me_pos, m_clash) <= 2100 and not H.has_active_march_at(m_clash, now) then
						local stand_i = H.find_stealth_lane_stand(me, m_clash, fpos_i, max_r_i, now, nil)
						if stand_i and H.dist2d(me_pos, stand_i) <= 1200 and H.eval_risk_at(stand_i, now) <= max_r_i and H.is_lane_wave_safe(me, m_clash, stand_i, tws_i, now) then
							H.set_farm_target({
								kind = "lane",
								id = "lane_" .. tostring(cur_ln),
								lane = cur_ln,
								pos = m_clash,
								stand_pos = stand_i,
								keen_pos = nil,
								use_tp = false,
								marches_needed = 2,
								gps = 999,
								label = "PRE-WAVE",
							}, now)
							f.next_order_at = now + 0.08
							return
						end
					end
				end
			end
		end

		local tp_rearm_min = (tgt.kind == "lane" and tgt.use_tp) and 1450 or 1850
		local allow_rearm_tp = (d_stand > tp_rearm_min) and not (tgt.kind == "lane" and (now - (f.tp_started_at or -999)) < 7.5 and d_stand <= 2250)
		local anchor, tp_eta, anchor_key, need_rearm, anchor_ent = H.select_keen_anchor(me, tgt.stand_pos, now, allow_rearm_tp)
		if anchor then
			local m_plan = math.max(1, tgt.marches_needed or 1)
			local mana_req = tgt.multi_trip and H.calc_clear_mana(me, math.min(2, m_plan), true) or H.calc_clear_mana(me, m_plan, true)
			if real_m_tr < mana_req and not H.in_fountain(me) and fpos then
				f.retreating_home = true
				H.set_farm_target(nil, now)
				return
			elseif keen and H.can_cast(keen, me) then
				if tgt.kind ~= "lane" and not H.in_fountain(me) and march and H.can_cast(march, me) and avail_m >= (m_cost + k_cost + 120) and (not ui.farm_mode or ui.farm_mode:Get() ~= 1) then
					local near_lc = NPCs.InRadius(me_pos, 920, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY, false, true) or {}
					local lc_n, lc_hp, sx_l, sy_l = 0, 0, 0, 0
					for li = 1, #near_lc do
						local lu = near_lc[li]
						if lu and Entity.IsAlive(lu) and not Entity.IsDormant(lu) and NPC.IsLaneCreep(lu) and not H.is_siege_creep(lu) then
							local lp = Entity.GetAbsOrigin(lu)
							if lp then
								lc_n = lc_n + 1
								lc_hp = lc_hp + (Entity.GetHealth(lu) or 0)
								sx_l = sx_l + lp.x
								sy_l = sy_l + lp.y
							end
						end
					end
					if lc_n >= 2 and lc_hp >= 320 and not H.has_active_march_at(Vector(sx_l / lc_n, sy_l / lc_n, me_pos.z), now) then
						local bx_l, by_l = H.norm2d((sx_l / lc_n) - me_pos.x, (sy_l / lc_n) - me_pos.y)
						local aim_l = Vector(me_pos.x + bx_l * 240, me_pos.y + by_l * 240, me_pos.z)
						if H.cast_pos(me, march, aim_l, true, "tnk_farm") then
							H.record_march(me, aim_l, now)
							f.cast_lock_until = now + 0.50
							f.next_order_at = now + 0.50
							f.farm_last_action_at = now
							f.target_badge = "1W->TP"
							return
						end
					end
				end
				if tgt.kind == "lane" and not tgt.pre_wave_tp and tgt.pos then
					local chk_tp_l = NPCs.InRadius(tgt.pos, 1050, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY, false, true) or {}
					local tp_lc_n, tp_lc_hp = 0, 0
					for li = 1, #chk_tp_l do
						local lu = chk_tp_l[li]
						if lu and Entity.IsAlive(lu) and not Entity.IsDormant(lu) and NPC.IsLaneCreep(lu) and not H.is_siege_creep(lu) then
							tp_lc_n = tp_lc_n + 1
							tp_lc_hp = tp_lc_hp + (Entity.GetHealth(lu) or 0)
						end
					end
					if tp_lc_n < 3 or tp_lc_hp < 850 then
						H.set_farm_target(nil, now)
						f.next_decide_at = 0
						return
					end
				end
				if H.step_safe_for_tp(me, now) then return end
				if H.cast_keen_smart(me, keen, anchor, anchor_key, anchor_ent, now) then
					f.keen_try = { key = anchor_key, at = now }
					f.tp_started_at = now
					f.cast_lock_until = now + 0.30
					f.next_order_at = now + 0.42
					f.farm_last_action_at = now
					f.target_badge = "TP"
					return
				end
			elseif need_rearm and rearm then
				local rlvl_tr = Ability.GetLevel(rearm) or 1
				local rch_tr = (rlvl_tr == 3) and 1.25 or ((rlvl_tr == 2) and 2.0 or 2.75)
				if H.get_avail_mana(me, rch_tr + 0.8) >= (r_cost + k_cost) then
					if H.can_cast(rearm, me) then
						if H.step_safe_for_tp(me, now) then return end
						if H.start_rearm_cast(me, rearm, now, "tnk_farm") then
							f.cast_lock_until = now + 0.30
							f.next_order_at = now + 0.42
							f.farm_last_action_at = now
							f.target_badge = "Rearm->TP"
							return
						end
					elseif rlvl_tr >= 1 and Ability.GetCooldown(rearm) > 0 and Ability.GetCooldown(rearm) <= 5.5 then
						H.step_safe_for_tp(me, now)
						f.farm_last_action_at = now
						f.target_badge = "CD->TP"
						return
					end
				end
			end
		end

		local blink = H.find_blink(me)
		local caut_b = ui.caution_level and ui.caution_level:Get() or 1
		local my_sign_b = (Entity.GetTeamNum(me) == Enum.TeamNum.TEAM_RADIANT) and 1 or -1
		local own_safe_b = (tgt.kind ~= "lane") and ((me_pos.x + me_pos.y) * my_sign_b < 200) and (H.eval_risk_at(me_pos, now) < 20)
		local hold_dark = ui.blink_hold_dark and ui.blink_hold_dark:Get() and state.threat.map_state == "DARK" and not own_safe_b
		local late_lane_d = (H.get_farm_phase(me) == "LATE") and 450 or 780
		local lane_blk_max_r = (caut_b == 2) and 18 or ((caut_b == 0) and 48 or 28)
		local lane_blk_safe = (state.threat.map_state == "FREE") or (state.threat.map_state == "CAUTIOUS" and caut_b <= 1 and H.eval_risk_at(me_pos, now) < lane_blk_max_r and H.eval_risk_at(tgt.stand_pos, now) < lane_blk_max_r)
		local blink_ok_dist = (tgt.kind ~= "lane") and (d_stand >= 380) or (d_stand >= late_lane_d and lane_blk_safe)
		local dark_blk_ok = (not hold_dark) or (tgt.kind ~= "lane" and d_stand >= 900)
		local max_blk_risk = (tgt.kind == "lane") and lane_blk_max_r or 85
		if ui.blink_travel and ui.blink_travel:Get() and blink and H.can_cast(blink, me) and now >= (f.mobility_lock_until or 0) and blink_ok_dist and dark_blk_ok then
			local sec_b = H.dota_time(now) % 60
			local guard_box = (sec_b >= 52.0 or sec_b <= 0.8)
			local bpos = (d_stand <= 1150) and tgt.stand_pos or me_pos:Extend2D(tgt.stand_pos, 1120)
			if guard_box and H.is_inside_any_camp_box(bpos, 55) then
				local bx_b, by_b = H.norm2d(tgt.stand_pos.x - me_pos.x, tgt.stand_pos.y - me_pos.y)
				local try_d = { math.min(d_stand, 1120), 940, 760, 580 }
				local try_a = { 0, 0.30, -0.30, 0.60, -0.60 }
				local safe_b = nil
				for di = 1, #try_d do
					if safe_b then break end
					for ai = 1, #try_a do
						local ca, sa = math.cos(try_a[ai]), math.sin(try_a[ai])
						local cand_b = H.vec_ground(me_pos.x + (bx_b * ca - by_b * sa) * try_d[di], me_pos.y + (bx_b * sa + by_b * ca) * try_d[di], me_pos.z)
						if H.is_traversable_clean(cand_b) and not H.is_inside_any_camp_box(cand_b, 55) and H.eval_risk_at(cand_b, now) < max_blk_risk then
							safe_b = cand_b
							break
						end
					end
				end
				bpos = safe_b
			end
			local lane_b_ok = (tgt.kind ~= "lane") or (bpos and H.is_tp_dest_safe(me, bpos, now, false) and (((bpos.x + bpos.y) * my_sign_b <= 300) or state.threat.map_state == "FREE"))
			if bpos and lane_b_ok and H.is_traversable_clean(bpos) and (not guard_box or not H.is_inside_any_camp_box(bpos, 55)) and H.eval_risk_at(bpos, now) < max_blk_risk then
				if H.cast_pos(me, blink, bpos) then
					f.mobility_lock_until = now + 0.45
					f.next_order_at = now + 0.14
					f.farm_last_action_at = now
					return
				end
			end
		end

		if H.try_neutral_mobility(me, me_pos, tgt.stand_pos, d_stand, now) then return end
		if H.try_turret_travel_jump(me, me_pos, tgt, d_stand, avail_m, now) then return end

		H.move_to_smart(me, tgt.stand_pos, now)
		f.next_order_at = now + 0.16
		return
	end

	f.fsm = "FARM"
	f.kite_until = 0
	f.kite_pos = nil
	if tgt.kind == "pair" then
		f.status_text = L("tnk_pill_double")
	elseif tgt.kind == "lane" then
		f.status_text = L("tnk_pill_lane")
		f.lane_stand_locked = true
	else
		f.status_text = L("tnk_pill_camp")
	end
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	local mlvl_cur = march and Ability.GetLevel(march) or 1
	if (f.arrived_at or 0) <= 0 then
		f.arrived_at = now
		f.farm_last_action_at = now
		local pl_ar = Players.GetLocal()
		local tp_ar = pl_ar and Player.GetTeamPlayer and Player.GetTeamPlayer(pl_ar) or nil
		f.pair_lh_start = tp_ar and (tp_ar.lasthit_count or 0) or 0
		local dt_cur = H.dota_time(now)
		local sec_cur = dt_cur % 60
		local wait_spawn = (dt_cur >= 52 and sec_cur >= 52.5 and tgt.pre_respawn)
		if tgt.kind == "pair" and tgt.pair then
			local c1, c2 = tgt.pair.c1, tgt.pair.c2
			local cl1 = (not wait_spawn) and H.is_camp_cleared(c1, now)
			local cl2 = (not wait_spawn) and H.is_camp_cleared(c2, now)
			if cl1 then
				f.committed_q1 = 0
			else
				local e1 = H.estimate_fog_camp_clear(me, c1, now, wait_spawn)
				local st1_q = (e1 and e1.stacks) or 1
				local min_q1 = (c1.tier == 3 and (st1_q >= 2 and 5 or 4)) or (c1.tier == 2 and 3) or (c1.tier == 1 and 2) or (mlvl_cur < 4 and 2 or 1)
				f.committed_q1 = e1 and math.max(e1.marches_needed, min_q1) or min_q1
			end
			if cl2 then
				f.committed_q2 = 0
			else
				local e2 = H.estimate_fog_camp_clear(me, c2, now, wait_spawn)
				local st2_q = (e2 and e2.stacks) or 1
				local min_q2 = (c2.tier == 3 and (st2_q >= 2 and 5 or 4)) or (c2.tier == 2 and 3) or (c2.tier == 1 and 2) or (mlvl_cur < 4 and 2 or 1)
				f.committed_q2 = e2 and math.max(e2.marches_needed, min_q2) or min_q2
			end
			f.committed_q = math.max(f.committed_q1, f.committed_q2)
		elseif tgt.kind == "camp" and tgt.camp then
			local ec = H.estimate_fog_camp_clear(me, tgt.camp, now, wait_spawn)
			local min_qc = (tgt.camp.tier == 3 and 4) or (tgt.camp.tier == 2 and 3) or (tgt.camp.tier == 1 and 2) or (mlvl_cur < 4 and 2 or 1)
			f.committed_q = ec and math.max(ec.marches_needed, min_qc) or min_qc
		end
	end

	if (now - (f.farm_last_action_at or now)) > 3.5 then
		H.set_farm_target(nil, now)
		f.next_decide_at = 0
		return
	end

	local live_creeps = {}
	local pair_fog_needed = 0
	local both_visible = true
	local res = nil
	if tgt.kind == "camp" then
		live_creeps = H.get_camp_live_creeps(tgt.camp)
		both_visible = FogOfWar.IsPointVisible(tgt.camp.pos)
		if #live_creeps == 0 and not both_visible then
			pair_fog_needed = math.max(0, (f.committed_q or 2) - (f.casts_done or 0))
		end
	elseif tgt.kind == "pair" then
		local unseen_pos = nil
		live_creeps, res, pair_fog_needed, both_visible, unseen_pos = H.analyze_pair_creeps(me, tgt, me_pos, now)
		local hero_lvl_f = (NPC.GetCurrentLevel and NPC.GetCurrentLevel(me)) or 1
		local need_safe_tri = (hp_frac < 0.65) or (hero_lvl_f < 16) or (#live_creeps >= 8 and (hero_lvl_f < 22 or hp_frac < 0.78))
		if tgt.pair and tgt.pair.stand_pos_safe and need_safe_tri then
			if not tgt.use_safe_stand then
				tgt.use_safe_stand = true
				tgt.stand_pos = tgt.pair.stand_pos_safe
			end
			if H.dist2d(me_pos, tgt.pair.stand_pos_safe) > 165 then
				f.fsm = "TRAVEL"
				f.arrived_at = 0
				if H.try_neutral_emergency_escape(me, me_pos, now, false) then return end
				H.move_to_smart(me, tgt.pair.stand_pos_safe, now)
				f.next_order_at = now + 0.18
				f.farm_last_action_at = now
				return
			end
		end
	elseif tgt.kind == "lane" then
		local my_team = Entity.GetTeamNum(me)
		local near_ec = NPCs.InRadius(tgt.pos, 1100, my_team, Enum.TeamType.TEAM_ENEMY, false, true) or {}
		for i = 1, #near_ec do
			local u = near_ec[i]
			if u and Entity.IsAlive(u) and NPC.IsLaneCreep(u) and not H.is_siege_creep(u) then
				live_creeps[#live_creeps + 1] = u
			end
		end
	end

	if #live_creeps == 0 and pair_fog_needed == 0 then
		local dt_now = H.dota_time(now)
		local sec_now = dt_now % 60
		local cur_min = math.floor(dt_now / 60)
		local m_cost_w = march and (Ability.GetManaCost(march) or 120) or 120
		local r_cost_w = (rearm and Ability.GetLevel(rearm) >= 1) and (Ability.GetManaCost(rearm) or 100) or 100
		local k_cost_w = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0
		local march_r_w = march and Ability.IsReady(march) or false
		local keen_r_w = keen and Ability.GetLevel(keen) >= 1 and Ability.IsReady(keen) or true
		local is_anc_w = (tgt.kind == "pair" and tgt.pair and (tgt.pair.c1.tier == 3 or tgt.pair.c2.tier == 3)) or (tgt.kind == "camp" and tgt.camp and tgt.camp.tier == 3)
		local need_w_cnt = is_anc_w and 3 or 2
		local has_2w_m = avail_m >= (m_cost_w * need_w_cnt + r_cost_w * (need_w_cnt - (march_r_w and 1 or 0)) + k_cost_w)
		local pre_win = (tgt.pre_respawn and sec_now >= 52.5 and sec_now <= 59.99) or (sec_now >= 57.5 and sec_now <= 59.99 and has_2w_m)
		local post_grace = (sec_now <= 1.6 and f.waited_respawn_min and f.waited_respawn_min >= 0 and cur_min == (f.waited_respawn_min + 1))
		if (tgt.kind == "camp" or tgt.kind == "pair") and dt_now >= 52 and hp_frac >= 0.45 and (pre_win or post_grace) then
			if pre_win then
				f.waited_respawn_min = cur_min
				f.waited_respawn_at = now
			end
			f.farm_last_action_at = now
			if pre_win and ui.wait_precast and ui.wait_precast:Get() and sec_now >= 58.9 and sec_now <= 59.95 and (f.pre_spawn_cast_min or -1) ~= cur_min and march and H.can_cast(march, me) and avail_m >= (m_cost_w + k_cost_w) then
				local pre_aim = nil
				local p_dirs_w = (tgt.kind == "pair" and tgt.pair) and ((tgt.use_safe_stand and tgt.pair.dirs_safe) or tgt.pair.dirs) or nil
				if p_dirs_w and p_dirs_w[1] then
					local dv = p_dirs_w[1]
					local poff = dv.off or (tgt.use_safe_stand and tgt.pair.cast_off_safe) or tgt.pair.cast_off or K.MARCH_PAIR_CAST_OFFSET
					pre_aim = Vector(me_pos.x + dv.x * poff, me_pos.y + dv.y * poff, me_pos.z)
				elseif tgt.pos then
					local bx_p, by_p = H.norm2d(tgt.pos.x - me_pos.x, tgt.pos.y - me_pos.y)
					pre_aim = Vector(me_pos.x + bx_p * 140, me_pos.y + by_p * 140, me_pos.z)
				end
				if pre_aim and H.cast_pos(me, march, pre_aim) then
					H.record_march(me, pre_aim, now)
					f.pre_spawn_cast_min = cur_min
					f.casts_done = 1
					f.cast_dir_idx = 1
					if tgt.kind == "pair" then
						f.pair_cast_idx = 1
						f.pair_casts_done = 1
						f.pair_march_at = now
					end
					f.plan_locked = false
					f.cast_lock_until = now + 0.54
					f.next_order_at = now + 0.54
					f.target_badge = "PRE :00"
					if ui.debug and ui.debug:Get() then
						H.log_dbg("[PRE:00] cast March #1 at :" .. string.format("%.1f", sec_now) .. " on " .. tostring(tgt.id))
					end
					return
				end
			end
			local rlvl_w = (rearm and Ability.GetLevel(rearm)) or 1
			local rch_w = (rlvl_w == 3) and 1.25 or ((rlvl_w == 2) and 2.0 or 2.75)
			local need_pre_rearm = (march and not march_r_w) or ((not keen_r_w) and pre_win and (sec_now + rch_w) <= 59.6)
			if need_pre_rearm and rearm and Ability.GetLevel(rearm) >= 1 and H.can_cast(rearm, me) and avail_m >= (r_cost_w + m_cost_w + k_cost_w) then
				if H.start_rearm_cast(me, rearm, now, "tnk_farm") then
					f.target_badge = "Rearm :00"
					f.cast_lock_until = now + 0.30
					f.next_order_at = now + 0.36
					return
				end
			end
			f.target_badge = "WAIT :00"
			return
		end
		f.finishing_aa = false
		f.aa_target = nil
		f.aa_last_pos = nil
		if tgt.kind == "lane" then
			if H.try_prewave_lane(me, tgt, me_pos, now) then
				return
			end
			if tgt.pre_wave_tp and (f.casts_done or 0) == 0 and (tgt.pre_wave_until or 0) > now and (tgt.pre_wave_until - now) <= 7.0 then
				f.farm_last_action_at = now
				f.target_badge = "WAIT WAVE"
				return
			end
			local dt_cl = H.dota_time(now)
			local cb_cl = H.lane_wave_bucket(me, tgt.lane, tgt.pos, dt_cl)
			if cb_cl >= 0 and f.last_lane_bucket then f.last_lane_bucket[tgt.lane] = cb_cl end
			f.lane_suppress[tgt.lane] = now + 2.5
			f.last_cleared_kind = "lane"
			f.last_cleared_lane = tgt.lane or 0
			f.last_cleared_at = now
			H.set_farm_target(nil, now)
			f.next_decide_at = 0
			return
		elseif tgt.kind == "camp" or tgt.kind == "pair" then
			local dying_t = ((f.casts_done or 0) > 0) and 9.0 or 0
			if tgt.kind == "camp" then H.mark_camp_cleared(tgt.camp.id, now, dying_t) end
			if tgt.kind == "pair" then
				H.mark_camp_cleared(tgt.pair.c1.id, now, dying_t)
				H.mark_camp_cleared(tgt.pair.c2.id, now, dying_t)
			end
			f.last_cleared_kind = tgt.kind
			f.last_cleared_lane = 0
			f.last_cleared_at = now
			H.set_farm_target(nil, now)
			f.next_decide_at = 0
			return
		end
		return
	end

	if (tgt.kind == "camp" or tgt.kind == "pair") and f.waited_respawn_min and f.waited_respawn_min >= 0 then
		local cur_min_s = math.floor(H.dota_time(now) / 60)
		if cur_min_s > f.waited_respawn_min then
			local kept_pre = (f.pre_spawn_cast_min == f.waited_respawn_min)
			f.waited_respawn_min = -1
			f.waited_respawn_at = 0
			tgt.pre_respawn = false
			f.casts_done = kept_pre and 1 or 0
			f.pair_casts_done = kept_pre and 1 or 0
			f.pair_seen_c1 = false
			f.pair_seen_c2 = false
			f.committed_q = 0
			f.committed_q1 = 0
			f.committed_q2 = 0
			f.plan_locked = false
			f.arrived_at = 0
			if tgt.kind == "camp" and tgt.camp then
				f.cleared[tgt.camp.id] = nil
				f.camp_dying_until[tgt.camp.id] = nil
			elseif tgt.kind == "pair" and tgt.pair then
				f.cleared[tgt.pair.c1.id] = nil
				f.cleared[tgt.pair.c2.id] = nil
				f.camp_dying_until[tgt.pair.c1.id] = nil
				f.camp_dying_until[tgt.pair.c2.id] = nil
			end
		end
	end

	if (tgt.kind == "camp" or tgt.kind == "pair") and H.try_neutral_emergency_escape(me, me_pos, now, false) then
		return
	end

	if (tgt.kind == "camp" or tgt.kind == "pair") and H.step_away_from_eggs(me, me_pos, tgt, now, fpos) then
		return
	end

	if (tgt.kind == "camp" or tgt.kind == "pair") and #live_creeps > 0 and not (march and H.can_cast(march, me)) and now >= (f.camp_kite_cd or 0) then
		local is_anc_k = (tgt.kind == "pair" and tgt.pair and (tgt.pair.c1.tier == 3 or tgt.pair.c2.tier == 3)) or (tgt.kind == "camp" and tgt.camp and tgt.camp.tier == 3)
		local is_late_k = (H.get_farm_phase(me) == "LATE")
		local kite_hp = math.max((ui.camp_kite_hp and ui.camp_kite_hp:Get() or 58) / 100.0, (is_anc_k and not is_late_k) and 0.72 or 0.50)
		local in_tornado = NPC.HasModifier(me, "modifier_enraged_wildkin_tornado")
		if in_tornado or hp_frac < kite_hp or (not is_late_k and hp_frac < 0.85) then
			local closest_np = nil
			local closest_nd = 99999
			for i = 1, #live_creeps do
				local np = Entity.GetAbsOrigin(live_creeps[i])
				if np then
					local nd = H.dist2d(me_pos, np)
					if nd < closest_nd then
						closest_nd = nd
						closest_np = np
					end
				end
			end
			local near_lim_k = is_anc_k and 340 or 215
			local low_lim_k = is_anc_k and 460 or 300
			if closest_np and (in_tornado or (not is_late_k and closest_nd < near_lim_k) or (hp_frac < kite_hp and closest_nd < low_lim_k)) then
				local sec_k = H.dota_time(now) % 60
				local bx_k, by_k = H.norm2d(me_pos.x - closest_np.x, me_pos.y - closest_np.y)
				local angs_k = { 0, 0.55, -0.55 }
				local chosen_k = nil
				for ai = 1, #angs_k do
					local a = angs_k[ai]
					local ca, sa = math.cos(a), math.sin(a)
					local cand_k = H.vec_ground(me_pos.x + (bx_k * ca - by_k * sa) * 220, me_pos.y + (bx_k * sa + by_k * ca) * 220, me_pos.z)
					if H.is_traversable_clean(cand_k) and H.dist2d(cand_k, tgt.stand_pos) <= 480 and (sec_k < 51.0 or not H.is_inside_any_camp_box(cand_k, 45)) then
						chosen_k = cand_k
						break
					end
				end
				if not chosen_k and fpos then
					local fb_k = me_pos:Extend2D(fpos, 220)
					if H.is_traversable_clean(fb_k) and H.dist2d(fb_k, tgt.stand_pos) <= 480 and (sec_k < 51.0 or not H.is_inside_any_camp_box(fb_k, 45)) then
						chosen_k = fb_k
					end
				end
				if chosen_k then
					H.move_to_smart(me, chosen_k, now)
					f.camp_kite_cd = now + 1.40
					f.next_order_at = now + 0.24
					f.farm_last_action_at = now
					return
				end
			end
		end
	end

	if not res then
		if #live_creeps > 0 then
			res = H.analyze_creeps_clear(me, live_creeps, now, tgt.kind)
		else
			res = { marches_needed = pair_fog_needed, finisher = nil, fin_target = nil, overkill_ratio = 0, alive_count = 0, label = tostring(pair_fog_needed) .. "W" }
		end
	end
	if pair_fog_needed > (res.marches_needed or 0) then
		res.marches_needed = pair_fog_needed
	end
	if tgt.kind == "lane" and (f.casts_done or 0) >= 2 and #live_creeps <= 6 then
		local all_cov = true
		for ci = 1, #live_creeps do
			local cp_c = Entity.GetAbsOrigin(live_creeps[ci])
			if not cp_c or not H.has_active_march_at(cp_c, now) then
				all_cov = false
				break
			end
		end
		if all_cov then
			res.marches_needed = 0
		end
	end
	if tgt.kind == "lane" and (f.casts_done or 0) >= 1 and H.has_active_march_at(tgt.pos, now) and (res.total_hp or 9999) <= 420 then
		local dt_dl = H.dota_time(now)
		local cb_dl = H.lane_wave_bucket(me, tgt.lane, tgt.pos, dt_dl)
		if cb_dl >= 0 and f.last_lane_bucket then f.last_lane_bucket[tgt.lane] = cb_dl end
		if H.try_prewave_lane(me, tgt, me_pos, now) then
			return
		end
		f.lane_suppress[tgt.lane] = now + 2.5
		f.last_cleared_kind = "lane"
		f.last_cleared_lane = tgt.lane or 0
		f.last_cleared_at = now
		H.set_farm_target(nil, now)
		f.next_decide_at = 0
		return
	end
	if tgt.kind == "lane" and #live_creeps == 1 then
		local lone_hp = res.top_hp or (res.top_unit and Entity.GetHealth(res.top_unit)) or 999
		local skip_lone = (lone_hp <= 260) or ((f.casts_done or 0) >= 1 and lone_hp <= 340) or (H.has_active_march_at(tgt.pos, now) and lone_hp <= 360)
		if not skip_lone and lone_hp <= 360 and res.top_unit and Entity.IsAlive(res.top_unit) then
			local lp = Entity.GetAbsOrigin(res.top_unit)
			if lp then
				local al_near = NPCs.InRadius(lp, 550, Entity.GetTeamNum(me), Enum.TeamType.TEAM_FRIEND, false, true) or {}
				local al_cnt = 0
				for ai = 1, #al_near do
					local au = al_near[ai]
					if au and Entity.IsAlive(au) and NPC.IsLaneCreep(au) then al_cnt = al_cnt + 1 end
				end
				if al_cnt >= 2 then skip_lone = true end
			end
		end
		if skip_lone then
			if H.try_prewave_lane(me, tgt, me_pos, now) then
				return
			end
			f.lane_suppress[tgt.lane] = now + 2.5
			f.last_cleared_kind = "lane"
			f.last_cleared_lane = tgt.lane or 0
			f.last_cleared_at = now
			H.set_farm_target(nil, now)
			f.next_decide_at = 0
			return
		end
	end
	if now >= (f.cast_lock_until or 0) then
		local done_c = f.casts_done or 0
		local need_c = res.marches_needed or 0
		local cand_plan = H.clamp(done_c + need_c, math.max(1, done_c), 5)
		if not f.plan_locked then
			if #live_creeps > 0 and both_visible then
				f.plan_casts = cand_plan
				f.plan_locked = true
			elseif done_c == 0 and need_c > 0 then
				f.plan_casts = cand_plan
			end
		elseif need_c == 0 then
			f.plan_casts = math.max(1, done_c)
		elseif cand_plan < (f.plan_casts or 99) then
			f.plan_casts = cand_plan
		elseif done_c > (f.plan_casts or 0) then
			f.plan_casts = H.clamp(done_c, 1, 5)
		end
	end
	if res.finisher == "aa" then
		f.target_badge = "AA"
	elseif res.finisher == "laser" then
		f.target_badge = "LASER"
	elseif (res.marches_needed or 0) == 0 and (f.casts_done or 0) >= 1 then
		f.target_badge = tostring(f.casts_done) .. "W OK"
	elseif (f.plan_casts or 0) > 0 then
		f.target_badge = tostring(f.casts_done or 0) .. "/" .. tostring(f.plan_casts) .. " W"
	else
		f.target_badge = "WAIT"
	end

	if res.marches_needed == 0 and pair_fog_needed == 0 and not res.finisher then
		local covered = H.pair_is_covered(tgt, now)
		if covered then
			local aa_ok_sl = (tgt.kind ~= "lane") and H.is_aa_allowed(me, (res.alive_count or 0) == 1 and (res.top_hp or 999) <= 300) or false
			local fat_alive_sl = aa_ok_sl and H.has_fat_alive(live_creeps) or false
			local lone_surv = (tgt.kind ~= "lane" and (res.alive_count or 0) == 1)
			local fat_rem = (tgt.kind ~= "lane" and (res.top_hp or 0) > 160)
			local is_anc_sl = (tgt.kind == "pair" and tgt.pair and (tgt.pair.c1.tier == 3 or tgt.pair.c2.tier == 3))
				or (tgt.kind == "camp" and tgt.camp and tgt.camp.tier == 3)
			local is_hard_sl = is_anc_sl or (res.top_unit and H.is_fat_neutral(res.top_unit))
			local is_late_sl = (H.get_farm_phase(me) == "LATE")
			local safe_ovk_req = is_anc_sl and 1.65 or (is_late_sl and (is_hard_sl and 1.55 or 1.38) or ((not aa_ok_sl) and (is_hard_sl and 1.50 or 1.32) or (lone_surv and 1.75 or (fat_rem and 1.55 or 1.35))))
			local pair_min_sl = true
			if tgt.kind == "pair" and tgt.pair and (f.pair_casts_done or 0) < 2 then
				if is_anc_sl then
					pair_min_sl = false
				elseif (not H.is_camp_cleared(tgt.pair.c1, now)) and (not H.is_camp_cleared(tgt.pair.c2, now)) and (res.overkill_ratio or 0) < 1.85 then
					pair_min_sl = false
				end
			end
			local aa_dmg_sl = ((NPC.GetTrueDamage(me) or 45) + (NPC.GetTrueMaximumDamage(me) or 55)) * 0.5
			local aa_cap_sl = aa_ok_sl and (ui.fin_aa_max_hits and ui.fin_aa_max_hits:Get() or 3) or 0
			local hold_for_aa = fat_alive_sl
			if (not hold_for_aa) and aa_cap_sl > 0 and hp_frac >= 0.34 and res.top_unit and Entity.IsAlive(res.top_unit) then
				local thp_sl = Entity.GetHealth(res.top_unit) or 0
				local tpos_sl = Entity.GetAbsOrigin(res.top_unit)
				local rng_sl = lone_surv and (H.get_attack_range(me) + 560) or (H.get_attack_range(me) + 220)
				if thp_sl > 0 and thp_sl <= aa_dmg_sl * aa_cap_sl and tpos_sl and H.dist2d(me_pos, tpos_sl) <= rng_sl then
					hold_for_aa = true
				end
			end
			local safe_leave = (tgt.kind == "lane" and (((f.casts_done or 0) >= 2) or ((res.overkill_ratio or 0) >= 0.95)))
				or (pair_min_sl and (not hold_for_aa) and tgt.kind ~= "lane" and (res.overkill_ratio or 0) >= safe_ovk_req)
			if safe_leave then
				if tgt.kind == "lane" and H.try_prewave_lane(me, tgt, me_pos, now) then
					return
				end
				local dt_lv = H.dota_time(now)
				local sec_lv = dt_lv % 60
				local m_c_lv = march and (Ability.GetManaCost(march) or 120) or 120
				local r_c_lv = (rearm and Ability.GetLevel(rearm) >= 1) and (Ability.GetManaCost(rearm) or 100) or 100
				local k_c_lv = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0
				local m_r_lv = march and Ability.IsReady(march) or false
				if (tgt.kind == "camp" or tgt.kind == "pair") and dt_lv >= 60 and sec_lv >= 57.5 and sec_lv <= 59.99 and hp_frac >= 0.45 and avail_m >= (m_c_lv * 2 + (m_r_lv and 0 or r_c_lv) + k_c_lv) then
					f.waited_respawn_min = math.floor(dt_lv / 60)
					f.waited_respawn_at = now
					f.farm_last_action_at = now
					if march and not m_r_lv and rearm and Ability.GetLevel(rearm) >= 1 and H.can_cast(rearm, me) and avail_m >= (r_c_lv + m_c_lv + k_c_lv) then
						if H.start_rearm_cast(me, rearm, now, "tnk_farm") then
							f.target_badge = "Rearm :00"
							f.cast_lock_until = now + 0.30
							f.next_order_at = now + 0.36
							return
						end
					end
					f.target_badge = "WAIT :00"
					return
				end
				f.finishing_aa = false
				f.aa_target = nil
				f.aa_last_pos = nil
				if tgt.kind == "camp" then
					H.mark_camp_cleared(tgt.camp.id, now, 12.5)
				elseif tgt.kind == "pair" then
					H.mark_camp_cleared(tgt.pair.c1.id, now, 12.5)
					H.mark_camp_cleared(tgt.pair.c2.id, now, 12.5)
				elseif tgt.kind == "lane" then
					local dt_sl = H.dota_time(now)
					local cb_sl = H.lane_wave_bucket(me, tgt.lane, tgt.pos, dt_sl)
					if cb_sl >= 0 and f.last_lane_bucket then f.last_lane_bucket[tgt.lane] = cb_sl end
					f.lane_suppress[tgt.lane] = now + 2.5
				end
				f.last_cleared_kind = tgt.kind
				f.last_cleared_lane = tgt.lane or 0
				f.last_cleared_at = now
				H.set_farm_target(nil, now)
				f.next_decide_at = 0
				return
			end
			if not safe_leave and (not aa_ok_sl) and tgt.kind ~= "lane" and (f.casts_done or 0) < 5 and march and rearm and Ability.GetLevel(rearm) >= 1 then
				res.marches_needed = 1
			else
				f.farm_last_action_at = now
				if aa_ok_sl and tgt.kind ~= "lane" and (hp_frac >= 0.36 or hold_for_aa) and res.top_unit and Entity.IsAlive(res.top_unit) then
					if H.try_camp_aa(me, me_pos, tgt, res.top_unit, live_creeps, now, hp_frac, false) then
						return
					end
				end
				return
			end
		else
			f.finishing_aa = false
			res.marches_needed = 1
			if now >= (f.cast_lock_until or 0) then
				f.plan_casts = H.clamp((f.casts_done or 0) + 1, 1, 5)
			end
			f.target_badge = tostring(f.casts_done or 0) .. "/" .. tostring(f.plan_casts) .. " W"
		end
	end

	if H.try_neutral_farm(me, me_pos, tgt, live_creeps, res.top_unit, now) then return end

	if res.finisher == "shiva" and res.fin_target then
		local shiva = NPC.GetItem(me, "item_shivas_guard", true)
		if shiva and H.cast_no_target(me, shiva) then
			f.finishing_aa = false
			f.next_order_at = now + 0.16
			f.farm_last_action_at = now
			return
		end
	elseif res.finisher == "laser" and res.fin_target and Entity.IsAlive(res.fin_target) and tgt.kind ~= "lane" then
		local laser_f = NPC.GetAbility(me, "tinker_laser")
		if laser_f and H.can_cast(laser_f, me) then
			local l_rng_f = 600 + H.get_cast_range_bonus(me)
			local tp_lf = Entity.GetAbsOrigin(res.fin_target)
			if tp_lf then
				local d_lf = H.dist2d(me_pos, tp_lf)
				if d_lf <= (l_rng_f + 20) then
					if H.cast_target(me, laser_f, res.fin_target, true, "tnk_farm") then
						f.finishing_aa = false
						f.cast_lock_until = now + 0.48
						f.next_order_at = now + 0.48
						f.farm_last_action_at = now
						f.target_badge = "LASER"
						return
					end
				elseif d_lf <= (l_rng_f + 240) then
					local step_lf = tp_lf:Extend2D(me_pos, math.max(120, l_rng_f - 40))
					if H.is_traversable_clean(step_lf) and H.eval_risk_at(step_lf, now) < 60 then
						H.move_to_smart(me, step_lf, now)
						f.next_order_at = now + 0.14
						f.farm_last_action_at = now
						f.target_badge = "LASER"
						return
					end
				end
			end
		end
	elseif res.finisher == "aa" and res.fin_target and tgt.kind ~= "lane" and H.is_aa_allowed(me) then
		if H.try_camp_aa(me, me_pos, tgt, res.fin_target, live_creeps, now, hp_frac, true) then
			return
		end
	end

	if res.marches_needed > 0 and march and H.can_cast(march, me) then
		local m_cost_m = Ability.GetManaCost(march) or 120
		local k_res_m = (keen and Ability.GetLevel(keen) >= 1 and Ability.IsReady(keen)) and (Ability.GetManaCost(keen) or 75) or 0
		local commit_finish = (tgt.kind ~= "lane" and (f.casts_done or 0) >= 1 and hp_frac >= 0.40 and mana >= m_cost_m)
		if (not commit_finish) and k_res_m > 0 and mana < (m_cost_m + k_res_m) and H.get_avail_mana(me, 2.0) < (m_cost_m + k_res_m) and not H.in_fountain(me) then
			if tgt.kind ~= "lane" and H.is_aa_allowed(me) and hp_frac >= 0.44 and #live_creeps <= 2 and res.top_unit and Entity.IsAlive(res.top_unit) then
				local aa_dmg_g = ((NPC.GetTrueDamage(me) or 45) + (NPC.GetTrueMaximumDamage(me) or 55)) * 0.5
				local rem_g = res.top_rem_hp or Entity.GetHealth(res.top_unit) or 999
				if rem_g <= aa_dmg_g * 3.5 and H.try_camp_aa(me, me_pos, tgt, res.top_unit, live_creeps, now, hp_frac, true) then
					return
				end
			end
			f.retreating_home = true
			H.set_farm_target(nil, now)
			return
		end
		local aim_dir = nil
		local cidx = ((f.cast_dir_idx or 0) % 4) + 1
		if tgt.kind == "pair" then
			local c1_a, c2_a = tgt.pair.c1, tgt.pair.c2
			local cl1_a = H.is_camp_cleared(c1_a, now)
			local cl2_a = H.is_camp_cleared(c2_a, now)
			if (not tgt.use_safe_stand) and (cl1_a ~= cl2_a) and #live_creeps > 0 then
				local sx_s, sy_s, cnt_s = 0, 0, 0
				for ci = 1, #live_creeps do
					local cp = Entity.GetAbsOrigin(live_creeps[ci])
					if cp then
						sx_s = sx_s + cp.x
						sy_s = sy_s + cp.y
						cnt_s = cnt_s + 1
					end
				end
				local tx_s = (cnt_s > 0) and (sx_s / cnt_s) or (cl1_a and c2_a.pos.x or c1_a.pos.x)
				local ty_s = (cnt_s > 0) and (sy_s / cnt_s) or (cl1_a and c2_a.pos.y or c1_a.pos.y)
				local bx_s, by_s, bd_s = H.norm2d(tx_s - me_pos.x, ty_s - me_pos.y)
				local cb_s = H.get_cast_range_bonus(me)
				local off_s = math.min(280 + cb_s * 0.5, math.max(85, bd_s))
				aim_dir = Vector(me_pos.x + bx_s * off_s, me_pos.y + by_s * off_s, me_pos.z)
			else
				local p_dirs = (tgt.use_safe_stand and tgt.pair.dirs_safe) or tgt.pair.dirs
				local n_dirs = #p_dirs
				local idx = ((f.pair_cast_idx or 0) % math.max(1, n_dirs)) + 1
				local dvec = p_dirs[idx]
				local poff = dvec.off or (tgt.use_safe_stand and tgt.pair.cast_off_safe) or tgt.pair.cast_off or K.MARCH_PAIR_CAST_OFFSET
				aim_dir = Vector(me_pos.x + dvec.x * poff, me_pos.y + dvec.y * poff, me_pos.z)
				if (not tgt.use_safe_stand) and #live_creeps > 0 then
					local far_p = nil
					local far_d = 0
					for ci = 1, #live_creeps do
						local cp = Entity.GetAbsOrigin(live_creeps[ci])
						if cp then
							local cd = H.march_cheb_dist(cp, aim_dir, dvec.x, dvec.y)
							if cd > far_d then
								far_d = cd
								far_p = cp
							end
						end
					end
					if far_p and far_d > (K.MARCH_HALF - 140) then
						local proj_f = (far_p.x - me_pos.x) * dvec.x + (far_p.y - me_pos.y) * dvec.y
						local nudged_off = H.clamp(poff + H.clamp(proj_f - poff, -120, 120), 45, 285)
						local cand_cp = Vector(me_pos.x + dvec.x * nudged_off, me_pos.y + dvec.y * nudged_off, me_pos.z)
						local w1_n = H.march_cheb_dist(c1_a.pos, cand_cp, dvec.x, dvec.y)
						local w2_n = H.march_cheb_dist(c2_a.pos, cand_cp, dvec.x, dvec.y)
						local wf_n = H.march_cheb_dist(far_p, cand_cp, dvec.x, dvec.y)
						if wf_n < far_d and w1_n <= (K.MARCH_HALF - 165) and w2_n <= (K.MARCH_HALF - 165) then
							aim_dir = cand_cp
						end
					end
				end
			end
		elseif tgt.kind == "camp" then
			local sx, sy, cnt = 0, 0, 0
			for i = 1, #live_creeps do
				local p = Entity.GetAbsOrigin(live_creeps[i])
				if p then
					sx = sx + p.x
					sy = sy + p.y
					cnt = cnt + 1
				end
			end
			local cx = (cnt > 0) and (sx / cnt) or tgt.pos.x
			local cy = (cnt > 0) and (sy / cnt) or tgt.pos.y
			local angs = { 0, 0.28, -0.28, 0.14 }
			local a = angs[cidx]
			local bx, by, bd = H.norm2d(cx - me_pos.x, cy - me_pos.y)
			local ca, sa = math.cos(a), math.sin(a)
			local dx = bx * ca - by * sa
			local dy = bx * sa + by * ca
			local cb = H.get_cast_range_bonus(me)
			local off = math.min(280 + cb * 0.5, math.max(85, bd))
			aim_dir = Vector(me_pos.x + dx * off, me_pos.y + dy * off, me_pos.z)
		else
			local sx, sy, cnt = 0, 0, 0
			local ranged_p, far_p = nil, nil
			local far_d = 0
			for i = 1, #live_creeps do
				local u = live_creeps[i]
				local p = Entity.GetAbsOrigin(u)
				if p then
					sx = sx + p.x
					sy = sy + p.y
					cnt = cnt + 1
					local du = H.dist2d(me_pos, p)
					if du > far_d then
						far_d = du
						far_p = p
					end
					if not ranged_p then
						local unm = NPC.GetUnitName(u) or ""
						if (NPC.IsRanged and NPC.IsRanged(u)) or unm:find("ranged", 1, true) then
							ranged_p = p
						end
					end
				end
			end
			local cx, cy = (cnt > 0) and (sx / cnt) or tgt.pos.x, (cnt > 0) and (sy / cnt) or tgt.pos.y
			local aim_tx, aim_ty = cx, cy
			if ranged_p then
				aim_tx = cx * 0.52 + ranged_p.x * 0.48
				aim_ty = cy * 0.52 + ranged_p.y * 0.48
			elseif far_p then
				aim_tx = cx * 0.72 + far_p.x * 0.28
				aim_ty = cy * 0.72 + far_p.y * 0.28
			end
			local cb = H.get_cast_range_bonus(me)
			if far_p and far_d > 1550 then
				f.lane_stand_locked = false
				H.set_farm_target(nil, now)
				f.next_decide_at = 0
				return
			elseif far_p and far_d > (1040 + cb) and d_stand <= 380 then
				local step_d = H.clamp(far_d - (980 + cb), 55, 260)
				local sx_p, sy_p = H.norm2d(aim_tx - me_pos.x, aim_ty - me_pos.y)
				local step_p = H.vec_ground(me_pos.x + sx_p * step_d, me_pos.y + sy_p * step_d, me_pos.z)
				if H.is_traversable_clean(step_p) and H.eval_risk_at(step_p, now) < 62 then
					tgt.stand_pos = step_p
					H.move_to_smart(me, step_p, now)
					f.next_order_at = now + 0.16
					f.farm_last_action_at = now
					return
				end
			end
			local angs = { 0.14, -0.14, 0.22, -0.22 }
			local a = angs[cidx]
			local bx, by = H.norm2d(aim_tx - me_pos.x, aim_ty - me_pos.y)
			local ca, sa = math.cos(a), math.sin(a)
			local dx = bx * ca - by * sa
			local dy = bx * sa + by * ca
			local off = math.min(295 + cb, 540)
			aim_dir = Vector(me_pos.x + dx * off, me_pos.y + dy * off, me_pos.z)
		end
		if H.cast_pos(me, march, aim_dir) then
			H.record_march(me, aim_dir, now)
			f.finishing_aa = false
			f.casts_done = (f.casts_done or 0) + 1
			f.cast_dir_idx = (f.cast_dir_idx or 0) + 1
			if tgt.kind == "pair" then
				f.pair_cast_idx = (f.pair_cast_idx or 0) + 1
				f.pair_casts_done = (f.pair_casts_done or 0) + 1
				f.pair_march_at = now
			end
			f.cast_lock_until = now + 0.54
			f.next_order_at = now + 0.54
			f.farm_last_action_at = now
			if ui.debug and ui.debug:Get() then
				H.log_dbg(string.format("[CAST] March #%d/%d on %s | live=%d | mana=%d",
					f.casts_done, f.plan_casts or 0, tostring(tgt.id), #live_creeps, math.floor(mana)))
			end
			return
		end
	end

	if res.marches_needed > 0 and march and not Ability.IsReady(march) and rearm and Ability.GetLevel(rearm) >= 1 then
		if tgt.kind == "lane" and (f.casts_done or 0) >= 1 and pair_fog_needed == 0 and res.marches_needed == 1 then
			local fresh_cov = tgt.pos and H.has_fresh_march_at(tgt.pos, now, 5.0) or false
			local margin_r = math.max(0.5, 1.0 + ((ui.dmg_margin and ui.dmg_margin:Get() or 20) / 100.0))
			local raw_ovk = (res.overkill_ratio or 0) * margin_r
			local rem_r = res.top_rem_hp or (res.top_unit and Entity.GetHealth(res.top_unit)) or 999
			local ovk_lim = ((f.casts_done or 0) >= 2) and 0.78 or 0.85
			local rem_cap = ((f.casts_done or 0) >= 2) and 275 or 180
			local lane_dying = ((f.casts_done or 0) >= 2) or ((res.top_hp or 999) <= 230)
			if fresh_cov and (raw_ovk >= ovk_lim or rem_r <= rem_cap or lane_dying) then
				local dt_sr = H.dota_time(now)
				local cb_sr = H.lane_wave_bucket(me, tgt.lane, tgt.pos, dt_sr)
				if cb_sr >= 0 and f.last_lane_bucket then f.last_lane_bucket[tgt.lane] = cb_sr end
				if H.try_prewave_lane(me, tgt, me_pos, now) then
					return
				end
				f.lane_suppress[tgt.lane] = now + 2.5
				f.last_cleared_kind = "lane"
				f.last_cleared_lane = tgt.lane or 0
				f.last_cleared_at = now
				H.set_farm_target(nil, now)
				f.next_decide_at = 0
				return
			end
		end
		local m_cost = Ability.GetManaCost(march) or 120
		local r_cost = Ability.GetManaCost(rearm) or 100
		local k_cost_r = (keen and Ability.GetLevel(keen) >= 1) and (Ability.GetManaCost(keen) or 75) or 0
		local rlvl_cr = Ability.GetLevel(rearm) or 1
		local rch_cr = (rlvl_cr == 3) and 1.25 or ((rlvl_cr == 2) and 2.0 or 2.75)
		local near_fnt_cr = (fpos and H.dist2d(me_pos, fpos) <= 2500) or false
		local av_rearm_cr = H.get_avail_mana(me, rch_cr + 1.5)
		local commit_rearm = (tgt.kind ~= "lane" and (f.casts_done or 0) >= 1 and hp_frac >= 0.40 and (near_fnt_cr or av_rearm_cr >= (r_cost + m_cost + k_cost_r)))
		if H.can_cast(rearm, me) and mana >= (r_cost + m_cost) and (H.in_fountain(me) or commit_rearm or av_rearm_cr >= (r_cost + m_cost + k_cost_r)) then
			local is_anc_r = (tgt.kind == "pair" and tgt.pair and (tgt.pair.c1.tier == 3 or tgt.pair.c2.tier == 3)) or (tgt.kind == "camp" and tgt.camp and tgt.camp.tier == 3)
			local is_late_r = (H.get_farm_phase(me) == "LATE")
			if is_anc_r and (hp_frac < 0.72 or not is_late_r) and #live_creeps > 0 and now >= (f.camp_kite_cd or 0) then
				local anc_cl = nil
				local anc_cd = 99999
				for ci = 1, #live_creeps do
					local cp = Entity.GetAbsOrigin(live_creeps[ci])
					if cp then
						local cd = H.dist2d(me_pos, cp)
						if cd < anc_cd then
							anc_cd = cd
							anc_cl = cp
						end
					end
				end
				if anc_cl and anc_cd < 420 and (hp_frac < 0.72 or anc_cd < 320) then
					local bx_a, by_a = H.norm2d(me_pos.x - anc_cl.x, me_pos.y - anc_cl.y)
					local blk_a = H.find_blink(me)
					if hp_frac < 0.55 and anc_cd < 380 and blk_a and H.can_cast(blk_a, me) then
						local b_a = H.vec_ground(me_pos.x + bx_a * 460, me_pos.y + by_a * 460, me_pos.z)
						if H.is_traversable_clean(b_a) and H.dist2d(b_a, tgt.stand_pos) <= 720 and H.eval_risk_at(b_a, now) < 65 then
							if H.cast_pos(me, blk_a, b_a, true, "tnk_farm") then
								f.camp_kite_cd = now + 1.80
								f.next_order_at = now + 0.16
								f.farm_last_action_at = now
								f.target_badge = "KITE"
								return
							end
						end
					end
					local cand_a = H.vec_ground(me_pos.x + bx_a * 380, me_pos.y + by_a * 380, me_pos.z)
					if H.is_traversable_clean(cand_a) and H.dist2d(cand_a, tgt.stand_pos) <= 580 then
						H.move_to_smart(me, cand_a, now)
						f.camp_kite_cd = now + 1.60
						f.next_order_at = now + 0.34
						f.farm_last_action_at = now
						f.target_badge = "KITE"
						return
					end
				end
			end
			if H.step_away_from_eggs(me, me_pos, tgt, now, fpos) then
				return
			end
			if H.start_rearm_cast(me, rearm, now, "tnk_farm") then
				local rlvl = Ability.GetLevel(rearm)
				local rch = (rlvl == 3) and 1.25 or ((rlvl == 2) and 2.0 or 2.75)
				f.finishing_aa = false
				f.cast_lock_until = now + rch * 0.30
				f.next_order_at = now + 0.34
				f.farm_last_action_at = now
				if ui.debug and ui.debug:Get() then
					H.log_dbg(string.format("[CAST] Rearm on %s | need=%dW | mana=%d",
						tostring(tgt.id), res.marches_needed or 0, math.floor(mana)))
				end
				return
			end
		elseif Ability.GetCooldown(rearm) > 0 and Ability.GetCooldown(rearm) <= 5.5 and avail_m >= (r_cost + m_cost) then
			if tgt.kind ~= "lane" and H.is_aa_allowed(me) and hp_frac >= 0.42 and res.top_unit and Entity.IsAlive(res.top_unit) then
				local tpos_w = Entity.GetAbsOrigin(res.top_unit)
				if tpos_w and H.dist2d(me_pos, tpos_w) <= (H.get_attack_range(me) + 20) then
					H.attack_target(me, res.top_unit)
					f.next_order_at = now + 0.30
				end
			end
			f.farm_last_action_at = now
			return
		elseif avail_m >= (r_cost + m_cost) and mana < (r_cost + m_cost) then
			f.farm_last_action_at = now
			return
		else
			if tgt.kind ~= "lane" and H.is_aa_allowed(me) and hp_frac >= 0.38 and #live_creeps <= 2 and res.top_unit and Entity.IsAlive(res.top_unit) then
				local aa_dmg_o = ((NPC.GetTrueDamage(me) or 45) + (NPC.GetTrueMaximumDamage(me) or 55)) * 0.5
				local rem_o = res.top_rem_hp or Entity.GetHealth(res.top_unit) or 999
				if rem_o <= aa_dmg_o * 3.5 and H.try_camp_aa(me, me_pos, tgt, res.top_unit, live_creeps, now, hp_frac, true) then
					return
				end
			end
			H.set_farm_target(nil, now)
			f.next_decide_at = 0
			return
		end
	end
end

function H.tick_background(me, now)
	H.init_camps(me)
	H.refresh_jcm_links()
	H.update_towers(me, now)
	H.has_any_live_neutrals(now)
	H.prune_marches(now, me)
	H.update_enemy_memory(me, now)
	H.update_ward_detector(me, now)
	local f_bg = state.farm
	local dt_bg = H.dota_time(now)
	local cur_min_bg = (dt_bg >= 60) and math.floor(dt_bg / 60) or -1
	if cur_min_bg >= 1 then
		if (f_bg.last_minute_reset or -1) < 0 then
			f_bg.last_minute_reset = cur_min_bg
		elseif cur_min_bg > f_bg.last_minute_reset then
			f_bg.last_minute_reset = cur_min_bg
			f_bg.cleared = {}
			f_bg.camp_dying_until = {}
			f_bg.camp_empty_since = {}
			f_bg.next_decide_at = 0
		end
	end
	H.update_camp_visibility(me, now)
	local tp_m = state.threat._tp_idx
	if tp_m then
		for k, v in pairs(tp_m) do
			if not v or (now - (v.at or 0)) > 5.0 then
				tp_m[k] = nil
			end
		end
	end
	local fg_m = state.threat._fog_idx
	if fg_m then
		for k, v in pairs(fg_m) do
			if not v or (now - (v.at or 0)) > 3.0 then
				fg_m[k] = nil
			end
		end
	end
	local hz_m = state.farm._hz_idx
	if hz_m then
		for k, t_c in pairs(hz_m) do
			if (now - (t_c or 0)) > 5.0 then
				hz_m[k] = nil
			end
		end
	end
	local f = state.farm
	if f.gpm_reset_req then
		H.reset_gpm_session(now)
	end
	local pl = Players.GetLocal()
	local tp = pl and Player.GetTeamPlayer and Player.GetTeamPlayer(pl) or nil
	local earned_tot = tp and (tp.totalearned_gold or 0) or (pl and Player.GetTotalGold and Player.GetTotalGold(pl) or 0)
	local farm_g = tp and ((tp.creep_kill_gold or 0) + (tp.neutral_kill_gold or 0)) or earned_tot
	local lh_tot = tp and (tp.lasthit_count or 0) or 0
	local xp_tot = tp and (tp.totalearned_xp or 0) or 0
	local stacks_tot = tp and (tp.camps_stacked or 0) or 0
	if not f.sess_init then
		f.sess_earned0 = earned_tot
		f.sess_farm0 = farm_g
		f.sess_prev_earned = earned_tot
		f.sess_prev_farm = farm_g
		f.sess_clean_gold = 0
		f.sess_lh0 = lh_tot
		f.sess_xp0 = xp_tot
		f.sess_stacks0 = stacks_tot
		f.sess_active_sec = 0
		f.sess_last_tick = now
		f.sess_started = (state.farm_active == true)
		f.sess_init = true
	else
		local step = (f.sess_last_tick and now > f.sess_last_tick) and math.min(1.0, now - f.sess_last_tick) or 0
		if farm_g < (f.sess_prev_farm or 0) then
			H.reset_gpm_session(now)
			return
		end
		local d_farm = math.max(0, farm_g - (f.sess_prev_farm or farm_g))
		local d_earn = math.max(0, earned_tot - (f.sess_prev_earned or earned_tot))
		f.sess_prev_farm = farm_g
		f.sess_prev_earned = earned_tot
		local gain_tick
		if d_earn > (d_farm + 350) then
			gain_tick = d_farm + step * 1.58
		else
			gain_tick = math.max(d_farm, d_earn)
		end
		if not f.sess_started then
			if state.farm_active or d_farm > 0 then
				f.sess_started = true
				f.sess_active_sec = step
				f.sess_clean_gold = gain_tick
			else
				f.sess_earned0 = earned_tot
				f.sess_farm0 = farm_g
				f.sess_lh0 = lh_tot
				f.sess_xp0 = xp_tot
				f.sess_stacks0 = stacks_tot
				f.sess_clean_gold = 0
				f.sess_active_sec = 0
			end
		else
			f.sess_active_sec = (f.sess_active_sec or 0) + step
			f.sess_clean_gold = (f.sess_clean_gold or 0) + gain_tick
		end
		f.sess_last_tick = now
	end
	local src_mode = ui.gpm_source and ui.gpm_source:Get() or 0
	if src_mode == 1 then
		local dt_m = H.dota_time(now)
		local clean_m_gold = earned_tot
		if earned_tot > (farm_g + math.max(600, dt_m * 3.5) + 1800) then
			clean_m_gold = math.floor(farm_g + math.max(0, dt_m) * 1.58)
		end
		if dt_m >= 5 then
			local mins_m = math.max(15.0, dt_m) / 60.0
			f.gpm = math.floor(clean_m_gold / mins_m)
			f.cs_min = math.floor((lh_tot / mins_m) * 10 + 0.5) / 10
			f.xpm = math.floor(xp_tot / mins_m)
		else
			f.gpm = 0
			f.cs_min = 0
			f.xpm = 0
		end
		f.disp_gold = clean_m_gold
		f.disp_lh = lh_tot
		f.disp_stacks = stacks_tot
		f.disp_sec = math.max(0, math.floor(dt_m))
	else
		local s_gold = math.floor(math.max(f.sess_clean_gold or 0, farm_g - (f.sess_farm0 or 0)))
		local s_lh = math.max(0, lh_tot - (f.sess_lh0 or 0))
		local s_xp = math.max(0, xp_tot - (f.sess_xp0 or 0))
		local s_st = math.max(0, stacks_tot - (f.sess_stacks0 or 0))
		local s_sec = f.sess_active_sec or 0
		if s_sec >= 3.0 then
			local mins_s = math.max(12.0, s_sec) / 60.0
			f.gpm = math.floor(s_gold / mins_s)
			f.cs_min = math.floor((s_lh / mins_s) * 10 + 0.5) / 10
			f.xpm = math.floor(s_xp / mins_s)
		else
			f.gpm = 0
			f.cs_min = 0
			f.xpm = 0
		end
		f.disp_gold = s_gold
		f.disp_lh = s_lh
		f.disp_stacks = s_st
		f.disp_sec = math.floor(s_sec)
	end
	if state.farm_active and ui.debug and ui.debug:Get() and (now - (f.dbg_stat_at or -999)) >= 30.0 then
		f.dbg_stat_at = now
		H.log_dbg(string.format("[STAT] GPM=%d | CS=%d (%.1f/m) | XPM=%d | Stacks=%d | Gold=+%d | Active=%ds",
			f.gpm or 0, f.disp_lh or 0, f.cs_min or 0, f.xpm or 0, f.disp_stacks or 0, f.disp_gold or 0, f.disp_sec or 0))
	end
end

function H.world_circle(pos, r, col, thick)
	if not pos or not R.ring_cos then return end
	local prev_s, prev_ok = Render.WorldToScreen(Vector(pos.x + r, pos.y, pos.z))
	for i = 2, #R.ring_cos do
		local wx = pos.x + R.ring_cos[i] * r
		local wy = pos.y + R.ring_sin[i] * r
		local cur_s, cur_ok = Render.WorldToScreen(Vector(wx, wy, pos.z))
		if prev_ok and cur_ok then
			Render.Line(prev_s, cur_s, col, thick or 1.4)
		end
		prev_s = cur_s
		prev_ok = cur_ok
	end
end

function H.world_dashed_circle(pos, r, col, thick)
	if not pos or not R.ring_cos then return end
	local prev_s, prev_ok = Render.WorldToScreen(Vector(pos.x + r, pos.y, pos.z))
	for i = 2, #R.ring_cos do
		local wx = pos.x + R.ring_cos[i] * r
		local wy = pos.y + R.ring_sin[i] * r
		local cur_s, cur_ok = Render.WorldToScreen(Vector(wx, wy, pos.z))
		if (i % 2 == 0) and prev_ok and cur_ok then
			Render.Line(prev_s, cur_s, col, thick or 1.2)
		end
		prev_s = cur_s
		prev_ok = cur_ok
	end
end

function H.draw_world_march_box(cast_pos, fx, fy, col)
	local px, py = -fy, fx
	local h = K.MARCH_HALF
	local w1 = Vector(cast_pos.x + fx * h + px * h, cast_pos.y + fy * h + py * h, cast_pos.z)
	local w2 = Vector(cast_pos.x + fx * h - px * h, cast_pos.y + fy * h - py * h, cast_pos.z)
	local w3 = Vector(cast_pos.x - fx * h - px * h, cast_pos.y - fy * h - py * h, cast_pos.z)
	local w4 = Vector(cast_pos.x - fx * h + px * h, cast_pos.y - fy * h + py * h, cast_pos.z)
	local s1, o1 = Render.WorldToScreen(w1)
	local s2, o2 = Render.WorldToScreen(w2)
	local s3, o3 = Render.WorldToScreen(w3)
	local s4, o4 = Render.WorldToScreen(w4)
	if o1 and o2 then Render.Line(s1, s2, col, 1.5) end
	if o2 and o3 then Render.Line(s2, s3, col, 1.5) end
	if o3 and o4 then Render.Line(s3, s4, col, 1.5) end
	if o4 and o1 then Render.Line(s4, s1, col, 1.5) end
end

function H.draw_world_visuals(me, now)
	if not (ui.world_visuals and ui.world_visuals:Get()) then return end
	H.ensure_render()
	local scr = Render.ScreenSize()
	local f = state.farm
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return end
	local me_s, me_ok = Render.WorldToScreen(me_pos)

	local show_esc = not ui.vis_escape_line or ui.vis_escape_line:Get()
	local show_route = not ui.vis_route or ui.vis_route:Get()
	local show_box = not ui.vis_march_box or ui.vis_march_box:Get()
	local show_badge = not ui.vis_badge or ui.vis_badge:Get()
	local show_enemy = not ui.vis_enemy_rings or ui.vis_enemy_rings:Get()

	if state.escape.active and show_esc then
		local esc_dest = state.escape.goal_pos or (state.escape.manual and Input.GetWorldCursorPos() or (f.fountain_pos or H.get_fountains(me)))
		if esc_dest then
			local es, eok = Render.WorldToScreen(esc_dest)
			if me_ok and eok then
				Render.Line(me_s, es, Color(245, 92, 84, 210), 2.2)
			end
		end
		if H.find_blink(me) and me_ok and me_s.x >= -420 and me_s.x <= scr.x + 420 and me_s.y >= -420 and me_s.y <= scr.y + 420 then
			H.world_circle(me_pos, 1150, Color(245, 130, 80, 110), 1.4)
		end
	end

	if f.target and f.target.stand_pos then
		local tpos = f.target.stand_pos
		local ts, tok = Render.WorldToScreen(tpos)
		local in_farm_st = (f.fsm == "FARM")
		if show_route and not in_farm_st and me_ok and tok then
			Render.Line(me_s, ts, Color(111, 214, 111, 185), 2.0)
		end
		if show_box and f.target.kind == "pair" and f.target.pair and f.target.pair.dirs then
			local d_list = (f.target.use_safe_stand and f.target.pair.dirs_safe) or f.target.pair.dirs
			local n_d = math.max(1, #d_list)
			local idx = ((f.pair_cast_idx or 0) % n_d) + 1
			local dvec = d_list[idx]
			local poff = dvec.off or (f.target.use_safe_stand and f.target.pair.cast_off_safe) or f.target.pair.cast_off or K.MARCH_PAIR_CAST_OFFSET
			local cp = Vector(tpos.x + dvec.x * poff, tpos.y + dvec.y * poff, tpos.z)
			H.draw_world_march_box(cp, dvec.x, dvec.y, Color(95, 205, 255, 130))
		elseif f.target.kind == "stack" and f.target.pull_pos then
			if show_box and f.target.pair and (f.target.pair.stack_dir or (f.target.pair.dirs and f.target.pair.dirs[1])) then
				local dvec = f.target.pair.stack_dir or f.target.pair.dirs[1]
				local poff = dvec.off or f.target.pair.cast_off or K.MARCH_PAIR_CAST_OFFSET
				local cp = Vector(tpos.x + dvec.x * poff, tpos.y + dvec.y * poff, tpos.z)
				H.draw_world_march_box(cp, dvec.x, dvec.y, Color(95, 205, 255, 130))
			end
			if show_route then
				local ps, pok = Render.WorldToScreen(f.target.pull_pos)
				if tok and pok then
					Render.Line(ts, ps, Color(255, 200, 75, 175), 1.8)
				end
				if pok and ps.x >= -200 and ps.x <= scr.x + 200 and ps.y >= -200 and ps.y <= scr.y + 200 then
					H.world_circle(f.target.pull_pos, 70, Color(255, 200, 75, 185), 1.6)
				end
			end
		end
		if show_route and not in_farm_st and f.target.keen_pos then
			local ks, kok = Render.WorldToScreen(f.target.keen_pos)
			if kok and ks.x >= -200 and ks.x <= scr.x + 200 and ks.y >= -200 and ks.y <= scr.y + 200 then
				H.world_circle(f.target.keen_pos, 75, Color(80, 215, 255, 165), 1.5)
			end
		end
		if show_route and not in_farm_st and tok and ts.x >= -200 and ts.x <= scr.x + 200 and ts.y >= -200 and ts.y <= scr.y + 200 then
			H.world_circle(tpos, 95, Color(111, 214, 111, 195), 1.8)
		end
		if show_badge and f.target_badge ~= "" then
			local bs = nil
			local bok = false
			if in_farm_st then
				local head_s, head_ok = Render.WorldToScreen(Vector(me_pos.x, me_pos.y, me_pos.z + 165))
				if head_ok then
					bs = head_s
					bok = true
				elseif me_ok then
					bs = Vec2(me_s.x, me_s.y - 54)
					bok = true
				end
			elseif tok then
				bs = Vec2(ts.x, ts.y - 18)
				bok = true
			end
			if bok and bs and bs.x >= -200 and bs.x <= scr.x + 200 and bs.y >= -200 and bs.y <= scr.y + 200 then
				local bsz = H.text_size(R.font_b, 12, f.target_badge)
				local bw = bsz.x + 16
				local bx = math.floor(bs.x - bw * 0.5)
				local by = math.floor(bs.y - 14)
				Render.FilledRect(Vec2(bx, by), Vec2(bx + bw, by + 22), Color(14, 16, 18, 205), 11, Enum.DrawFlags.RoundCornersAll)
				Render.Text(R.font_b, 12, f.target_badge, Vec2(bx + 8, by + 4), Color(240, 240, 242, 255))
			end
		end
	end

	if show_enemy then
		local mem_sec = ui.enemy_mem_sec and ui.enemy_mem_sec:Get() or 28
		for _, rec in pairs(state.threat.enemies) do
			if rec.alive and rec.has_pos and rec.pos then
				if rec.visible then
					local cs, cok = Render.WorldToScreen(rec.pos)
					if cok and cs.x >= -360 and cs.x <= scr.x + 360 and cs.y >= -360 and cs.y <= scr.y + 360 then
						local er = math.min(1350, rec.eff_reach or 900)
						local ecol = ((rec.threat_lvl or 1) >= 3) and Color(245, 92, 84, 92) or Color(235, 148, 86, 62)
						H.world_dashed_circle(rec.pos, er, ecol, 1.15)
					end
				else
					local dt = now - rec.last_seen
					if dt >= 0 and dt <= mem_sec then
						local cs, cok = Render.WorldToScreen(rec.pos)
						if cok and cs.x >= -140 and cs.x <= scr.x + 140 and cs.y >= -140 and cs.y <= scr.y + 140 then
							local rem_frac = H.clamp(1.0 - (dt / mem_sec), 0, 1)
							local a_ring = math.floor(78 * rem_frac)
							local rad = H.clamp(rec.ms * dt * 0.55, 160, 920)
							if a_ring >= 10 then
								H.world_dashed_circle(rec.pos, rad, Color(245, 98, 88, a_ring), 1.15)
							end
							local a_ui = math.floor(225 * math.min(1.0, rem_frac * 1.45))
							local high_t = (rec.threat_lvl or 1) >= 3
							local rim_col = high_t and Color(245, 86, 78, a_ui) or Color(245, 165, 76, a_ui)
							Render.FilledCircle(cs, 17, Color(14, 16, 20, math.floor(a_ui * 0.72)), 0, 1, 20)
							Render.Circle(cs, 16.5, Color(255, 255, 255, math.floor(a_ui * 0.14)), 1.4, 0, 1, false, 24)
							Render.Circle(cs, 16.5, rim_col, 2.0, 0, rem_frac, false, 24)
							local e_ic = H.img("panorama/images/heroes/icons/" .. tostring(rec.uname) .. "_png.vtex_c")
							if e_ic then
								Render.Image(e_ic, Vec2(cs.x - 11, cs.y - 11), Vec2(22, 22), Color(255, 255, 255, a_ui), 11, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0.35)
							end
							local t_lbl = tostring(math.floor(dt)) .. "s"
							local tsz = H.text_size(R.font_b, 10, t_lbl)
							local pw = tsz.x + 10
							local px = math.floor(cs.x - pw * 0.5)
							local py = math.floor(cs.y + 18)
							Render.FilledRect(Vec2(px, py), Vec2(px + pw, py + 15), Color(14, 16, 20, math.floor(a_ui * 0.85)), 7, Enum.DrawFlags.RoundCornersAll)
							Render.Text(R.font_b, 10, t_lbl, Vec2(px + 5, py + 2), Color(240, 232, 232, a_ui))
						end
					end
				end
			end
		end
	end
end

function H.draw_status_hud()
	if not (ui.hud_status and ui.hud_status:Get()) then
		state.hud.status_rect = nil
		state.hud.status_btns = {}
		return
	end
	H.load_farm_prefs()
	H.ensure_render()
	local h = state.hud
	local theme = H.panel_theme()
	local ac = theme.primary
	local scr = Render.ScreenSize()
	local f = state.farm
	local th = state.threat
	local on = state.farm_active

	local st_txt = on and ((f.status_text ~= "") and f.status_text or L("tnk_pill_wait")) or L("tnk_pill_off")
	local st_col = Color(174, 178, 184, 245)
	if state.escape.active and state.escape.status_text ~= "" then
		st_txt = state.escape.status_text
		st_col = Color(245, 92, 84, 255)
	elseif state.mspam and state.mspam.active then
		st_txt = L("tnk_pill_mspam")
		st_col = ac
	elseif on then
		if f.fsm == "ESCAPE" then
			st_col = Color(232, 98, 90, 255)
		elseif f.fsm == "FOUNTAIN" then
			st_col = Color(100, 195, 255, 255)
		else
			st_col = Color(111, 214, 111, 255)
		end
	end

	local extra_txt = ""
	if on and f.target_badge ~= "" then
		extra_txt = f.target_badge
	end
	local gpm_on = ui.hud_gpm and ui.hud_gpm:Get()
	local gpm_mode = ui.gpm_mode and ui.gpm_mode:Get() or 0
	if gpm_on and gpm_mode ~= 2 and ((f.gpm or 0) > 0 or on) then
		local g_str = tostring(f.gpm or 0) .. " GPM"
		extra_txt = (extra_txt ~= "") and (extra_txt .. "  |  " .. g_str) or g_str
		if gpm_mode == 1 and ui.gpm_show_cs and ui.gpm_show_cs:Get() then
			extra_txt = extra_txt .. "  |  " .. string.format("%.1f CS/m", f.cs_min or 0)
		end
	end

	local threat_txt = ""
	local threat_col = Color(111, 214, 111, 245)
	if (th.total_alive or 0) > 0 then
		local lbl = L("tnk_map_safe")
		if th.map_state == "CAUTIOUS" then
			lbl = L("tnk_map_risk")
			threat_col = Color(255, 195, 70, 245)
		elseif th.map_state == "DARK" then
			lbl = L("tnk_map_dark")
			threat_col = Color(232, 98, 90, 245)
		end
		threat_txt = lbl .. " " .. tostring(th.visible_alive) .. "/" .. tostring(th.total_alive)
	end

	local map_lbl = L("tnk_pill_map_btn")
	local ddg_lbl = L("tnk_pill_dodge_btn")
	local ex_sz = (extra_txt ~= "") and H.text_size(R.font_n, 11, extra_txt) or nil
	local th_sz = (threat_txt ~= "") and H.text_size(R.font_b, 11, threat_txt) or nil
	local mg_sz = H.text_size(R.font_fa, 12, "\u{f279}")
	local ml_sz = H.text_size(R.font_b, 11, map_lbl)
	local dg_sz = H.text_size(R.font_fa, 12, "\u{f3ed}")
	local dl_sz = H.text_size(R.font_b, 11, ddg_lbl)
	local map_btn_w = mg_sz.x + 5 + ml_sz.x + 14
	local ddg_btn_w = dg_sz.x + 5 + dl_sz.x + 14

	local hh = 34
	local fixed_w = 92 + map_btn_w + ddg_btn_w
	local text_w = math.min(116, math.max(1, scr.x - fixed_w - 24))
	local full_w = math.ceil((fixed_w + text_w) * 0.5) * 2
	local edge_dock = (ui.hud_edge_dock and ui.hud_edge_dock:Get() == true)
	local x, py, right_side, docked
	if edge_dock then
		local limit = math.max(0, scr.x - full_w)
		x = math.floor(H.clamp(h.status_pos.x, 0, limit))
		if h.status_right and h.drag_target ~= "status" then x = limit end
		if x <= 6 then x = 0 elseif x >= limit - 6 then x = limit end
		py = math.floor(H.clamp(h.status_pos.y, 6, scr.y - hh - 6))
		right_side = x > limit * 0.5
		docked = (x == 0 or x == limit)
		h.status_pos.x, h.status_pos.y = x, py
		h.status_right = (x == limit)
		if not docked then h.status_folded = false end
	else
		local limit = math.max(6, scr.x - full_w - 6)
		x = math.floor(H.clamp(h.status_pos.x, 6, limit))
		py = math.floor(H.clamp(h.status_pos.y, 6, scr.y - hh - 6))
		h.status_pos.x, h.status_pos.y = x, py
		h.status_right = false
		h.status_folded = false
		right_side = false
		docked = false
	end

	local open = edge_dock and (1 - H.hud_motion("status_fold", h.status_folded, 0.22)) or 1
	local fade = H.clamp((open - 0.75) / 0.25, 0, 1)
	local arrow = edge_dock and H.hud_motion("status_edge", docked, 0.14) or 0
	local function span(small, large)
		return math.floor(small + (large - small) * open + 0.5)
	end
	local edge_w = edge_dock and math.floor(24 * arrow + 0.5) or 0
	local body_w = span(103, full_w)
	local w = body_w + edge_w
	local px = (edge_dock and right_side) and (x + full_w - w) or x
	local mirror = edge_dock and (not right_side)
	local function place(offset, width)
		return mirror and (px + body_w - offset - width) or (px + edge_w + offset)
	end
	h.status_rect = { x = px, y = py, w = w, h = hh }
	h.status_btns = {}
	local inset = (edge_dock and docked) and span(17, 0) or 0
	local frame_x = mirror and (px - inset) or px
	H.panel_frame(frame_x, py, w + inset, hh, theme, theme.main_background, 17, 0.94, false)

	local ix = place(6, 24)
	local ih = fade > 0 and H.img(K.HERO_ICON)
	if ih then
		Render.Image(ih, Vec2(ix, py + 5), Vec2(24, 24), Color(255, 255, 255, math.floor((on and 255 or 180) * fade)), 12, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), on and 0 or 1.0)
	end
	local strict_on = on and (ui.farm_strict_lock and ui.farm_strict_lock:Get() == true)
	if strict_on and fade > 0.5 then
		Render.FilledCircle(Vec2(ix + 21, py + 24), 5.5, Color(14, 16, 20, math.floor(235 * fade)), 0, 1, 12)
		Render.Text(R.font_fa, 8, "\u{f023}", Vec2(ix + 18, py + 20), H.panel_alpha(ac, fade))
	end

	local tw, cy = 26, py + 17
	local sx = place(span(9, 38), tw)
	local farm_mix = H.hud_motion("status_farm", on, 0.19)
	h.status_btns[#h.status_btns + 1] = { id = "toggle_farm", x = sx - 2, y = py + 4, w = tw + 4, h = hh - 8 }
	local sw_bg = H.hud_mix(Color(255, 255, 255, 42), Color(111, 214, 111, 165), farm_mix)
	Render.FilledRect(Vec2(sx, cy - 7), Vec2(sx + tw, cy + 7), sw_bg, 7, Enum.DrawFlags.RoundCornersAll)
	local kx = sx + 7 + (tw - 14) * farm_mix
	Render.FilledCircle(Vec2(kx, cy), 5, H.hud_mix(Color(174, 178, 184, 255), Color(255, 255, 255, 255), farm_mix), 0, 1, 16)

	local mw, dw = span(24, map_btn_w), span(24, ddg_btn_w)
	local mx = place(body_w - dw - mw - 12, mw)
	local dx = place(body_w - dw - 6, dw)
	if fade > 0 then
		local left = mirror and (mx + mw + 7) or (sx + tw + 8)
		local right = mirror and (sx - 8) or (mx - 7)
		local after_status = left + H.text_size(R.font_b, 12, st_txt).x + 8
		local show_threat = th_sz and after_status + th_sz.x <= right
		local extra_right = show_threat and (right - th_sz.x - 8) or right
		Render.PushClip(Vec2(left, py), Vec2(right, py + hh), true)
		Render.Text(R.font_b, 12, st_txt, Vec2(left, py + 10), H.panel_alpha(st_col, fade))
		if ex_sz and after_status + ex_sz.x <= extra_right then
			Render.Text(R.font_n, 11, extra_txt, Vec2(after_status, py + 11), Color(175, 180, 188, math.floor(245 * fade)))
		end
		if show_threat then
			Render.Text(R.font_b, 11, threat_txt, Vec2(right - th_sz.x, py + 11), H.panel_alpha(threat_col, fade))
		end
		Render.PopClip()
	end

	local function action(id, bx, bw, glyph, size, label, active)
		local hover = Input.IsCursorInRect(bx, py + 5, bw, 24)
		h.status_btns[#h.status_btns + 1] = { id = "toggle_" .. id, x = bx, y = py + 5, w = bw, h = 24 }
		local mix = H.hud_motion("status_" .. id, active, 0.18)
		local bg = H.hud_mix(Color(255, 255, 255, hover and 30 or 16), Color(ac.r, ac.g, ac.b, 55), mix)
		local fg = H.hud_mix(Color(230, 234, 240, 245), ac, mix)
		Render.FilledRect(Vec2(bx, py + 5), Vec2(bx + bw, py + 29), bg, 12, Enum.DrawFlags.RoundCornersAll)
		local gx = bx + span((24 - size.x) * 0.5, 7)
		Render.Text(R.font_fa, 12, glyph, Vec2(gx, py + 11), fg)
		if fade > 0 then
			Render.PushClip(Vec2(bx, py), Vec2(bx + bw - 3, py + hh), true)
			Render.Text(R.font_b, 11, label, Vec2(gx + size.x + 5, py + 10), H.panel_alpha(fg, fade))
			Render.PopClip()
		end
	end
	action("map", mx, mw, "\u{f279}", mg_sz, map_lbl, ui.hud_map and ui.hud_map:Get())
	action("dodge", dx, dw, "\u{f3ed}", dg_sz, ddg_lbl, ui.dodge_enable:Get() and ui.dodge_panel_open:Get())
	if edge_w > 0 then
		local ax = mirror and (px + body_w - 4) or (px + 4)
		local glyph = (right_side ~= (h.status_folded == true)) and "\u{f054}" or "\u{f053}"
		local size = H.text_size(R.font_fa, 12, glyph)
		local hot = H.hud_motion("status_arrow", Input.IsCursorInRect(ax, py, edge_w, hh), 0.12)
		local ink = H.hud_mix(Color(185, 192, 201, 230), ac, hot)
		Render.Text(R.font_fa, 12, glyph, Vec2(math.floor(ax + (edge_w - size.x) * 0.5), cy - 6), H.panel_alpha(ink, arrow))
		if docked then
			h.status_btns[#h.status_btns + 1] = { id = "fold", x = ax, y = py, w = edge_w, h = hh }
		end
	end
end

function H.draw_gpm_card()
	local gpm_mode = ui.gpm_mode and ui.gpm_mode:Get() or 0
	if not (ui.hud_gpm and ui.hud_gpm:Get()) or gpm_mode == 1 then
		state.hud.gpm_rect = nil
		state.hud.gpm_btns = {}
		return
	end
	H.load_farm_prefs()
	H.ensure_render()
	local h = state.hud
	local theme = H.panel_theme()
	local ac = theme.primary
	local scr = Render.ScreenSize()
	local f = state.farm
	local show_cs = ui.gpm_show_cs and ui.gpm_show_cs:Get()
	local show_xpm = ui.gpm_show_xpm and ui.gpm_show_xpm:Get()
	local show_st = ui.gpm_show_stacks and ui.gpm_show_stacks:Get()
	local row_cnt = 1 + (show_cs and 1 or 0) + (show_xpm and 1 or 0) + (show_st and 1 or 0)
	local w = 196
	local hh = 76 + row_cnt * 18
	local px = math.floor(H.clamp(h.gpm_pos.x, 6, scr.x - w - 6))
	local py = math.floor(H.clamp(h.gpm_pos.y, 6, scr.y - hh - 6))
	h.gpm_pos.x = px
	h.gpm_pos.y = py
	h.gpm_rect = { x = px, y = py, w = w, h = hh }
	h.gpm_btns = {}

	H.panel_frame(px, py, w, hh, theme, theme.main_background, 10, 0.94, false)

	local hdr_hov = Input.IsCursorInRect(px, py, w - 30, 28)
	if hdr_hov then
		Render.Text(R.font_fa, 10, "\u{f58e}", Vec2(px + 8, py + 10), Color(200, 206, 218, 220))
	else
		Render.FilledCircle(Vec2(px + 13, py + 15), 3.5, state.farm_active and Color(111, 214, 111, 240) or Color(ac.r, ac.g, ac.b, 220), 0, 1, 12)
	end
	Render.Text(R.font_b, 12, L("tnk_gpm_card_title"), Vec2(px + 22, py + 8), Color(238, 242, 248, 255))

	local rx = px + w - 28
	local ry = py + 6
	local rhov = Input.IsCursorInRect(rx, ry, 20, 20)
	h.gpm_btns[#h.gpm_btns + 1] = { id = "reset_gpm", x = rx, y = ry, w = 20, h = 20 }
	Render.FilledRect(Vec2(rx, ry), Vec2(rx + 20, ry + 20), Color(255, 255, 255, rhov and 36 or 14), 5, Enum.DrawFlags.RoundCornersAll)
	Render.Text(R.font_fa, 11, "\u{f021}", Vec2(rx + 4, ry + 4), Color(210, 215, 224, 245))

	local src_mode = ui.gpm_source and ui.gpm_source:Get() or 0
	local src_txt = L(src_mode == 1 and "tnk_gpm_lbl_match" or "tnk_gpm_lbl_sess")
	local ssz = H.text_size(R.font_b, 9, src_txt)
	local sbx = rx - ssz.x - 14
	Render.FilledRect(Vec2(sbx, py + 7), Vec2(sbx + ssz.x + 10, py + 23), Color(ac.r, ac.g, ac.b, 38), 4, Enum.DrawFlags.RoundCornersAll)
	Render.Text(R.font_b, 9, src_txt, Vec2(sbx + 5, py + 10), Color(ac.r, ac.g, ac.b, 245))

	local g_num = tostring(f.gpm or 0)
	local gsz = H.text_size(R.font_b, 22, g_num)
	Render.Text(R.font_b, 22, g_num, Vec2(px + 12, py + 31), Color(255, 214, 92, 255))
	Render.Text(R.font_b, 10, "GPM", Vec2(px + 16 + gsz.x, py + 41), Color(165, 174, 186, 225))

	local secs = f.disp_sec or 0
	local t_str = string.format("%02d:%02d", math.floor(secs / 60), secs % 60)
	local tsz = H.text_size(R.font_n, 11, t_str)
	Render.Text(R.font_n, 11, t_str, Vec2(px + w - tsz.x - 12, py + 39), Color(175, 184, 196, 230))

	Render.FilledRect(Vec2(px + 10, py + 62), Vec2(px + w - 10, py + 63), Color(255, 255, 255, 24))

	local cy = py + 69
	local function draw_stat_row(lbl, val, val_col)
		Render.Text(R.font_n, 11, lbl, Vec2(px + 12, cy), Color(172, 180, 192, 235))
		local vsz = H.text_size(R.font_b, 11, val)
		Render.Text(R.font_b, 11, val, Vec2(px + w - vsz.x - 12, cy), val_col)
		cy = cy + 18
	end

	draw_stat_row(L("tnk_gpm_lbl_gold"), "+" .. tostring(f.disp_gold or 0), Color(245, 210, 95, 245))
	if show_cs then
		draw_stat_row(L("tnk_gpm_lbl_cs"), tostring(f.disp_lh or 0) .. " (" .. string.format("%.1f", f.cs_min or 0) .. "/m)", Color(111, 214, 111, 245))
	end
	if show_xpm then
		draw_stat_row(L("tnk_gpm_lbl_xpm"), tostring(f.xpm or 0), Color(110, 198, 255, 245))
	end
	if show_st then
		draw_stat_row(L("tnk_gpm_lbl_stacks"), tostring(f.disp_stacks or 0), Color(255, 192, 92, 245))
	end
end

function H.map_w2s(wx, wy, mx, my, mw, mh)
	local nx = (wx - K.MAP_MIN) / K.MAP_SPAN
	local ny = 1.0 - (wy - K.MAP_MIN) / K.MAP_SPAN
	return mx + nx * mw, my + ny * mh
end

function H.draw_map_march_box(cast_pos, fx, fy, mx, my, mw, mh, col)
	local px, py = -fy, fx
	local h = K.MARCH_HALF
	local x1, y1 = H.map_w2s(cast_pos.x + fx * h + px * h, cast_pos.y + fy * h + py * h, mx, my, mw, mh)
	local x2, y2 = H.map_w2s(cast_pos.x + fx * h - px * h, cast_pos.y + fy * h - py * h, mx, my, mw, mh)
	local x3, y3 = H.map_w2s(cast_pos.x - fx * h - px * h, cast_pos.y - fy * h - py * h, mx, my, mw, mh)
	local x4, y4 = H.map_w2s(cast_pos.x - fx * h + px * h, cast_pos.y - fy * h + py * h, mx, my, mw, mh)
	Render.Line(Vec2(x1, y1), Vec2(x2, y2), col, 1.4)
	Render.Line(Vec2(x2, y2), Vec2(x3, y3), col, 1.4)
	Render.Line(Vec2(x3, y3), Vec2(x4, y4), col, 1.4)
	Render.Line(Vec2(x4, y4), Vec2(x1, y1), col, 1.4)
end

function H.map_paths(mx, my, mw, mh)
	local h = state.hud
	local paths = h.map_paths
	if paths and paths.x == mx and paths.y == my and paths.w == mw and paths.h == mh then return paths end
	paths = { x = mx, y = my, w = mw, h = mh }
	local function road(id, ...)
		local line = h.map_paths and h.map_paths[id] or {}
		local points = { ... }
		for i = 1, #points, 2 do
			line[(i + 1) / 2] = Vec2(mx + points[i] * mw / 612, my + points[i + 1] * mh / 612)
		end
		if not line.texture then
			local path = '<path d="M' .. table.concat(points, " ") .. '" stroke-width="'
			local function strip(outer, middle, inner)
				local svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 612 612" fill="none" stroke="#fff" stroke-linecap="round" stroke-linejoin="round">'
					.. path .. outer .. '" stroke-opacity="0.20"/>' .. path .. middle .. '" stroke-opacity="0.43"/>'
					.. path .. inner .. '" stroke-opacity="0.33"/></svg>'
				return Render.LoadSvgString(svg, Vec2(612, 612), "tnk_lane_v1_" .. id .. "_" .. outer)
			end
			line.texture, line.glow = strip(21, 14, 8), strip(27, 18, 11)
		end
		return line
	end
	paths[1] = road(1, 94,403, 96,372, 104,332, 105,304, 109,274, 103,250, 105,208, 103,182, 110,149,
		112,133, 116,125, 125,120, 157,114, 187,112, 221,109, 260,105, 285,106, 312,116, 333,118, 365,112, 408,114)
	paths[2] = road(2, 170,428, 199,399, 218,384, 242,370, 259,359, 277,341, 293,321, 314,300,
		328,290, 344,285, 363,267, 379,247, 399,235, 415,224, 434,204)
	paths[3] = road(3, 198,503, 229,503, 252,509, 273,508, 304,512, 342,515, 372,511, 405,507, 431,506,
		462,502, 475,498, 487,484, 501,459, 509,430, 506,404, 511,386, 515,359, 507,329, 503,301, 514,273, 510,255, 513,224)
	h.map_paths = paths
	return paths
end

function H.map_pair_center(pair, paths)
	local a, b = pair.c1.pos, pair.c2.pos
	return H.map_w2s((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, paths.x, paths.y, paths.w, paths.h)
end

function H.map_hit(x, y)
	local h, f = state.hud, state.farm
	local paths = h.map_paths
	if not paths or x < paths.x or x > paths.x + paths.w or y < paths.y or y > paths.y + paths.h then
		for _, b in ipairs(h.map_btns) do
			if x >= b.x and x <= b.x + b.w and y >= b.y and y <= b.y + b.h then return b.id end
		end
		return
	end
	local hit, kind, distance = nil, nil, 121
	for _, c in ipairs(f.camps) do
		local sx, sy = H.map_w2s(c.pos.x, c.pos.y, paths.x, paths.y, paths.w, paths.h)
		local d = (sx - x)^2 + (sy - y)^2
		if d <= distance then hit, kind, distance = c, "camp", d end
	end
	for _, p in ipairs(f.pairs) do
		local sx, sy = H.map_pair_center(p, paths)
		local d = (sx - x)^2 + (sy - y)^2
		if d <= 49 and d < distance then hit, kind, distance = p, "pair", d end
	end
	if hit then return hit, kind end
	local lane, best = nil, 81
	for ln, path in ipairs(paths) do
		for i = 2, #path do
			local a, b = path[i - 1], path[i]
			local dx, dy = b.x - a.x, b.y - a.y
			local denom = dx * dx + dy * dy
			local t = denom > 0 and H.clamp(((x - a.x) * dx + (y - a.y) * dy) / denom, 0, 1) or 0
			local d = (a.x + t * dx - x)^2 + (a.y + t * dy - y)^2
			if d <= best then lane, best = ln, d end
		end
	end
	if lane then return "lane_" .. lane end
end

function H.draw_farm_map_content(now, opacity)
	H.load_farm_prefs()
	H.ensure_render()
	local h = state.hud
	local theme = H.panel_theme()
	local ac = theme.primary
	local scr = Render.ScreenSize()
	local f = state.farm
	local w, hh = 430, 518
	local px = math.floor(H.clamp(h.map_pos.x, 6, scr.x - w - 6))
	local py = math.floor(H.clamp(h.map_pos.y, 6, scr.y - hh - 6))
	h.map_pos.x = px
	h.map_pos.y = py
	h.map_rect = { x = px, y = py, w = w, h = hh }
	h.map_btns = {}
	h.hover_camp = nil
	h.hover_pair = nil

	H.panel_frame(px, py, w, hh, theme, theme.main_background, 10, 0.96 * opacity, false)
	Render.SetGlobalAlpha(opacity)

	local center_y = py + 18
	local title_icon = "\u{f279}"
	local title = L("tnk_map_title")
	local icon_size = H.text_size(R.font_fa, 14, title_icon)
	local title_size = H.text_size(R.font_b, 14, title)
	Render.Text(R.font_fa, 14, title_icon, Vec2(px + 12, math.floor(center_y - icon_size.y * 0.5 + 0.5)), ac)
	Render.Text(R.font_b, 14, title, Vec2(px + 20 + icon_size.x, math.floor(center_y - title_size.y * 0.5 + 0.5)),
		theme.active_widgets_text)

	local cx_btn = px + w - 30
	local xhov = Input.IsCursorInRect(cx_btn, center_y - 10, 20, 20)
	h.map_btns[#h.map_btns + 1] = { id = "close_map", x = cx_btn, y = center_y - 10, w = 20, h = 20 }
	local close_icon = "\u{f00d}"
	local close_size = H.text_size(R.font_fa, 13, close_icon)
	Render.Text(R.font_fa, 13, close_icon, Vec2(math.floor(cx_btn + (20 - close_size.x) * 0.5 + 0.5), math.floor(center_y - close_size.y * 0.5 + 0.5)),
		xhov and ac or theme.primary_widgets_text)

	local mstyle = (ui.map_visual_style and ui.map_visual_style:Get()) or 0
	local show_towers = not ui.map_show_towers or ui.map_show_towers:Get() == true
	local show_tips = not ui.map_show_tooltips or ui.map_show_tooltips:Get() == true

	local mx, my, mw, mh = px + 12, py + 38, w - 24, 406
	local mtex = H.get_map_texture()
	if mtex then
		if mstyle == 2 then
			Render.Image(mtex, Vec2(mx, my), Vec2(mw, mh), Color(218, 224, 232, 255), 6, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0)
			Render.FilledRect(Vec2(mx, my), Vec2(mx + mw, my + mh), Color(10, 12, 16, 52), 6, Enum.DrawFlags.RoundCornersAll)
		else
			Render.Image(mtex, Vec2(mx, my), Vec2(mw, mh), Color(151, 176, 191, 255), 6, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0.72)
			Render.FilledRect(Vec2(mx, my), Vec2(mx + mw, my + mh), Color(8, 13, 19, 86), 6, Enum.DrawFlags.RoundCornersAll)
		end
	else
		Render.FilledRect(Vec2(mx, my), Vec2(mx + mw, my + mh), Color(19, 25, 23, 255), 6, Enum.DrawFlags.RoundCornersAll)
		local rx1, ry1 = H.map_w2s(-7200, 4800, mx, my, mw, mh)
		local rx2, ry2 = H.map_w2s(7200, -4800, mx, my, mw, mh)
		Render.Line(Vec2(rx1, ry1), Vec2(rx2, ry2), Color(38, 86, 118, 165), 8.0)
	end
	Render.Rect(Vec2(mx, my), Vec2(mx + mw, my + mh), Color(255, 255, 255, 28), 6, Enum.DrawFlags.RoundCornersAll, 1)

	Render.PushClip(Vec2(mx, my), Vec2(mx + mw, my + mh), false)

	local paths = H.map_paths(mx, my, mw, mh)
	local hot, hot_kind = H.map_hit(Input.GetCursorPos())
	local bar_y, lw = my + mh + 10, math.floor((mw - 18) / 4)
	local lane_fade, origin, size = {}, Vec2(mx, my), Vec2(mw, mh)
	local lane_on_col = (mstyle == 1) and Color(ac.r, ac.g, ac.b, 155) or Color(118, 218, 147, 145)
	local lane_hov_col = (mstyle == 1) and Color(math.min(255, ac.r + 35), math.min(255, ac.g + 35), math.min(255, ac.b + 35), 235) or Color(169, 255, 186, 225)
	for ln, path in ipairs(paths) do
		local key = "map_lane_" .. ln
		if R.hud_motion[key] == nil then R.hud_motion[key] = f.lane_disabled[ln] and 0 or 1 end
		local lit = H.hud_motion(key, not f.lane_disabled[ln], 0.18)
		local hover = H.hud_motion("road_hover_" .. ln, hot == "lane_" .. ln or Input.IsCursorInRect(mx + (ln - 1) * (lw + 6), bar_y, lw, 24), 0.13)
		lane_fade[ln] = lit
		if mstyle ~= 2 and path.texture then
			local ink = H.hud_mix(Color(192, 93, 82, 102), lane_on_col, lit)
			ink = H.hud_mix(ink, H.hud_mix(Color(254, 142, 113, 215), lane_hov_col, lit), hover)
			Render.Image(path.texture, origin, size, ink)
			if hover > 0 and path.glow then
				Render.Image(path.glow, origin, size, H.panel_alpha(ink, 0.58 * hover))
			end
		end
	end
	if mstyle == 2 then
		local rb_x, rb_y = H.map_w2s(-6600, -6200, mx, my, mw, mh)
		local db_x, db_y = H.map_w2s(6500, 6100, mx, my, mw, mh)
		local tl_x, tl_y = H.map_w2s(-6600, 6100, mx, my, mw, mh)
		local br_x, br_y = H.map_w2s(6500, -6200, mx, my, mw, mh)
		local l_off_col = Color(140, 145, 155, 45)
		local l_on_col = Color(111, 214, 111, 80)
		Render.Line(Vec2(rb_x, rb_y), Vec2(tl_x, tl_y), H.hud_mix(l_off_col, l_on_col, lane_fade[1]), 1.5)
		Render.Line(Vec2(tl_x, tl_y), Vec2(db_x, db_y), H.hud_mix(l_off_col, l_on_col, lane_fade[1]), 1.5)
		Render.Line(Vec2(rb_x, rb_y), Vec2(db_x, db_y), H.hud_mix(l_off_col, l_on_col, lane_fade[2]), 1.5)
		Render.Line(Vec2(rb_x, rb_y), Vec2(br_x, br_y), H.hud_mix(l_off_col, l_on_col, lane_fade[3]), 1.5)
		Render.Line(Vec2(br_x, br_y), Vec2(db_x, db_y), H.hud_mix(l_off_col, l_on_col, lane_fade[3]), 1.5)
	end

	if show_towers then
		for i = 1, #f.towers_cache do
			local tw = f.towers_cache[i]
			local tx, ty = H.map_w2s(tw.pos.x, tw.pos.y, mx, my, mw, mh)
			local tcol = tw.is_ally and Color(90, 220, 120, 225) or Color(235, 90, 85, 225)
			Render.FilledRect(Vec2(tx - 3, ty - 3), Vec2(tx + 3, ty + 3), Color(0, 0, 0, 200), 1, Enum.DrawFlags.RoundCornersAll)
			Render.FilledRect(Vec2(tx - 2, ty - 2), Vec2(tx + 2, ty + 2), tcol, 1, Enum.DrawFlags.RoundCornersAll)
		end
		for i = 1, #f.outposts_cache do
			local op = f.outposts_cache[i]
			local ox, oy = H.map_w2s(op.pos.x, op.pos.y, mx, my, mw, mh)
			local ocol = op.is_ally and Color(80, 210, 255, 235) or Color(255, 160, 60, 235)
			Render.FilledCircle(Vec2(ox, oy), 4.0, Color(0, 0, 0, 210), 0, 1, 12)
			Render.FilledCircle(Vec2(ox, oy), 2.8, ocol, 0, 1, 12)
		end
	end

	for i = 1, #f.pairs do
		local p = f.pairs[i]
		local p1x, p1y = H.map_w2s(p.c1.pos.x, p.c1.pos.y, mx, my, mw, mh)
		local p2x, p2y = H.map_w2s(p.c2.pos.x, p.c2.pos.y, mx, my, mw, mh)
		local psx, psy = H.map_pair_center(p, paths)
		local both_on = (not f.camp_disabled[p.c1.id]) and (not f.camp_disabled[p.c2.id])
		local beam_col = both_on and Color(90, 205, 255, 160) or Color(110, 115, 125, 60)
		Render.Line(Vec2(p1x - 0.5, p1y - 0.5), Vec2(p2x - 0.5, p2y - 0.5), beam_col, both_on and 2.2 or 1.2)
		Render.FilledCircle(Vec2(psx, psy), 4.2, Color(12, 14, 18, 230), 0, 1, 12)
		Render.FilledCircle(Vec2(psx, psy), 2.8, both_on and Color(90, 215, 255, 245) or Color(110, 115, 125, 160), 0, 1, 12)
		if hot == p then
			h.hover_pair = { pair = p, sx = psx, sy = psy }
			Render.Circle(Vec2(psx, psy), 6.0, Color(255, 255, 255, 235), 1.5, 0, 1, false, 16)
		end
	end

	local camp_on_ring = (mstyle == 1) and Color(ac.r, ac.g, ac.b, 255) or Color(119, 226, 73, 255)
	for i = 1, #f.camps do
		local c = f.camps[i]
		local sx, sy = H.map_w2s(c.pos.x, c.pos.y, mx, my, mw, mh)
		local disabled = (f.camp_disabled[c.id] == true)
		local cl_until = f.cleared[c.id]
		local cleared = H.is_camp_cleared(c, now)
		local r
		if mstyle == 2 then
			r = (c.tier == 3) and 7.5 or ((c.tier == 2) and 6.0 or ((c.tier == 1) and 5.2 or 4.4))
			local col
			if disabled then
				col = Color(80, 84, 92, 185)
			elseif cleared then
				col = Color(110, 118, 130, 200)
			elseif c.team == 2 then
				col = (c.tier == 3) and Color(85, 235, 145, 255) or Color(111, 214, 111, 245)
			else
				col = (c.tier == 3) and Color(255, 110, 85, 255) or Color(232, 98, 90, 245)
			end
			Render.FilledCircle(Vec2(sx, sy), r + 1.8, Color(10, 12, 16, 225), 0, 1, 20)
			if c.tier == 3 then
				Render.Circle(Vec2(sx, sy), r + 2.5, Color(255, 205, 75, disabled and 65 or 235), 1.5, 0, 1, false, 20)
			end
			Render.FilledCircle(Vec2(sx, sy), r, col, 0, 1, 20)
			if disabled then
				Render.Line(Vec2(sx - 3, sy - 3), Vec2(sx + 3, sy + 3), Color(220, 95, 90, 220), 1.4)
				Render.Line(Vec2(sx + 3, sy - 3), Vec2(sx - 3, sy + 3), Color(220, 95, 90, 220), 1.4)
			end
		else
			local key = "map_camp_" .. c.id
			if R.hud_motion[key] == nil then R.hud_motion[key] = disabled and 0 or 1 end
			local selected = H.hud_motion(key, not disabled, 0.14)
			local hover = H.hud_motion("camp_hover_" .. c.id, hot == c, 0.12)
			r = ((c.tier == 3) and 8.5 or 7.6) + 2.5 * hover
			local center = Vec2(sx, sy)
			local ring = H.hud_mix(Color(175, 62, 53, 200), camp_on_ring, selected)
			Render.FilledCircle(center, r + 2, Color(4, 7, 10, 160), 0, 1, 28)
			if c.tier == 3 and not disabled then
				Render.Circle(center, r + 2.2, Color(255, 205, 75, 205), 1.3, 0, 1, false, 28)
			end
			Render.FilledCircle(center, r, Color(17, 21, 24, 246), 0, 1, 28)
			Render.Circle(center, r, ring, 1.25 + 0.35 * hover, 0, 1, false, 32)
			if selected > 0 then
				local dot_col = cleared and Color(110, 118, 130, 205) or ring
				Render.FilledCircle(center, (3.4 + hover) * selected, H.panel_alpha(dot_col, selected), 0, 1, 20)
			end
		end

		if not disabled then
			local stacks = (c.jcm and c.jcm.stacks_cache and c.jcm.stacks_cache.count) or 0
			local badge = (cleared and cl_until) and tostring(math.max(1, math.ceil(cl_until - now))) or nil
			if not cleared and stacks >= 2 then badge = "x" .. tostring(stacks) end
			if badge then
				local bsz = H.text_size(R.font_b, 9, badge)
				Render.FilledRect(Vec2(sx + r - 2, sy - r - 6), Vec2(sx + r + bsz.x + 4, sy - r + 5), Color(14, 16, 20, 235), 3, Enum.DrawFlags.RoundCornersAll)
				Render.Text(R.font_b, 9, badge, Vec2(sx + r + 1, sy - r - 5), cleared and Color(225, 230, 240, 235) or Color(255, 210, 80, 255))
			end
			if (state.threat.total_alive or 0) > 0 and H.eval_risk_at(c.pos, now) >= 65 then
				Render.Circle(Vec2(sx, sy), r + 4.0, Color(255, 75, 75, 195), 1.3, 0, 1, false, 20)
			end
		end

		if hot_kind == "camp" and hot == c then
			h.hover_camp = { camp = c, sx = sx, sy = sy }
			h.hover_pair = nil
			if mstyle == 2 then
				Render.Circle(Vec2(sx, sy), r + 3.5, Color(255, 255, 255, 240), 1.6, 0, 1, false, 20)
			end
		end
	end

	if f.target and f.target.stand_pos then
		local me_m = Heroes.GetLocal()
		local t1x, t1y = H.map_w2s(f.target.stand_pos.x, f.target.stand_pos.y, mx, my, mw, mh)
		if me_m and Entity.IsAlive(me_m) then
			local mp = Entity.GetAbsOrigin(me_m)
			if mp then
				local m0x, m0y = H.map_w2s(mp.x, mp.y, mx, my, mw, mh)
				Render.Line(Vec2(m0x, m0y), Vec2(t1x, t1y), Color(111, 214, 111, 215), 1.8)
			end
		end
		local next2_pos = nil
		local best_d2n = 99999
		for pi = 1, #f.pairs do
			local pr = f.pairs[pi]
			if pr.id ~= f.target.id and not f.camp_disabled[pr.c1.id] and not f.camp_disabled[pr.c2.id] then
				local cl1_n = H.is_camp_cleared(pr.c1, now)
				local cl2_n = H.is_camp_cleared(pr.c2, now)
				if not cl1_n and not cl2_n and H.eval_risk_at(pr.stand_pos, now) < 60 then
					local dn = H.dist2d(f.target.stand_pos, pr.stand_pos)
					if dn < best_d2n then
						best_d2n = dn
						next2_pos = pr.stand_pos
					end
				end
			end
		end
		if next2_pos then
			local t2x, t2y = H.map_w2s(next2_pos.x, next2_pos.y, mx, my, mw, mh)
			Render.Line(Vec2(t1x, t1y), Vec2(t2x, t2y), Color(95, 215, 255, 165), 1.4)
			Render.FilledCircle(Vec2(t2x, t2y), 6.5, Color(14, 16, 20, 235), 0, 1, 14)
			Render.Circle(Vec2(t2x, t2y), 6.5, Color(95, 215, 255, 220), 1.0, 0, 1, false, 14)
			Render.Text(R.font_b, 9, "2", Vec2(t2x - 2.5, t2y - 5), Color(95, 215, 255, 255))
		end
		Render.FilledCircle(Vec2(t1x, t1y), 7.0, Color(14, 16, 20, 240), 0, 1, 14)
		Render.Circle(Vec2(t1x, t1y), 7.0, Color(111, 214, 111, 235), 1.2, 0, 1, false, 14)
		Render.Text(R.font_b, 9, "1", Vec2(t1x - 2.5, t1y - 5), Color(111, 214, 111, 255))
		if f.target.kind == "pair" and f.target.pair and f.target.pair.dirs then
			local d_list = (f.target.use_safe_stand and f.target.pair.dirs_safe) or f.target.pair.dirs
			local n_d = math.max(1, #d_list)
			local idx = ((f.pair_cast_idx or 0) % n_d) + 1
			local dvec = d_list[idx]
			local poff = dvec.off or (f.target.use_safe_stand and f.target.pair.cast_off_safe) or f.target.pair.cast_off or K.MARCH_PAIR_CAST_OFFSET
			local cp = Vector(f.target.stand_pos.x + dvec.x * poff, f.target.stand_pos.y + dvec.y * poff, f.target.stand_pos.z)
			H.draw_map_march_box(cp, dvec.x, dvec.y, mx, my, mw, mh, Color(95, 215, 255, 185))
		end
	end

	local me_w = Heroes.GetLocal()
	if show_towers and me_w and ui.precast_wave and ui.precast_wave:Get() then
		local p_waves = H.get_predicted_enemy_waves(me_w, now)
		for i = 1, #p_waves do
			local pw = p_waves[i]
			if not f.lane_disabled[pw.lane] then
				local wx, wy = H.map_w2s(pw.pos.x, pw.pos.y, mx, my, mw, mh)
				Render.FilledCircle(Vec2(wx, wy), 4.0, Color(14, 16, 20, 220), 0, 1, 12)
				Render.FilledCircle(Vec2(wx, wy), 2.7, Color(255, 196, 68, 230), 0, 1, 12)
			end
		end
	end

	local mem_sec = ui.enemy_mem_sec and ui.enemy_mem_sec:Get() or 28
	for _, rec in pairs(state.threat.enemies) do
		if rec.alive and rec.has_pos then
			local ex, ey = H.map_w2s(rec.x, rec.y, mx, my, mw, mh)
			local e_ic = H.img("panorama/images/heroes/icons/" .. tostring(rec.uname) .. "_png.vtex_c")
			if rec.visible then
				local reach_px = H.clamp(((rec.eff_reach or 900) / K.MAP_SPAN) * mw, 8, 52)
				local r_col = ((rec.threat_lvl or 1) >= 3) and Color(245, 88, 78, 145) or Color(245, 148, 82, 85)
				Render.Circle(Vec2(ex, ey), reach_px, r_col, 1.2, 0, 1, false, 24)
				Render.FilledCircle(Vec2(ex, ey), 9.5, Color(232, 70, 70, 235), 0, 1, 18)
				if e_ic then
					Render.Image(e_ic, Vec2(ex - 8, ey - 8), Vec2(16, 16), Color(255, 255, 255, 255), 8, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0)
				end
			else
				local dt = now - rec.last_seen
				if dt >= 0 and dt <= mem_sec then
					local rad_px = H.clamp((rec.ms * dt / K.MAP_SPAN) * mw, 5, 58)
					local a = math.floor(175 * (1.0 - dt / mem_sec))
					Render.Circle(Vec2(ex, ey), rad_px, Color(255, 95, 80, a), 1.3, 0, 1, false, 24)
					local mh_dt = rec.mh_at and (now - rec.mh_at) or 999
					if mh_dt >= 0 and mh_dt <= 6.0 and rec.mh_x and rec.mh_y then
						local mx_p, my_p = H.map_w2s(rec.mh_x, rec.mh_y, mx, my, mw, mh)
						local pulse = (mh_dt % 1.4) / 1.4
						Render.Circle(Vec2(mx_p, my_p), 8 + pulse * 14, Color(255, 145, 55, math.floor(215 * (1 - pulse))), 1.4, 0, 1, false, 20)
					end
					if e_ic then
						Render.Image(e_ic, Vec2(ex - 7, ey - 7), Vec2(14, 14), Color(255, 255, 255, math.max(90, a + 40)), 7, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 1.0)
					end
				end
			end
		end
	end

	if state.threat.hotspots then
		for i = 1, #state.threat.hotspots do
			local hs = state.threat.hotspots[i]
			if hs and hs.pos and now <= hs.expires then
				local hx, hy = H.map_w2s(hs.pos.x, hs.pos.y, mx, my, mw, mh)
				local h_rad = H.clamp(((hs.rad or 1750) / K.MAP_SPAN) * mw, 10, 42)
				local span = math.max(1.0, hs.expires - (hs.at or (hs.expires - 22.0)))
				local ha = math.floor(110 * H.clamp((hs.expires - now) / span, 0.15, 1.0))
				Render.FilledCircle(Vec2(hx, hy), h_rad, Color(245, 76, 76, math.floor(ha * 0.28)), 0, 1, 20)
				Render.Circle(Vec2(hx, hy), h_rad, Color(245, 92, 84, ha), 1.0, 0, 1, false, 20)
			end
		end
	end

	if ui.ward_detect and ui.ward_detect:Get() and state.threat.suspected_wards then
		for i = 1, #state.threat.suspected_wards do
			local wd = state.threat.suspected_wards[i]
			if now <= wd.expires then
				local wx, wy = H.map_w2s(wd.pos.x, wd.pos.y, mx, my, mw, mh)
				local thr_w = H.count_ward_threat_enemies(wd.pos, now)
				local w_rad = H.clamp((1600 / K.MAP_SPAN) * mw, 10, 40)
				local w_col = (thr_w >= 2) and Color(248, 78, 78, 175) or ((thr_w == 1) and Color(255, 185, 65, 130) or Color(155, 165, 180, 75))
				Render.Circle(Vec2(wx, wy), w_rad, w_col, 1.1, 0, 1, false, 20)
				Render.FilledCircle(Vec2(wx, wy), 4.5, Color(14, 16, 20, 225), 0, 1, 12)
				Render.FilledCircle(Vec2(wx, wy), 2.8, w_col, 0, 1, 12)
			end
		end
	end

	local me = Heroes.GetLocal()
	if me and Entity.IsAlive(me) then
		local mp = Entity.GetAbsOrigin(me)
		if mp then
			local tx, ty = H.map_w2s(mp.x, mp.y, mx, my, mw, mh)
			Render.FilledCircle(Vec2(tx, ty), 10.5, Color(95, 215, 255, 240), 0, 1, 20)
			local ih = H.img(K.HERO_ICON)
			if ih then
				Render.Image(ih, Vec2(tx - 9, ty - 9), Vec2(18, 18), Color(255, 255, 255, 255), 9, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0)
			end
		end
	end

	Render.PopClip()

	local bar_y = my + mh + 10
	local lw = math.floor((mw - 18) / 4)
	local lane_keys = { "tnk_map_lane_top", "tnk_map_lane_mid", "tnk_map_lane_bot" }
	for ln = 1, 3 do
		local lx = mx + (ln - 1) * (lw + 6)
		local fade = lane_fade[ln]
		local hov = hot == "lane_" .. ln or Input.IsCursorInRect(lx, bar_y, lw, 24)
		h.map_btns[#h.map_btns + 1] = { id = "lane_" .. tostring(ln), lane = ln, x = lx, y = bar_y, w = lw, h = 24 }
		local bg = H.hud_mix(Color(255, 255, 255, hov and 24 or 12), Color(111, 214, 111, hov and 65 or 42), fade)
		local bdr = H.hud_mix(Color(255, 255, 255, 24), Color(111, 214, 111, 195), fade)
		Render.FilledRect(Vec2(lx, bar_y), Vec2(lx + lw, bar_y + 24), bg, 6, Enum.DrawFlags.RoundCornersAll)
		Render.Rect(Vec2(lx, bar_y), Vec2(lx + lw, bar_y + 24), bdr, 6, Enum.DrawFlags.RoundCornersAll, 1)
		local lt = L(lane_keys[ln])
		local lsz = H.text_size(R.font_b, 11, lt)
		Render.Text(R.font_b, 11, lt, Vec2(lx + (lw - lsz.x) * 0.5, bar_y + 5), H.hud_mix(Color(155, 162, 175, 200), Color(150, 245, 185, 255), fade))
	end

	local st_x = mx + 3 * (lw + 6)
	local st_w = mw - 3 * (lw + 6)
	local st_fade = H.hud_motion("map_stack", ui.auto_stack and ui.auto_stack:Get(), 0.18)
	local st_hov = Input.IsCursorInRect(st_x, bar_y, st_w, 24)
	h.map_btns[#h.map_btns + 1] = { id = "toggle_stack", x = st_x, y = bar_y, w = st_w, h = 24 }
	Render.FilledRect(Vec2(st_x, bar_y), Vec2(st_x + st_w, bar_y + 24), H.hud_mix(Color(255, 255, 255, st_hov and 24 or 12), Color(ac.r, ac.g, ac.b, st_hov and 75 or 50), st_fade), 6, Enum.DrawFlags.RoundCornersAll)
	Render.Rect(Vec2(st_x, bar_y), Vec2(st_x + st_w, bar_y + 24), H.hud_mix(Color(255, 255, 255, 24), Color(ac.r, ac.g, ac.b, 200), st_fade), 6, Enum.DrawFlags.RoundCornersAll, 1)
	local slbl = L("tnk_map_stack_btn")
	local slsz = H.text_size(R.font_b, 11, slbl)
	Render.Text(R.font_b, 11, slbl, Vec2(st_x + (st_w - slsz.x) * 0.5, bar_y + 5), H.hud_mix(Color(155, 162, 175, 200), Color(220, 240, 255, 255), st_fade))

	local p_y = bar_y + 30
	local presets = {
		{ id = "preset_all", lbl = L("tnk_map_preset_all") },
		{ id = "preset_mine", lbl = L("tnk_map_preset_mine") },
		{ id = "preset_tri", lbl = L("tnk_map_preset_tri") },
		{ id = "preset_safe", lbl = L("tnk_map_preset_safe") },
		{ id = "preset_none", lbl = L("tnk_map_preset_none") },
	}
	local active_preset = H.current_map_preset(presets)
	local pw = math.floor((mw - 24) / 5)
	for pi = 1, 5 do
		local pr = presets[pi]
		local pbx = mx + (pi - 1) * (pw + 6)
		local pbw = (pi == 5) and (mw - 4 * (pw + 6)) or pw
		local phov = Input.IsCursorInRect(pbx, p_y, pbw, 24)
		h.map_btns[#h.map_btns + 1] = { id = pr.id, x = pbx, y = p_y, w = pbw, h = 24 }
		local fade = H.hud_motion("map_" .. pr.id, pr.id == active_preset, 0.18)
		local bg = H.hud_mix(Color(255, 255, 255, phov and 30 or 16), H.panel_alpha(ac, 0.26), fade)
		local rim = H.hud_mix(Color(255, 255, 255, phov and 55 or 26), ac, fade)
		H.panel_fill(pbx, p_y, pbw, 24, bg, 6)
		Render.Rect(Vec2(pbx, p_y), Vec2(pbx + pbw, p_y + 24), rim, 6, Enum.DrawFlags.RoundCornersAll, 1 + fade * 0.4)
		local psz = H.text_size(R.font_b, 10, pr.lbl)
		Render.Text(R.font_b, 10, pr.lbl, Vec2(pbx + (pbw - psz.x) * 0.5, p_y + 6), H.hud_mix(Color(228, 234, 244, 245), theme.active_widgets_text, fade))
	end

	if show_tips and h.hover_camp then
		local hc = h.hover_camp
		local c = hc.camp
		local tnames = { [0] = L("tnk_camp_small"), [1] = L("tnk_camp_med"), [2] = L("tnk_camp_large"), [3] = L("tnk_camp_anc") }
		local snames = { [2] = L("tnk_side_rad"), [3] = L("tnk_side_dir") }
		local st = f.camp_disabled[c.id] and L("tnk_hud_off") or L("tnk_hud_on")
		local l1 = string.format("#%d %s %s  [%s]", c.num, snames[c.team] or "", tnames[c.tier] or "", st)
		local l2 = L("tnk_map_click_hint")
		local stacks = (c.jcm and c.jcm.stacks_cache and c.jcm.stacks_cache.count) or 0
		local cl_until = f.cleared[c.id]
		if cl_until and now < cl_until then
			l2 = string.format(L("tnk_map_respawn_fmt"), math.ceil(cl_until - now))
		elseif stacks >= 2 then
			l2 = string.format(L("tnk_map_stacks_fmt"), stacks) .. "  |  " .. l2
		end
		local w1 = H.text_size(R.font_b, 11, l1).x
		local w2 = H.text_size(R.font_n, 10, l2).x
		local tw = math.max(w1, w2) + 16
		local th_box = 38
		local tx = H.clamp(hc.sx + 12, mx, mx + mw - tw - 4)
		local ty = H.clamp(hc.sy - 42, my, my + mh - th_box - 4)
		Render.FilledRect(Vec2(tx, ty), Vec2(tx + tw, ty + th_box), Color(12, 14, 18, 245), 6, Enum.DrawFlags.RoundCornersAll)
		Render.Rect(Vec2(tx, ty), Vec2(tx + tw, ty + th_box), Color(255, 255, 255, 40), 6, Enum.DrawFlags.RoundCornersAll, 1)
		Render.Text(R.font_b, 11, l1, Vec2(tx + 8, ty + 5), f.camp_disabled[c.id] and Color(232, 98, 90, 255) or Color(111, 214, 111, 255))
		Render.Text(R.font_n, 10, l2, Vec2(tx + 8, ty + 21), Color(180, 188, 200, 235))
	elseif show_tips and h.hover_pair then
		local hp = h.hover_pair
		local p = hp.pair
		local both_on = (not f.camp_disabled[p.c1.id]) and (not f.camp_disabled[p.c2.id])
		local l1 = string.format("%s #%d + #%d", L("tnk_map_pair_lbl"), p.c1.num, p.c2.num)
		local l2 = L("tnk_map_pair_hint")
		local tw = math.max(H.text_size(R.font_b, 11, l1).x, H.text_size(R.font_n, 10, l2).x) + 16
		local tx = H.clamp(hp.sx + 12, mx, mx + mw - tw - 4)
		local ty = H.clamp(hp.sy - 42, my, my + mh - 42)
		Render.FilledRect(Vec2(tx, ty), Vec2(tx + tw, ty + 38), Color(12, 14, 18, 245), 6, Enum.DrawFlags.RoundCornersAll)
		Render.Rect(Vec2(tx, ty), Vec2(tx + tw, ty + 38), Color(90, 215, 255, 110), 6, Enum.DrawFlags.RoundCornersAll, 1)
		Render.Text(R.font_b, 11, l1, Vec2(tx + 8, ty + 5), both_on and Color(95, 215, 255, 255) or Color(174, 178, 184, 245))
		Render.Text(R.font_n, 10, l2, Vec2(tx + 8, ty + 21), Color(180, 188, 200, 235))
	end
end

function H.draw_farm_map(now)
	local open = ui.hud_map and ui.hud_map:Get()
	local opacity = H.hud_motion("window_map", open, open and 0.22 or 0.16)
	if opacity > 0 then
		H.draw_farm_map_content(now, opacity)
		Render.ResetGlobalAlpha()
	end
	if not open then
		state.hud.map_rect, state.hud.hover_camp, state.hud.hover_pair, state.hud.map_press = nil, nil, nil, nil
		state.hud.map_btns = {}
	end
end

function H.map_preset_tri_camps(f, team)
	local ids = {}
	for _, pair in ipairs(f.pairs) do
		if pair.team == team then
			ids[pair.c1.id], ids[pair.c2.id] = true, true
		end
	end
	return ids
end

function H.map_preset_disables(id, camp, team, tri)
	if id == "preset_none" then return true end
	if id == "preset_mine" then return camp.team ~= team end
	if id == "preset_safe" then return camp.team ~= team or (camp.pos.x + camp.pos.y) * (team == 2 and 1 or -1) > -1800 end
	if id == "preset_tri" then return not tri[camp.id] end
	return false
end

function H.current_map_preset(presets)
	local f = state.farm
	if #f.camps == 0 then return end
	local team = f.my_team or 2
	local tri = H.map_preset_tri_camps(f, team)
	local match
	for _, preset in ipairs(presets) do
		local same = true
		for _, camp in ipairs(f.camps) do
			if (f.camp_disabled[camp.id] == true) ~= H.map_preset_disables(preset.id, camp, team, tri) then
				same = false
				break
			end
		end
		if same then
			if f.map_preset == preset.id then return preset.id end
			match = match or preset.id
		end
	end
	return match
end

function H.apply_map_preset(pid)
	local f = state.farm
	local team = f.my_team or 2
	local tri = H.map_preset_tri_camps(f, team)
	for _, camp in ipairs(f.camps) do
		f.camp_disabled[camp.id] = H.map_preset_disables(pid, camp, team, tri) and true or nil
	end
	f.map_preset = pid
	H.save_camp_disabled()
end

function H.dodge_pretty_name(key)
	if key == "melee_attack" then
		return L("tnk_dodge_melee_lbl")
	end
	local s = tostring(key or "")
	s = s:gsub("^item_", "")
	s = s:gsub("^npc_dota_hero_", "")
	s = s:gsub("_", " ")
	return s:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)
end

function H.draw_dodge_panel_content(now, opacity)
	local d = state.dodge
	H.load_farm_prefs()
	H.ensure_render()
	local theme = H.panel_theme()
	local scr = Render.ScreenSize()
	local rows = {}
	local max_cols = 5
	for idx, rec in pairs(state.threat.enemies) do
		if rec and rec.hero and rec.uname then
			local list = {}
			local seen_k = {}
			local cached = d.enemy_abs[idx] and d.enemy_abs[idx].list or nil
			if rec.visible or not cached then
				if not Entity.IsDormant(rec.hero) then
					cached = H.dodge_get_cached_ab(rec.hero, now)
				end
			end
			local has_blink_entry = false
			if cached then
				for i = 1, #cached do
					local nm = cached[i].name
					if nm and not seen_k[nm] then
						seen_k[nm] = true
						local is_it = (nm:sub(1, 5) == "item_")
						if cached[i].info.cat == "blink" and is_it then
							has_blink_entry = true
						end
						local ic = is_it and ("panorama/images/items/" .. nm:sub(6) .. "_png.vtex_c") or ("panorama/images/spellicons/" .. nm .. "_png.vtex_c")
						list[#list + 1] = { key = nm, icon = ic, is_item = is_it }
					end
				end
			end
			if not has_blink_entry and not seen_k["item_blink"] then
				seen_k["item_blink"] = true
				list[#list + 1] = { key = "item_blink", icon = "panorama/images/items/blink_png.vtex_c", is_item = true }
			end
			if not NPC.IsRanged(rec.hero) then
				list[#list + 1] = { key = "melee_attack", icon = "panorama/images/items/blades_of_attack_png.vtex_c", is_item = true }
			end
			if #list > max_cols then max_cols = math.min(#list, 10) end
			rows[#rows + 1] = { idx = idx, rec = rec, items = list }
		end
	end
	table.sort(rows, function(a, b) return (a.idx or 0) < (b.idx or 0) end)

	local isz = 30
	local gap = 6
	local row_h = 44
	local header_h = 34
	local w = math.max(360, 14 + 38 + max_cols * (isz + gap) + 12)
	local body_h = (#rows > 0) and (#rows * row_h) or 38
	local hh = header_h + body_h + 10
	local px = math.floor(H.clamp(d.panel_pos.x or 420, 6, scr.x - w - 6))
	local py = math.floor(H.clamp(d.panel_pos.y or 140, 6, scr.y - hh - 6))
	d.panel_pos.x = px
	d.panel_pos.y = py
	d.panel_rect = { x = px, y = py, w = w, h = hh }
	d.panel_btns = {}
	d.panel_hits = {}

	H.panel_frame(px, py, w, hh, theme, theme.main_background, 10, 0.95 * opacity, false)
	Render.SetGlobalAlpha(opacity)
	Render.Text(R.font_fa, 12, "\u{f3ed}", Vec2(px + 11, py + 10), theme.primary)
	Render.Text(R.font_b, 12, L("tnk_dodge_panel_title"), Vec2(px + 30, py + 9), theme.active_widgets_text)

	local cx = px + w - 28
	local cy_b = py + 7
	local xhov = Input.IsCursorInRect(cx, cy_b, 20, 20)
	d.panel_btns[#d.panel_btns + 1] = { id = "close_dodge", x = cx, y = cy_b, w = 20, h = 20 }
	Render.FilledRect(Vec2(cx, cy_b), Vec2(cx + 20, cy_b + 20), Color(255, 255, 255, xhov and 34 or 16), 5, Enum.DrawFlags.RoundCornersAll)
	Render.Text(R.font_b, 11, "X", Vec2(cx + 6, cy_b + 3), Color(215, 220, 230, 240))

	if #rows == 0 then
		Render.Text(R.font_n, 11, L("tnk_dodge_panel_empty"), Vec2(px + 12, py + header_h + 10), theme.primary_widgets_text)
		return
	end

	local tip_txt = nil
	local mx, my = Input.GetCursorPos()
	for r = 1, #rows do
		local row = rows[r]
		local uname = row.rec.uname
		local ry = py + header_h + (r - 1) * row_h
		Render.FilledRect(Vec2(px + 8, ry + 2), Vec2(px + w - 8, ry + row_h - 4), H.panel_alpha(theme.group_background, 0.72), 6, Enum.DrawFlags.RoundCornersAll)

		local hero_off = H.dodge_is_off(uname, "__hero__")
		local hero_fade = H.hud_motion("dodge_hero:" .. uname, hero_off, 0.18)
		local hx = px + 14
		local hy = ry + 6
		local h_ic = H.img("panorama/images/heroes/icons/" .. tostring(uname) .. "_png.vtex_c")
		local h_hov = Input.IsCursorInRect(hx, hy, isz, isz)
		d.panel_hits[#d.panel_hits + 1] = { kind = "hero", uname = uname, key = "__hero__", x = hx, y = hy, w = isz, h = isz }
		if h_ic then
			H.draw_icon_sq(h_ic, hx, hy, isz, false, math.floor(255 - 160 * hero_fade), 6, hero_fade)
		end
		if h_hov then
			Render.Rect(Vec2(hx, hy), Vec2(hx + isz, hy + isz), theme.primary, 6, Enum.DrawFlags.RoundCornersAll, 1.5)
			tip_txt = H.dodge_pretty_name(uname)
		end
		if hero_fade > 0 then
			Render.Line(Vec2(hx + 4, hy + 4), Vec2(hx + isz - 4, hy + isz - 4), Color(235, 76, 70, math.floor(235 * hero_fade)), 2.0)
		end

		local bx = hx + isz + 10
		local max_items = math.min(#row.items, 10)
		for ii = 1, max_items do
			local it = row.items[ii]
			local is_off = hero_off or H.dodge_is_off(uname, it.key)
			local fade = H.hud_motion("dodge_spell:" .. uname .. ":" .. it.key, is_off, 0.18)
			local hov = Input.IsCursorInRect(bx, hy, isz, isz)
			d.panel_hits[#d.panel_hits + 1] = { kind = "spell", uname = uname, key = it.key, x = bx, y = hy, w = isz, h = isz }
			local tex = it.icon and H.img(it.icon) or nil
			if tex then
				H.draw_icon_sq(tex, bx, hy, isz, it.is_item == true, math.floor(255 - 170 * fade), 6, fade)
			else
				Render.FilledRect(Vec2(bx, hy), Vec2(bx + isz, hy + isz), Color(255, 255, 255, math.floor(26 - 14 * fade)), 6, Enum.DrawFlags.RoundCornersAll)
			end
			if hov then
				Render.Rect(Vec2(bx, hy), Vec2(bx + isz, hy + isz), theme.primary, 6, Enum.DrawFlags.RoundCornersAll, 1.5)
				tip_txt = H.dodge_pretty_name(it.key)
			elseif fade < 1 then
				Render.Rect(Vec2(bx, hy), Vec2(bx + isz, hy + isz), Color(255, 255, 255, math.floor(34 * (1 - fade))), 6, Enum.DrawFlags.RoundCornersAll, 1.0)
			end
			if fade > 0 then
				local mark = Color(235, 76, 70, math.floor(230 * fade))
				Render.Line(Vec2(bx + 5, hy + 5), Vec2(bx + isz - 5, hy + isz - 5), mark, 2.0)
				Render.Line(Vec2(bx + isz - 5, hy + 5), Vec2(bx + 5, hy + isz - 5), mark, 2.0)
			end
			bx = bx + isz + gap
		end
	end

	if tip_txt then
		local tsz = H.text_size(R.font_b, 11, tip_txt)
		local tw = math.ceil(tsz.x) + 16
		local tx = math.floor(H.clamp(mx + 14, 8, math.max(8, scr.x - tw - 8)))
		local ty = math.floor(H.clamp(my - 28, 8, math.max(8, scr.y - 28)))
		H.panel_frame(tx, ty, tw, 24, theme, theme.left_tabs_background, 5, 0.96, false, true)
		Render.Text(R.font_b, 11, tip_txt, Vec2(tx + 8, ty + 5), theme.active_widgets_text)
	end
end

function H.draw_dodge_panel(now)
	local open = ui.dodge_enable and ui.dodge_enable:Get() and ui.dodge_panel_open and ui.dodge_panel_open:Get()
	local opacity = H.hud_motion("window_dodge", open, open and 0.22 or 0.16)
	if opacity > 0 then
		H.draw_dodge_panel_content(now, opacity)
		Render.ResetGlobalAlpha()
	end
	if not open then
		state.dodge.panel_rect = nil
		state.dodge.panel_btns, state.dodge.panel_hits = {}, {}
	end
end

function H.dodge_panel_on_key(data)
	if not state.is_hero_active or not data then return true end
	local d = state.dodge
	local pr = d.panel_rect
	if not pr then return true end
	if data.key ~= Enum.ButtonCode.KEY_MOUSE1 then return true end
	local h = state.hud
	local mx, my = Input.GetCursorPos()
	if data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
		for i = 1, #d.panel_btns do
			local b = d.panel_btns[i]
			if mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h then
				h.mouse_down = true
				return false
			end
		end
		for i = 1, #d.panel_hits do
			local b = d.panel_hits[i]
			if mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h then
				h.mouse_down = true
				return false
			end
		end
		if mx >= pr.x and mx <= pr.x + pr.w and my >= pr.y and my <= pr.y + 34 then
			h.drag_target = "dodge"
			h.drag_ox = mx - pr.x
			h.drag_oy = my - pr.y
			return false
		end
		return true
	elseif data.event == Enum.EKeyEvent.EKeyEvent_KEY_UP then
		if h.drag_target == "dodge" then
			h.drag_target = nil
			H.save_hud_pos()
			return false
		end
		if not h.mouse_down then return true end
		for i = 1, #d.panel_btns do
			local b = d.panel_btns[i]
			if mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h then
				h.mouse_down = false
				if b.id == "close_dodge" and ui.dodge_panel_open then
					ui.dodge_panel_open:Set(false)
				end
				return false
			end
		end
		for i = 1, #d.panel_hits do
			local b = d.panel_hits[i]
			if mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h then
				h.mouse_down = false
				local cur = H.dodge_is_off(b.uname, b.key)
				H.dodge_set_off(b.uname, b.key, not cur)
				return false
			end
		end
	end
	return true
end

function H.hud_on_key(data)
	if not state.is_hero_active or not data then return true end
	local h = state.hud
	local mx, my = Input.GetCursorPos()
	if data.key ~= Enum.ButtonCode.KEY_MOUSE1 then return true end
	if data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
		h.status_press, h.map_press = nil, nil
		local sr = h.status_rect
		if sr and Input.IsCursorInRect(sr.x, sr.y, sr.w, sr.h) then
			local ctrl_drag = ui.hud_ctrl_drag:Get() and H.ctrl_held()
			if not ctrl_drag then
				for _, b in ipairs(h.status_btns) do
					if Input.IsCursorInRect(b.x, b.y, b.w, b.h) then
						h.status_press = { id = b.id, x = mx, y = my }
						return false
					end
				end
			end
			if H.can_drag_hud() then
				h.drag_target = "status"
				h.drag_ox, h.drag_oy = mx - h.status_pos.x, my - sr.y
				return false
			end
		end
		if h.gpm_rect then
			for i = 1, #h.gpm_btns do
				local b = h.gpm_btns[i]
				if mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h then
					h.mouse_down = true
					return false
				end
			end
			local gr = h.gpm_rect
			if mx >= gr.x and mx <= gr.x + gr.w and my >= gr.y and my <= gr.y + gr.h and (my <= gr.y + 30 or H.can_drag_hud()) then
				h.drag_target = "gpm"
				h.drag_ox = mx - gr.x
				h.drag_oy = my - gr.y
				return false
			end
		end
		if h.map_rect then
			local mr = h.map_rect
			if mx >= mr.x and mx <= mr.x + mr.w and my >= mr.y and my <= mr.y + mr.h then
				h.map_press = H.map_hit(mx, my) or false
				if my <= mr.y + 34 and mx < mr.x + mr.w - 34 then
					h.drag_target = "map"
					h.drag_ox = mx - mr.x
					h.drag_oy = my - mr.y
				end
				return false
			end
		end
		local as = state.assist
		if as and (not state.farm_active) and ui.farm_assist and ui.farm_assist:Get() and ui.farm_assist_click and ui.farm_assist_click:Get() then
			as.press = nil
			local hits = as.hits or {}
			for i = 1, #hits do
				local hb = hits[i]
				if mx >= hb.x and mx <= hb.x + hb.w and my >= hb.y and my <= hb.y + hb.h then
					as.press = hb.pair and hb.pair.id or nil
					if as.press then return false end
				end
			end
		end
		return true
	elseif data.event == Enum.EKeyEvent.EKeyEvent_KEY_UP then
		if state.assist and state.assist.press then
			local as = state.assist
			local pid = as.press
			as.press = nil
			local hits = as.hits or {}
			for i = 1, #hits do
				local hb = hits[i]
				if hb.pair and hb.pair.id == pid and mx >= hb.x and mx <= hb.x + hb.w and my >= hb.y and my <= hb.y + hb.h then
					local me_a = Heroes.GetLocal()
					if me_a and Entity.IsAlive(me_a) then
						if as.active and as.pair and as.pair.id == pid then
							as.active = false
							as.pair = nil
						else
							H.start_farm_assist(me_a, hb, GameRules.GetGameTime())
						end
					end
					return false
				end
			end
			return false
		end
		if h.drag_target then
			h.drag_target, h.map_press = nil, nil
			H.save_hud_pos()
			return false
		end
		local press = h.status_press
		if press then
			h.status_press = nil
			for _, b in ipairs(h.status_btns) do
				if press.id == b.id and Input.IsCursorInRect(b.x, b.y, b.w, b.h) then
					if b.id == "fold" then
						h.status_folded = not h.status_folded
						H.save_hud_pos()
					elseif b.id == "toggle_farm" then
						state.farm_active = not state.farm_active
						if state.farm_active then
							state.farm.manual_pause_until = 0
							state.farm.next_decide_at = 0
							state.farm.next_order_at = 0
							state.farm.target = nil
							if not state.farm.sess_init then
								H.reset_gpm_session(GameRules.GetGameTime())
							end
						end
						if ui.farm_key and type(ui.farm_key.SetToggled) == "function" then
							ui.farm_key:SetToggled(state.farm_active)
						end
					elseif b.id == "toggle_map" and ui.hud_map then
						ui.hud_map:Set(not ui.hud_map:Get())
					elseif b.id == "toggle_dodge" and ui.dodge_panel_open then
						ui.dodge_panel_open:Set(not ui.dodge_panel_open:Get())
					end
				end
			end
			return false
		end
		if h.map_press ~= nil then
			local pressed = h.map_press
			h.map_press = nil
			if not h.map_rect or not pressed then return false end
			local hit, kind = H.map_hit(mx, my)
			if hit ~= pressed then return false end
			for i = 1, #h.map_btns do
				local b = h.map_btns[i]
				if b.id == hit then
					if b.id == "close_map" and ui.hud_map then
						ui.hud_map:Set(false)
					elseif b.id == "toggle_stack" and ui.auto_stack then
						ui.auto_stack:Set(not ui.auto_stack:Get())
					elseif b.lane then
						state.farm.lane_disabled[b.lane] = not state.farm.lane_disabled[b.lane]
						H.save_lane_disabled()
					elseif b.id:sub(1, 7) == "preset_" then
						H.apply_map_preset(b.id)
					end
					return false
				end
			end
			if kind == "camp" then
				local cid = hit.id
				state.farm.camp_disabled[cid] = (not state.farm.camp_disabled[cid]) and true or nil
				H.save_camp_disabled()
				return false
			elseif kind == "pair" then
				local p = hit
				local both_on = (not state.farm.camp_disabled[p.c1.id]) and (not state.farm.camp_disabled[p.c2.id])
				local new_dis = both_on and true or nil
				state.farm.camp_disabled[p.c1.id] = new_dis
				state.farm.camp_disabled[p.c2.id] = new_dis
				H.save_camp_disabled()
				return false
			end
		end
		if not h.mouse_down then return true end
		h.mouse_down = false
		for i = 1, #h.gpm_btns do
			local b = h.gpm_btns[i]
			if mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h then
				if b.id == "reset_gpm" then
					H.reset_gpm_session(GameRules.GetGameTime())
				end
				return false
			end
		end
	end
	return true
end

function H.upd_script_path()
	local sdir = H.upd_scripts_dir()
	if debug and type(debug.getinfo) == "function" then
		local info = debug.getinfo(1, "S")
		local src = info and info.source
		if type(src) == "string" and src:sub(1, 1) == "@" then
			local cand = src:sub(2):gsub("\\", "/")
			local base = cand:match("([^/]+)$")
			if cand ~= "" and cand:find("%.lua$") and base and not H.upd_is_browser_dup_name(base) and H.upd_read_file(cand) ~= nil then
				return cand
			end
		end
	end
	local files = H.upd_scan_files(true)
	if #files == 1 and not H.upd_is_browser_dup_name(files[1].name) then
		return files[1].path
	end
	if sdir then
		return sdir .. "/" .. K.UPD_FILE
	end
	return nil
end

function H.upd_refresh_ui()
	if not ui.upd_status then
		return
	end
	local u = state.upd
	local st = u.st
	local cur = K.VERSION
	local lat = u.latest or cur
	local mode = ui.upd_mode and ui.upd_mode:Get() or 0
	local text = cur
	if (u.dup_warn or 0) > 0 then
		text = string.format(L("tnk_upd_st_dup"), cur, u.dup_warn)
	elseif u.checked_latest then
		text = string.format(L("tnk_upd_st_idle"), cur)
	elseif mode == 2 then
		text = string.format(L("tnk_upd_st_off"), cur)
	end
	if st == "checking" then
		text = string.format(L("tnk_upd_st_checking"), cur)
	elseif st == "downloading" then
		text = string.format(L("tnk_upd_st_downloading"), lat)
	elseif st == "avail" then
		text = string.format(L("tnk_upd_st_avail"), lat)
	elseif st == "ready" then
		text = string.format(L("tnk_upd_st_ready"), lat)
	elseif st == "err" then
		text = string.format(L("tnk_upd_st_err"), cur)
	elseif st == "nowrite" then
		text = string.format(L("tnk_upd_st_nowrite"), lat)
	end
	u.last_lang = localization.GetLanguage()
	u.last_mode = mode
	ui.upd_status:ForceLocalization(text)
	ui.upd_status:Name(text)
	if ui.upd_reload then
		ui.upd_reload:Visible(u.pending_reload == true or u.dup_reload_at ~= nil)
	end
end

function H.upd_mirror_url(mirror, ref, file)
	local url = mirror.base .. ref .. "/" .. file
	if mirror.bust and ref == "main" and os and type(os.time) == "function" then
		url = url .. "?t=" .. tostring(math.floor(os.time()))
	end
	return url
end

function H.upd_fetch(urls, idx, timeout_sec, validate_fn, on_done, is_stale_fn)
	if is_stale_fn and is_stale_fn() then
		return
	end
	if not HTTP or type(HTTP.Request) ~= "function" then
		on_done(false, "no_http")
		return
	end
	local url = urls[idx]
	if not url then
		on_done(false, "no_url")
		return
	end
	local sent = HTTP.Request("GET", url, { timeout = timeout_sec or 8, headers = { ["User-Agent"] = "Umbrella-" .. K.DB_KEY } }, function(res)
		if is_stale_fn and is_stale_fn() then
			return
		end
		local body = res and res.response or nil
		local ok = res and tonumber(res.code) == 200 and type(body) == "string" and #body > 0
		if ok and validate_fn then
			ok = validate_fn(body) == true
		end
		if ok then
			on_done(true, body)
			return
		end
		if idx < #urls then
			H.upd_fetch(urls, idx + 1, timeout_sec, validate_fn, on_done, is_stale_fn)
		else
			local err = res and (res.error_message or tostring(res.code or "err")) or "err"
			on_done(false, err)
		end
	end, K.DB_KEY .. "_upd_" .. tostring(idx))
	if sent == false then
		if idx < #urls then
			H.upd_fetch(urls, idx + 1, timeout_sec, validate_fn, on_done, is_stale_fn)
		else
			on_done(false, "send_fail")
		end
	end
end

function H.upd_parse_changelog(body, target_ver)
	if type(body) ~= "string" or #body == 0 then
		return nil
	end
	local ru_list, en_list = {}, {}
	local tgt_v = H.upd_parse_ver(target_ver)
	local in_target = false
	local matched_any = false
	local cur_lang = nil
	for raw in body:gmatch("[^\r\n]+") do
		local line = raw:gsub("^%s+", ""):gsub("%s+$", "")
		local hdr = line:match("^%[(.-)%]$")
		if hdr then
			local hv = H.upd_parse_ver(hdr)
			if tgt_v and hv and H.upd_ver_cmp(hv, tgt_v) == 0 then
				in_target = true
				matched_any = true
				cur_lang = nil
			elseif not tgt_v and not matched_any then
				in_target = true
				matched_any = true
				cur_lang = nil
			elseif in_target then
				break
			end
		elseif in_target or not matched_any then
			local low = line:lower()
			if low == "ru:" then
				cur_lang = "ru"
			elseif low == "en:" then
				cur_lang = "en"
			elseif cur_lang and (line:sub(1, 1) == "-" or line:sub(1, 1) == "*") then
				local item = line:sub(2):gsub("^%s+", ""):gsub("%s+$", "")
				if item ~= "" then
					local dst = (cur_lang == "ru") and ru_list or en_list
					if #dst < 6 then
						dst[#dst + 1] = item
					end
				end
			end
		end
	end
	if #ru_list == 0 and #en_list == 0 then
		return nil
	end
	if #ru_list == 0 then
		ru_list = en_list
	end
	if #en_list == 0 then
		en_list = ru_list
	end
	return { ru = ru_list, en = en_list }
end

function H.upd_fetch_changelog(target_ver, on_done)
	local urls = {}
	for _, m in ipairs(K.UPD_MIRRORS) do
		urls[#urls + 1] = H.upd_mirror_url(m, target_ver, "changelog.txt")
	end
	for _, m in ipairs(K.UPD_MIRRORS) do
		urls[#urls + 1] = H.upd_mirror_url(m, "main", "changelog.txt")
	end
	H.upd_fetch(urls, 1, 6, function(body)
		return type(body) == "string" and #body > 0 and not body:find("^%s*<")
	end, function(ok, body)
		if ok then
			on_done(H.upd_parse_changelog(body, target_ver))
		else
			on_done(nil)
		end
	end)
end

function H.upd_open_card(mode)
	local u = state.upd
	u.card_open = true
	u.card_mode = mode or "whatsnew"
	u.card_opened_at = os.clock()
	u.mouse_down = false
	u.scroll = 0
	u.max_scroll = 0
	u.sb_rect = nil
	u.sb_drag = nil
end

function H.upd_wrap_lines(font, fsz, text, max_w)
	local lines = {}
	local cur = ""
	for word in tostring(text or ""):gmatch("%S+") do
		local cand = (cur == "") and word or (cur .. " " .. word)
		if cur ~= "" and Render.TextSize(font, fsz, cand).x > max_w then
			lines[#lines + 1] = cur
			cur = word
		else
			cur = cand
		end
	end
	if cur ~= "" then
		lines[#lines + 1] = cur
	end
	if #lines == 0 then
		lines[1] = ""
	end
	return lines
end

function H.upd_notes_for_card()
	local u = state.upd
	local lang = localization.GetLanguage()
	local is_ru = (lang == "ru")
	if u.card_mode == "avail" or u.card_mode == "downloading" or u.card_mode == "ready" then
		if u.remote_notes then
			local list = is_ru and u.remote_notes.ru or u.remote_notes.en
			if list and #list > 0 then
				return list
			end
		end
		return { L("tnk_upd_card_fallback") }
	end
	local local_list = is_ru and K.CHANGELOG.ru or K.CHANGELOG.en
	if local_list and #local_list > 0 then
		return local_list
	end
	return K.CHANGELOG.en or { L("tnk_upd_card_fallback") }
end

function H.upd_sections_for_card()
	local u = state.upd
	if u.card_mode == "avail" or u.card_mode == "downloading" or u.card_mode == "ready" then
		return { { ver = tostring(u.latest or K.VERSION), items = H.upd_notes_for_card() } }
	end
	local is_ru = (localization.GetLanguage() == "ru")
	local hist = K.CHANGELOG_HISTORY
	if type(hist) == "table" and #hist > 0 then
		local out = {}
		for i = 1, #hist do
			local e = hist[i]
			local list = (is_ru and e.ru or e.en) or e.en
			if list and #list > 0 then
				out[#out + 1] = { ver = e.ver, items = list }
			end
		end
		if #out > 0 then
			return out
		end
	end
	return { { ver = K.VERSION, items = H.upd_notes_for_card() } }
end

function H.upd_get_layout(text_w)
	local u = state.upd
	local lang = localization.GetLanguage()
	local c = u.layout_cache
	if c
		and c.mode == u.card_mode
		and c.latest == u.latest
		and c.notes == u.remote_notes
		and c.lang == lang
		and c.text_w == text_w
		and c.font_n == R.font_n
		and c.font_b == R.font_b
	then
		return c
	end
	local sections = H.upd_sections_for_card()
	local multi_ver = (#sections > 1)
	local wrapped_secs = {}
	local y = 0
	for s_i = 1, #sections do
		local sec = sections[s_i]
		local s_items = sec.items or {}
		local sy0 = y
		local v_lbl = tostring(sec.ver or "")
		local vpw = 0
		if multi_ver then
			vpw = Render.TextSize(R.font_b, 11, v_lbl).x + 12
			y = y + 24
		end
		local w_bullets = {}
		for b_i = 1, #s_items do
			local lines = H.upd_wrap_lines(R.font_n, 13, s_items[b_i], text_w)
			local bh = #lines * 17
			local by0 = y
			w_bullets[#w_bullets + 1] = { lines = lines, bh = bh, y0 = by0, y1 = by0 + bh }
			y = y + bh + 6
		end
		if multi_ver and s_i < #sections then
			y = y + 8
		end
		wrapped_secs[#wrapped_secs + 1] = { ver = v_lbl, vpw = vpw, y0 = sy0, y1 = y, bullets = w_bullets }
	end
	c = {
		mode = u.card_mode,
		latest = u.latest,
		notes = u.remote_notes,
		lang = lang,
		text_w = text_w,
		font_n = R.font_n,
		font_b = R.font_b,
		multi_ver = multi_ver,
		content_h = y,
		sections = wrapped_secs,
	}
	u.layout_cache = c
	return c
end

function H.upd_dl_mark(active)
	local has_db = (type(db) == "userdata" or type(db) == "table")
	if not has_db then return end
	local k = "__better_dl_" .. K.DB_KEY
	if active then
		local now_ep = (os and type(os.time) == "function") and os.time() or math.floor(os.clock())
		db[k] = tostring(now_ep)
		local idx_s = db["__better_uc_ids"]
		if type(idx_s) ~= "string" or idx_s == "" then
			db["__better_uc_ids"] = K.DB_KEY
		elseif not (("," .. idx_s .. ","):find("," .. K.DB_KEY .. ",", 1, true)) then
			db["__better_uc_ids"] = idx_s .. "," .. K.DB_KEY
		end
	elseif db[k] ~= nil then
		db[k] = nil
	end
end

function H.upd_any_other_downloading()
	local has_db = (type(db) == "userdata" or type(db) == "table")
	if not has_db then return false end
	local now_ep = (os and type(os.time) == "function") and os.time() or math.floor(os.clock())
	local ids = { "invoker_pro", "tinker_pro", "arc_pro", "chen_pro", "meepo_pro", "techies_pro", "rubick_pro" }
	local idx_s = db["__better_uc_ids"]
	if type(idx_s) == "string" and idx_s ~= "" then
		for tok in idx_s:gmatch("[^,]+") do
			if tok ~= "" then
				ids[#ids + 1] = tok
			end
		end
	end
	local seen = {}
	for i = 1, #ids do
		local id = ids[i]
		if id ~= K.DB_KEY and not seen[id] then
			seen[id] = true
			local raw = db["__better_dl_" .. id]
			local ts = tonumber(raw)
			if ts and math.abs(now_ep - ts) <= 15 then
				return true
			elseif ts and math.abs(now_ep - ts) > 30 then
				db["__better_dl_" .. id] = nil
			end
		end
	end
	return false
end

function H.upd_install(target_ver, manual)
	local u = state.upd
	if u.st == "downloading" and (os.clock() - (u.busy_since or 0)) <= 125 then
		return
	end
	u.req_id = (u.req_id or 0) + 1
	local my_id = u.req_id
	u.st = "downloading"
	u.busy_since = os.clock()
	u.latest = target_ver
	u._dl_hb_at = u.busy_since
	H.upd_dl_mark(true)
	H.upd_refresh_ui()
	local urls = {}
	for _, m in ipairs(K.UPD_MIRRORS) do
		urls[#urls + 1] = H.upd_mirror_url(m, target_ver, K.UPD_FILE)
	end
	H.upd_fetch(urls, 1, 15, function(body)
		return H.upd_validate_script(body, target_ver)
	end, function(ok, body)
		if u.req_id ~= my_id then
			return
		end
		H.upd_dl_mark(false)
		if not ok then
			u.st = "err"
			u.err = tostring(body or "dl")
			H.upd_refresh_ui()
			return
		end
		if body:sub(1, 3) == "\239\187\191" then
			body = body:sub(4)
		end
		local path = H.upd_script_path()
		local wrote = path ~= nil and H.upd_write_file(path, body) and H.upd_read_file(path) == body
		if not wrote then
			local fname = (path and path:match("([^/]+)$")) or K.UPD_FILE
			local rel_path = "scripts/" .. fname
			if rel_path ~= path and H.upd_write_file(rel_path, body) and H.upd_read_file(rel_path) == body then
				path = rel_path
				wrote = true
			end
		end
		if not wrote then
			if Log and type(Log.Write) == "function" then
				Log.Write("[" .. K.SCRIPT_TITLE .. "] Update write failed: " .. tostring(path or "nil"))
			end
			u.st = "nowrite"
			u.err = "write"
			H.upd_refresh_ui()
			return
		end
		local path_low = path:lower()
		local all_files = H.upd_scan_files(true)
		for i = 1, #all_files do
			local f = all_files[i]
			if f.path:lower() ~= path_low then
				if os and type(os.remove) == "function" then
					os.remove(f.path)
				end
				if H.upd_read_file(f.path) == nil and Log and type(Log.Write) == "function" then
					Log.Write("[" .. K.SCRIPT_TITLE .. "] Cleaned duplicate after update: " .. f.name)
				end
			end
		end
		H.upd_kv_set("upd_post_ver", target_ver)
		u.st = "ready"
		u.pending_reload = true
		local in_game_now = Engine and type(Engine.IsInGame) == "function" and Engine.IsInGame()
		local cur_mode = ui.upd_mode and ui.upd_mode:Get() or 0
		local auto_reload = (not manual) and (cur_mode == 1)
		u.force_reload = false
		u.reload_at = auto_reload and (os.clock() + 1.5) or nil
		if u.card_open then
			u.card_mode = "ready"
		end
		H.upd_refresh_ui()
		if Render and type(Render.CenteredNotification) == "function" then
			local toast_key = (auto_reload and not in_game_now) and "tnk_upd_toast_ready" or "tnk_upd_toast_ready_manual"
			Render.CenteredNotification(string.format(L(toast_key), target_ver), 5.0)
		end
	end, function()
		return u.req_id ~= my_id
	end)
end

function H.upd_check(manual)
	local u = state.upd
	local clk = os.clock()
	if u.st == "downloading" and (clk - (u.busy_since or 0)) <= 125 then
		return
	end
	if u.st == "checking" and (clk - (u.busy_since or 0)) <= 30 then
		return
	end
	if type(K.UPD_MIRRORS) ~= "table" or #K.UPD_MIRRORS == 0 then
		return
	end
	local mode = ui.upd_mode and ui.upd_mode:Get() or 0
	if not manual and mode == 2 then
		return
	end
	u.req_id = (u.req_id or 0) + 1
	local my_id = u.req_id
	u.st = "checking"
	u.busy_since = clk
	H.upd_refresh_ui()
	local urls = {}
	for _, m in ipairs(K.UPD_MIRRORS) do
		urls[#urls + 1] = H.upd_mirror_url(m, "main", "version.txt")
	end
	H.upd_fetch(urls, 1, 6, function(body)
		return H.upd_parse_ver(body) ~= nil and not body:find("<")
	end, function(ok, body)
		if u.req_id ~= my_id then
			return
		end
		if not ok then
			u.st = "err"
			u.err = tostring(body or "ver")
			H.upd_refresh_ui()
			return
		end
		local rv_t = H.upd_parse_ver(body)
		local cv_t = H.upd_parse_ver(K.VERSION)
		if not rv_t or not cv_t then
			u.st = "err"
			H.upd_refresh_ui()
			return
		end
		local rv = string.format("v%d.%d.%d", rv_t[1], rv_t[2], rv_t[3])
		if H.upd_ver_cmp(rv_t, cv_t) <= 0 then
			u.checked_latest = true
			u.st = u.pending_reload and "ready" or "idle"
			H.upd_refresh_ui()
			if manual and not u.pending_reload and Render and type(Render.CenteredNotification) == "function" then
				Render.CenteredNotification(string.format(L("tnk_upd_toast_latest"), K.VERSION), 4.0)
			end
			return
		end
		u.latest = rv
		local cur_mode = ui.upd_mode and ui.upd_mode:Get() or 0
		if not manual and cur_mode == 1 then
			H.upd_install(rv, false)
			return
		end
		u.st = "avail"
		H.upd_refresh_ui()
		H.upd_fetch_changelog(rv, function(notes)
			if u.req_id ~= my_id then
				return
			end
			u.remote_notes = notes
			local skip_ver = tostring(H.upd_kv_get("upd_skip_ver", "") or "")
			local in_game = Engine and type(Engine.IsInGame) == "function" and Engine.IsInGame()
			if manual or ((not in_game) and rv ~= skip_ver and u.auto_shown ~= rv) then
				u.auto_shown = rv
				H.upd_open_card("avail")
			elseif u.notified ~= rv then
				u.notified = rv
				if Render and type(Render.CenteredNotification) == "function" then
					Render.CenteredNotification(string.format(L("tnk_upd_toast_avail"), rv), 6.0)
				end
			end
		end)
	end, function()
		return u.req_id ~= my_id
	end)
end

function H.upd_dedup_on_load()
	local inst_key = "__" .. K.DB_KEY .. "_inst"
	local scan_key = "__" .. K.DB_KEY .. "_scan"
	local inst = _G and _G[inst_key] or nil
	if type(inst) == "table" then
		inst.loaded = true
	end
	if _G then
		_G[scan_key] = nil
	end
	local u = state.upd
	local removed, locked, need_reload = H.upd_consolidate_files()
	u.dup_warn = (locked > 0) and locked or nil
	if locked > 0 and Render and type(Render.CenteredNotification) == "function" then
		Render.CenteredNotification(string.format(L("tnk_upd_toast_dedup_lock"), locked), 9.0)
	end
	if removed > 0 then
		if need_reload then
			H.upd_kv_set("dup_cleaned", tostring(removed))
			local now_ts = (os and type(os.time) == "function") and os.time() or 0
			local last_ts = tonumber(H.upd_kv_get("dup_reload_at", 0)) or 0
			if now_ts == 0 or (now_ts - last_ts) >= 60 then
				u.dup_reload_at = os.clock() + 1.0
				u.pending_reload = true
			elseif Render and type(Render.CenteredNotification) == "function" then
				Render.CenteredNotification(string.format(L("tnk_upd_toast_dedup"), removed, K.UPD_FILE), 7.0)
			end
		elseif Render and type(Render.CenteredNotification) == "function" then
			Render.CenteredNotification(string.format(L("tnk_upd_toast_dedup"), removed, K.UPD_FILE), 7.0)
		end
	end
	local prev_cleaned = tonumber(H.upd_kv_get("dup_cleaned", "")) or 0
	if prev_cleaned > 0 and not u.dup_reload_at then
		H.upd_kv_set("dup_cleaned", nil)
		if Render and type(Render.CenteredNotification) == "function" then
			Render.CenteredNotification(string.format(L("tnk_upd_toast_dedup"), prev_cleaned, K.UPD_FILE), 7.0)
		end
	end
end

function H.upd_tick()
	local u = state.upd
	local clk = os.clock()
	if clk - (u.last_tick or 0) < 0.05 then
		return
	end
	u.last_tick = clk
	local lang = localization.GetLanguage()
	local cur_mode_ui = ui.upd_mode and ui.upd_mode:Get() or 0
	if u.last_lang ~= lang or u.last_mode ~= cur_mode_ui then
		H.upd_refresh_ui()
	end
	local in_game = Engine and type(Engine.IsInGame) == "function" and Engine.IsInGame()
	if (not u.post_checked) and not in_game then
		u.post_checked = true
		local pv = tostring(H.upd_kv_get("upd_post_ver", "") or "")
		if pv == K.VERSION then
			H.upd_kv_set("upd_post_ver", nil)
			H.upd_open_card("done")
		end
	end
	if u.dup_reload_at and clk >= u.dup_reload_at and not in_game then
		u.dup_reload_at = nil
		local now_ts = (os and type(os.time) == "function") and os.time() or 0
		if now_ts > 0 then
			H.upd_kv_set("dup_reload_at", now_ts)
		end
		if Engine and type(Engine.ReloadScriptSystem) == "function" then
			Engine.ReloadScriptSystem()
		end
		return
	end
	if u.st == "downloading" and (clk - (u._dl_hb_at or 0)) >= 1.5 then
		u._dl_hb_at = clk
		H.upd_dl_mark(true)
	end
	if u.pending_reload and u.reload_at and clk >= u.reload_at then
		if cur_mode_ui ~= 1 then
			u.reload_at = nil
		elseif not in_game then
			if H.upd_any_other_downloading() then
				u.reload_at = clk + 1.0
				return
			end
			u.reload_at = nil
			H.upd_dl_mark(false)
			H.upd_stack_clear()
			if Engine and type(Engine.ReloadScriptSystem) == "function" then
				Engine.ReloadScriptSystem()
			end
			return
		end
	end
	if cur_mode_ui == 2 then
		return
	end
	if u.first then
		if clk - u.start_clock >= 2.0 then
			u.first = false
			u.next_tick = clk + K.UPD_CHECK_SEC
			H.upd_check(false)
		end
	elseif clk >= u.next_tick then
		u.next_tick = clk + K.UPD_CHECK_SEC
		H.upd_check(false)
	end
end

function H.upd_draw_btn(id, bx, by, bw, bh, label, accent_fill, e, ac)
	local hov = Input.IsCursorInRect(bx, by, bw, bh)
	local u = state.upd
	u.btns[#u.btns + 1] = { id = id, x = bx, y = by, w = bw, h = bh }
	local bg, bdr, txt
	if accent_fill == "primary" then
		local boost = hov and 18 or 0
		bg = Color(math.min(255, ac.r + boost), math.min(255, ac.g + boost), math.min(255, ac.b + boost), math.floor((hov and 245 or 220) * e))
		bdr = Color(math.min(255, ac.r + 25), math.min(255, ac.g + 25), math.min(255, ac.b + 25), math.floor(235 * e))
		txt = Color(255, 255, 255, math.floor(255 * e))
	elseif accent_fill == "soft" then
		bg = Color(255, 255, 255, math.floor((hov and 26 or 14) * e))
		bdr = Color(255, 255, 255, math.floor((hov and 48 or 24) * e))
		txt = Color(230, 234, 242, math.floor(245 * e))
	else
		bg = Color(255, 255, 255, math.floor((hov and 16 or 6) * e))
		bdr = Color(255, 255, 255, math.floor((hov and 30 or 12) * e))
		txt = Color(175, 182, 196, math.floor((hov and 245 or 200) * e))
	end
	Render.FilledRect(Vec2(bx, by), Vec2(bx + bw, by + bh), bg, 6, Enum.DrawFlags.RoundCornersAll)
	Render.Rect(Vec2(bx, by), Vec2(bx + bw, by + bh), bdr, 6, Enum.DrawFlags.RoundCornersAll, 1)
	local tsz = H.text_size(R.font_b, 12, label)
	Render.Text(R.font_b, 12, label, Vec2(bx + math.floor((bw - tsz.x) * 0.5), by + math.floor((bh - tsz.y) * 0.5)), txt)
end

function H.upd_stack_clear()
	local reg = _G and _G.__better_upd_cards
	if type(reg) == "table" and reg[K.DB_KEY] ~= nil then
		reg[K.DB_KEY] = nil
	end
	local u = state.upd
	local has_db = (type(db) == "userdata" or type(db) == "table")
	if has_db and (not u or u._stack_db_at ~= 0) then
		if db["__better_uc_" .. K.DB_KEY] ~= nil then
			db["__better_uc_" .. K.DB_KEY] = nil
		end
	end
	if u then
		u._stack_db_at = 0
		u._stack_db_h = 0
		u._stack_op_ep = 0
	end
end

function H.upd_stack_collect(clk)
	local out = {}
	local seen = {}
	local now_ep = (os and type(os.time) == "function") and os.time() or math.floor(clk)
	local has_db = (type(db) == "userdata" or type(db) == "table")
	if has_db then
		local ids = { "invoker_pro", "tinker_pro", "arc_pro", "chen_pro", "meepo_pro", "techies_pro", "rubick_pro", K.DB_KEY }
		local idx_s = db["__better_uc_ids"]
		if type(idx_s) == "string" and idx_s ~= "" then
			for tok in idx_s:gmatch("[^,]+") do
				if tok ~= "" then
					ids[#ids + 1] = tok
				end
			end
		end
		for i = 1, #ids do
			local id = ids[i]
			if not seen[id] then
				local raw = db["__better_uc_" .. id]
				if type(raw) == "string" and raw ~= "" then
					local hs, os_s, ts_s = raw:match("^(%d+)|([%d%.]+)|(%d+)$")
					local h_v, op_v, ts_v = tonumber(hs), tonumber(os_s), tonumber(ts_s)
					if h_v and op_v and ts_v and math.abs(now_ep - ts_v) <= 3 then
						seen[id] = true
						out[#out + 1] = { id = id, h = h_v, opened_at = op_v }
					elseif ts_v and math.abs(now_ep - ts_v) > 8 then
						db["__better_uc_" .. id] = nil
					end
				end
			end
		end
	end
	local reg = _G and _G.__better_upd_cards
	if type(reg) == "table" then
		for k, v in pairs(reg) do
			if type(v) == "table" and (clk - (v.ts or 0)) <= 0.45 then
				if not seen[v.id] then
					seen[v.id] = true
					out[#out + 1] = { id = v.id, h = v.h or 260, opened_at = v.opened_at or 0 }
				end
			else
				reg[k] = nil
			end
		end
	end
	table.sort(out, function(a, b)
		if a.opened_at ~= b.opened_at then
			return (a.opened_at or 0) < (b.opened_at or 0)
		end
		return tostring(a.id) < tostring(b.id)
	end)
	return out
end

function H.upd_stack_pos(w, h, scr, clk, opened_at)
	local now_ep = (os and type(os.time) == "function") and os.time() or math.floor(clk)
	local op_ep = state.upd and state.upd._stack_op_ep
	if not op_ep or op_ep <= 0 then
		op_ep = now_ep
		if state.upd then state.upd._stack_op_ep = op_ep end
	end
	if _G then
		if type(_G.__better_upd_cards) ~= "table" then
			_G.__better_upd_cards = {}
		end
		_G.__better_upd_cards[K.DB_KEY] = { id = K.DB_KEY, w = w, h = h, opened_at = op_ep, ts = clk }
	end
	local has_db = (type(db) == "userdata" or type(db) == "table")
	if has_db and state.upd then
		local h_i = math.floor(h)
		if (clk - (state.upd._stack_db_at or 0)) >= 0.45 or state.upd._stack_db_h ~= h_i then
			if (state.upd._stack_db_at or 0) == 0 then
				local idx_s = db["__better_uc_ids"]
				local cur_i = (type(idx_s) == "string") and idx_s or ""
				if not ("," .. cur_i .. ","):find("," .. K.DB_KEY .. ",", 1, true) then
					db["__better_uc_ids"] = (cur_i == "") and K.DB_KEY or (cur_i .. "," .. K.DB_KEY)
				end
			end
			state.upd._stack_db_at = clk
			state.upd._stack_db_h = h_i
			db["__better_uc_" .. K.DB_KEY] = string.format("%d|%.2f|%d", h_i, op_ep, now_ep)
		end
	end
	local list = H.upd_stack_collect(clk)
	if #list == 0 then
		return math.max(12, math.floor(scr.x - w - 20)), 64
	end
	local col = 0
	local y_cur = 64
	for i = 1, #list do
		local it = list[i]
		if it.id == K.DB_KEY then
			if y_cur > 64 and (y_cur + h) > (scr.y - 24) then
				col = col + 1
				y_cur = 64
			end
			break
		end
		local ih = it.h or 260
		if y_cur > 64 and (y_cur + ih) > (scr.y - 24) then
			col = col + 1
			y_cur = 64
		end
		y_cur = y_cur + ih + 12
	end
	local px = math.max(12, math.floor(scr.x - w - 20 - col * (w + 14)))
	return px, y_cur
end

function H.upd_is_top_card(clk)
	local list = H.upd_stack_collect(clk)
	if #list == 0 then return true end
	return list[#list].id == K.DB_KEY
end

function H.upd_draw_card()
	local u = state.upd
	if not u.card_open then
		H.upd_stack_clear()
		if u.card_rect ~= nil then
			u.card_rect = nil
			u.btns = {}
			u.sb_rect = nil
			u.sb_drag = nil
		end
		return
	end
	local in_game = Engine and type(Engine.IsInGame) == "function" and Engine.IsInGame()
	if in_game and u.card_mode == "done" then
		u.card_open = false
		H.upd_stack_clear()
		u.card_rect = nil
		u.btns = {}
		u.sb_rect = nil
		u.sb_drag = nil
		return
	end
	H.ensure_render()
	local scr = Render.ScreenSize()
	local theme = H.panel_theme()
	local ac = theme.primary
	local clk = os.clock()
	R.panel_time = clk
	local t = H.clamp((clk - (u.card_opened_at or clk)) / 0.18, 0, 1)
	local inv_t = 1 - t
	local e = 1 - inv_t * inv_t * inv_t

	local w = 368
	local pad = 16
	local text_w = w - pad * 2 - 26
	local layout = H.upd_get_layout(text_w)
	local wrapped_secs = layout.sections
	local multi_ver = layout.multi_ver
	local content_h = layout.content_h
	local max_view_h = math.max(150, math.min(310, math.floor(scr.y * 0.42)))
	local view_h = math.min(content_h, max_view_h)
	u.max_scroll = math.max(0, content_h - view_h)
	u.scroll = H.clamp(u.scroll or 0, 0, u.max_scroll)

	local is_dl = (u.st == "downloading")
	local is_ready = (u.pending_reload == true) or (u.card_mode == "ready")
	local is_avail = (u.card_mode == "avail") and (not is_ready)
	local extra_h = (is_dl or is_ready) and 28 or 0
	local header_h = 46
	local footer_h = 30
	local h = pad + header_h + 10 + view_h + extra_h + 10 + footer_h + pad

	local px_s, py_s = H.upd_stack_pos(w, h, scr, clk, u.card_opened_at or clk)
	local px = px_s
	local py = math.floor(py_s + (1 - e) * 8)
	u.card_rect = { x = px, y = py, w = w, h = h }
	u.btns = {}

	H.panel_frame(px, py, w, h, theme, theme.main_background, 10, e * 0.96, false)

	local ih = H.img(K.HERO_ICON)
	local ix = px + pad
	local iy = py + pad + 2
	if ih then
		Render.Image(ih, Vec2(ix, iy), Vec2(24, 24), Color(255, 255, 255, math.floor(255 * e)), 5, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0)
	end

	local tx = ix + 34
	Render.Text(R.font_b, 14, L("tnk_upd_card_title"), Vec2(tx, py + pad - 1), Color(242, 244, 248, math.floor(255 * e)))
	local sub_key = "tnk_upd_card_sub_cur"
	if u.card_mode == "done" or is_ready then
		sub_key = "tnk_upd_card_sub_done"
	elseif is_avail then
		sub_key = "tnk_upd_card_sub_avail"
	end
	Render.Text(R.font_n, 12, L(sub_key), Vec2(tx, py + pad + 17), Color(158, 165, 178, math.floor(230 * e)))

	local pill_text = K.VERSION
	local pill_col = Color(ac.r, ac.g, ac.b, math.floor(225 * e))
	local pill_bg = Color(ac.r, ac.g, ac.b, math.floor(38 * e))
	if is_avail or is_dl then
		pill_text = K.VERSION .. " -> " .. tostring(u.latest or K.VERSION)
	elseif is_ready or u.card_mode == "done" then
		pill_text = tostring(u.latest or K.VERSION)
		pill_col = Color(94, 224, 140, math.floor(245 * e))
		pill_bg = Color(94, 224, 140, math.floor(36 * e))
	end
	local psz = H.text_size(R.font_b, 11, pill_text)
	local pw = psz.x + 14
	local ph = 20
	local cx = px + w - pad - 20
	local cy = py + pad + 1
	local pbx = cx - pw - 8
	local pby = cy + 1
	Render.FilledRect(Vec2(pbx, pby), Vec2(pbx + pw, pby + ph), pill_bg, 5, Enum.DrawFlags.RoundCornersAll)
	Render.Text(R.font_b, 11, pill_text, Vec2(pbx + 7, pby + 3), pill_col)

	local xhov = Input.IsCursorInRect(cx, cy, 20, 20)
	u.btns[#u.btns + 1] = { id = "close", x = cx, y = cy, w = 20, h = 20 }
	Render.FilledRect(Vec2(cx, cy), Vec2(cx + 20, cy + 20), Color(255, 255, 255, math.floor((xhov and 30 or 12) * e)), 5, Enum.DrawFlags.RoundCornersAll)
	Render.Text(R.font_b, 11, "X", Vec2(cx + 6, cy + 3), Color(210, 215, 224, math.floor((xhov and 255 or 200) * e)))

	local div_y = py + pad + header_h
	Render.FilledRect(Vec2(px + pad, div_y), Vec2(px + w - pad, div_y + 1), Color(255, 255, 255, math.floor(16 * e)))

	local body_top = div_y + 10
	local body_bot = body_top + view_h
	if (u.max_scroll or 0) > 0 and content_h > 0 then
		local trk_x = px + w - 12
		local trk_y0 = body_top + 2
		local trk_h = math.max(24, view_h - 4)
		local th_h = math.max(24, math.floor(trk_h * (view_h / content_h)))
		local travel = math.max(1, trk_h - th_h)
		if u.sb_drag then
			if Input.IsKeyDown(Enum.ButtonCode.KEY_MOUSE1, true) then
				local _, cur_my = Input.GetCursorPos()
				local new_ty = H.clamp(cur_my - (u.sb_drag.grab or 0), trk_y0, trk_y0 + travel)
				u.scroll = H.clamp(((new_ty - trk_y0) / travel) * u.max_scroll, 0, u.max_scroll)
			else
				u.sb_drag = nil
			end
		end
		local th_y = trk_y0 + math.floor(travel * ((u.scroll or 0) / u.max_scroll))
		u.sb_rect = {
			x = trk_x - 8,
			y = trk_y0 - 4,
			w = 20,
			h = trk_h + 8,
			trk_x = trk_x,
			trk_y0 = trk_y0,
			trk_h = trk_h,
			th_y = th_y,
			th_h = th_h,
			travel = travel,
		}
	else
		u.sb_rect = nil
		u.sb_drag = nil
	end
	local scroll_px = math.floor(u.scroll or 0)
	local base_y = body_top - scroll_px
	local vis_top = scroll_px - 24
	local vis_bot = scroll_px + view_h + 24
	local col_cur_bg = Color(ac.r, ac.g, ac.b, math.floor(38 * e))
	local col_cur_fg = Color(ac.r, ac.g, ac.b, math.floor(240 * e))
	local col_old_bg = Color(255, 255, 255, math.floor(16 * e))
	local col_old_fg = Color(175, 182, 196, math.floor(225 * e))
	local col_rule = Color(255, 255, 255, math.floor(14 * e))
	local col_dot = Color(ac.r, ac.g, ac.b, math.floor(235 * e))
	local col_txt = Color(224, 228, 236, math.floor(245 * e))
	Render.PushClip(Vec2(px + pad, body_top), Vec2(px + w - pad, body_bot), false)
	for s_i = 1, #wrapped_secs do
		local sec = wrapped_secs[s_i]
		if sec.y0 > vis_bot then
			break
		end
		if sec.y1 >= vis_top then
			if multi_ver then
				local sy = base_y + sec.y0
				if sy + 20 >= body_top and sy <= body_bot then
					local vpw = sec.vpw
					local is_cur_v = (s_i == 1)
					Render.FilledRect(Vec2(px + pad, sy), Vec2(px + pad + vpw, sy + 18), is_cur_v and col_cur_bg or col_old_bg, 4, Enum.DrawFlags.RoundCornersAll)
					Render.Text(R.font_b, 11, sec.ver, Vec2(px + pad + 6, sy + 2), is_cur_v and col_cur_fg or col_old_fg)
					Render.FilledRect(Vec2(px + pad + vpw + 8, sy + 9), Vec2(px + w - pad - 10, sy + 10), col_rule)
				end
			end
			local w_bullets = sec.bullets
			for b_i = 1, #w_bullets do
				local b = w_bullets[b_i]
				if b.y0 > vis_bot then
					break
				end
				if b.y1 >= vis_top then
					local by = base_y + b.y0
					Render.FilledCircle(Vec2(px + pad + 4, by + 8), 2.5, col_dot)
					local lines = b.lines
					for j = 1, #lines do
						local ly = by + (j - 1) * 17
						if ly + 17 >= body_top and ly <= body_bot then
							Render.Text(R.font_n, 13, lines[j], Vec2(px + pad + 14, ly), col_txt)
						end
					end
				end
			end
		end
	end
	Render.PopClip()

	if u.sb_rect then
		local sb = u.sb_rect
		local sb_hov = (u.sb_drag ~= nil) or Input.IsCursorInRect(sb.x, sb.y, sb.w, sb.h)
		Render.FilledRect(Vec2(sb.trk_x, sb.trk_y0), Vec2(sb.trk_x + 6, sb.trk_y0 + sb.trk_h), Color(255, 255, 255, math.floor((sb_hov and 28 or 18) * e)), 3, Enum.DrawFlags.RoundCornersAll)
		Render.FilledRect(Vec2(sb.trk_x, sb.th_y), Vec2(sb.trk_x + 6, sb.th_y + sb.th_h), Color(ac.r, ac.g, ac.b, math.floor((sb_hov and 245 or 185) * e)), 3, Enum.DrawFlags.RoundCornersAll)
	end

	local fy_base = body_bot
	if is_dl then
		Render.Text(R.font_n, 12, L("tnk_upd_card_dl"), Vec2(px + pad, fy_base), Color(180, 186, 198, math.floor(240 * e)))
		local bar_y = fy_base + 17
		local bar_w = w - pad * 2
		Render.FilledRect(Vec2(px + pad, bar_y), Vec2(px + pad + bar_w, bar_y + 4), Color(255, 255, 255, math.floor(20 * e)), 2, Enum.DrawFlags.RoundCornersAll)
		local seg_w = math.floor(bar_w * 0.35)
		local travel = bar_w - seg_w
		local phase = (clk * 1.4) % 1
		local sx = px + pad + math.floor(travel * phase)
		Render.FilledRect(Vec2(sx, bar_y), Vec2(sx + seg_w, bar_y + 4), Color(ac.r, ac.g, ac.b, math.floor(235 * e)), 2, Enum.DrawFlags.RoundCornersAll)
	elseif is_ready then
		Render.Text(R.font_n, 12, L("tnk_upd_card_ready"), Vec2(px + pad, fy_base + 4), Color(94, 224, 140, math.floor(245 * e)))
	end

	local fy = py + h - pad - footer_h
	local inner_w = w - pad * 2
	if is_ready then
		local bw1 = math.floor((inner_w - 8) * 0.6)
		local bw2 = inner_w - 8 - bw1
		H.upd_draw_btn("reload", px + pad, fy, bw1, footer_h, L("tnk_upd_btn_reload"), "primary", e, ac)
		H.upd_draw_btn("later", px + pad + bw1 + 8, fy, bw2, footer_h, L("tnk_upd_btn_later"), "soft", e, ac)
	elseif is_avail then
		local gap = 6
		local bw3 = math.floor((inner_w - gap * 2) * 0.30)
		local bw2 = math.floor((inner_w - gap * 2) * 0.28)
		local bw1 = inner_w - gap * 2 - bw2 - bw3
		H.upd_draw_btn("update", px + pad, fy, bw1, footer_h, L("tnk_upd_btn_update"), "primary", e, ac)
		H.upd_draw_btn("later", px + pad + bw1 + gap, fy, bw2, footer_h, L("tnk_upd_btn_later"), "soft", e, ac)
		H.upd_draw_btn("skip", px + pad + bw1 + gap + bw2 + gap, fy, bw3, footer_h, L("tnk_upd_btn_skip"), "ghost", e, ac)
	else
		H.upd_draw_btn("ok", px + pad, fy, inner_w, footer_h, L("tnk_upd_btn_ok"), "soft", e, ac)
	end
end

function H.upd_on_key(data)
	local u = state.upd
	if not u.card_open or not data then
		return true
	end
	if data.key == Enum.ButtonCode.KEY_ESCAPE and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
		if not H.upd_is_top_card(os.clock()) then
			return true
		end
		u.card_open = false
		H.upd_stack_clear()
		u.sb_drag = nil
		return false
	end
	local mx, my = Input.GetCursorPos()
	local r = u.card_rect
	local inside = r and mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h
	local is_scroll_up = (data.event == Enum.EKeyEvent.EKeyEvent_SCROLL_UP)
		or (data.key == Enum.ButtonCode.KEY_MWHEELUP and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN)
	local is_scroll_down = (data.event == Enum.EKeyEvent.EKeyEvent_SCROLL_DOWN)
		or (data.key == Enum.ButtonCode.KEY_MWHEELDOWN and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN)
	if (is_scroll_up or is_scroll_down) and inside then
		if (u.max_scroll or 0) > 0 then
			local step = is_scroll_up and -42 or 42
			u.scroll = H.clamp((u.scroll or 0) + step, 0, u.max_scroll)
		end
		return false
	end
	if data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN and (u.max_scroll or 0) > 0 and (inside or (not Heroes.GetLocal() and H.upd_is_top_card(os.clock()))) then
		if data.key == Enum.ButtonCode.KEY_UP or data.key == Enum.ButtonCode.KEY_DOWN
			or data.key == Enum.ButtonCode.KEY_PAGEUP or data.key == Enum.ButtonCode.KEY_PAGEDOWN
		then
			local kstep = (data.key == Enum.ButtonCode.KEY_UP) and -34
				or (data.key == Enum.ButtonCode.KEY_DOWN) and 34
				or (data.key == Enum.ButtonCode.KEY_PAGEUP) and -140
				or 140
			u.scroll = H.clamp((u.scroll or 0) + kstep, 0, u.max_scroll)
			return false
		end
	end
	if data.key ~= Enum.ButtonCode.KEY_MOUSE1 then
		return true
	end
	if data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
		local sb = u.sb_rect
		if sb and (u.max_scroll or 0) > 0 and mx >= sb.x and mx <= sb.x + sb.w and my >= sb.y and my <= sb.y + sb.h then
			if my >= sb.th_y and my <= sb.th_y + sb.th_h then
				u.sb_drag = { grab = my - sb.th_y }
			else
				local new_ty = H.clamp(my - sb.th_h * 0.5, sb.trk_y0, sb.trk_y0 + sb.travel)
				u.scroll = H.clamp(((new_ty - sb.trk_y0) / sb.travel) * u.max_scroll, 0, u.max_scroll)
				u.sb_drag = { grab = sb.th_h * 0.5 }
			end
			u.mouse_down = true
			return false
		end
		if inside then
			u.mouse_down = true
			return false
		end
		return true
	elseif data.event == Enum.EKeyEvent.EKeyEvent_KEY_UP then
		if u.sb_drag then
			u.sb_drag = nil
			u.mouse_down = false
			return false
		end
		if not u.mouse_down and not inside then
			return true
		end
		u.mouse_down = false
		if inside then
			for i = 1, #u.btns do
				local b = u.btns[i]
				if mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h then
					if b.id == "close" or b.id == "later" or b.id == "ok" then
						u.reload_at = nil
						u.force_reload = false
						u.card_open = false
						H.upd_stack_clear()
					elseif b.id == "skip" then
						if u.latest then
							H.upd_kv_set("upd_skip_ver", u.latest)
						end
						u.reload_at = nil
						u.force_reload = false
						u.card_open = false
						H.upd_stack_clear()
					elseif b.id == "update" then
						if u.latest then
							H.upd_install(u.latest, true)
						end
					elseif b.id == "reload" then
						u.reload_at = nil
						H.upd_dl_mark(false)
						if Engine and type(Engine.ReloadScriptSystem) == "function" then
							H.upd_stack_clear()
							Engine.ReloadScriptSystem()
						end
					end
					break
				end
			end
			return false
		end
	end
	return true
end

if ui.upd_check then
	ui.upd_check:SetCallback(function()
		H.upd_check(true)
	end)
end
if ui.upd_changelog then
	ui.upd_changelog:SetCallback(function()
		local u = state.upd
		if u.card_open then
			u.card_open = false
			return
		end
		local mode = u.pending_reload and "ready" or ((u.st == "avail") and "avail" or "whatsnew")
		H.upd_open_card(mode)
	end)
end
if ui.upd_reload then
	ui.upd_reload:SetCallback(function()
		state.upd.reload_at = nil
		H.upd_dl_mark(false)
		H.upd_stack_clear()
		if Engine and type(Engine.ReloadScriptSystem) == "function" then
			Engine.ReloadScriptSystem()
		end
	end)
end
if ui.gpm_reset then
	ui.gpm_reset:SetCallback(function()
		state.farm.gpm_reset_req = true
	end)
end
if ui.debug_dump then
	ui.debug_dump:SetCallback(function()
		H.dump_debug_log()
	end)
end

function H.dodge_ability_name(ab)
	if not ab or not Entity.IsAbility(ab) then return nil end
	return Ability.GetName(ab)
end

function H.dodge_cat_enabled(cat)
	if cat == "blink" then return ui.dodge_blinks and ui.dodge_blinks:Get() == true
	elseif cat == "ult" then return ui.dodge_ults and ui.dodge_ults:Get() == true
	elseif cat == "stun" then return ui.dodge_stuns and ui.dodge_stuns:Get() == true
	elseif cat == "charge" then return ui.dodge_charges and ui.dodge_charges:Get() == true
	elseif cat == "melee" then return ui.dodge_melee and ui.dodge_melee:Get() == true
	end
	return false
end

function H.dodge_get_cached_ab(enemy, now)
	if not enemy then return {} end
	local idx = Entity.GetIndex(enemy)
	local d = state.dodge
	local cache = d.enemy_abs[idx]
	if cache and (now - (cache.at or -999)) < 1.2 then
		return cache.list
	end
	local list = {}
	for i = 0, 15 do
		local ab = NPC.GetAbilityByIndex(enemy, i)
		if ab then
			local nm = Ability.GetName(ab)
			local info = nm and K.DODGE_THREATS[nm]
			if info then
				list[#list + 1] = { ab = ab, name = nm, info = info, is_item = false }
			end
		end
	end
	for i = 0, 8 do
		local it = NPC.GetItemByIndex(enemy, i)
		if it then
			local nm = Ability.GetName(it)
			local info = nm and K.DODGE_THREATS[nm]
			if info then
				list[#list + 1] = { ab = it, name = nm, info = info, is_item = true }
			end
		end
	end
	d.enemy_abs[idx] = { at = now, list = list }
	return list
end

function H.dodge_find_cast_pos(me, me_pos, threat_pos, dist_offset, now)
	local dx, dy = H.norm2d(threat_pos.x - me_pos.x, threat_pos.y - me_pos.y)
	if not (ui.dodge_safe_dir and ui.dodge_safe_dir:Get()) then
		return H.vec_ground(me_pos.x + dx * dist_offset, me_pos.y + dy * dist_offset, me_pos.z)
	end
	local fpos = state.farm.fountain_pos or H.get_fountains(me) or Vector(-7456, -6938, 393)
	local d_cur_thr = H.dist2d(me_pos, threat_pos)
	local d_cur_fnt = H.dist2d(me_pos, fpos)
	local towers = state.farm.towers_cache or {}
	local zones = H.combat_danger_zones(me, now)
	local angles = { 0, 0.45, -0.45, 0.90, -0.90, 1.35, -1.35, 1.80, -1.80, 2.35, -2.35 }
	local best_cast = H.vec_ground(me_pos.x + dx * dist_offset, me_pos.y + dy * dist_offset, me_pos.z)
	local best_score = -999999
	for i = 1, #angles do
		local a = angles[i]
		local ca, sa = math.cos(a), math.sin(a)
		local tx = dx * ca - dy * sa
		local ty = dx * sa + dy * ca
		local land = H.vec_ground(me_pos.x - tx * 410, me_pos.y - ty * 410, me_pos.z)
		local mid = H.vec_ground(me_pos.x - tx * 205, me_pos.y - ty * 205, me_pos.z)
		local sc = -math.abs(a) * 18
		if H.is_traversable_clean(land) then
			sc = sc + 120
		else
			sc = sc - 520
		end
		if H.is_traversable_clean(mid) then
			sc = sc + 40
		end
		if H.pos_in_danger_zone(land, zones, 85) then
			sc = sc - 1800
		end
		sc = sc + (H.dist2d(land, threat_pos) - d_cur_thr) * 0.16
		if H.dist2d(land, fpos) < d_cur_fnt then
			sc = sc + 25
		end
		for ti = 1, #towers do
			local tw = towers[ti]
			if tw and not tw.is_ally and H.dist2d(land, tw.pos) < 920 then
				sc = sc - 450
			end
		end
		if sc > best_score then
			best_score = sc
			best_cast = H.vec_ground(me_pos.x + tx * dist_offset, me_pos.y + ty * dist_offset, me_pos.z)
		end
	end
	return best_cast
end

function H.dodge_try_cast(me, threat_pos, enemy, ab_key, cat, is_lethal_global, now)
	if not (ui.dodge_enable and ui.dodge_enable:Get()) then return false end
	if not H.dodge_cat_enabled(cat) then return false end
	if H.is_disabled_self(me) or H.in_fountain(me) then return false end
	local t = now or GameRules.GetGameTime()
	if H.is_ext_cast_yielding(t) or t < (state.ext_save_until or 0) then
		return false
	end
	if enemy and (H.is_enemy_neutralized(enemy) or (enemy == state.ext_disable_tgt and t < (state.ext_disable_until or 0))) then
		return false
	end
	local enemy_name = (enemy and NPC.GetUnitName(enemy)) or "global"
	if H.dodge_is_off(enemy_name, "__hero__") or H.dodge_is_off(enemy_name, ab_key) then
		return false
	end
	local d = state.dodge
	if (t - (d.last_cast_at or -999)) < 0.08 then return false end
	local k = enemy_name .. ":" .. tostring(ab_key)
	if d.last_key == k and (t - (d.last_key_at or -999)) < 0.45 then
		return false
	end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos or not threat_pos then return false end
	if (ui.dodge_invis_safe and ui.dodge_invis_safe:Get()) and not is_lethal_global then
		if NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVISIBLE) and not H.is_revealed_invis(me, me_pos, t) then
			return false
		end
	end
	if (ui.dodge_preserve_tp and ui.dodge_preserve_tp:Get()) and not is_lethal_global and NPC.HasModifier(me, "modifier_teleporting") then
		if cat == "blink" or cat == "melee" or H.dist2d(me_pos, threat_pos) > 550 then
			return false
		end
	end
	if cat == "melee" and ((state.combat and state.combat.active) or (state.escape and state.escape.active)) and (NPC.HasModifier(me, "modifier_tinker_rearm") or NPC.IsChannellingAbility(me) or state.rearm_pending) then
		return false
	end
	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	if not H.can_cast(turrets, me) then return false end
	local cast_pos = H.dodge_find_cast_pos(me, me_pos, threat_pos, K.TURRET_DODGE_OFFSET, t)
	if not cast_pos then return false end
	if NPC.HasModifier(me, "modifier_tinker_rearm") or NPC.HasModifier(me, "modifier_teleporting") or NPC.IsChannellingAbility(me) then
		H.abort_channel_now(me, "tnk_dodge")
	end
	if not H.cast_pos(me, turrets, cast_pos, true, "tnk_dodge") then
		return false
	end
	d.last_cast_at = t
	d.last_key = k
	d.last_key_at = t
	state.farm.cast_lock_until = math.max(state.farm.cast_lock_until or 0, t + 0.54)
	state.farm.mobility_lock_until = math.max(state.farm.mobility_lock_until or 0, t + 0.65)
	state.farm.next_order_at = math.max(state.farm.next_order_at or 0, t + 0.28)
	if state.escape then
		state.escape.next_order_at = math.max(state.escape.next_order_at or 0, t + 0.55)
	end
	if state.combat then
		state.combat.next_order_at = math.max(state.combat.next_order_at or 0, t + 0.30)
		state.combat.next_move_at = math.max(state.combat.next_move_at or 0, t + 0.54)
	end
	if (t - (d.last_toast_at or -999)) >= 2.5 then
		d.last_toast_at = t
		H.push_toast("dodge", L("tnk_toast_dodge"), ab_key, threat_pos, enemy_name ~= "global" and enemy_name or nil, "panorama/images/spellicons/tinker_deploy_turrets_png.vtex_c", 3.5, t)
	end
	return true
end

function H.dodge_match_proj_name(pname)
	if not pname or pname == "" then return nil end
	local lo = pname:lower()
	if lo:find("meat_hook", 1, true) then return "pudge_meat_hook"
	elseif lo:find("hookshot", 1, true) then return "rattletrap_hookshot"
	elseif lo:find("spell_arrow", 1, true) or lo:find("mirana_arrow", 1, true) then return "mirana_arrow"
	elseif lo:find("lion_spell_impale", 1, true) then return "lion_impale"
	elseif lo:find("nyx_assassin_impale", 1, true) then return "nyx_assassin_impale"
	elseif lo:find("mars_spear", 1, true) then return "mars_spear"
	elseif lo:find("ice_path", 1, true) then return "jakiro_ice_path"
	elseif lo:find("tornado", 1, true) then return "invoker_tornado"
	elseif lo:find("ice_shards", 1, true) then return "tusk_ice_shards"
	elseif lo:find("shackleshot", 1, true) then return "windrunner_shackleshot"
	elseif lo:find("earthbind", 1, true) then return "meepo_earthbind"
	elseif lo:find("bushwhack", 1, true) then return "hoodwink_bushwhack"
	elseif lo:find("blast_off", 1, true) then return "techies_suicide"
	elseif lo:find("celestial_hammer", 1, true) then return "dawnbreaker_celestial_hammer"
	elseif lo:find("dead_shot", 1, true) then return "muerta_dead_shot"
	elseif lo:find("timber_chain", 1, true) then return "shredder_timber_chain"
	end
	return nil
end

function H.dodge_on_order(data)
	if not state.is_hero_active or not data or not data.npc or not data.ability then return end
	if not (ui.dodge_enable and ui.dodge_enable:Get()) then return end
	local me = Heroes.GetLocal()
	if not me or Entity.IsSameTeam(me, data.npc) or not Entity.IsHero(data.npc) then return end
	if H.is_enemy_neutralized(data.npc) then return end
	local ab_name = H.dodge_ability_name(data.ability)
	local info = ab_name and K.DODGE_THREATS[ab_name]
	if not info then return end
	local me_pos = Entity.GetAbsOrigin(me)
	local en_pos = Entity.GetAbsOrigin(data.npc)
	if not me_pos or not en_pos then return end
	local now = GameRules.GetGameTime()
	if H.is_ext_cast_yielding(now) or now < (state.ext_save_until or 0) then return end
	local d_en = H.dist2d(me_pos, en_pos)
	local cp_ab = Ability.GetCastPoint(data.ability, true) or 0
	if cp_ab >= 0.20 and H.has_ready_auto_disable(me, data.npc, d_en) then
		return
	end
	if data.target == me then
		H.dodge_try_cast(me, en_pos, data.npc, ab_name, info.cat, info.global == true, now)
		return
	end
	local rad = info.radius or (info.cat == "blink" and 480 or 460)
	if data.position and (data.position.x ~= 0 or data.position.y ~= 0) then
		if H.dist2d(me_pos, data.position) <= rad then
			local thr = (info.cat == "blink") and data.position or en_pos
			H.dodge_try_cast(me, thr, data.npc, ab_name, info.cat, info.global == true, now)
			return
		end
	end
	if (info.area or info.global) and d_en <= rad then
		H.dodge_try_cast(me, en_pos, data.npc, ab_name, info.cat, info.global == true, now)
	end
end

function H.dodge_on_projectile(data)
	if not state.is_hero_active or not data or data.isAttack then return end
	if not (ui.dodge_enable and ui.dodge_enable:Get()) then return end
	local me = Heroes.GetLocal()
	if not me or data.target ~= me then return end
	local src = data.source
	if not src or Entity.IsSameTeam(me, src) or not Entity.IsHero(src) then return end
	local ab_name = H.dodge_ability_name(data.ability) or H.dodge_match_proj_name(data.fullName or data.name or "")
	local info = ab_name and K.DODGE_THREATS[ab_name]
	if not info then return end
	local src_pos = Entity.GetAbsOrigin(src) or data.target_loc
	if src_pos then
		H.dodge_try_cast(me, src_pos, src, ab_name, info.cat, info.global == true, GameRules.GetGameTime())
	end
end

function H.dodge_on_linear_proj(data)
	if not state.is_hero_active or not data or not data.origin or not data.velocity then return end
	if not (ui.dodge_enable and ui.dodge_enable:Get()) then return end
	local me = Heroes.GetLocal()
	if not me then return end
	if data.source and (Entity.IsSameTeam(me, data.source) or not Entity.IsAlive(data.source)) then return end
	local ab_name = H.dodge_match_proj_name(data.fullName or data.name or "")
	local info = ab_name and K.DODGE_THREATS[ab_name]
	if not info then return end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return end
	local vx, vy = data.velocity.x or 0, data.velocity.y or 0
	local v2 = vx * vx + vy * vy
	if v2 < 100 then return end
	local ox, oy = data.origin.x, data.origin.y
	local t_proj = ((me_pos.x - ox) * vx + (me_pos.y - oy) * vy) / v2
	if t_proj < -0.05 or t_proj > 1.35 then return end
	local ct = H.clamp(t_proj, 0, 1.35)
	local cx, cy = ox + vx * ct, oy + vy * ct
	local d_line = H.dist2d_xy(me_pos.x, me_pos.y, cx, cy)
	if d_line <= 160 then
		local inv = 1 / math.sqrt(v2)
		local px, py = -vy * inv, vx * inv
		local fpos = state.farm.fountain_pos or H.get_fountains(me) or Vector(-7456, -6938, 393)
		local fx, fy = fpos.x - me_pos.x, fpos.y - me_pos.y
		if (px * fx + py * fy) < 0 then
			px, py = -px, -py
		end
		local thr = H.vec_ground(me_pos.x - px * 220, me_pos.y - py * 220, me_pos.z)
		H.dodge_try_cast(me, thr, data.source, ab_name, info.cat, false, GameRules.GetGameTime())
	end
end

function H.dodge_on_hurt(data)
	if not state.is_hero_active or not data or not data.source or not data.ability then return end
	if not (ui.dodge_enable and ui.dodge_enable:Get()) then return end
	local me = Heroes.GetLocal()
	if not me or data.target ~= me or Entity.IsSameTeam(me, data.source) or not Entity.IsHero(data.source) then return end
	local ab_name = H.dodge_ability_name(data.ability)
	local info = ab_name and K.DODGE_THREATS[ab_name]
	if not info or (info.cat ~= "ult" and info.cat ~= "blink") then return end
	local src_pos = Entity.GetAbsOrigin(data.source)
	if src_pos then
		H.dodge_try_cast(me, src_pos, data.source, ab_name, info.cat, info.global == true, GameRules.GetGameTime())
	end
end

function H.tick_turret_dodge(me, now)
	if not (ui.dodge_enable and ui.dodge_enable:Get()) then return end
	if H.in_fountain(me) or H.is_disabled_self(me) then return end
	if H.is_ext_cast_yielding(now) or now < (state.ext_save_until or 0) then return end
	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	if not H.can_cast(turrets, me) then return end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return end
	local mx, my = me_pos.x, me_pos.y
	local my_team = Entity.GetTeamNum(me)
	local melee_ok = (ui.dodge_melee and ui.dodge_melee:Get()) and (H.dota_time(now) >= ((ui.dodge_melee_min and ui.dodge_melee_min:Get() or 8) * 60))

	for _, rec in pairs(state.threat.enemies) do
		local eh = rec.hero
		local skip_eh = (not eh) or H.is_enemy_neutralized(eh) or (eh == state.ext_disable_tgt and now < (state.ext_disable_until or 0))
		if rec.alive and rec.visible and rec.has_pos and not skip_eh then
			local d = H.dist2d_xy(mx, my, rec.x, rec.y)
			if rec.dodge_px and rec.dodge_pt and (now - rec.dodge_pt) <= 0.18 then
				local jump_d = H.dist2d_xy(rec.x, rec.y, rec.dodge_px, rec.dodge_py)
				if jump_d >= 380 and d <= 470 and rec.has_blink then
					local abs = H.dodge_get_cached_ab(eh, now)
					for i = 1, #abs do
						local e = abs[i]
						if e.info.cat == "blink" and (Ability.GetCooldown(e.ab) or 0) > 0 then
							rec.dodge_px, rec.dodge_py, rec.dodge_pt = rec.x, rec.y, now
							H.dodge_try_cast(me, Vector(rec.x, rec.y, rec.z), eh, e.name, "blink", false, now)
							return
						end
					end
				end
			end
			rec.dodge_px, rec.dodge_py, rec.dodge_pt = rec.x, rec.y, now

			if d <= 1650 then
				local abs = H.dodge_get_cached_ab(eh, now)
				local saw_phase = false
				for i = 1, #abs do
					local e = abs[i]
					local info = e.info
					local lvl_ok = e.is_item or ((Ability.GetLevel(e.ab) or 0) >= 1)
					if lvl_ok and info.mod and NPC.HasModifier(eh, info.mod) then
						local trig = false
						if e.name == "techies_suicide" then
							trig = (d <= 540) or (rec.approaching_me and d <= 720)
						else
							trig = (d <= 480 and (rec.approaching_me or d <= 360))
						end
						if trig and H.dodge_try_cast(me, Vector(rec.x, rec.y, rec.z), eh, e.name, info.cat, false, now) then
							return
						end
					elseif lvl_ok and (Ability.IsInAbilityPhase(e.ab) or (e.name == "elder_titan_echo_stomp" and Ability.IsChannelling(e.ab))) then
						saw_phase = true
						local trig = false
						if info.cat == "ult" then
							trig = d <= ((info.radius or 520) + 75)
						elseif info.cat == "blink" then
							trig = d <= 1250 and NPC.FindRotationAngle(eh, me_pos) <= 0.55
						else
							local max_r = (info.radius or 1100) + 60
							trig = d <= max_r and (d <= 390 or NPC.FindRotationAngle(eh, me_pos) <= 0.65)
						end
						if trig then
							local cp_ab = Ability.GetCastPoint(e.ab, true) or 0
							local wait_dis = (cp_ab >= 0.20) and H.has_ready_auto_disable(me, eh, d)
							if wait_dis then
								if rec.cast_seen_ab ~= e.name or (now - (rec.cast_seen_at or -999)) > 1.0 then
									rec.cast_seen_ab = e.name
									rec.cast_seen_at = now
								end
								if (now - rec.cast_seen_at) < 0.09 then
									trig = false
								end
							end
						end
						if trig and H.dodge_try_cast(me, Vector(rec.x, rec.y, rec.z), eh, e.name, info.cat, info.global == true, now) then
							return
						end
					end
				end
				if not saw_phase then
					rec.cast_seen_ab = nil
					rec.cast_seen_at = nil
				end

				if melee_ok and d <= 330 and not NPC.IsRanged(eh) and NPC.IsAttacking(eh) and NPC.FindRotationAngle(eh, me_pos) <= 0.55 then
					if H.dodge_try_cast(me, Vector(rec.x, rec.y, rec.z), eh, "melee_attack", "melee", false, now) then
						return
					end
				end
			end
		end
	end

	if ui.dodge_stuns and ui.dodge_stuns:Get() then
		local npcs = NPCs.InRadius(me_pos, 560, my_team, Enum.TeamType.TEAM_ENEMY, false, true) or {}
		for i = 1, #npcs do
			local u = npcs[i]
			if u and Entity.IsAlive(u) and NPC.GetUnitName(u) == "npc_dota_elder_titan_ancestral_spirit" then
				local stomp = NPC.GetAbility(u, "elder_titan_echo_stomp")
				if stomp and (Ability.IsInAbilityPhase(stomp) or Ability.IsChannelling(stomp)) then
					local sp = Entity.GetAbsOrigin(u)
					if sp and H.dodge_try_cast(me, sp, u, "elder_titan_echo_stomp", "stun", false, now) then
						return
					end
				end
			end
		end
	end

	local lpm = _G and _G["LinearProjectilesManager"]
	if type(lpm) == "table" and type(lpm.get_list) == "function" then
		local plist = lpm:get_list()
		if type(plist) == "table" then
			for _, lp in pairs(plist) do
				if type(lp) == "table" and lp.origin and lp.velocity then
					H.dodge_on_linear_proj(lp)
				end
			end
		end
	end
end

function H.combat_set_slot(slot_id, show_toast, now)
	local s = H.clamp(math.floor(tonumber(slot_id) or 1), 1, #K.COMBAT_SLOTS)
	state.combat.slot = s
	if ui.combat_slot and ui.combat_slot:Get() ~= (s - 1) then
		ui.combat_slot:Set(s - 1)
	end
	state.combat.custom_step = 1
	if show_toast then
		local t = now or GameRules.GetGameTime()
		if (t - (state.combat.last_toast_at or -999)) >= 0.45 then
			state.combat.last_toast_at = t
			local info = K.COMBAT_SLOTS[s]
			H.push_toast("slot", L("tnk_toast_slot"), L(info.key), nil, nil, K.HERO_ICON, 2.0, t)
		end
	end
end

function H.combat_cast_range(me, ab, base_fb)
	local bonus = H.get_cast_range_bonus(me)
	local r = (ab and Ability.GetCastRange and Ability.GetCastRange(ab)) or 0
	if r <= 0 then
		return (base_fb or 600) + bonus
	end
	if base_fb and r <= base_fb + 5 and bonus > 0 then
		return r + bonus
	end
	return r
end

function H.combat_find_dagon(me)
	if not me then return nil, 0 end
	local names = { "item_dagon_5", "item_dagon_4", "item_dagon_3", "item_dagon_2", "item_dagon" }
	for i = 1, #names do
		local it = NPC.GetItem(me, names[i], true)
		if it then
			return it, (6 - i)
		end
	end
	return nil, 0
end

function H.combat_get_item(me, names)
	if not me or not names then return nil end
	for i = 1, #names do
		local it = NPC.GetItem(me, names[i], true)
		if it then return it end
	end
	return nil
end

function H.combat_is_busy(me, now)
	if not me then return true end
	if H.is_channeling(me, now) then return true end
	if H.is_disabled_self(me) then return true end
	if state.escape and state.escape.active then return true end
	if now < (state.combat.starforge_until or 0) then return true end
	local lp = state.combat.laser_pending
	if lp then
		if now < lp.started_at - 0.1 or now >= lp.until_at or not lp.ent or not Entity.IsAbility(lp.ent) or (lp.tgt and (not Entity.IsAlive(lp.tgt) or Entity.IsDormant(lp.tgt))) then
			state.combat.laser_pending = nil
		else
			local cur_lcd = Ability.GetCooldown(lp.ent) or 0
			if cur_lcd > (lp.cd_before or 0) + 0.05 then
				state.combat.laser_pending = nil
				state.combat.next_order_at = math.min(state.combat.next_order_at or now, now + 0.04)
				state.combat.next_move_at = math.min(state.combat.next_move_at or now, now + 0.04)
			elseif Ability.IsInAbilityPhase(lp.ent) then
				lp.saw_phase = true
				lp.phase_end_at = 0
				return true
			elseif lp.saw_phase then
				if (lp.phase_end_at or 0) <= 0 then
					lp.phase_end_at = now
				end
				if (now - lp.phase_end_at) < 0.06 then
					return true
				end
				state.combat.laser_pending = nil
			elseif (now - lp.started_at) < (lp.cp_wait or 0.56) then
				return true
			else
				state.combat.laser_pending = nil
			end
		end
	end
	local sf = NPC.GetItem(me, "item_starforge", true) or NPC.GetItem(me, "item_meteor_hammer", true)
	if sf and (Ability.IsChannelling(sf) or Ability.IsInAbilityPhase(sf)) then
		return true
	end
	local abs = { "tinker_laser", "tinker_march_of_the_machines", "tinker_deploy_turrets", "tinker_warp_grenade", "tinker_rearm" }
	for i = 1, #abs do
		local ab = NPC.GetAbility(me, abs[i])
		if ab and (Ability.IsInAbilityPhase(ab) or Ability.IsChannelling(ab)) then
			return true
		end
	end
	if state.dodge and (now - (state.dodge.last_cast_at or -999)) < 0.26 then
		return true
	end
	return false
end

function H.combat_glimmer_in_rearm(me, now)
	if not (ui.combat_glimmer_rearm and ui.combat_glimmer_rearm:Get()) then return false end
	if not me or not Entity.IsAlive(me) then return false end
	local rearm = NPC.GetAbility(me, "tinker_rearm")
	local is_rearming = NPC.HasModifier(me, "modifier_tinker_rearm")
		or (rearm and (Ability.IsChannelling(rearm) or Ability.IsInAbilityPhase(rearm)))
	if not is_rearming then return false end
	if NPC.HasModifier(me, "modifier_item_glimmer_cape_fade") or NPC.HasModifier(me, "modifier_invisible") then return false end
	local glim = NPC.GetItem(me, "item_glimmer_cape", true)
	if not glim or not H.can_cast(glim, me) then return false end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end
	local near_en = Heroes.InRadius(me_pos, 1350, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY) or {}
	if #near_en == 0 then return false end
	return H.cast_during_channel(me, glim, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, me, now)
end

function H.has_clear_sight(p1, p2)
	if not p1 or not p2 then return true end
	local d = H.dist2d(p1, p2)
	if d < 120 then return true end
	local fracs = { 0.16, 0.40, 0.64, 0.84 }
	for i = 1, #fracs do
		local t = fracs[i]
		local pt = H.vec_ground(p1.x + (p2.x - p1.x) * t, p1.y + (p2.y - p1.y) * t, p1.z)
		if pt.z > p1.z + 95 and pt.z > p2.z + 95 then
			return false
		end
		local tr = Trees.InRadius(pt, 80, true)
		if tr and #tr > 0 then
			return false
		end
		if TempTrees and type(TempTrees.InRadius) == "function" then
			local tt = TempTrees.InRadius(pt, 80)
			if tt and #tt > 0 then
				return false
			end
		end
	end
	if p2.z > p1.z + 115 then
		return false
	end
	return true
end

function H.me_has_debuff_immune(me)
	if not me then return false end
	return NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE)
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_MAGIC_IMMUNE)
		or NPC.HasModifier(me, "modifier_black_king_bar_immune")
end

function H.combat_danger_zones(me, now)
	local c = state.combat
	local t = now or GameRules.GetGameTime()
	if c.danger_zones and (t - (c.danger_zones_at or -999)) < 0.08 and t >= (c.danger_zones_at or -999) then
		return c.danger_zones
	end
	local zones = {}
	local traps = {}
	if not me then
		c.danger_zones = zones
		c.danger_traps = traps
		c.danger_zones_at = t
		return zones
	end
	local function add_zone(cp, r, tag, escape, urgent, pierce_bkb)
		if not cp or r <= 0 then return end
		for i = 1, #zones do
			local z = zones[i]
			if z.tag == tag and H.dist2d(z.pos, cp) <= 120 then
				if r > z.r then z.r = r end
				if escape then z.escape = true end
				if urgent then z.urgent = true end
				if pierce_bkb then z.pierce_bkb = true end
				return
			end
		end
		zones[#zones + 1] = {
			pos = cp,
			r = r,
			tag = tag,
			escape = (escape == true),
			urgent = (urgent == true),
			pierce_bkb = (pierce_bkb == true),
		}
	end
	local function add_trap(cp, r, tag)
		if not cp or r <= 0 then return end
		for i = 1, #traps do
			local trp = traps[i]
			if trp.tag == tag and H.dist2d(trp.pos, cp) <= 120 then
				if r > trp.r then trp.r = r end
				return
			end
		end
		traps[#traps + 1] = { pos = cp, r = r, tag = tag }
	end
	local function mod_rad(m, caster, key, def_r)
		local ab = Modifier.GetAbility and Modifier.GetAbility(m) or nil
		local r = (ab and Ability.GetLevelSpecialValueFor(ab, key or "radius")) or 0
		if type(r) ~= "number" or r <= 0 then r = def_r end
		if caster and Entity.IsNPC(caster) and NPC.GetModifierProperty then
			r = r + (NPC.GetModifierProperty(caster, Enum.ModifierFunction.MODIFIER_PROPERTY_AOE_BONUS_CONSTANT) or 0)
		end
		return r
	end

	local my_team = Entity.GetTeamNum(me)
	local npcs = NPCs.GetAll() or {}
	for i = 1, #npcs do
		local u = npcs[i]
		if u and not Entity.IsDormant(u) then
			local is_hero = Entity.IsHero(u)
			local is_creep = (NPC.IsCreep and NPC.IsCreep(u)) or (NPC.IsLaneCreep and NPC.IsLaneCreep(u)) or (NPC.IsNeutral and NPC.IsNeutral(u))
			local is_struct = (NPC.IsStructure and NPC.IsStructure(u)) == true
			if not is_hero and not is_creep and not is_struct then
				local mods = NPC.GetModifiers and NPC.GetModifiers(u) or nil
				if type(mods) == "table" and #mods > 0 then
					local cp = Entity.GetAbsOrigin(u)
					if cp then
						local un = NPC.GetUnitName(u) or ""
						if un == "npc_dota_phoenix_sun" and Entity.GetTeamNum(u) ~= my_team then
							add_zone(cp, 640, "sun", true, false, false)
						end
						for m_i = 1, #mods do
							local m = mods[m_i]
							local mn = Modifier.GetName(m)
							if mn == "modifier_faceless_void_chronosphere" or mn == "modifier_faceless_void_chronosphere_thinker" then
								local caster = Modifier.GetCaster(m)
								add_zone(cp, mod_rad(m, caster, "radius", 500) + 60, "chrono", false, false, true)
							elseif mn then
								local caster = Modifier.GetCaster(m)
								local enemy_src = (caster and not Entity.IsSameTeam(me, caster)) or ((not caster) and Entity.GetTeamNum(u) ~= my_team)
								if enemy_src then
									if mn == "modifier_enigma_black_hole_thinker" then
										add_zone(cp, mod_rad(m, caster, "radius", 420) + 55, "bh", false, false, true)
									elseif mn == "modifier_mars_arena_of_blood_thinker" or mn == "modifier_mars_arena_of_blood" then
										local raw_r = mod_rad(m, caster, "radius", 550)
										add_zone(cp, raw_r + 30, "arena", false, false, false)
										add_trap(cp, raw_r, "arena")
									elseif mn == "modifier_disruptor_static_storm_thinker" or mn == "modifier_disruptor_static_storm" then
										add_zone(cp, mod_rad(m, caster, "radius", 550) + 40, "storm", true, true, false)
									elseif mn == "modifier_disruptor_kinetic_field_thinker" then
										local raw_r = mod_rad(m, caster, "radius", 350)
										local ct = Modifier.GetCreationTime and Modifier.GetCreationTime(m) or 0
										local elapsed = (ct > 0) and (t - ct) or 1.0
										if elapsed >= 0.90 then
											add_zone(cp, raw_r + 35, "kf_wall", false, false, false)
											add_trap(cp, raw_r, "kf")
										else
											add_zone(cp, raw_r + 45, "kf_form", true, true, false)
										end
									elseif mn == "modifier_riki_smoke_screen_thinker" then
										add_zone(cp, mod_rad(m, caster, "radius", 400) + 40, "smoke", true, true, false)
									elseif mn == "modifier_abyssal_underlord_pit_of_malice_thinker" then
										add_zone(cp, mod_rad(m, caster, "radius", 400) + 40, "pit", true, true, false)
									elseif mn == "modifier_abyssal_underlord_firestorm_thinker" then
										add_zone(cp, mod_rad(m, caster, "radius", 425) + 30, "fire", true, false, false)
									elseif mn == "modifier_bloodseeker_blood_bath_thinker" then
										add_zone(cp, mod_rad(m, caster, "radius", 600) + 35, "blood", true, true, false)
									elseif mn == "modifier_skywrath_mage_mystic_flare_thinker" then
										add_zone(cp, mod_rad(m, caster, "radius", 170) + 50, "flare", true, true, false)
									elseif mn == "modifier_viper_nethertoxin_thinker" then
										add_zone(cp, mod_rad(m, caster, "radius", 400) + 35, "toxin", true, true, false)
									elseif mn == "modifier_alchemist_acid_spray_thinker" then
										add_zone(cp, mod_rad(m, caster, "radius", 450) + 30, "acid", true, false, true)
									elseif mn == "modifier_enigma_midnight_pulse_thinker" then
										add_zone(cp, mod_rad(m, caster, "radius", 600) + 35, "pulse", true, false, false)
									elseif mn == "modifier_faceless_void_time_zone_thinker" then
										add_zone(cp, mod_rad(m, caster, "radius", 350) + 40, "tz", true, false, false)
									elseif mn == "modifier_muerta_the_calling_aura" then
										add_zone(cp, mod_rad(m, caster, "radius", 580) + 30, "calling", true, true, false)
									elseif K.DANGER_MOD_ZONES[mn] then
										add_zone(cp, K.DANGER_MOD_ZONES[mn], mn, true, false, false)
									end
								end
							end
						end
					end
				end
			elseif is_hero and Entity.IsAlive(u) then
				if NPC.HasModifier(u, "modifier_faceless_void_chronosphere_freeze") then
					local hp_f = Entity.GetAbsOrigin(u)
					if hp_f then add_zone(hp_f, 540, "chrono", false, false, true) end
				end
				if Entity.GetTeamNum(u) ~= my_team and NPC.IsChannellingAbility and NPC.IsChannellingAbility(u) then
					local ch_ab = NPC.GetChannellingAbility and NPC.GetChannellingAbility(u) or nil
					local anm = ch_ab and Ability.GetName(ch_ab) or nil
					local rad = anm and K.DANGER_CHAN_ABS[anm] or nil
					if rad then
						local hp_c = Entity.GetAbsOrigin(u)
						if hp_c then
							local pb = (anm == "enigma_black_hole")
							add_zone(hp_c, rad, anm, not pb, anm == "sandking_epicenter", pb)
						end
					end
				end
			end
		end
	end
	c.danger_zones = zones
	c.danger_traps = traps
	c.danger_zones_at = t
	return zones
end

function H.pos_in_danger_zone(pos, zones, pad, me)
	if not pos or not zones or #zones == 0 then return false end
	local extra = pad or 75
	local hero_me = me or (Heroes and Heroes.GetLocal and Heroes.GetLocal()) or nil
	local me_bkb = hero_me and H.me_has_debuff_immune(hero_me) or false
	local me_sil = hero_me and (NPC.IsSilenced and NPC.IsSilenced(hero_me) == true) or false
	for i = 1, #zones do
		local z = zones[i]
		if z and z.pos and ((not me_bkb) or z.pierce_bkb or (me_sil and z.tag == "storm")) then
			if H.dist2d(pos, z.pos) <= (z.r + extra) then
				return true
			end
		end
	end
	return false
end

function H.safe_detour_move_pos(me, from_pos, dst_pos, zones)
	if not from_pos or not dst_pos or not zones or #zones == 0 then return dst_pos, false end
	local me_bkb = me and H.me_has_debuff_immune(me) or false
	local me_sil = me and (NPC.IsSilenced and NPC.IsSilenced(me) == true) or false
	for i = 1, #zones do
		local z = zones[i]
		if z and z.pos and ((not me_bkb) or z.pierce_bkb or (me_sil and z.tag == "storm")) then
			local d_from = H.dist2d(from_pos, z.pos)
			if d_from > (z.r - 15) then
				local d_dst = H.dist2d(dst_pos, z.pos)
				if d_dst <= (z.r + 20) then
					if d_from <= (z.r + 55) then
						return nil, true
					end
					local ox, oy, ol = H.norm2d(from_pos.x - z.pos.x, from_pos.y - z.pos.y)
					if ol < 1 then ox, oy = 1, 0 end
					local edge = H.vec_ground(z.pos.x + ox * (z.r + 45), z.pos.y + oy * (z.r + 45), from_pos.z)
					if not H.is_traversable_clean(edge) or H.dist2d(from_pos, edge) < 55 or H.pos_in_danger_zone(edge, zones, 25, me) then
						return nil, true
					end
					return edge, false
				end
				local sdx, sdy = dst_pos.x - from_pos.x, dst_pos.y - from_pos.y
				local seg_l2 = sdx * sdx + sdy * sdy
				if seg_l2 > 100 then
					local t_p = ((z.pos.x - from_pos.x) * sdx + (z.pos.y - from_pos.y) * sdy) / seg_l2
					if t_p > 0 and t_p < 1 then
						local cx = from_pos.x + sdx * t_p
						local cy = from_pos.y + sdy * t_p
						if H.dist2d_xy(cx, cy, z.pos.x, z.pos.y) < (z.r + 20) then
							local px, py, pl = H.norm2d(cx - z.pos.x, cy - z.pos.y)
							if pl < 5 then
								local snx, sny = H.norm2d(sdx, sdy)
								px, py = -sny, snx
							end
							local det = H.vec_ground(z.pos.x + px * (z.r + 65), z.pos.y + py * (z.r + 65), from_pos.z)
							if H.is_traversable_clean(det) and H.dist2d(from_pos, det) >= 50 and not H.pos_in_danger_zone(det, zones, 25, me) then
								return det, false
							end
							local det2 = H.vec_ground(z.pos.x - px * (z.r + 65), z.pos.y - py * (z.r + 65), from_pos.z)
							if H.is_traversable_clean(det2) and H.dist2d(from_pos, det2) >= 50 and not H.pos_in_danger_zone(det2, zones, 25, me) then
								return det2, false
							end
							return nil, true
						end
					end
				end
			end
		end
	end
	return dst_pos, false
end

function H.find_danger_exit_pos(me, me_pos, zones, prefer_pos, urgent_only)
	if not me or not me_pos or not zones or #zones == 0 then return nil, false end
	if NPC.IsStunned(me)
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_ROOTED)
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_HEXED)
		or NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_NIGHTMARED)
	then
		return nil, false
	end
	local me_bkb = H.me_has_debuff_immune(me)
	local me_sil = (NPC.IsSilenced and NPC.IsSilenced(me) == true) or false
	local active_z = {}
	local any_urgent = false
	local sum_x, sum_y = 0, 0
	local max_need = 0
	for i = 1, #zones do
		local z = zones[i]
		if z and z.pos and z.escape and ((not me_bkb) or z.pierce_bkb or (me_sil and z.tag == "storm")) and ((not urgent_only) or z.urgent) then
			local dz = H.dist2d(me_pos, z.pos)
			if dz <= (z.r + 12) then
				active_z[#active_z + 1] = z
				if z.urgent then any_urgent = true end
				local ox, oy, ol = H.norm2d(me_pos.x - z.pos.x, me_pos.y - z.pos.y)
				if ol < 1 then ox, oy = 1, 0 end
				local w = z.urgent and 1.4 or 1.0
				sum_x = sum_x + ox * w
				sum_y = sum_y + oy * w
				local need = (z.r + 80) - dz
				if need > max_need then max_need = need end
			end
		end
	end
	if #active_z == 0 then return nil, false end
	local traps = state.combat and state.combat.danger_traps or {}
	local enc_traps = {}
	for i = 1, #traps do
		if H.dist2d(me_pos, traps[i].pos) <= (traps[i].r + 25) then
			enc_traps[#enc_traps + 1] = traps[i]
		end
	end
	if #enc_traps == 0 and NPC.HasModifier(me, "modifier_disruptor_kinetic_field") then
		return nil, false
	end
	local bx, by, bl = H.norm2d(sum_x, sum_y)
	if bl < 0.01 then bx, by = 1, 0 end
	local base_step = H.clamp(max_need, 170, 560)
	local angs = { 0, 0.42, -0.42, 0.85, -0.85, 1.30, -1.30, 1.75, -1.75, 2.25, -2.25 }
	local best_pt, best_sc = nil, math.huge
	for ai = 1, #angs do
		local a = angs[ai]
		local ca, sa = math.cos(a), math.sin(a)
		local rx = bx * ca - by * sa
		local ry = bx * sa + by * ca
		local step_r = base_step
		for zi = 1, #active_z do
			local az = active_z[zi]
			local vx, vy = me_pos.x - az.pos.x, me_pos.y - az.pos.y
			local b_q = vx * rx + vy * ry
			local c_q = vx * vx + vy * vy - (az.r + 70) * (az.r + 70)
			local disc = b_q * b_q - c_q
			if disc >= 0 then
				local t_out = -b_q + math.sqrt(disc)
				if t_out > step_r and t_out <= 660 then
					step_r = t_out
				end
			end
		end
		local cand = H.vec_ground(me_pos.x + rx * step_r, me_pos.y + ry * step_r, me_pos.z)
		if H.is_traversable_clean(cand) and not H.pos_in_danger_zone(cand, zones, 25, me) then
			local trap_ok = true
			for ti = 1, #enc_traps do
				if H.dist2d(cand, enc_traps[ti].pos) > (enc_traps[ti].r - 35) then
					trap_ok = false
					break
				end
			end
			if trap_ok then
				local seg_blk = false
				for oi = 1, #zones do
					local oz = zones[oi]
					if ((not me_bkb) or oz.pierce_bkb) and H.dist2d(me_pos, oz.pos) > (oz.r + 15) then
						local sdx, sdy = cand.x - me_pos.x, cand.y - me_pos.y
						local sl2 = sdx * sdx + sdy * sdy
						if sl2 > 100 then
							local t_p = ((oz.pos.x - me_pos.x) * sdx + (oz.pos.y - me_pos.y) * sdy) / sl2
							if t_p > 0 and t_p < 1 then
								local cx = me_pos.x + sdx * t_p
								local cy = me_pos.y + sdy * t_p
								if H.dist2d_xy(cx, cy, oz.pos.x, oz.pos.y) < oz.r then
									seg_blk = true
									break
								end
							end
						end
					end
				end
				if not seg_blk then
					local sc = H.dist2d(me_pos, cand)
					if prefer_pos then
						sc = sc + H.dist2d(cand, prefer_pos) * 0.12
					end
					if sc < best_sc then
						best_sc = sc
						best_pt = cand
					end
				end
			end
		end
	end
	return best_pt, any_urgent
end

function H.try_combat_danger_escape(me, target, now)
	if not me then return false end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end
	local zones = H.combat_danger_zones(me, now)
	if not zones or #zones == 0 then return false end
	local pref = (target and Entity.IsAlive(target)) and Entity.GetAbsOrigin(target) or H.get_fountains(me)
	local exit_pos = H.find_danger_exit_pos(me, me_pos, zones, pref, true)
	if not exit_pos then return false end

	local c = state.combat
	local bmode = ui.combat_blink_mode and ui.combat_blink_mode:Get() or 0
	if bmode ~= 2 then
		local blink = H.find_blink(me)
		if blink and H.can_cast(blink, me) then
			if H.cast_pos(me, blink, exit_pos, true, "tnk_cmb") then
				c.last_blink_at = now
				c.last_cast_at = now
				c.next_order_at = now + 0.08
				c.status_text = "EXIT AOE"
				return true
			end
		end
	end
	local fs = NPC.GetItem(me, "item_caduceus", true) or NPC.GetItem(me, "item_hurricane_pike", true) or NPC.GetItem(me, "item_force_staff", true)
	if fs and H.can_cast(fs, me) then
		local ex_x, ex_y = H.norm2d(exit_pos.x - me_pos.x, exit_pos.y - me_pos.y)
		local fwd = Entity.GetRotation(me):GetForward()
		if (fwd.x * ex_x + fwd.y * ex_y) > 0.62 then
			if H.cast_target(me, fs, me, true, "tnk_cmb") then
				c.last_cast_at = now
				c.next_order_at = now + 0.08
				c.status_text = "EXIT AOE"
				return true
			end
		end
	end
	if not (NPC.IsSilenced and NPC.IsSilenced(me)) and now >= (state.farm.mobility_lock_until or 0) then
		local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
		if turrets and H.can_cast(turrets, me) then
			local ex_x, ex_y = H.norm2d(exit_pos.x - me_pos.x, exit_pos.y - me_pos.y)
			local land_t = H.vec_ground(me_pos.x + ex_x * H.get_turret_jump_dist(me), me_pos.y + ex_y * H.get_turret_jump_dist(me), me_pos.z)
			if H.is_traversable_clean(land_t) and not H.pos_in_danger_zone(land_t, zones, 35, me) then
				local cast_t = H.vec_ground(me_pos.x - ex_x * 105, me_pos.y - ex_y * 105, me_pos.z)
				if H.cast_pos(me, turrets, cast_t, true, "tnk_cmb") then
					state.farm.mobility_lock_until = now + 0.65
					c.last_cast_at = now
					c.next_order_at = now + 0.09
					c.status_text = "EXIT AOE"
					return true
				end
			end
		end
	end
	if now >= (c.next_move_at or 0) then
		H.move_to(me, exit_pos, true, "tnk_cmb")
		c.next_move_at = now + 0.09
		c.status_text = "EXIT AOE"
	end
	return true
end

function H.get_target_cc_info(target, now)
	local imm_rem, hex_rem, inv_rem, stun_rem, warp_rem = 0, 0, 0, 0, 0
	if not target then return 0, 0, 0, 0, 0, 0 end
	local t = now or GameRules.GetGameTime()
	if NPC.GetStatesDuration then
		local st = NPC.GetStatesDuration(target, K.CC_STATE_MAP, true)
		if type(st) == "table" then
			local sr = tonumber(st[Enum.ModifierState.MODIFIER_STATE_STUNNED]) or 0
			local rr = tonumber(st[Enum.ModifierState.MODIFIER_STATE_ROOTED]) or 0
			local hr = tonumber(st[Enum.ModifierState.MODIFIER_STATE_HEXED]) or 0
			if sr > stun_rem then stun_rem = sr end
			if sr > imm_rem then imm_rem = sr end
			if rr > imm_rem then imm_rem = rr end
			if hr > hex_rem then hex_rem = hr end
		end
	end
	for i = 1, #K.AURA_CC_MODS do
		local m = NPC.GetModifier(target, K.AURA_CC_MODS[i])
		if m then
			local dt = Modifier.GetDieTime(m) or 0
			local rem = (dt > t) and (dt - t) or 1.45
			if rem > stun_rem then stun_rem = rem end
			if rem > imm_rem then imm_rem = rem end
		end
	end
	local wm = NPC.GetModifier(target, "modifier_tinker_warp_grenade")
	if wm then
		local wdt = Modifier.GetDieTime(wm) or 0
		if wdt > t then
			warp_rem = wdt - t
		end
	end
	for i = 1, #K.INVULN_TIMED_MODS do
		local m = NPC.GetModifier(target, K.INVULN_TIMED_MODS[i])
		if m then
			local dt = Modifier.GetDieTime(m) or 0
			if dt > t then
				local rem = dt - t
				if rem > inv_rem then inv_rem = rem end
			end
		end
	end
	return imm_rem, hex_rem, math.max(imm_rem, hex_rem), inv_rem, stun_rem, warp_rem
end

function H.combat_should_skip_warp(me, chk, dist, now)
	if now < (state.combat.sf_impact_until or 0) then return true end
	local warp_no_cc = (ui.combat_warp_no_cc == nil) or (ui.combat_warp_no_cc:Get() == true)
	if not warp_no_cc or not chk then return false end
	local amp = me and H.get_spell_amp(me) or 0
	local lethal_dmg = 150 * (chk.magic_mult or 0.75) * (1 + amp)
	if (chk.hp or 9999) <= lethal_dmg then return false end
	local lead_t = 0.45 + math.min(0.20, (dist or 500) / 3000)
	local cc_left = math.max(chk.cc_immobile_rem or 0, chk.cc_hex_rem or 0, chk.cc_warp_rem or 0)
	return cc_left > lead_t
end

function H.combat_should_skip_hex(chk)
	if not chk then return false end
	if chk.hexed then return true end
	local hard_left = math.max(chk.cc_stun_rem or 0, chk.cc_hex_rem or 0)
	return hard_left > 0.35
end

function H.combat_target_checks(me, target, now)
	local res = {
		valid = false,
		invuln = false,
		invuln_timed = false,
		invuln_rem = 0,
		unkillable = false,
		linken = false,
		lotus = false,
		bkb = false,
		bm = false,
		ethereal = false,
		controlled = false,
		hexed = false,
		silenced = false,
		cc_immobile_rem = 0,
		cc_hex_rem = 0,
		cc_stun_rem = 0,
		cc_warp_rem = 0,
		cc_rem = 0,
		magic_mult = 0.75,
		hp = 0,
		max_hp = 1,
		hp_pct = 1,
		pos = nil,
	}
	if not target or not Entity.IsNPC(target) or not Entity.IsAlive(target) or Entity.IsDormant(target) then
		return res
	end
	if me and Entity.IsSameTeam(me, target) then return res end
	if NPC.IsIllusion and NPC.IsIllusion(target) then return res end
	local pos = Entity.GetAbsOrigin(target)
	if not pos then return res end
	res.pos = pos
	res.hp = Entity.GetHealth(target) or 0
	res.max_hp = math.max(1, Entity.GetMaxHealth(target) or 1)
	res.hp_pct = res.hp / res.max_hp

	local imm_rem, hex_rem, cc_rem, inv_rem, stun_rem, warp_rem = H.get_target_cc_info(target, now)
	res.cc_immobile_rem = imm_rem
	res.cc_hex_rem = hex_rem
	res.cc_stun_rem = stun_rem
	res.cc_warp_rem = warp_rem
	res.cc_rem = cc_rem
	res.invuln_rem = inv_rem
	res.invuln_timed = (inv_rem > 0.05)

	local inv = NPC.HasState(target, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE)
		or NPC.HasState(target, Enum.ModifierState.MODIFIER_STATE_OUT_OF_GAME)
		or NPC.HasState(target, Enum.ModifierState.MODIFIER_STATE_UNTARGETABLE_ENEMY)
		or res.invuln_timed
		or NPC.HasModifier(target, "modifier_puck_phase_shift")
	res.invuln = inv
	if inv then return res end

	res.unkillable = NPC.HasModifier(target, "modifier_item_aeon_disk_buff")
		or NPC.HasModifier(target, "modifier_abaddon_borrowed_time")
		or NPC.HasModifier(target, "modifier_dazzle_shallow_grave")
		or NPC.HasModifier(target, "modifier_oracle_false_promise_timer")
		or NPC.HasModifier(target, "modifier_troll_warlord_battle_trance")
	local sph = NPC.GetItem(target, "item_sphere", true)
	res.linken = (NPC.IsLinkensProtected and NPC.IsLinkensProtected(target) == true)
		or NPC.HasModifier(target, "modifier_item_sphere_target")
		or (sph ~= nil and Ability.IsReady(sph))
	res.lotus = NPC.HasModifier(target, "modifier_item_lotus_orb_active")
		or NPC.HasModifier(target, "modifier_antimage_counterspell")
	res.bkb = NPC.HasState(target, Enum.ModifierState.MODIFIER_STATE_DEBUFF_IMMUNE)
		or NPC.HasState(target, Enum.ModifierState.MODIFIER_STATE_MAGIC_IMMUNE)
		or NPC.HasModifier(target, "modifier_black_king_bar_immune")
	res.bm = NPC.HasModifier(target, "modifier_item_blade_mail_reflect")
	res.ethereal = NPC.HasState(target, Enum.ModifierState.MODIFIER_STATE_ATTACK_IMMUNE)
		or NPC.HasModifier(target, "modifier_item_ethereal_blade_ethereal")
		or NPC.HasModifier(target, "modifier_ghost_state")
		or NPC.HasModifier(target, "modifier_pugna_decrepify")
		or NPC.HasModifier(target, "modifier_necrolyte_sadist_active")
	res.hexed = NPC.HasState(target, Enum.ModifierState.MODIFIER_STATE_HEXED)
	res.silenced = NPC.IsSilenced and NPC.IsSilenced(target) == true or false
	res.rooted_or_stunned = (NPC.IsStunned and NPC.IsStunned(target) == true)
		or NPC.HasState(target, Enum.ModifierState.MODIFIER_STATE_ROOTED)
		or NPC.HasModifier(target, "modifier_tinker_warp_grenade")
	res.controlled = res.hexed or res.rooted_or_stunned
	local mult = (NPC.GetMagicalArmorDamageMultiplier and NPC.GetMagicalArmorDamageMultiplier(target)) or 0.75
	res.magic_mult = H.clamp(mult, 0.05, 1.8)
	res.valid = true
	return res
end

function H.combat_find_target(me, now)
	local c = state.combat
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return nil, nil end
	local max_acquire = 2050
	if ui.combat_target_lock and ui.combat_target_lock:Get() and c.target then
		local chk_l = H.combat_target_checks(me, c.target, now)
		if chk_l.valid and H.dist2d(me_pos, chk_l.pos) <= max_acquire then
			return c.target, chk_l
		end
	end
	local cur_pos = Input.GetWorldCursorPos() or me_pos
	local rad = (ui.combat_target_radius and ui.combat_target_radius:Get()) or 950
	local tmode = (ui.combat_target_mode and ui.combat_target_mode:Get()) or 0
	local my_team = Entity.GetTeamNum(me)
	local heroes = Heroes.GetAll() or {}
	local best_h, best_chk, best_sc = nil, nil, 1e18
	for i = 1, #heroes do
		local h = heroes[i]
		if h and Entity.GetTeamNum(h) ~= my_team then
			local chk = H.combat_target_checks(me, h, now)
			if chk.valid then
				local d_me = H.dist2d(me_pos, chk.pos)
				local d_cur = H.dist2d(cur_pos, chk.pos)
				if d_me <= max_acquire and d_cur <= rad then
					local sc = d_cur
					if tmode == 1 then
						sc = chk.hp + d_cur * 0.25
					elseif tmode == 2 then
						local un = NPC.GetUnitName(h) or ""
						local prio = (K.PHYS_CORES[un] or K.HEAVY_MAGICS[un]) and -350 or 0
						sc = d_me * 0.45 + d_cur * 0.55 + prio + chk.hp_pct * 220
					end
					if chk.unkillable then
						sc = sc + 900
					end
					if sc < best_sc then
						best_sc = sc
						best_h = h
						best_chk = chk
					end
				end
			end
		end
	end
	c.target = best_h
	if best_h then c.target_set_at = now end
	return best_h, best_chk
end

function H.combat_pop_linken(me, target, chk, dist, now)
	if not chk or not chk.linken then return false end
	local items = ui.combat_linken_pop:ListEnabled() or {}
	if #items == 0 then return false end
	if state.combat.last_linken_tgt == target and (now - (state.combat.last_linken_at or -999)) < 0.22 then
		return true
	end
	local resp_lotus = ui.combat_respect_lotus and ui.combat_respect_lotus:Get()
	local resp_bkb = ui.combat_respect_bkb and ui.combat_respect_bkb:Get()
	local function try_pop(ab, base_r, magic_only)
		if not ab or not H.can_cast(ab, me) then return false end
		if magic_only and resp_bkb and chk.bkb then return false end
		local r = H.combat_cast_range(me, ab, base_r)
		if dist > r + 20 then return false end
		if H.cast_target(me, ab, target, true, "tnk_cmb") then
			state.combat.last_linken_at = now
			state.combat.last_linken_tgt = target
			state.combat.last_cast_at = now
			state.combat.next_order_at = now + 0.14
			return true
		end
		return false
	end
	for _, choice in ipairs(items) do
		if choice == "tnk_lnk_force" then
			local fs = NPC.GetItem(me, "item_force_staff", true)
			if try_pop(fs, 550, true) then return true end
			local pk = NPC.GetItem(me, "item_hurricane_pike", true)
			if try_pop(pk, 450, true) then return true end
		elseif choice == "tnk_lnk_atos" then
			local it = NPC.GetItem(me, "item_rod_of_atos", true)
			if try_pop(it, 1150, true) then return true end
		elseif choice == "tnk_lnk_eul" and not (resp_lotus and chk.lotus) then
			local it = H.combat_get_item(me, { "item_cyclone", "item_wind_waker" })
			if try_pop(it, 550, true) then return true end
		elseif choice == "tnk_lnk_nullifier" then
			local it = NPC.GetItem(me, "item_nullifier", true)
			if try_pop(it, 900, true) then return true end
		elseif choice == "tnk_lnk_warp" then
			local ab = NPC.GetAbility(me, "tinker_warp_grenade")
			if try_pop(ab, 700, true) then return true end
		elseif choice == "tnk_lnk_eblade" and not (resp_lotus and chk.lotus) then
			local it = NPC.GetItem(me, "item_ethereal_blade", true)
			if try_pop(it, 800, true) then return true end
		elseif choice == "tnk_lnk_orchid" and not (resp_lotus and chk.lotus) then
			local it = H.combat_get_item(me, { "item_bloodthorn", "item_orchid" })
			if try_pop(it, 900, true) then return true end
		elseif choice == "tnk_lnk_laser" then
			local ab = NPC.GetAbility(me, "tinker_laser")
			local cd_bl = ab and (Ability.GetCooldown(ab) or 0) or 0
			if try_pop(ab, 600, false) then
				H.mark_laser_pending(me, ab, target, cd_bl, dist, H.combat_cast_range(me, ab, 600), now)
				return true
			end
		elseif choice == "tnk_lnk_dagon" and not (resp_lotus and chk.lotus) then
			local dg = H.combat_find_dagon(me)
			if try_pop(dg, 700, true) then return true end
		elseif choice == "tnk_lnk_hex" and not (resp_lotus and chk.lotus) then
			local hx = NPC.GetItem(me, "item_sheepstick", true)
			if try_pop(hx, 800, true) then return true end
		end
	end
	return false
end

function H.combat_find_cursor_blink_pos(me, now)
	local blink = H.find_blink(me)
	if not blink or not H.can_cast(blink, me) then return nil end
	local bmode = ui.combat_blink_mode and ui.combat_blink_mode:Get() or 0
	if bmode == 2 then return nil end
	local me_pos = Entity.GetAbsOrigin(me)
	local cur_pos = Input.GetWorldCursorPos()
	if not me_pos or not cur_pos then return nil end
	local dx, dy, cd = H.norm2d(cur_pos.x - me_pos.x, cur_pos.y - me_pos.y)
	if cd < 180 then return nil end
	local b_range = math.min(1180, math.max(960, H.combat_cast_range(me, blink, 1200) - 25))
	local zones = H.combat_danger_zones(me, now)
	local step = math.min(cd, b_range)
	local p0 = H.vec_ground(me_pos.x + dx * step, me_pos.y + dy * step, me_pos.z)
	if H.is_traversable_clean(p0) and not H.pos_in_danger_zone(p0, zones, 75) then
		return p0
	end
	local try_r = { step, math.max(180, step - 95), math.min(b_range, step + 95), math.max(180, step - 190) }
	local try_a = { 0, 0.22, -0.22, 0.45, -0.45, 0.72, -0.72 }
	for ri = 1, #try_r do
		local rr = try_r[ri]
		for ai = 1, #try_a do
			local a = try_a[ai]
			if ri > 1 or a ~= 0 then
				local ca, sa = math.cos(a), math.sin(a)
				local vx, vy = dx * ca - dy * sa, dx * sa + dy * ca
				local p = H.vec_ground(me_pos.x + vx * rr, me_pos.y + vy * rr, me_pos.z)
				if H.is_traversable_clean(p) and not H.pos_in_danger_zone(p, zones, 75) then
					return p
				end
			end
		end
	end
	return nil
end

function H.combat_find_safe_blink_pos(me, target, style, now, req_range)
	local blink = H.find_blink(me)
	if not blink or not H.can_cast(blink, me) then return nil end
	local bmode = ui.combat_blink_mode and ui.combat_blink_mode:Get() or 0
	if bmode == 2 then return nil end
	if bmode == 1 or (ui.combat_blink_cursor and ui.combat_blink_cursor:Get()) then
		return H.combat_find_cursor_blink_pos(me, now)
	end
	local me_pos = Entity.GetAbsOrigin(me)
	local t_pos = target and Entity.GetAbsOrigin(target) or nil
	if not me_pos or not t_pos then return nil end
	local zones = H.combat_danger_zones(me, now)
	local b_range = math.min(1180, math.max(960, H.combat_cast_range(me, blink, 1200) - 25))
	local cur_pos = Input.GetWorldCursorPos() or t_pos
	local fpos = H.get_fountains(me) or Vector(-7456, -6938, 393)

	local laser = NPC.GetAbility(me, "tinker_laser")
	local l_rng = H.combat_cast_range(me, laser, 650)
	local t_rng = H.combat_cast_range(me, NPC.GetAbility(me, "tinker_deploy_turrets"), K.TURRET_CAST_BASE)
	local w_rng = H.combat_cast_range(me, NPC.GetAbility(me, "tinker_warp_grenade"), 700)
	local safe_d = (ui.combat_blink_safe_dist and ui.combat_blink_safe_dist:Get()) or 520
	local pref_trees = (ui.combat_blink_trees and ui.combat_blink_trees:Get()) == true
	local need_los = (style ~= "siege")
	local dist_to_t = H.dist2d(me_pos, t_pos)
	local target_cap = req_range and math.max(280, req_range - 35) or math.max(320, l_rng - 35)
	local ideal_d = math.max(math.min(safe_d, target_cap), math.min(target_cap, safe_d + 60))
	if style == "burst" and not req_range and ui.cmb_use_items:Get("tnk_ci_starforge") then
		local sf = NPC.GetItem(me, "item_starforge", true) or NPC.GetItem(me, "item_meteor_hammer", true)
		if sf and H.can_cast(sf, me) then
			local sf_r = H.combat_cast_range(me, sf, 600)
			ideal_d = math.min(ideal_d, math.max(360, sf_r - 55))
		end
	elseif style == "siege" then
		ideal_d = math.max(880, math.min(1150, K.TURRET_CAST_BASE + H.get_cast_range_bonus(me) + 260))
	elseif style == "lock" and not req_range then
		ideal_d = math.max(math.min(safe_d, 480), math.min(t_rng - 75, w_rng - 50))
	end

	local my_team = Entity.GetTeamNum(me)
	local all_en = Heroes.InRadius(t_pos, 1550, my_team, Enum.TeamType.TEAM_ENEMY) or {}
	local other_pts = {}
	for i = 1, #all_en do
		local eh = all_en[i]
		if eh and eh ~= target and Entity.IsAlive(eh) and not (NPC.IsIllusion and NPC.IsIllusion(eh)) then
			local ep = Entity.GetAbsOrigin(eh)
			if ep then other_pts[#other_pts + 1] = ep end
		end
	end
	local towers = state.farm.towers_cache or {}

	local best_p, best_sc = nil, -1e18
	local base_ang = math.atan(me_pos.y - t_pos.y, me_pos.x - t_pos.x)
	local offsets = { 0, 0.35, -0.35, 0.72, -0.72, 1.15, -1.15, 1.60, -1.60 }
	local min_ok = (style == "siege") and (safe_d * 0.76) or math.max(240, math.min(safe_d * 0.68, ideal_d - 80))
	local radii = { ideal_d, math.max(min_ok + 20, ideal_d - 105) }
	local min_hop = (dist_to_t > target_cap + 20) and 135 or 220

	for ri = 1, #radii do
		local rad_r = radii[ri]
		for i = 1, #offsets do
			local a = base_ang + offsets[i]
			local cx = t_pos.x + math.cos(a) * rad_r
			local cy = t_pos.y + math.sin(a) * rad_r
			local d_me = H.dist2d_xy(me_pos.x, me_pos.y, cx, cy)
			if d_me >= min_hop then
				if d_me > b_range then
					local nx, ny = H.norm2d(cx - me_pos.x, cy - me_pos.y)
					cx = me_pos.x + nx * b_range
					cy = me_pos.y + ny * b_range
				end
				local cand = H.vec_ground(cx, cy, me_pos.z)
				if H.is_traversable_clean(cand) and not H.pos_in_danger_zone(cand, zones, 85) then
					local dt = H.dist2d(cand, t_pos)
					if dt >= min_ok then
						local sc = 0
						sc = sc - math.abs(dt - ideal_d) * 1.15
						if need_los and req_range and dt > req_range - 15 then
							sc = sc - (dt - (req_range - 15)) * 3.2
						end
						sc = sc - H.dist2d(cand, cur_pos) * 0.16
						sc = sc - H.dist2d(cand, fpos) * 0.02
						if need_los then
							if H.has_clear_sight(cand, t_pos) then
								sc = sc + 360
							elseif t_pos.z > cand.z + 115 then
								sc = sc - 1100
							else
								sc = sc - 380
							end
						end
						if pref_trees and style == "siege" then
							local tr_n = Trees.InRadius(cand, 250, true)
							local t_cnt = tr_n and #tr_n or 0
							if t_cnt >= 2 then
								sc = sc + math.min(t_cnt, 5) * 28
							end
						end
						for oi = 1, #other_pts do
							local do_e = H.dist2d(cand, other_pts[oi])
							if do_e < 560 then
								sc = sc - (560 - do_e) * 4.2
							end
						end
						for ti = 1, #towers do
							local tw = towers[ti]
							if tw and not tw.is_ally and H.dist2d(cand, tw.pos) < 900 then
								sc = sc - 520
							end
						end
						if sc > best_sc then
							best_sc = sc
							best_p = cand
						end
					end
				end
			end
		end
	end
	if not best_p then
		local rx, ry = H.norm2d(t_pos.x - me_pos.x, t_pos.y - me_pos.y)
		local step = math.min(b_range, math.max(150, dist_to_t - ideal_d))
		if step >= 135 then
			local ray_a = { 0, 0.25, -0.25, 0.50, -0.50 }
			for ai = 1, #ray_a do
				local ca, sa = math.cos(ray_a[ai]), math.sin(ray_a[ai])
				local vx, vy = rx * ca - ry * sa, rx * sa + ry * ca
				local cand = H.vec_ground(me_pos.x + vx * step, me_pos.y + vy * step, me_pos.z)
				if H.is_traversable_clean(cand) and not H.pos_in_danger_zone(cand, zones, 85) then
					best_p = cand
					break
				end
			end
		end
	end
	return best_p
end

function H.combat_cast_sustain_items(me, style, now, choice)
	if not choice then
		for _, option in ipairs(ui.cmb_use_items:ListEnabled() or {}) do
			if (option == "tnk_ci_bkb" or option == "tnk_ci_sustain") and H.combat_cast_sustain_items(me, style, now, option) then return true end
		end
		return false
	end
	local hp_pct = (Entity.GetHealth(me) or 1) / math.max(1, Entity.GetMaxHealth(me) or 1)
	local my_team = Entity.GetTeamNum(me)
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end
	local near_en = Heroes.InRadius(me_pos, 780, my_team, Enum.TeamType.TEAM_ENEMY) or {}
	local en_cnt = #near_en

	if choice == "tnk_ci_bkb" then
		local bkb = NPC.GetItem(me, "item_black_king_bar", true)
		if bkb and H.can_cast(bkb, me) and not NPC.HasModifier(me, "modifier_black_king_bar_immune") then
			if (style == "siege" and en_cnt >= 2 and hp_pct < 0.72) or (en_cnt >= 1 and hp_pct < 0.42) then
				if H.cast_no_target(me, bkb, true, "tnk_cmb") then
					state.combat.last_cast_at = now
					state.combat.next_order_at = now + 0.08
					return true
				end
			end
		end
	end
	if choice == "tnk_ci_sustain" then
		if hp_pct < ((style == "siege") and 0.72 or 0.55) and en_cnt >= 1 then
			local bs = NPC.GetItem(me, "item_bloodstone", true)
			if bs and H.can_cast(bs, me) and H.cast_no_target(me, bs, true, "tnk_cmb") then
				state.combat.last_cast_at = now
				state.combat.next_order_at = now + 0.08
				return true
			end
			local shr = NPC.GetItem(me, "item_eternal_shroud", true)
			if shr and H.can_cast(shr, me) and H.cast_no_target(me, shr, true, "tnk_cmb") then
				state.combat.last_cast_at = now
				state.combat.next_order_at = now + 0.08
				return true
			end
		end
		if hp_pct < ((style == "siege") and 0.80 or 0.58) and en_cnt >= 1 then
			local lot = NPC.GetItem(me, "item_lotus_orb", true)
			if lot and H.can_cast(lot, me) and not NPC.HasModifier(me, "modifier_item_lotus_orb_active") then
				if H.cast_target(me, lot, me, true, "tnk_cmb") then
					state.combat.last_cast_at = now
					state.combat.next_order_at = now + 0.08
					return true
				end
			end
		end
		if hp_pct < 0.45 and en_cnt >= 1 then
			local glim = NPC.GetItem(me, "item_glimmer_cape", true)
			if glim and H.can_cast(glim, me) and not NPC.HasModifier(me, "modifier_item_glimmer_cape_fade") then
				if H.cast_target(me, glim, me, true, "tnk_cmb") then
					state.combat.last_cast_at = now
					state.combat.next_order_at = now + 0.08
					return true
				end
			end
		end
	end
	return false
end

function H.combat_cast_items(me, target, chk, style, dist, now)
	local items = ui.cmb_use_items:ListEnabled() or {}
	if #items == 0 then return false end
	if not target or not chk or not chk.valid then return false end

	local resp_bkb = ui.combat_respect_bkb and ui.combat_respect_bkb:Get()
	local resp_lotus = ui.combat_respect_lotus and ui.combat_respect_lotus:Get()
	local resp_bm = ui.combat_respect_bm and ui.combat_respect_bm:Get()
	local my_hp_pct = (Entity.GetHealth(me) or 1) / math.max(1, Entity.GetMaxHealth(me) or 1)
	local bm_block = resp_bm and chk.bm and my_hp_pct < 0.55

	if chk.linken then
		if H.combat_pop_linken(me, target, chk, dist, now) then
			return true
		end
	end

	local function try_tgt(ab, base_r, block_bkb, block_lotus, block_bm)
		if not ab or not H.can_cast(ab, me) then return false end
		if block_bkb and resp_bkb and chk.bkb then return false end
		if block_lotus and resp_lotus and chk.lotus then return false end
		if block_bm and bm_block then return false end
		if chk.linken then return false end
		local r = H.combat_cast_range(me, ab, base_r)
		if dist > r + 15 then return false end
		if H.cast_target(me, ab, target, true, "tnk_cmb") then
			state.combat.last_cast_at = now
			state.combat.next_order_at = now + 0.08
			return true
		end
		return false
	end

	for _, choice in ipairs(items) do
		if choice == "tnk_ci_bkb" or choice == "tnk_ci_sustain" then
			if H.combat_cast_sustain_items(me, style, now, choice) then return true end
		elseif choice == "tnk_ci_hex" and not H.combat_should_skip_hex(chk) then
			local hex = NPC.GetItem(me, "item_sheepstick", true)
			if try_tgt(hex, 800, true, true, false) then return true end
		elseif choice == "tnk_ci_orchid" and not chk.silenced then
			local orc = H.combat_get_item(me, { "item_bloodthorn", "item_orchid" })
			if try_tgt(orc, 900, true, true, false) then return true end
		elseif choice == "tnk_ci_atos" and math.max(chk.cc_immobile_rem or 0, chk.cc_hex_rem or 0) <= 0.45 then
			local gl = NPC.GetItem(me, "item_gungir", true)
			if gl and H.can_cast(gl, me) and not (resp_bkb and chk.bkb) then
				local r = H.combat_cast_range(me, gl, 1100)
				if dist <= r + 15 and H.cast_pos(me, gl, chk.pos, true, "tnk_cmb") then
					state.combat.last_cast_at = now
					state.combat.next_order_at = now + 0.08
					return true
				end
			end
			local atos = NPC.GetItem(me, "item_rod_of_atos", true)
			if try_tgt(atos, 1150, true, true, false) then return true end
		elseif choice == "tnk_ci_nullifier" then
			local nul = NPC.GetItem(me, "item_nullifier", true)
			local has_save = chk.ethereal
				or NPC.HasModifier(target, "modifier_item_glimmer_cape_fade")
				or NPC.HasModifier(target, "modifier_windrunner_windrun")
				or NPC.HasModifier(target, "modifier_item_aeon_disk_buff")
				or NPC.HasModifier(target, "modifier_item_satanic_unholy")
			if has_save or (style ~= "siege" and dist <= 850) then
				if try_tgt(nul, 900, true, true, false) then return true end
			end
		elseif choice == "tnk_ci_eblade" and not chk.ethereal then
			local eb = NPC.GetItem(me, "item_ethereal_blade", true)
			if try_tgt(eb, 800, true, true, true) then
				local fl_t = H.clamp(dist / 1275, 0.12, 0.65) + 0.09
				state.combat.eblade_flight_until = now + fl_t
				state.combat.eblade_tgt = target
				return true
			end
		elseif choice == "tnk_ci_dagon" and not chk.unkillable then
			local eb_ready = (ui.cmb_use_items:Get("tnk_ci_eblade")) and NPC.GetItem(me, "item_ethereal_blade", true) or nil
			local wait_eb_cast = eb_ready and H.can_cast(eb_ready, me) and not chk.ethereal and not chk.linken and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) and dist <= H.combat_cast_range(me, eb_ready, 800) + 15
			local wait_eb_fly = (state.combat.eblade_tgt == target) and (now < (state.combat.eblade_flight_until or 0)) and (not chk.ethereal)
			if not wait_eb_cast and not wait_eb_fly then
				local dg = H.combat_find_dagon(me)
				if try_tgt(dg, 700, true, true, true) then return true end
			end
		elseif choice == "tnk_ci_shiva" and dist <= 860 then
			local shiva = NPC.GetItem(me, "item_shivas_guard", true)
			if shiva and H.can_cast(shiva, me) and H.cast_no_target(me, shiva, true, "tnk_cmb") then
				state.combat.last_cast_at = now
				state.combat.next_order_at = now + 0.08
				return true
			end
		elseif choice == "tnk_ci_caduceus" then
			local cad = NPC.GetItem(me, "item_caduceus", true)
			if cad and H.can_cast(cad, me) then
				local my_pos = Entity.GetAbsOrigin(me)
				local sf_it = ui.cmb_use_items:Get("tnk_ci_starforge")
					and (NPC.GetItem(me, "item_starforge", true) or NPC.GetItem(me, "item_meteor_hammer", true)) or nil
				local sf_pend = (sf_it and H.can_cast(sf_it, me) and dist <= H.combat_cast_range(me, sf_it, 600) + 25) or (now < (state.combat.sf_impact_until or 0))
				if style == "siege" then
					if my_pos and my_hp_pct >= 0.70 and dist >= 460 then
						local al_h = Heroes.InRadius(my_pos, H.combat_cast_range(me, cad, 600), Entity.GetTeamNum(me), Enum.TeamType.TEAM_FRIEND) or {}
						for i = 1, #al_h do
							local ah = al_h[i]
							if ah and ah ~= me and Entity.IsAlive(ah) then
								local ahp = (Entity.GetHealth(ah) or 1) / math.max(1, Entity.GetMaxHealth(ah) or 1)
								if ahp < 0.55 and H.cast_target(me, cad, ah, true, "tnk_cmb") then
									state.combat.last_cast_at = now
									state.combat.next_order_at = now + 0.10
									return true
								end
							end
						end
					end
				elseif not chk.controlled and not chk.hexed and not sf_pend and (dist < 285 or (my_hp_pct < 0.50 and dist < 350)) then
					if H.combat_cast_force_away(me, target, chk, chk.pos, now) then
						return true
					end
				elseif not sf_pend and not chk.linken and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) and my_pos then
					local cad_en_r = 850 + H.get_cast_range_bonus(me)
					if dist <= cad_en_r + 15 then
						local cad_lethal = chk.hp <= (175 * (chk.magic_mult or 0.75))
						local ang_to_me = (NPC.FindRotationAngle and NPC.FindRotationAngle(target, my_pos)) or 3.14
						local pull_chase = (not chk.controlled) and dist >= 560 and ang_to_me <= 0.75
						if (cad_lethal or pull_chase) and H.cast_target(me, cad, target, true, "tnk_cmb") then
							state.combat.last_cast_at = now
							state.combat.next_order_at = now + 0.10
							return true
						end
					end
				end
			end
		elseif choice == "tnk_ci_force" and style ~= "siege" then
			local fs = H.combat_get_item(me, { "item_hurricane_pike", "item_force_staff" })
			if fs and H.can_cast(fs, me) then
				local sf_it = ui.cmb_use_items:Get("tnk_ci_starforge")
					and (NPC.GetItem(me, "item_starforge", true) or NPC.GetItem(me, "item_meteor_hammer", true)) or nil
				local sf_pend = sf_it and H.can_cast(sf_it, me) and dist <= H.combat_cast_range(me, sf_it, 600) + 25
				if not chk.controlled and not chk.hexed and not sf_pend and (dist < 285 or (my_hp_pct < 0.50 and dist < 350)) then
					if H.combat_cast_force_away(me, target, chk, chk.pos, now) then
						return true
					end
				end
			end
		elseif choice == "tnk_ci_neutrals" then
			local neut = H.get_neutral_item(me)
			if neut and H.can_cast(neut, me) then
				local nn = Ability.GetName(neut) or ""
				if (nn == "item_rippers_lash" or nn == "item_crippling_crossbow" or nn == "item_psychic_headband") and not chk.linken and not (resp_bkb and chk.bkb) then
					if try_tgt(neut, 750, true, false, false) then return true end
				elseif nn == "item_jidi_pollen_bag" and dist <= 750 and not (resp_bkb and chk.bkb) then
					if H.cast_pos(me, neut, chk.pos, true, "tnk_cmb") then
						state.combat.last_cast_at = now
						state.combat.next_order_at = now + 0.08
						return true
					end
				elseif nn == "item_havoc_hammer" and dist <= 380 and not (resp_bkb and chk.bkb) then
					if H.cast_no_target(me, neut, true, "tnk_cmb") then
						state.combat.last_cast_at = now
						state.combat.next_order_at = now + 0.08
						return true
					end
				elseif nn == "item_ex_machina" then
					local hex = NPC.GetItem(me, "item_sheepstick", true)
					local dg = H.combat_find_dagon(me)
					local eb = NPC.GetItem(me, "item_ethereal_blade", true)
					local blk = H.find_blink(me)
					local need_ref = (hex and (Ability.GetCooldown(hex) or 0) > 2.0)
						or (dg and (Ability.GetCooldown(dg) or 0) > 2.0)
						or (eb and (Ability.GetCooldown(eb) or 0) > 2.0)
						or (blk and (Ability.GetCooldown(blk) or 0) > 2.0)
					if need_ref and H.cast_no_target(me, neut, true, "tnk_cmb") then
						state.combat.last_cast_at = now
						state.combat.next_order_at = now + 0.08
						return true
					end
				end
			end
		end
	end
	return false
end

function H.combat_try_rearm(me, now, force_rearm)
	if now < (state.farm.mobility_lock_until or 0) - 0.55 then
		return false
	end
	local rearm = NPC.GetAbility(me, "tinker_rearm")
	if not rearm or not H.can_cast(rearm, me) then return false end
	local laser = NPC.GetAbility(me, "tinker_laser")
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	local warp = NPC.GetAbility(me, "tinker_warp_grenade")
	local any_cd = force_rearm
		or (laser and Ability.GetLevel(laser) > 0 and (Ability.GetCooldown(laser) or 0) > 0.35)
		or (turrets and Ability.GetLevel(turrets) > 0 and (Ability.GetCooldown(turrets) or 0) > 0.35)
		or (warp and Ability.GetLevel(warp) > 0 and (Ability.GetCooldown(warp) or 0) > 0.35)
		or (march and Ability.GetLevel(march) > 0 and (Ability.GetCooldown(march) or 0) > 0.35)
	if not any_cd then return false end
	if H.start_rearm_cast(me, rearm, now, "tnk_cmb") then
		state.combat.last_cast_at = now
		state.combat.next_order_at = math.max(state.combat.next_order_at or 0, now + 0.36)
		state.combat.next_move_at = math.max(state.combat.next_move_at or 0, now + 0.62)
		return true
	end
	return false
end

function H.combat_hit_and_run(me, target, chk, style, dist, now, req_range)
	local cur_move_fight = (ui.combat_move_cursor_fight and ui.combat_move_cursor_fight:Get() == true) or false
	local hr_on = (ui.combat_hitrun and ui.combat_hitrun:Get() == true) or false
	if not hr_on and not cur_move_fight then return false end
	if H.combat_is_busy(me, now) or now < (state.combat.next_move_at or 0) then return false end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end
	local zones = H.combat_danger_zones(me, now)

	if not target or not chk or not chk.valid then
		if cur_move_fight or (hr_on and ui.combat_move_cursor and ui.combat_move_cursor:Get()) then
			local cp = Input.GetWorldCursorPos()
			if cp and H.dist2d(me_pos, cp) > 65 and not H.pos_in_danger_zone(cp, zones, 75) then
				H.move_to(me, cp, true, "tnk_cmb")
				state.combat.next_move_at = now + 0.09
				return true
			end
		end
		return false
	end

	if cur_move_fight then
		local cp = Input.GetWorldCursorPos()
		if cp and H.dist2d(me_pos, cp) > 65 and not H.pos_in_danger_zone(cp, zones, 65) then
			H.move_to(me, cp, true, "tnk_cmb")
			state.combat.next_move_at = now + 0.09
			return true
		end
		if not hr_on or (not req_range) or dist <= (req_range - 20) then
			return false
		end
	end
	if not hr_on then return false end

	local atk_r = H.get_attack_range(me)
	local laser = NPC.GetAbility(me, "tinker_laser")
	local warp = NPC.GetAbility(me, "tinker_warp_grenade")
	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	local l_rng = H.combat_cast_range(me, laser, 600)
	local w_rng = H.combat_cast_range(me, warp, 700)
	local t_rng = H.combat_cast_range(me, turrets, K.TURRET_CAST_BASE)
	local keep_pct = (ui.combat_keep_dist and ui.combat_keep_dist:Get()) or 68
	local ref_r = (style == "burst" or style == "lock" or style == "custom") and math.max(atk_r, l_rng * 0.92) or atk_r
	local eff_keep = math.max(220, math.min(ref_r - 20, ref_r * (keep_pct / 100)))
	if style == "siege" then
		eff_keep = math.max(720, math.min(1050, K.TURRET_CAST_BASE + H.get_cast_range_bonus(me) + 140))
	end

	local want_cast_r = req_range and math.max(220, req_range - 25) or (l_rng - 35)
	if not req_range then
		if style == "lock" then
			want_cast_r = math.min(w_rng, t_rng) - 45
		elseif style == "burst" and ui.cmb_use_items:Get("tnk_ci_starforge") then
			local sf = NPC.GetItem(me, "item_starforge", true) or NPC.GetItem(me, "item_meteor_hammer", true)
			if sf and H.can_cast(sf, me) then
				want_cast_r = math.min(want_cast_r, H.combat_cast_range(me, sf, 600) - 35)
			end
		end
	else
		eff_keep = math.min(eff_keep, want_cast_r - 35)
	end

	if style ~= "siege" and dist > want_cast_r then
		local tx, ty = chk.pos.x, chk.pos.y
		local c = state.combat
		if (c.tgt_vel_spd or 0) >= 60 and (math.abs(c.tgt_vel_x or 0) + math.abs(c.tgt_vel_y or 0)) > 0.2 then
			local lead = math.min((c.tgt_vel_spd or 0) * 0.25, 110)
			tx = tx + c.tgt_vel_x * lead
			ty = ty + c.tgt_vel_y * lead
		end
		local nx, ny = H.norm2d(me_pos.x - tx, me_pos.y - ty)
		local goal_d = req_range and math.max(200, want_cast_r - 35) or math.max(eff_keep, want_cast_r - 25)
		local dst = H.vec_ground(tx + nx * goal_d, ty + ny * goal_d, chk.pos.z)
		if not H.is_traversable_clean(dst) then dst = chk.pos end
		if not H.pos_in_danger_zone(dst, zones, 75) then
			H.move_to(me, dst, true, "tnk_cmb")
			state.combat.next_move_at = now + 0.09
			return true
		end
	end

	if dist < eff_keep - 25 or H.pos_in_danger_zone(me_pos, zones, 45) then
		local ax, ay = H.norm2d(me_pos.x - chk.pos.x, me_pos.y - chk.pos.y)
		if math.abs(ax) < 0.01 and math.abs(ay) < 0.01 then ax, ay = 1, 0 end
		local cp = Input.GetWorldCursorPos()
		if cp then
			local cx, cy, cl = H.norm2d(cp.x - me_pos.x, cp.y - me_pos.y)
			if cl > 50 and (cx * ax + cy * ay) > 0.20 then
				ax, ay = cx, cy
			end
		end
		local step = math.max(200, math.min(340, (eff_keep - dist) + 90))
		local try_angs = { 0, 0.55, -0.55, 1.10, -1.10, 1.65, -1.65 }
		local best_away = nil
		local best_sc = -1e18
		for ai = 1, #try_angs do
			local a = try_angs[ai]
			local ca, sa = math.cos(a), math.sin(a)
			local vx, vy = ax * ca - ay * sa, ax * sa + ay * ca
			local cand = H.vec_ground(me_pos.x + vx * step, me_pos.y + vy * step, me_pos.z)
			if H.is_traversable_clean(cand) then
				local sc = H.dist2d(cand, chk.pos) * 0.45 - math.abs(a) * 35
				if H.pos_in_danger_zone(cand, zones, 75) then sc = sc - 2200 end
				if sc > best_sc then
					best_sc = sc
					best_away = cand
				end
			end
		end
		if best_away then
			H.move_to(me, best_away, true, "tnk_cmb")
			state.combat.next_move_at = now + 0.11
			return true
		end
	end

	if style == "siege" then
		return false
	end

	if not req_range and not chk.ethereal and dist <= atk_r + 30 then
		local atk_cd = 0.72
		if NPC.GetAttackTime then
			local at = NPC.GetAttackTime(me)
			if type(at) == "number" and at > 0.25 and at < 2.5 then
				atk_cd = at * 0.78
			end
		end
		local atk_pt = math.min(0.35, atk_cd * 0.40)
		if (now - (state.combat.last_attack_at or -999)) >= atk_cd and not NPC.IsAttacking(me) then
			if H.attack_target(me, target) then
				state.combat.last_attack_at = now
				state.combat.next_move_at = now + atk_pt
				return true
			end
		end
	end

	if (now - (state.combat.last_attack_at or -999)) < 1.5 then
		local cp = Input.GetWorldCursorPos()
		if cp and H.dist2d(me_pos, cp) > 75 then
			local mx, my = H.norm2d(cp.x - me_pos.x, cp.y - me_pos.y)
			local orb_p = H.vec_ground(me_pos.x + mx * 210, me_pos.y + my * 210, me_pos.z)
			local do_p = H.dist2d(orb_p, chk.pos)
			if do_p >= (eff_keep - 20) and do_p <= want_cast_r and H.is_traversable_clean(orb_p) and not H.pos_in_danger_zone(orb_p, zones, 75) then
				H.move_to(me, orb_p, true, "tnk_cmb")
				state.combat.next_move_at = now + 0.11
				return true
			end
		end
	end
	return false
end

function H.combat_update_target_vel(target, chk, now)
	local c = state.combat
	if not target or not chk or not chk.pos then
		c.tgt_prev_ent = nil
		c.tgt_vel_x = 0
		c.tgt_vel_y = 0
		c.tgt_vel_spd = 0
		return
	end
	local px, py = chk.pos.x, chk.pos.y
	if c.tgt_prev_ent == target and c.tgt_prev_t and now > c.tgt_prev_t then
		local dt = now - c.tgt_prev_t
		if dt >= 0.02 and dt <= 0.45 then
			local dx = px - (c.tgt_prev_x or px)
			local dy = py - (c.tgt_prev_y or py)
			local dist = math.sqrt(dx * dx + dy * dy)
			local spd = dist / dt
			if spd < 1200 then
				if dist > 2 then
					local vx, vy = dx / dist, dy / dist
					c.tgt_vel_x = (c.tgt_vel_x or 0) * 0.35 + vx * 0.65
					c.tgt_vel_y = (c.tgt_vel_y or 0) * 0.35 + vy * 0.65
					local vn = math.sqrt(c.tgt_vel_x * c.tgt_vel_x + c.tgt_vel_y * c.tgt_vel_y)
					if vn > 0.01 then
						c.tgt_vel_x = c.tgt_vel_x / vn
						c.tgt_vel_y = c.tgt_vel_y / vn
					end
				end
				c.tgt_vel_spd = (c.tgt_vel_spd or 0) * 0.40 + spd * 0.60
			end
		elseif dt > 0.45 then
			c.tgt_vel_spd = 0
		end
	else
		c.tgt_vel_x = 0
		c.tgt_vel_y = 0
		c.tgt_vel_spd = 0
	end
	c.tgt_prev_ent = target
	c.tgt_prev_x = px
	c.tgt_prev_y = py
	c.tgt_prev_t = now
end

function H.combat_starforge_timing(sf)
	local ch_t = (Ability.GetChannelTime and Ability.GetChannelTime(sf)) or 0
	if ch_t <= 0.1 then
		local sv_ch = Ability.GetLevelSpecialValueFor(sf, "channel_time", 1)
		ch_t = (type(sv_ch) == "number" and sv_ch > 0.1) and sv_ch or 1.65
	end
	local sv_ld = Ability.GetLevelSpecialValueFor(sf, "land_time", 1)
	local land_t = (type(sv_ld) == "number" and sv_ld > 0.05) and sv_ld or 0.50
	return H.clamp(ch_t + land_t, 0.90, 2.55)
end

function H.combat_try_starforge_precast(me, now)
	if #(ui.cmb_use_items:ListEnabled() or {}) == 0 then return nil end
	if not (ui.cmb_use_items:Get("tnk_ci_starforge")) then return nil end
	local sf = NPC.GetItem(me, "item_starforge", true) or NPC.GetItem(me, "item_meteor_hammer", true)
	if not sf or not H.can_cast(sf, me) then return nil end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return nil end
	local sf_rng = H.combat_cast_range(me, sf, 600)
	local total_t = H.combat_starforge_timing(sf)
	local cur_pos = Input.GetWorldCursorPos() or me_pos
	local rad = (ui.combat_target_radius and ui.combat_target_radius:Get()) or 950
	local my_team = Entity.GetTeamNum(me)
	local heroes = Heroes.GetAll() or {}
	local best_wait = false
	for i = 1, #heroes do
		local h = heroes[i]
		if h and Entity.IsAlive(h) and not Entity.IsDormant(h) and Entity.GetTeamNum(h) ~= my_team and not (NPC.IsIllusion and NPC.IsIllusion(h)) then
			local ep = Entity.GetAbsOrigin(h)
			if ep and H.dist2d(me_pos, ep) <= (sf_rng + 20) and H.dist2d(cur_pos, ep) <= rad then
				local _, _, _, inv_rem = H.get_target_cc_info(h, now)
				if inv_rem > 0.15 then
					if inv_rem <= (total_t + 0.12) and inv_rem >= math.max(0.45, total_t - 0.55) then
						if H.cast_pos(me, sf, ep, true, "tnk_cmb") then
							state.combat.starforge_until = now + 0.35
							state.combat.last_cast_at = now
							state.combat.next_order_at = now + 0.22
							H.log_dbg(string.format("COMBAT: Starforge precast on invuln (rem=%.2fs total=%.2fs)", inv_rem, total_t))
							return "cast"
						end
					elseif inv_rem > (total_t + 0.12) and inv_rem <= 4.3 then
						best_wait = true
					end
				end
			end
		end
	end
	return best_wait and "wait" or nil
end

function H.combat_cast_starforge(me, target, chk, dist, now, force_custom)
	if #(ui.cmb_use_items:ListEnabled() or {}) == 0 then return false end
	if not (ui.cmb_use_items:Get("tnk_ci_starforge")) then return false end
	if not target or not chk or not chk.valid then return false end
	local sf = NPC.GetItem(me, "item_starforge", true) or NPC.GetItem(me, "item_meteor_hammer", true)
	if not sf or not H.can_cast(sf, me) then return false end
	local resp_bkb = ui.combat_respect_bkb and ui.combat_respect_bkb:Get()
	if resp_bkb and chk.bkb then return false end
	local sf_rng = H.combat_cast_range(me, sf, 600)
	if dist > sf_rng + 20 then return false end
	local ally_imm = (chk.cc_immobile_rem or 0) >= 1.05
	local ally_hex = (chk.cc_hex_rem or 0) >= 1.35
	if not force_custom and not ally_imm and not ally_hex then
		local has_hex = ui.cmb_use_items:Get("tnk_ci_hex") and NPC.GetItem(me, "item_sheepstick", true) or nil
		local hex_ready = has_hex and H.can_cast(has_hex, me)
		if hex_ready and not chk.controlled and not chk.linken then return false end
	end

	local me_pos = Entity.GetAbsOrigin(me)
	local cast_p = chk.pos
	if me_pos and not chk.rooted_or_stunned and not ally_imm then
		local c = state.combat
		local total_t = H.combat_starforge_timing(sf)
		local is_run = (NPC.IsRunning and NPC.IsRunning(target) == true) or ((c.tgt_vel_spd or 0) >= 42)
		if is_run then
			local vx, vy = 0, 0
			local live_ms = (NPC.GetMoveSpeed and NPC.GetMoveSpeed(target)) or (chk.hexed and 140 or 300)
			if chk.hexed and live_ms < 100 then live_ms = 140 end
			local ms = live_ms
			if (c.tgt_vel_spd or 0) >= 42 and (math.abs(c.tgt_vel_x or 0) + math.abs(c.tgt_vel_y or 0)) > 0.2 then
				vx, vy = c.tgt_vel_x, c.tgt_vel_y
				ms = math.max(c.tgt_vel_spd, live_ms * 0.85)
			else
				local rot = Entity.GetRotation(target)
				if rot then
					local fwd = rot:GetForward()
					vx, vy = H.norm2d(fwd.x, fwd.y)
				end
			end
			if (math.abs(vx) + math.abs(vy)) > 0.2 then
				local lead = math.min(ms * total_t * 0.88, 280)
				local pred = H.vec_ground(chk.pos.x + vx * lead, chk.pos.y + vy * lead, chk.pos.z)
				local d_pred = H.dist2d(me_pos, pred)
				if d_pred <= sf_rng - 8 then
					cast_p = pred
				else
					local rx, ry = H.norm2d(pred.x - me_pos.x, pred.y - me_pos.y)
					cast_p = H.vec_ground(me_pos.x + rx * (sf_rng - 10), me_pos.y + ry * (sf_rng - 10), chk.pos.z)
				end
			end
		end
	end

	if H.cast_pos(me, sf, cast_p, true, "tnk_cmb") then
		state.combat.starforge_until = now + 0.55
		state.combat.sf_impact_until = now + H.combat_starforge_timing(sf)
		state.combat.last_cast_at = now
		state.combat.next_order_at = now + 0.24
		H.log_dbg(string.format("COMBAT: Starforge cast (imm=%.2fs hex=%.2fs)", chk.cc_immobile_rem or 0, chk.cc_hex_rem or 0))
		return true
	end
	return false
end

function H.combat_cast_turret_pull(me, target, chk, now)
	if not me or not target or not chk or not chk.valid then return false end
	if now < (state.farm.mobility_lock_until or 0) then return false end
	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	if not turrets or not H.can_cast(turrets, me) then return false end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end
	local t_rng = H.combat_cast_range(me, turrets, K.TURRET_CAST_BASE)
	local dx, dy, dist = H.norm2d(chk.pos.x - me_pos.x, chk.pos.y - me_pos.y)
	if dist > t_rng + 480 then return false end
	local pull_on = (not ui.combat_turret_pull) or ui.combat_turret_pull:Get()
	local target_d = pull_on and math.min(t_rng - 10, dist + 115) or math.min(t_rng - 10, dist)
	local cast_p = H.vec_ground(me_pos.x + dx * target_d, me_pos.y + dy * target_d, chk.pos.z)
	if H.cast_pos(me, turrets, cast_p, true, "tnk_cmb") then
		state.combat.last_cast_at = now
		state.combat.next_order_at = now + 0.14
		return true
	end
	return false
end

function H.combat_cast_force_away(me, target, chk, away_from_pos, now)
	if #(ui.cmb_use_items:ListEnabled() or {}) == 0 then return false end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos or not away_from_pos then return false end
	local cad = (ui.cmb_use_items:Get("tnk_ci_caduceus")) and NPC.GetItem(me, "item_caduceus", true) or nil
	local fs = nil
	if ui.cmb_use_items:Get("tnk_ci_force") then
		fs = H.combat_get_item(me, { "item_hurricane_pike", "item_force_staff" })
	end
	local pick = (cad and H.can_cast(cad, me)) and cad or ((fs and H.can_cast(fs, me)) and fs or nil)
	if not pick then return false end
	local pnm = Ability.GetName(pick) or ""
	local resp_bkb = ui.combat_respect_bkb and ui.combat_respect_bkb:Get()
	if pnm == "item_hurricane_pike" and target and chk and chk.valid and H.dist2d(me_pos, chk.pos) <= 420 and not chk.linken and not (resp_bkb and chk.bkb) then
		if H.cast_target(me, pick, target, true, "tnk_cmb") then
			state.combat.last_cast_at = now
			state.combat.next_order_at = now + 0.10
			return true
		end
	end
	local ax, ay = H.norm2d(me_pos.x - away_from_pos.x, me_pos.y - away_from_pos.y)
	if math.abs(ax) < 0.01 and math.abs(ay) < 0.01 then ax, ay = 1, 0 end
	local zones = H.combat_danger_zones(me, now)
	local push_land = H.vec_ground(me_pos.x + ax * 600, me_pos.y + ay * 600, me_pos.z)
	if H.pos_in_danger_zone(push_land, zones, 80) then
		local best_ax, best_ay = nil, nil
		local try_a = { 0.65, -0.65, 1.25, -1.25, 1.85, -1.85 }
		for i = 1, #try_a do
			local ca, sa = math.cos(try_a[i]), math.sin(try_a[i])
			local vx, vy = ax * ca - ay * sa, ax * sa + ay * ca
			local pl = H.vec_ground(me_pos.x + vx * 600, me_pos.y + vy * 600, me_pos.z)
			if H.is_traversable_clean(pl) and not H.pos_in_danger_zone(pl, zones, 80) then
				best_ax, best_ay = vx, vy
				break
			end
		end
		if not best_ax then return false end
		ax, ay = best_ax, best_ay
	end
	local fwd = Entity.GetRotation(me):GetForward()
	local dot_f = fwd.x * ax + fwd.y * ay
	if dot_f > 0.60 then
		if H.cast_target(me, pick, me, true, "tnk_cmb") then
			state.combat.last_cast_at = now
			state.combat.next_order_at = now + 0.10
			return true
		end
	else
		local turn_p = H.vec_ground(me_pos.x + ax * 220, me_pos.y + ay * 220, me_pos.z)
		H.move_to(me, turn_p, true, "tnk_cmb")
		state.combat.next_order_at = now + 0.09
		state.combat.next_move_at = now + 0.09
		return true
	end
	return false
end

function H.mark_laser_pending(me, laser, target, cd_b, dist, l_rng, now)
	if not laser then return end
	local cp_l = (Ability.GetCastPoint and Ability.GetCastPoint(laser, true)) or 0.40
	if type(cp_l) ~= "number" or cp_l < 0.15 or cp_l > 0.70 then cp_l = 0.40 end
	local turn_est = 0
	if me and target and NPC.FindRotationAngle then
		local tp = Entity.GetAbsOrigin(target)
		if tp then
			local ang = NPC.FindRotationAngle(me, tp) or 0
			if type(ang) == "number" and ang > 0.15 then
				turn_est = math.min(0.24, (ang / 3.14) * 0.22)
			end
		end
	end
	local walk_est = (dist and l_rng and dist > l_rng) and math.min(0.10, (dist - l_rng) / 280) or 0
	local total_cp = cp_l + turn_est + walk_est
	state.combat.laser_pending = {
		ent = laser,
		tgt = target,
		cd_before = cd_b or 0,
		started_at = now,
		saw_phase = false,
		phase_end_at = 0,
		cp_wait = total_cp + 0.14,
		until_at = now + total_cp + 0.34,
	}
	state.combat.last_cast_at = now
	state.combat.next_order_at = math.max(state.combat.next_order_at or 0, now + math.min(0.55, total_cp * 0.90))
	state.combat.next_move_at = math.max(state.combat.next_move_at or 0, now + math.min(0.68, total_cp + 0.10))
end

function H.combat_cast_laser(me, target, chk, dist, now)
	if not me or not target or not chk or not chk.valid then return false end
	local laser = NPC.GetAbility(me, "tinker_laser")
	if not laser or not H.can_cast(laser, me) then return false end
	local l_rng = H.combat_cast_range(me, laser, 600)
	if dist > l_rng + 20 then return false end
	local resp_lotus = ui.combat_respect_lotus and ui.combat_respect_lotus:Get()
	local resp_bm = ui.combat_respect_bm and ui.combat_respect_bm:Get()
	local my_hp_pct = (Entity.GetHealth(me) or 1) / math.max(1, Entity.GetMaxHealth(me) or 1)
	local bm_block = resp_bm and chk.bm and my_hp_pct < 0.55
	if chk.linken or bm_block or (resp_lotus and chk.lotus and chk.hp > 380) then
		return false
	end
	local cd_b = Ability.GetCooldown(laser) or 0
	if H.cast_target(me, laser, target, true, "tnk_cmb") then
		H.mark_laser_pending(me, laser, target, cd_b, dist, l_rng, now)
		return true
	end
	return false
end

function H.combat_step_to_cast_range(me, target, chk, dist, want_r, now)
	if not want_r or not chk or not chk.pos then return false end
	if dist <= (want_r + 15) or dist > (want_r + 450) then return false end
	if ui.combat_move_cursor_fight and ui.combat_move_cursor_fight:Get() == true then return false end
	if H.combat_is_busy(me, now) then return false end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end

	if now < (state.combat.next_move_at or 0) then
		return (state.combat.stepping_until or 0) > now
	end

	local zones = H.combat_danger_zones(me, now)
	local me_bkb = NPC.HasModifier(me, "modifier_black_king_bar_immune")
	local my_team = Entity.GetTeamNum(me)
	local near_en = Heroes.InRadius(me_pos, 1450, my_team, Enum.TeamType.TEAM_ENEMY) or {}
	local other_en = {}
	for i = 1, #near_en do
		local eh = near_en[i]
		if eh and eh ~= target and Entity.IsAlive(eh) and not (NPC.IsIllusion and NPC.IsIllusion(eh)) then
			local ep = Entity.GetAbsOrigin(eh)
			if ep then other_en[#other_en + 1] = ep end
		end
	end
	local towers = state.farm.towers_cache or {}

	local tx, ty = chk.pos.x, chk.pos.y
	local c = state.combat
	if (c.tgt_vel_spd or 0) >= 60 and (math.abs(c.tgt_vel_x or 0) + math.abs(c.tgt_vel_y or 0)) > 0.2 then
		local lead = math.min((c.tgt_vel_spd or 0) * 0.20, 85)
		tx = tx + c.tgt_vel_x * lead
		ty = ty + c.tgt_vel_y * lead
	end
	local nx, ny = H.norm2d(me_pos.x - tx, me_pos.y - ty)
	if math.abs(nx) < 0.01 and math.abs(ny) < 0.01 then nx, ny = 1, 0 end

	local ring_r = math.max(240, want_r - 35)
	local angs = { 0, 0.35, -0.35, 0.70, -0.70, 1.05, -1.05 }
	local best_dst = nil
	local best_sc = -1e18
	for ai = 1, #angs do
		local a = angs[ai]
		local ca, sa = math.cos(a), math.sin(a)
		local rx = nx * ca - ny * sa
		local ry = nx * sa + ny * ca
		local cand = H.vec_ground(tx + rx * ring_r, ty + ry * ring_r, chk.pos.z)
		if H.is_traversable_clean(cand) and not H.pos_in_danger_zone(cand, zones, 85) then
			local mid = Vector((me_pos.x + cand.x) * 0.5, (me_pos.y + cand.y) * 0.5, me_pos.z)
			if not H.pos_in_danger_zone(mid, zones, 70) then
				local unsafe = false
				local close_cnt = 0
				local min_od = 1200
				for ei = 1, #other_en do
					local ep = other_en[ei]
					local ed = H.dist2d(cand, ep)
					local md = H.dist2d(mid, ep)
					if ed < min_od then min_od = ed end
					if not me_bkb then
						if ed < 460 or md < 420 then
							unsafe = true
							break
						end
						if ed < 620 then
							close_cnt = close_cnt + 1
						end
					end
				end
				if not unsafe and (me_bkb or close_cnt < 2) then
					local sc = -H.dist2d(me_pos, cand) * 0.85 - math.abs(a) * 45 + min_od * 0.35
					for ti = 1, #towers do
						local tw = towers[ti]
						if tw and (not tw.is_ally) and tw.pos and H.dist2d(cand, tw.pos) < 780 then
							sc = sc - 320
							break
						end
					end
					if sc > best_sc then
						best_sc = sc
						best_dst = cand
					end
				end
			end
		end
	end
	if not best_dst then
		state.combat.stepping_until = 0
		return false
	end
	local safe_dst, blk_dst = H.safe_detour_move_pos(me, me_pos, best_dst, zones)
	if blk_dst or not safe_dst then
		state.combat.stepping_until = 0
		return false
	end
	H.move_to(me, safe_dst, true, "tnk_cmb")
	state.combat.next_move_at = now + 0.09
	state.combat.stepping_until = now + 0.22
	return true
end

function H.combat_cast_burst(me, target, chk, dist, now, dyn_opts)
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end
	local laser = NPC.GetAbility(me, "tinker_laser")
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	local warp = NPC.GetAbility(me, "tinker_warp_grenade")
	local l_rng = H.combat_cast_range(me, laser, 600)
	local w_rng = H.combat_cast_range(me, warp, 700)
	local safe_d = (ui.combat_blink_safe_dist and ui.combat_blink_safe_dist:Get()) or 520
	local resp_bkb = ui.combat_respect_bkb and ui.combat_respect_bkb:Get()
	local resp_lotus = ui.combat_respect_lotus and ui.combat_respect_lotus:Get()
	local resp_bm = ui.combat_respect_bm and ui.combat_respect_bm:Get()
	local my_hp_pct = (Entity.GetHealth(me) or 1) / math.max(1, Entity.GetMaxHealth(me) or 1)
	local bm_block = resp_bm and chk.bm and my_hp_pct < 0.55
	local allow_blink = (not dyn_opts) or (dyn_opts.allow_blink ~= false)
	local allow_sf = (not dyn_opts) or (dyn_opts.allow_starforge ~= false)

	local main_rng = l_rng
	local sf_chk = (allow_sf and ui.cmb_use_items:Get("tnk_ci_starforge"))
		and (NPC.GetItem(me, "item_starforge", true) or NPC.GetItem(me, "item_meteor_hammer", true)) or nil
	local sf_ready = sf_chk and H.can_cast(sf_chk, me)
	if sf_ready then
		main_rng = math.min(main_rng, H.combat_cast_range(me, sf_chk, 600) - 20)
	end
	if allow_blink and dist > main_rng + 20 then
		local bpos = H.combat_find_safe_blink_pos(me, target, "burst", now, main_rng)
		if bpos then
			local blink = H.find_blink(me)
			if blink and H.cast_pos(me, blink, bpos, true, "tnk_cmb") then
				state.combat.last_blink_at = now
				state.combat.last_cast_at = now
				state.combat.next_order_at = now + 0.08
				return true
			end
		end
	end

	if chk.linken and H.combat_pop_linken(me, target, chk, dist, now) then
		return true
	end

	local ally_cc_sf = allow_sf and sf_ready
		and dist <= (H.combat_cast_range(me, sf_chk, 600) + 20)
		and not (resp_bkb and chk.bkb)
		and ((chk.cc_immobile_rem or 0) >= 1.05 or (chk.cc_hex_rem or 0) >= 1.35)
	if ally_cc_sf and H.combat_cast_starforge(me, target, chk, dist, now) then
		return true
	end

	if ui.cmb_use_items:Get("tnk_ci_hex") and not H.combat_should_skip_hex(chk) and not chk.linken then
		local hex = NPC.GetItem(me, "item_sheepstick", true)
		if hex and H.can_cast(hex, me) and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) then
			if dist <= H.combat_cast_range(me, hex, 800) + 15 and H.cast_target(me, hex, target, true, "tnk_cmb") then
				state.combat.last_cast_at = now
				state.combat.next_order_at = now + 0.08
				return true
			end
		end
	end

	if allow_sf and H.combat_cast_starforge(me, target, chk, dist, now) then
		return true
	end

	if H.combat_cast_items(me, target, chk, "burst", dist, now) then
		return true
	end

	if H.combat_cast_laser(me, target, chk, dist, now) then
		return true
	end

	local wait_eb = (state.combat.eblade_tgt == target) and (now < (state.combat.eblade_flight_until or 0)) and (not chk.ethereal)
	if wait_eb then
		local dg_w = (ui.cmb_use_items:Get("tnk_ci_dagon")) and H.combat_find_dagon(me) or nil
		if dg_w and H.can_cast(dg_w, me) and dist <= H.combat_cast_range(me, dg_w, 700) + 20 then
			return true
		end
	end

	local sf_falling = (now < (state.combat.sf_impact_until or 0))
	local skip_warp = H.combat_should_skip_warp(me, chk, dist, now)
	if not skip_warp and warp and H.can_cast(warp, me) and dist <= w_rng + 20 and not chk.linken and not (resp_bkb and chk.bkb) then
		if not (resp_lotus and chk.lotus) then
			if H.cast_target(me, warp, target, true, "tnk_cmb") then
				state.combat.last_cast_at = now
				state.combat.next_order_at = now + 0.12
				return true
			end
		end
	end

	local tmode = ui.cmb_turret_mode and ui.cmb_turret_mode:Get() or 0
	if turrets and H.can_cast(turrets, me) and now >= (state.farm.mobility_lock_until or 0) then
		local t_rng_b = H.combat_cast_range(me, turrets, K.TURRET_CAST_BASE)
		if tmode == 3 or (tmode ~= 2 and (not sf_falling) and (not sf_ready) and dist < safe_d * 0.56) then
			if H.combat_cast_turret_push(me, chk.pos, 0, now) then
				return true
			end
		elseif tmode == 1 or tmode == 2 or dist <= (t_rng_b + 480) then
			if H.combat_cast_turret_pull(me, target, chk, now) then
				return true
			end
		end
	end

	local mpol = ui.combat_march_policy and ui.combat_march_policy:Get() or 0
	if mpol == 1 and march and H.can_cast(march, me) and dist <= 880 then
		local dx, dy = H.norm2d(chk.pos.x - me_pos.x, chk.pos.y - me_pos.y)
		local mpos = H.vec_ground(me_pos.x + dx * 220, me_pos.y + dy * 220, me_pos.z)
		if H.cast_pos(me, march, mpos, true, "tnk_cmb") then
			H.record_march(me, mpos, now)
			state.combat.last_cast_at = now
			state.combat.next_order_at = now + 0.14
			return true
		end
	end

	local pending_r = nil
	local function add_pend(r)
		if dist > r + 15 and dist <= r + 450 then
			if not pending_r or r > pending_r then pending_r = r end
		end
	end
	if sf_ready and not (resp_bkb and chk.bkb) then
		add_pend(H.combat_cast_range(me, sf_chk, 600))
	end
	if laser and H.can_cast(laser, me) and not bm_block then
		add_pend(l_rng)
	end
	if not skip_warp and warp and H.can_cast(warp, me) and not chk.linken and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) then
		add_pend(w_rng)
	end
	if ui.cmb_use_items:Get("tnk_ci_hex") and not H.combat_should_skip_hex(chk) and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) then
		local hx_p = NPC.GetItem(me, "item_sheepstick", true)
		if hx_p and H.can_cast(hx_p, me) then
			add_pend(H.combat_cast_range(me, hx_p, 800))
		end
	end
	if ui.cmb_use_items:Get("tnk_ci_orchid") and not chk.silenced and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) then
		local or_p = NPC.GetItem(me, "item_bloodthorn", true) or NPC.GetItem(me, "item_orchid", true)
		if or_p and H.can_cast(or_p, me) then
			add_pend(H.combat_cast_range(me, or_p, 900))
		end
	end
	if ui.cmb_use_items:Get("tnk_ci_atos") and not chk.rooted_or_stunned and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) then
		local at_p = NPC.GetItem(me, "item_gungir", true) or NPC.GetItem(me, "item_rod_of_atos", true)
		if at_p and H.can_cast(at_p, me) then
			add_pend(H.combat_cast_range(me, at_p, 1100))
		end
	end
	if ui.cmb_use_items:Get("tnk_ci_nullifier") and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) then
		local nu_p = NPC.GetItem(me, "item_nullifier", true)
		if nu_p and H.can_cast(nu_p, me) then
			add_pend(H.combat_cast_range(me, nu_p, 900))
		end
	end
	if ui.cmb_use_items:Get("tnk_ci_eblade") and not chk.ethereal and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) and not bm_block then
		local eb_p = NPC.GetItem(me, "item_ethereal_blade", true)
		if eb_p and H.can_cast(eb_p, me) then
			add_pend(H.combat_cast_range(me, eb_p, 800))
		end
	end
	if ui.cmb_use_items:Get("tnk_ci_dagon") and not chk.unkillable and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) and not bm_block then
		local dg_p = H.combat_find_dagon(me)
		if dg_p and H.can_cast(dg_p, me) then
			add_pend(H.combat_cast_range(me, dg_p, 700))
		end
	end
	if pending_r then
		if allow_blink then
			local bpos = H.combat_find_safe_blink_pos(me, target, "burst", now, pending_r)
			if bpos then
				local blink = H.find_blink(me)
				if blink and H.cast_pos(me, blink, bpos, true, "tnk_cmb") then
					state.combat.last_blink_at = now
					state.combat.last_cast_at = now
					state.combat.next_order_at = now + 0.08
					return true
				end
			end
		end
		if H.combat_step_to_cast_range(me, target, chk, dist, pending_r, now) then
			return true
		end
		if H.combat_hit_and_run(me, target, chk, "burst", dist, now, pending_r) then
			return true
		end
	end

	if H.combat_try_rearm(me, now, false) then
		return true
	end

	return H.combat_hit_and_run(me, target, chk, "burst", dist, now)
end

function H.combat_cast_lock(me, target, chk, dist, now)
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end
	local laser = NPC.GetAbility(me, "tinker_laser")
	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	local warp = NPC.GetAbility(me, "tinker_warp_grenade")
	local w_rng = H.combat_cast_range(me, warp, 700)
	local l_rng = H.combat_cast_range(me, laser, 600)
	local t_rng = H.combat_cast_range(me, turrets, K.TURRET_CAST_BASE)
	local resp_bkb = ui.combat_respect_bkb and ui.combat_respect_bkb:Get()
	local resp_lotus = ui.combat_respect_lotus and ui.combat_respect_lotus:Get()
	local resp_bm = ui.combat_respect_bm and ui.combat_respect_bm:Get()
	local my_hp_pct = (Entity.GetHealth(me) or 1) / math.max(1, Entity.GetMaxHealth(me) or 1)
	local bm_block = resp_bm and chk.bm and my_hp_pct < 0.55
	local use_it = #(ui.cmb_use_items:ListEnabled() or {}) > 0

	local lock_req_r = math.min(w_rng, t_rng)
	if dist > lock_req_r + 30 or dist < 240 then
		local bpos = H.combat_find_safe_blink_pos(me, target, "lock", now, lock_req_r)
		if bpos then
			local blink = H.find_blink(me)
			if blink and H.cast_pos(me, blink, bpos, true, "tnk_cmb") then
				state.combat.last_blink_at = now
				state.combat.last_cast_at = now
				state.combat.next_order_at = now + 0.08
				return true
			end
		end
	end

	if H.combat_cast_sustain_items(me, "lock", now) then
		return true
	end

	if chk.linken and H.combat_pop_linken(me, target, chk, dist, now) then
		return true
	end

	if use_it and ui.cmb_use_items:Get("tnk_ci_hex") and not H.combat_should_skip_hex(chk) and not chk.linken then
		local hex = NPC.GetItem(me, "item_sheepstick", true)
		if hex and H.can_cast(hex, me) and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) then
			if dist <= H.combat_cast_range(me, hex, 800) + 15 and H.cast_target(me, hex, target, true, "tnk_cmb") then
				state.combat.last_cast_at = now
				state.combat.next_order_at = now + 0.08
				return true
			end
		end
	end

	local has_warp = warp and (Ability.GetLevel(warp) or 0) > 0
	local skip_warp_l = H.combat_should_skip_warp(me, chk, dist, now)
	local warp_ready = has_warp and (not skip_warp_l) and H.can_cast(warp, me) and dist <= w_rng + 20 and not chk.linken and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus)
	local turrets_ready = turrets and H.can_cast(turrets, me) and now >= (state.farm.mobility_lock_until or 0) and dist <= (t_rng + 480)

	if turrets_ready and warp_ready and dist <= (t_rng - 25) and (dist + 300) > t_rng then
		if H.combat_cast_turret_pull(me, target, chk, now) then
			return true
		end
	end

	if (chk.controlled or dist >= 320) and dist <= l_rng + 10 and H.combat_cast_laser(me, target, chk, dist, now) then
		return true
	end

	if warp_ready then
		if H.cast_target(me, warp, target, true, "tnk_cmb") then
			state.combat.last_cast_at = now
			state.combat.next_order_at = now + 0.12
			return true
		end
	end

	if turrets_ready then
		if H.combat_cast_turret_pull(me, target, chk, now) then
			return true
		end
	end

	if use_it and ui.cmb_use_items:Get("tnk_ci_eblade") and not chk.ethereal and not chk.linken and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) and not bm_block then
		local eb = NPC.GetItem(me, "item_ethereal_blade", true)
		if eb and H.can_cast(eb, me) and dist <= H.combat_cast_range(me, eb, 800) + 15 then
			if H.cast_target(me, eb, target, true, "tnk_cmb") then
				local fl_t = H.clamp(dist / 1275, 0.12, 0.65) + 0.09
				state.combat.eblade_flight_until = now + fl_t
				state.combat.eblade_tgt = target
				state.combat.last_cast_at = now
				state.combat.next_order_at = now + 0.08
				return true
			end
		end
	end

	local wait_eb_fly = (state.combat.eblade_tgt == target) and (now < (state.combat.eblade_flight_until or 0)) and (not chk.ethereal)
	if use_it and ui.cmb_use_items:Get("tnk_ci_dagon") and not chk.unkillable and not chk.linken and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) and not bm_block then
		local eb_it = (ui.cmb_use_items:Get("tnk_ci_eblade")) and NPC.GetItem(me, "item_ethereal_blade", true) or nil
		local wait_eb_cast = eb_it and H.can_cast(eb_it, me) and not chk.ethereal and dist <= H.combat_cast_range(me, eb_it, 800) + 15
		if not wait_eb_cast and not wait_eb_fly then
			local dg = H.combat_find_dagon(me)
			if dg and H.can_cast(dg, me) and dist <= H.combat_cast_range(me, dg, 700) + 15 then
				if H.cast_target(me, dg, target, true, "tnk_cmb") then
					state.combat.last_cast_at = now
					state.combat.next_order_at = now + 0.08
					return true
				end
			end
		end
	end

	if use_it and ui.cmb_use_items:Get("tnk_ci_shiva") and dist <= 860 then
		local shiva = NPC.GetItem(me, "item_shivas_guard", true)
		if shiva and H.can_cast(shiva, me) and H.cast_no_target(me, shiva, true, "tnk_cmb") then
			state.combat.last_cast_at = now
			state.combat.next_order_at = now + 0.08
			return true
		end
	end

	if H.combat_cast_laser(me, target, chk, dist, now) then
		return true
	end

	if wait_eb_fly and use_it and ui.cmb_use_items:Get("tnk_ci_dagon") and not chk.unkillable and not chk.linken and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) and not bm_block then
		local dg_w = H.combat_find_dagon(me)
		if dg_w and H.can_cast(dg_w, me) and dist <= H.combat_cast_range(me, dg_w, 700) + 20 then
			return true
		end
	end

	local pend_l = nil
	local function add_pend_l(r)
		if dist > r + 15 and dist <= r + 450 then
			if not pend_l or r > pend_l then pend_l = r end
		end
	end
	if has_warp and (not skip_warp_l) and H.can_cast(warp, me) and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) then
		add_pend_l(w_rng)
	end
	if laser and H.can_cast(laser, me) and not bm_block and not (resp_lotus and chk.lotus and chk.hp > 380) then
		add_pend_l(l_rng)
	end
	if turrets and H.can_cast(turrets, me) and dist > (t_rng + 480) then
		add_pend_l(t_rng)
	end
	if use_it and ui.cmb_use_items:Get("tnk_ci_hex") and not H.combat_should_skip_hex(chk) and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) then
		local hx_l = NPC.GetItem(me, "item_sheepstick", true)
		if hx_l and H.can_cast(hx_l, me) then
			add_pend_l(H.combat_cast_range(me, hx_l, 800))
		end
	end
	if use_it and ui.cmb_use_items:Get("tnk_ci_eblade") and not chk.ethereal and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) and not bm_block then
		local eb_l = NPC.GetItem(me, "item_ethereal_blade", true)
		if eb_l and H.can_cast(eb_l, me) then
			add_pend_l(H.combat_cast_range(me, eb_l, 800))
		end
	end
	if use_it and ui.cmb_use_items:Get("tnk_ci_dagon") and not chk.unkillable and not (resp_bkb and chk.bkb) and not (resp_lotus and chk.lotus) and not bm_block then
		local dg_l = H.combat_find_dagon(me)
		if dg_l and H.can_cast(dg_l, me) then
			add_pend_l(H.combat_cast_range(me, dg_l, 700))
		end
	end
	if pend_l then
		if H.combat_step_to_cast_range(me, target, chk, dist, pend_l, now) then
			return true
		end
		if H.combat_hit_and_run(me, target, chk, "lock", dist, now, pend_l) then
			return true
		end
	end

	local laser_ready_in_r = laser and H.can_cast(laser, me) and dist <= l_rng + 20 and not chk.linken and not bm_block and not (resp_lotus and chk.lotus and chk.hp > 380)
	local need_rearm = (not turrets_ready) and (not laser_ready_in_r)
		and ((has_warp and (Ability.GetCooldown(warp) or 0) > 0.35)
			or (turrets and Ability.GetLevel(turrets) > 0 and (Ability.GetCooldown(turrets) or 0) > 0.35)
			or (laser and Ability.GetLevel(laser) > 0 and (Ability.GetCooldown(laser) or 0) > 0.35))
	if need_rearm and H.combat_try_rearm(me, now, true) then
		return true
	end

	return H.combat_hit_and_run(me, target, chk, "lock", dist, now)
end

function H.combat_cast_turret_push(me, away_from_pos, side_bias, now)
	if not me or not away_from_pos then return false end
	if now < (state.farm.mobility_lock_until or 0) then return false end
	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	if not turrets or not H.can_cast(turrets, me) then return false end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end
	local fpos = H.get_fountains(me) or Vector(-7456, -6938, 393)
	local jump_d = H.get_turret_jump_dist(me)
	local zones = H.combat_danger_zones(me, now)
	local towers = state.farm.towers_cache or {}
	local my_team = Entity.GetTeamNum(me)
	local all_en = Heroes.InRadius(me_pos, 1350, my_team, Enum.TeamType.TEAM_ENEMY) or {}
	local en_pts = {}
	for i = 1, #all_en do
		local eh = all_en[i]
		if eh and Entity.IsAlive(eh) and not (NPC.IsIllusion and NPC.IsIllusion(eh)) then
			local ep = Entity.GetAbsOrigin(eh)
			if ep and H.dist2d(ep, away_from_pos) > 85 then
				en_pts[#en_pts + 1] = ep
			end
		end
	end
	local ax, ay = H.norm2d(me_pos.x - away_from_pos.x, me_pos.y - away_from_pos.y)
	if math.abs(ax) < 0.01 and math.abs(ay) < 0.01 then
		ax, ay = H.norm2d(fpos.x - me_pos.x, fpos.y - me_pos.y)
	end
	local sb = (side_bias and side_bias ~= 0) and side_bias or 1
	local angs = { 0, 0.45 * sb, -0.45 * sb, 0.90 * sb, -0.90 * sb, 1.35 * sb, -1.35 * sb, 1.85 * sb, -1.85 * sb }
	if side_bias and side_bias ~= 0 then
		angs = { 0.65 * sb, 0.30 * sb, 1.05 * sb, 0, -0.55 * sb, -1.05 * sb, 1.45 * sb, -1.45 * sb }
	end
	local best_cast, best_sc = nil, -1e18
	for i = 1, #angs do
		local a = angs[i]
		local ca, sa = math.cos(a), math.sin(a)
		local jx = ax * ca - ay * sa
		local jy = ax * sa + ay * ca
		local land = H.vec_ground(me_pos.x + jx * jump_d, me_pos.y + jy * jump_d, me_pos.z)
		if H.is_traversable_clean(land) then
			local sc = H.dist2d(land, away_from_pos) * 0.72 - H.dist2d(land, fpos) * 0.06 - (H.eval_risk_at(land, now, true) or 0) * 85
			if H.pos_in_danger_zone(land, zones, 85) then sc = sc - 2200 end
			for ei = 1, #en_pts do
				local de = H.dist2d(land, en_pts[ei])
				if de < 520 then sc = sc - (520 - de) * 4.2 end
			end
			for ti = 1, #towers do
				local tw = towers[ti]
				if tw and not tw.is_ally and H.dist2d(land, tw.pos) < 900 then sc = sc - 520 end
			end
			if sc > best_sc then
				best_sc = sc
				best_cast = H.vec_ground(me_pos.x - jx * K.TURRET_DODGE_OFFSET, me_pos.y - jy * K.TURRET_DODGE_OFFSET, me_pos.z)
			end
		end
	end
	if not best_cast or best_sc < -1500 then
		return false
	end
	if H.cast_pos(me, turrets, best_cast, true, "tnk_cmb") then
		state.farm.cast_lock_until = math.max(state.farm.cast_lock_until or 0, now + 0.54)
		state.farm.mobility_lock_until = math.max(state.farm.mobility_lock_until or 0, now + 0.56)
		state.combat.last_cast_at = now
		state.combat.next_order_at = now + 0.18
		state.combat.next_move_at = now + 0.54
		state.combat.monkey_side = -(state.combat.monkey_side or 1)
		return true
	end
	return false
end

function H.combat_aim_heal_march(me, target, chk, now)
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	if not march or not H.can_cast(march, me) then return false end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end
	local my_team = Entity.GetTeamNum(me)
	local has_scep = NPC.HasScepter and NPC.HasScepter(me) == true
	local enemies = Heroes.InRadius(me_pos, 1050, my_team, Enum.TeamType.TEAM_ENEMY) or {}
	local allies = has_scep and (Heroes.InRadius(me_pos, 980, my_team, Enum.TeamType.TEAM_FRIEND) or {}) or {}
	local pts = {}
	for i = 1, #enemies do
		local eh = enemies[i]
		if eh and Entity.IsAlive(eh) and not (NPC.IsIllusion and NPC.IsIllusion(eh)) then
			local p = Entity.GetAbsOrigin(eh)
			if p then
				pts[#pts + 1] = { pos = p, w = (eh == target) and 3.0 or 2.0 }
			end
		end
	end
	for i = 1, #allies do
		local ah = allies[i]
		if ah and Entity.IsAlive(ah) and not (NPC.IsIllusion and NPC.IsIllusion(ah)) then
			local p = Entity.GetAbsOrigin(ah)
			if p then
				local hp_f = (Entity.GetHealth(ah) or 1) / math.max(1, Entity.GetMaxHealth(ah) or 1)
				if hp_f < 0.96 then
					pts[#pts + 1] = { pos = p, w = 2.8 * (1.28 - hp_f) }
				end
			end
		end
	end
	if #pts == 0 then return false end
	local best_dx, best_dy, best_sc = 1, 0, -1e18
	for k = 0, 23 do
		local a = (k / 24) * (math.pi * 2)
		local fx, fy = math.cos(a), math.sin(a)
		local sc = 0
		local hits = 0
		for i = 1, #pts do
			local p = pts[i].pos
			local dx = p.x - me_pos.x
			local dy = p.y - me_pos.y
			local dot_fwd = dx * fx + dy * fy
			local dot_side = math.abs(-dx * fy + dy * fx)
			if dot_fwd >= -560 and dot_fwd <= 980 and dot_side <= 430 then
				hits = hits + 1
				sc = sc + pts[i].w + (dot_fwd * 0.0009) - (dot_side * 0.0022)
			end
		end
		if hits > 0 and sc > best_sc then
			best_sc = sc
			best_dx, best_dy = fx, fy
		end
	end
	if best_sc <= -1e17 then
		if chk and chk.pos then
			best_dx, best_dy = H.norm2d(chk.pos.x - me_pos.x, chk.pos.y - me_pos.y)
		else
			return false
		end
	end
	local mpos = H.vec_ground(me_pos.x + best_dx * 240, me_pos.y + best_dy * 240, me_pos.z)
	if H.cast_pos(me, march, mpos, true, "tnk_cmb") then
		H.record_march(me, mpos, now)
		state.combat.last_cast_at = now
		state.combat.next_order_at = now + 0.14
		return true
	end
	return false
end

function H.combat_cast_siege(me, target, chk, dist, now)
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	local t_rng = H.combat_cast_range(me, turrets, K.TURRET_CAST_BASE)
	local t_lvl = turrets and H.clamp(Ability.GetLevel(turrets) or 1, 1, 4) or 1
	local search_rad = K.TURRET_SEARCH_RAD[t_lvl] or 800
	local ratio = ((ui.combat_art_ratio and ui.combat_art_ratio:Get()) or 75) / 100
	local max_art_reach = (t_rng - 18) + (search_rad * ratio)
	local my_team = Entity.GetTeamNum(me)
	local zones = H.combat_danger_zones(me, now)

	local near_en = Heroes.InRadius(me_pos, 640, my_team, Enum.TeamType.TEAM_ENEMY) or {}
	local closest_e, closest_d = nil, 99999
	for i = 1, #near_en do
		local eh = near_en[i]
		if eh and Entity.IsAlive(eh) and not (NPC.IsIllusion and NPC.IsIllusion(eh)) then
			local p = Entity.GetAbsOrigin(eh)
			if p then
				local d = H.dist2d(me_pos, p)
				if d < closest_d then closest_d = d; closest_e = eh end
			end
		end
	end
	local in_dz = H.pos_in_danger_zone(me_pos, zones, 45)
	if (closest_e and closest_d < 600) or in_dz then
		local ref_e = closest_e or target
		local ep = ref_e and Entity.GetAbsOrigin(ref_e) or nil
		if ref_e then
			local bpos = H.combat_find_safe_blink_pos(me, ref_e, "siege", now)
			if bpos and (in_dz or (ep and H.dist2d(bpos, ep) > closest_d + 150)) then
				local blink = H.find_blink(me)
				if blink and H.cast_pos(me, blink, bpos, true, "tnk_cmb") then
					state.combat.last_cast_at = now
					state.combat.next_order_at = now + 0.08
					return true
				end
			end
		end
		if ep and H.combat_cast_force_away(me, ref_e, ref_e and H.combat_target_checks(me, ref_e, now) or nil, ep, now) then
			return true
		end
		if ep and H.combat_cast_turret_push(me, ep, 0, now) then
			return true
		end
	end

	if H.combat_cast_sustain_items(me, "siege", now) then
		return true
	end

	if #(ui.cmb_use_items:ListEnabled() or {}) > 0 then
		if ui.cmb_use_items:Get("tnk_ci_shiva") then
			local shiva = NPC.GetItem(me, "item_shivas_guard", true)
			if shiva and H.can_cast(shiva, me) then
				local en_s = Heroes.InRadius(me_pos, 860, my_team, Enum.TeamType.TEAM_ENEMY) or {}
				if #en_s > 0 and H.cast_no_target(me, shiva, true, "tnk_cmb") then
					state.combat.last_cast_at = now
					state.combat.next_order_at = now + 0.08
					return true
				end
			end
		end
		if ui.cmb_use_items:Get("tnk_ci_caduceus") then
			local cad = NPC.GetItem(me, "item_caduceus", true)
			if cad and H.can_cast(cad, me) then
				local al_h = Heroes.InRadius(me_pos, H.combat_cast_range(me, cad, 600), my_team, Enum.TeamType.TEAM_FRIEND) or {}
				for i = 1, #al_h do
					local ah = al_h[i]
					if ah and ah ~= me and Entity.IsAlive(ah) then
						local ahp = (Entity.GetHealth(ah) or 1) / math.max(1, Entity.GetMaxHealth(ah) or 1)
						if ahp < 0.55 and H.cast_target(me, cad, ah, true, "tnk_cmb") then
							state.combat.last_cast_at = now
							state.combat.next_order_at = now + 0.10
							return true
						end
					end
				end
			end
		end
	end

	if march and H.can_cast(march, me) then
		if H.combat_aim_heal_march(me, target, chk, now) then
			return true
		end
		local aim_p = (chk and chk.pos) or Input.GetWorldCursorPos()
		if aim_p then
			local dx, dy, d_a = H.norm2d(aim_p.x - me_pos.x, aim_p.y - me_pos.y)
			if d_a < 15 then dx, dy = 1, 0 end
			local mpos = H.vec_ground(me_pos.x + dx * 240, me_pos.y + dy * 240, me_pos.z)
			if H.cast_pos(me, march, mpos, true, "tnk_cmb") then
				H.record_march(me, mpos, now)
				state.combat.last_cast_at = now
				state.combat.next_order_at = now + 0.14
				return true
			end
		end
	end

	if turrets and H.can_cast(turrets, me) and now >= (state.farm.mobility_lock_until or 0) then
		local t_aim = nil
		if target and chk and chk.pos and dist <= max_art_reach then
			local dx, dy = H.norm2d(chk.pos.x - me_pos.x, chk.pos.y - me_pos.y)
			local place_d = math.min(dist, t_rng - 18)
			t_aim = H.vec_ground(me_pos.x + dx * place_d, me_pos.y + dy * place_d, chk.pos.z)
		elseif not target then
			local cp = Input.GetWorldCursorPos()
			if cp then
				local dx, dy, dc = H.norm2d(cp.x - me_pos.x, cp.y - me_pos.y)
				if dc >= 240 then
					local place_d = math.min(dc, t_rng - 18)
					t_aim = H.vec_ground(me_pos.x + dx * place_d, me_pos.y + dy * place_d, cp.z)
				end
			end
		end
		if t_aim and H.cast_pos(me, turrets, t_aim, true, "tnk_cmb") then
			state.combat.art_last_pos = t_aim
			state.combat.last_cast_at = now
			state.combat.next_order_at = now + 0.14
			return true
		end
	end

	if target and chk and chk.valid and H.combat_cast_laser(me, target, chk, dist, now) then
		return true
	end

	local m_cd = march and Ability.GetLevel(march) > 0 and (Ability.GetCooldown(march) or 0) > 0.35
	local t_cd = turrets and Ability.GetLevel(turrets) > 0 and (Ability.GetCooldown(turrets) or 0) > 0.35
	local l_cd = target and chk and chk.valid and (NPC.GetAbility(me, "tinker_laser") and (Ability.GetCooldown(NPC.GetAbility(me, "tinker_laser")) or 0) > 0.35)
	if (m_cd or t_cd or l_cd) and H.combat_try_rearm(me, now, true) then
		return true
	end

	if target and chk and chk.valid then
		return H.combat_hit_and_run(me, target, chk, "siege", dist, now)
	end
	return false
end

function H.combat_eval_dynamic(me, target, chk, dist, now)
	local me_pos = Entity.GetAbsOrigin(me)
	local my_team = Entity.GetTeamNum(me)
	local tgt_escape_ready = false
	if target and not chk.controlled and not chk.silenced then
		for i = 0, 15 do
			local ab = NPC.GetAbilityByIndex(target, i)
			if ab and (Ability.GetLevel(ab) or 0) >= 1 then
				local nm = Ability.GetName(ab)
				if nm and K.ESCAPE_SPELLS[nm] and (Ability.GetCooldown(ab) or 0) <= 0.35 then
					tgt_escape_ready = true
					break
				end
			end
		end
		if not tgt_escape_ready then
			for i = 0, 5 do
				local it = NPC.GetItemByIndex(target, i)
				if it then
					local nm = Ability.GetName(it)
					if nm and K.ESCAPE_SPELLS[nm] and (Ability.GetCooldown(it) or 0) <= 0.35 then
						tgt_escape_ready = true
						break
					end
				end
			end
		end
	end

	local use_it = #(ui.cmb_use_items:ListEnabled() or {}) > 0
	local hex = (use_it and ui.cmb_use_items:Get("tnk_ci_hex")) and NPC.GetItem(me, "item_sheepstick", true) or nil
	local orc = (use_it and ui.cmb_use_items:Get("tnk_ci_orchid")) and H.combat_get_item(me, { "item_bloodthorn", "item_orchid" }) or nil
	local sf = (use_it and ui.cmb_use_items:Get("tnk_ci_starforge")) and (NPC.GetItem(me, "item_starforge", true) or NPC.GetItem(me, "item_meteor_hammer", true)) or nil
	local eb = (use_it and ui.cmb_use_items:Get("tnk_ci_eblade")) and NPC.GetItem(me, "item_ethereal_blade", true) or nil
	local dg = (use_it and ui.cmb_use_items:Get("tnk_ci_dagon")) and H.combat_find_dagon(me) or nil
	local warp = NPC.GetAbility(me, "tinker_warp_grenade")
	local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
	local blink = H.find_blink(me)
	local bmode = ui.combat_blink_mode and ui.combat_blink_mode:Get() or 0
	local blink_ready = (bmode ~= 2) and blink and H.can_cast(blink, me)

	local my_instant_lock = (hex and H.can_cast(hex, me)) or (orc and H.can_cast(orc, me))
	local my_burst_ready = my_instant_lock or (sf and H.can_cast(sf, me)) or (eb and H.can_cast(eb, me)) or (dg and H.can_cast(dg, me))
	local my_has_shard = warp and (Ability.GetLevel(warp) or 0) > 0
	local my_has_aghs = NPC.HasScepter and NPC.HasScepter(me) == true

	local all_en = Heroes.InRadius(me_pos, 1150, my_team, Enum.TeamType.TEAM_ENEMY) or {}
	local en_mid_near = 0
	local en_near_tgt = 0
	local en_in_march = 0
	local closest_diver, closest_diver_d = nil, 99999
	local interrupt_threat = false
	for i = 1, #all_en do
		local eh = all_en[i]
		if eh and Entity.IsAlive(eh) and not (NPC.IsIllusion and NPC.IsIllusion(eh)) then
			local ep = Entity.GetAbsOrigin(eh)
			if ep then
				local dm = H.dist2d(me_pos, ep)
				local dt = H.dist2d(chk.pos, ep)
				if dm <= 980 then en_mid_near = en_mid_near + 1 end
				if dm <= 880 then en_in_march = en_in_march + 1 end
				if dt <= 640 then en_near_tgt = en_near_tgt + 1 end
				local neut_e = H.is_enemy_neutralized(eh)
				if not neut_e then
					local un = NPC.GetUnitName(eh) or ""
					local is_diver = (not NPC.IsRanged(eh)) or K.PHYS_CORES[un] or K.GANKERS[un]
					if dm < closest_diver_d and (is_diver or dm < 380) then
						closest_diver_d = dm
						closest_diver = eh
					end
					if eh ~= target and dm <= 980 then
						if K.GANKERS[un] then
							interrupt_threat = true
						else
							for ai = 0, 15 do
								local ab = NPC.GetAbilityByIndex(eh, ai)
								if ab and (Ability.GetLevel(ab) or 0) >= 1 then
									local anm = Ability.GetName(ab)
									if anm and K.HERO_CC_SPELLS[anm] and (Ability.GetCooldown(ab) or 0) <= 0.5 then
										interrupt_threat = true
										break
									end
								end
							end
						end
					end
				end
			end
		end
	end

	local wounded_allies = 0
	if my_has_aghs then
		local al = Heroes.InRadius(me_pos, 860, my_team, Enum.TeamType.TEAM_FRIEND) or {}
		for i = 1, #al do
			local ah = al[i]
			if ah and Entity.IsAlive(ah) and not (NPC.IsIllusion and NPC.IsIllusion(ah)) then
				local ahp = (Entity.GetHealth(ah) or 1) / math.max(1, Entity.GetMaxHealth(ah) or 1)
				if ahp < 0.78 then
					wounded_allies = wounded_allies + 1
				end
			end
		end
	end

	local t_rng = H.combat_cast_range(me, turrets, K.TURRET_CAST_BASE)
	local t_lvl = turrets and H.clamp(Ability.GetLevel(turrets) or 1, 1, 4) or 1
	local s_rad = K.TURRET_SEARCH_RAD[t_lvl] or 800
	local ratio = ((ui.combat_art_ratio and ui.combat_art_ratio:Get()) or 75) / 100
	local max_art_reach = (t_rng - 18) + (s_rad * ratio)

	return {
		tgt_escape_ready = tgt_escape_ready,
		my_instant_lock = my_instant_lock,
		my_burst_ready = my_burst_ready,
		my_has_shard = my_has_shard,
		my_has_aghs = my_has_aghs,
		blink_ready = blink_ready,
		en_mid_near = en_mid_near,
		en_near_tgt = en_near_tgt,
		en_in_march = en_in_march,
		closest_diver = closest_diver,
		closest_diver_d = closest_diver_d,
		interrupt_threat = interrupt_threat,
		wounded_allies = wounded_allies,
		max_art_reach = max_art_reach,
	}
end

function H.combat_cast_dynamic(me, target, chk, dist, now)
	local ev = H.combat_eval_dynamic(me, target, chk, dist, now)
	local c = state.combat
	local prev_sub = c.dyn_sub
	local me_bkb = NPC.HasModifier(me, "modifier_black_king_bar_immune")
	local safe_sf = me_bkb or (not ev.interrupt_threat and ev.en_mid_near <= 2) or ((chk.cc_immobile_rem or 0) >= 1.05 and ev.en_mid_near <= 3)

	local function switch_log(sub)
		if sub ~= prev_sub then
			H.log_dbg(string.format("COMBAT AUTO -> %s (dist=%d en=%d diver=%d esc=%s)", sub, math.floor(dist), ev.en_mid_near, math.floor(ev.closest_diver_d or 9999), tostring(ev.tgt_escape_ready)))
		end
	end

	local laser_d = NPC.GetAbility(me, "tinker_laser")
	local warp_d = NPC.GetAbility(me, "tinker_warp_grenade")
	local reach_d = math.max(
		H.combat_cast_range(me, laser_d, 600),
		(warp_d and (Ability.GetLevel(warp_d) or 0) > 0) and H.combat_cast_range(me, warp_d, 700) or 0
	)
	local can_step_in = (ev.en_mid_near <= 2) and (dist <= reach_d + 320)
		and ((laser_d and H.can_cast(laser_d, me)) or (warp_d and (Ability.GetLevel(warp_d) or 0) > 0 and H.can_cast(warp_d, me)))

	if dist > 1150 and (not ev.blink_ready) and (not can_step_in) and dist <= ev.max_art_reach then
		c.dyn_sub = "siege"
		c.resolved_style = "siege"
		c.status_text = L("tnk_slot_1_short") .. ": " .. L("tnk_slot_4_short")
		switch_log("siege")
		return H.combat_cast_siege(me, target, chk, dist, now)
	end

	if (ev.my_has_aghs and ev.wounded_allies >= 2 and ev.en_in_march >= 1 and dist > 720)
		or (ev.en_in_march >= 3 and ev.en_mid_near >= 3 and not ev.my_burst_ready and dist > 820) then
		c.dyn_sub = "siege"
		c.resolved_style = "siege"
		c.status_text = L("tnk_slot_1_short") .. ": " .. L("tnk_slot_4_short")
		switch_log("siege_tf")
		return H.combat_cast_siege(me, target, chk, dist, now)
	end

	local hard_cc_d = math.max(chk.cc_immobile_rem or 0, chk.cc_hex_rem or 0)
	if ev.my_has_shard and not chk.bkb and hard_cc_d < 0.85 and ev.en_near_tgt <= 1 and not ev.my_burst_ready and dist <= 780 then
		c.dyn_sub = "lock"
		c.resolved_style = "lock"
		c.status_text = L("tnk_slot_1_short") .. ": " .. L("tnk_slot_3_short")
		switch_log("lock")
		return H.combat_cast_lock(me, target, chk, dist, now)
	end

	c.dyn_sub = "burst"
	c.resolved_style = "burst"
	c.status_text = L("tnk_slot_1_short") .. ": " .. L("tnk_slot_2_short")
	switch_log("burst")
	local cur_blk_a = (ui.combat_blink_cursor and ui.combat_blink_cursor:Get() == true)
	return H.combat_cast_burst(me, target, chk, dist, now, {
		allow_blink = (ev.en_near_tgt <= 2 or me_bkb or cur_blk_a),
		allow_starforge = safe_sf,
	})
end

function H.combat_act_by_id(aid)
	for i = 1, #K.BUILDER_ACTIONS do
		if K.BUILDER_ACTIONS[i].id == aid then return K.BUILDER_ACTIONS[i] end
	end
	return nil
end

function H.combat_act_by_code(code)
	local c = (code == "c") and "f" or (((code == "q") or (code == "p")) and "t" or code)
	for i = 1, #K.BUILDER_ACTIONS do
		if K.BUILDER_ACTIONS[i].code == c then return K.BUILDER_ACTIONS[i] end
	end
	return nil
end

function H.combat_copy_default_slot(slot_id)
	local def = K.CUSTOM_DEFAULTS[slot_id] or K.CUSTOM_DEFAULTS[5]
	local acts = {}
	for i = 1, #def.actions do
		acts[i] = def.actions[i]
	end
	return {
		actions = acts,
		opt_blink = def.opt_blink ~= false,
		opt_linken = def.opt_linken ~= false,
		opt_hitrun = def.opt_hitrun ~= false,
		opt_rearm = def.opt_rearm ~= false,
	}
end

function H.combat_encode_custom()
	local parts = {}
	for sid = 5, 7 do
		local sl = state.combat.custom_slots[sid] or H.combat_copy_default_slot(sid)
		local codes = {}
		for i = 1, #(sl.actions or {}) do
			local a = H.combat_act_by_id(sl.actions[i])
			if a then codes[#codes + 1] = a.code end
		end
		local flags = (sl.opt_blink and 1 or 0) + (sl.opt_linken and 2 or 0) + (sl.opt_hitrun and 4 or 0) + (sl.opt_rearm and 8 or 0)
		parts[#parts + 1] = tostring(sid) .. ":" .. tostring(flags) .. ":" .. table.concat(codes)
	end
	return table.concat(parts, "|")
end

function H.combat_decode_custom(raw)
	if type(raw) ~= "string" or raw == "" then return false end
	local parsed = {}
	for seg in raw:gmatch("[^|]+") do
		local sid_s, fl_s, seq = seg:match("^(%d+):(%d+):(.*)$")
		local sid = tonumber(sid_s)
		local fl = tonumber(fl_s)
		if sid and sid >= 5 and sid <= 8 and fl then
			local acts = {}
			for i = 1, math.min(#seq, 16) do
				local a = H.combat_act_by_code(seq:sub(i, i))
				if a then acts[#acts + 1] = a.id end
			end
			parsed[sid] = {
				actions = acts,
				opt_blink = (fl % 2) >= 1,
				opt_linken = (math.floor(fl / 2) % 2) >= 1,
				opt_hitrun = (math.floor(fl / 4) % 2) >= 1,
				opt_rearm = (math.floor(fl / 8) % 2) >= 1,
			}
		end
	end
	if parsed[5] == nil and (parsed[6] ~= nil or parsed[7] ~= nil or parsed[8] ~= nil) then
		parsed = {
			[5] = parsed[6],
			[6] = parsed[7],
			[7] = parsed[8],
		}
	end
	local any = false
	for sid = 5, 7 do
		if parsed[sid] then
			state.combat.custom_slots[sid] = parsed[sid]
			any = true
		elseif not state.combat.custom_slots[sid] then
			state.combat.custom_slots[sid] = H.combat_copy_default_slot(sid)
		end
	end
	return any
end

function H.combat_load_custom_slots()
	if state.combat.custom_loaded then return end
	state.combat.custom_loaded = true
	local raw = tostring(H.upd_kv_get("custom_slots_v3", "") or "")
	if not H.combat_decode_custom(raw) then
		for sid = 5, 7 do
			state.combat.custom_slots[sid] = H.combat_copy_default_slot(sid)
		end
	end
end

function H.combat_save_custom_slots()
	H.upd_kv_set("custom_slots_v3", H.combat_encode_custom())
end

function H.combat_get_custom_slot(slot_id)
	H.combat_load_custom_slots()
	local sid = H.clamp(math.floor(tonumber(slot_id) or 5), 5, 7)
	if not state.combat.custom_slots[sid] then
		state.combat.custom_slots[sid] = H.combat_copy_default_slot(sid)
	end
	return state.combat.custom_slots[sid]
end

function H.combat_reset_custom_slot(slot_id)
	local sid = H.clamp(math.floor(tonumber(slot_id) or 5), 5, 7)
	state.combat.custom_slots[sid] = H.combat_copy_default_slot(sid)
	H.combat_save_custom_slots()
end

function H.combat_action_status(me, target, chk, dist, act_id, now, next_req_r)
	if not me or not target or not chk or not chk.valid then return "skip", 0 end
	local resp_bkb = ui.combat_respect_bkb and ui.combat_respect_bkb:Get()
	local resp_lotus = ui.combat_respect_lotus and ui.combat_respect_lotus:Get()
	local resp_bm = ui.combat_respect_bm and ui.combat_respect_bm:Get()
	local my_hp_pct = (Entity.GetHealth(me) or 1) / math.max(1, Entity.GetMaxHealth(me) or 1)
	local bm_block = resp_bm and chk.bm and my_hp_pct < 0.55

	local function chk_tgt(ab, base_r, bkb_b, lot_b, bm_b)
		if not ab or not H.can_cast(ab, me) then return "skip", 0 end
		if bkb_b and resp_bkb and chk.bkb then return "skip", 0 end
		if lot_b and resp_lotus and chk.lotus then return "skip", 0 end
		if bm_b and bm_block then return "skip", 0 end
		local r = H.combat_cast_range(me, ab, base_r)
		if dist > r + 15 then return "out_of_range", r end
		if chk.linken then return "skip", 0 end
		return "ready", r
	end

	if act_id == "blink" then
		local bmode = ui.combat_blink_mode and ui.combat_blink_mode:Get() or 0
		if bmode == 2 then return "skip", 0 end
		local blk = H.find_blink(me)
		if not blk or not H.can_cast(blk, me) then return "skip", 0 end
		local cur_on = (bmode == 1) or (ui.combat_blink_cursor and ui.combat_blink_cursor:Get() == true)
		if not cur_on and next_req_r and next_req_r > 0 and dist <= next_req_r + 25 then
			return "skip", 0
		end
		return "ready", 0
	elseif act_id == "hex" then
		if chk.hexed then return "skip", 0 end
		return chk_tgt(NPC.GetItem(me, "item_sheepstick", true), 800, true, true, false)
	elseif act_id == "eblade" then
		if chk.ethereal then return "skip", 0 end
		return chk_tgt(NPC.GetItem(me, "item_ethereal_blade", true), 800, true, true, true)
	elseif act_id == "dagon" then
		local dg = H.combat_find_dagon(me)
		if not dg or not H.can_cast(dg, me) or chk.unkillable then return "skip", 0 end
		if (state.combat.eblade_tgt == target) and (now < (state.combat.eblade_flight_until or 0)) and (not chk.ethereal) then
			return "wait", H.combat_cast_range(me, dg, 700)
		end
		return chk_tgt(dg, 700, true, true, true)
	elseif act_id == "starforge" then
		local sf = NPC.GetItem(me, "item_starforge", true) or NPC.GetItem(me, "item_meteor_hammer", true)
		if not sf or not H.can_cast(sf, me) or (resp_bkb and chk.bkb) then return "skip", 0 end
		local sr = H.combat_cast_range(me, sf, 600)
		if dist > sr + 15 then return "out_of_range", sr end
		return "ready", sr
	elseif act_id == "glimmer" then
		local glim = NPC.GetItem(me, "item_glimmer_cape", true)
		if glim and H.can_cast(glim, me) and not NPC.HasModifier(me, "modifier_item_glimmer_cape_fade") then
			return "ready", 0
		end
		return "skip", 0
	elseif act_id == "force" or act_id == "caduceus" then
		local cad = NPC.GetItem(me, "item_caduceus", true)
		local fs = H.combat_get_item(me, { "item_hurricane_pike", "item_force_staff" })
		if (cad and H.can_cast(cad, me)) or (fs and H.can_cast(fs, me)) then
			return "ready", 0
		end
		return "skip", 0
	elseif act_id == "eul" then
		return chk_tgt(H.combat_get_item(me, { "item_wind_waker", "item_cyclone" }), 550, true, true, false)
	elseif act_id == "orchid" then
		if chk.silenced then return "skip", 0 end
		return chk_tgt(H.combat_get_item(me, { "item_bloodthorn", "item_orchid" }), 900, true, true, false)
	elseif act_id == "shiva" then
		local sh = NPC.GetItem(me, "item_shivas_guard", true)
		if not sh or not H.can_cast(sh, me) then return "skip", 0 end
		if dist > 860 then return "out_of_range", 820 end
		return "ready", 820
	elseif act_id == "nullifier" then
		return chk_tgt(NPC.GetItem(me, "item_nullifier", true), 900, true, true, false)
	elseif act_id == "atos" then
		local gl = NPC.GetItem(me, "item_gungir", true)
		if gl and H.can_cast(gl, me) and not (resp_bkb and chk.bkb) then
			local gr = H.combat_cast_range(me, gl, 1100)
			if dist > gr + 15 then return "out_of_range", gr end
			return "ready", gr
		end
		if chk.controlled then return "skip", 0 end
		return chk_tgt(NPC.GetItem(me, "item_rod_of_atos", true), 1150, true, true, false)
	elseif act_id == "bkb" then
		local bkb = NPC.GetItem(me, "item_black_king_bar", true)
		if bkb and H.can_cast(bkb, me) and not NPC.HasModifier(me, "modifier_black_king_bar_immune") then
			return "ready", 0
		end
		return "skip", 0
	elseif act_id == "laser" then
		return chk_tgt(NPC.GetAbility(me, "tinker_laser"), 600, false, chk.hp > 380, true)
	elseif act_id == "warp" then
		return chk_tgt(NPC.GetAbility(me, "tinker_warp_grenade"), 700, true, true, false)
	elseif act_id == "march" then
		local m = NPC.GetAbility(me, "tinker_march_of_the_machines")
		if not m or not H.can_cast(m, me) then return "skip", 0 end
		if dist > 880 then return "out_of_range", 820 end
		return "ready", 820
	elseif act_id == "turrets" or act_id == "turret_pull" or act_id == "turret_push" then
		local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
		if not turrets or not H.can_cast(turrets, me) or now < (state.farm.mobility_lock_until or 0) then return "skip", 0 end
		local t_rng = H.combat_cast_range(me, turrets, K.TURRET_CAST_BASE)
		local tmode = ui.cmb_turret_mode and ui.cmb_turret_mode:Get() or 0
		local max_r = (act_id == "turret_push" or tmode == 3) and 580 or (t_rng + 520)
		if dist > max_r then return "out_of_range", t_rng end
		return "ready", t_rng
	elseif act_id == "rearm" then
		local rearm = NPC.GetAbility(me, "tinker_rearm")
		if not rearm or not H.can_cast(rearm, me) then return "skip", 0 end
		if now < (state.farm.mobility_lock_until or 0) - 0.55 then return "wait", 0 end
		local any_cd = false
		local c_abs = { "tinker_laser", "tinker_march_of_the_machines", "tinker_deploy_turrets", "tinker_warp_grenade" }
		for ci = 1, #c_abs do
			local ab = NPC.GetAbility(me, c_abs[ci])
			if ab and Ability.GetLevel(ab) > 0 and (Ability.GetCooldown(ab) or 0) > 0.35 then
				any_cd = true
				break
			end
		end
		if not any_cd then
			local c_its = { "item_sheepstick", "item_ethereal_blade", "item_shivas_guard", "item_nullifier", "item_rod_of_atos", "item_gungir", "item_glimmer_cape", "item_caduceus", "item_force_staff", "item_hurricane_pike", "item_cyclone", "item_wind_waker", "item_orchid", "item_bloodthorn" }
			for ii = 1, #c_its do
				local it = NPC.GetItem(me, c_its[ii], true)
				if it and (Ability.GetCooldown(it) or 0) > 0.35 then
					any_cd = true
					break
				end
			end
			if not any_cd then
				local blk = H.find_blink(me)
				local dg = H.combat_find_dagon(me)
				if (blk and (Ability.GetCooldown(blk) or 0) > 0.35) or (dg and (Ability.GetCooldown(dg) or 0) > 0.35) then
					any_cd = true
				end
			end
		end
		return any_cd and "ready" or "skip", 0
	end
	return "skip", 0
end

function H.combat_exec_action(me, target, chk, dist, act_id, now, req_r)
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos or not target or not chk or not chk.valid then return false end
	local resp_bkb = ui.combat_respect_bkb and ui.combat_respect_bkb:Get()
	local resp_lotus = ui.combat_respect_lotus and ui.combat_respect_lotus:Get()
	local resp_bm = ui.combat_respect_bm and ui.combat_respect_bm:Get()
	local my_hp_pct = (Entity.GetHealth(me) or 1) / math.max(1, Entity.GetMaxHealth(me) or 1)
	local bm_block = resp_bm and chk.bm and my_hp_pct < 0.55

	local function try_t(ab, base_r, bkb_b, lot_b, bm_b, delay)
		if not ab or not H.can_cast(ab, me) then return false end
		if bkb_b and resp_bkb and chk.bkb then return false end
		if lot_b and resp_lotus and chk.lotus then return false end
		if bm_b and bm_block then return false end
		if chk.linken then return false end
		local r = H.combat_cast_range(me, ab, base_r)
		if dist > r + 20 then return false end
		if H.cast_target(me, ab, target, true, "tnk_cmb") then
			state.combat.last_cast_at = now
			state.combat.next_order_at = now + (delay or 0.09)
			return true
		end
		return false
	end

	if act_id == "blink" then
		local bpos = H.combat_find_safe_blink_pos(me, target, "custom", now, req_r)
		if bpos then
			local blk = H.find_blink(me)
			if blk and H.cast_pos(me, blk, bpos, true, "tnk_cmb") then
				state.combat.last_blink_at = now
				state.combat.last_cast_at = now
				state.combat.next_order_at = now + 0.08
				return true
			end
		end
		return false
	elseif act_id == "hex" then
		return (not chk.hexed) and try_t(NPC.GetItem(me, "item_sheepstick", true), 800, true, true, false, 0.08)
	elseif act_id == "eblade" then
		if (not chk.ethereal) and try_t(NPC.GetItem(me, "item_ethereal_blade", true), 800, true, true, true, 0.08) then
			state.combat.eblade_flight_until = now + H.clamp(dist / 1275, 0.12, 0.65) + 0.09
			state.combat.eblade_tgt = target
			return true
		end
		return false
	elseif act_id == "dagon" then
		if (state.combat.eblade_tgt == target) and (now < (state.combat.eblade_flight_until or 0)) and (not chk.ethereal) then
			return true
		end
		return (not chk.unkillable) and try_t(H.combat_find_dagon(me), 700, true, true, true, 0.08)
	elseif act_id == "starforge" then
		return H.combat_cast_starforge(me, target, chk, dist, now, true)
	elseif act_id == "glimmer" then
		local glim = NPC.GetItem(me, "item_glimmer_cape", true)
		if glim and H.can_cast(glim, me) and not NPC.HasModifier(me, "modifier_item_glimmer_cape_fade") then
			if H.cast_target(me, glim, me, true, "tnk_cmb") then
				state.combat.last_cast_at = now
				state.combat.next_order_at = now + 0.08
				return true
			end
		end
		return false
	elseif act_id == "turret_pull" then
		return H.combat_cast_turret_pull(me, target, chk, now)
	elseif act_id == "force" or act_id == "caduceus" then
		return H.combat_cast_force_away(me, target, chk, chk.pos, now)
	elseif act_id == "eul" then
		return try_t(H.combat_get_item(me, { "item_wind_waker", "item_cyclone" }), 550, true, true, false, 0.08)
	elseif act_id == "orchid" then
		return (not chk.silenced) and try_t(H.combat_get_item(me, { "item_bloodthorn", "item_orchid" }), 900, true, true, false, 0.08)
	elseif act_id == "shiva" then
		local sh = NPC.GetItem(me, "item_shivas_guard", true)
		if sh and H.can_cast(sh, me) and dist <= 880 and H.cast_no_target(me, sh, true, "tnk_cmb") then
			state.combat.last_cast_at = now
			state.combat.next_order_at = now + 0.08
			return true
		end
		return false
	elseif act_id == "nullifier" then
		return try_t(NPC.GetItem(me, "item_nullifier", true), 900, true, true, false, 0.08)
	elseif act_id == "atos" then
		local gl = NPC.GetItem(me, "item_gungir", true)
		if gl and H.can_cast(gl, me) and not (resp_bkb and chk.bkb) and dist <= H.combat_cast_range(me, gl, 1100) then
			if H.cast_pos(me, gl, chk.pos, true, "tnk_cmb") then
				state.combat.last_cast_at = now
				state.combat.next_order_at = now + 0.08
				return true
			end
		end
		return (not chk.controlled) and try_t(NPC.GetItem(me, "item_rod_of_atos", true), 1150, true, true, false, 0.08)
	elseif act_id == "bkb" then
		local bkb = NPC.GetItem(me, "item_black_king_bar", true)
		if bkb and H.can_cast(bkb, me) and not NPC.HasModifier(me, "modifier_black_king_bar_immune") then
			if H.cast_no_target(me, bkb, true, "tnk_cmb") then
				state.combat.last_cast_at = now
				state.combat.next_order_at = now + 0.08
				return true
			end
		end
		return false
	elseif act_id == "laser" then
		return H.combat_cast_laser(me, target, chk, dist, now)
	elseif act_id == "warp" then
		return try_t(NPC.GetAbility(me, "tinker_warp_grenade"), 700, true, true, false, 0.12)
	elseif act_id == "march" then
		return dist <= 900 and H.combat_aim_heal_march(me, target, chk, now)
	elseif act_id == "turrets" then
		local tmode = ui.cmb_turret_mode and ui.cmb_turret_mode:Get() or 0
		if tmode == 3 then
			return H.combat_cast_turret_push(me, chk.pos, state.combat.monkey_side or 1, now)
		end
		local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
		if turrets and H.can_cast(turrets, me) and now >= (state.farm.mobility_lock_until or 0) then
			local t_rng = H.combat_cast_range(me, turrets, K.TURRET_CAST_BASE)
			if dist <= t_rng + 480 then
				return H.combat_cast_turret_pull(me, target, chk, now)
			elseif dist <= t_rng + 620 then
				local dx, dy = H.norm2d(chk.pos.x - me_pos.x, chk.pos.y - me_pos.y)
				local pd = math.min(dist, t_rng - 15)
				local tpos = H.vec_ground(me_pos.x + dx * pd, me_pos.y + dy * pd, chk.pos.z)
				if H.cast_pos(me, turrets, tpos, true, "tnk_cmb") then
					state.combat.last_cast_at = now
					state.combat.next_order_at = now + 0.14
					return true
				end
			end
		end
		return false
	elseif act_id == "turret_push" then
		return H.combat_cast_turret_push(me, chk.pos, state.combat.monkey_side or 1, now)
	elseif act_id == "rearm" then
		return H.combat_try_rearm(me, now, true)
	end
	return false
end

function H.combat_cast_custom(me, target, chk, dist, now)
	local sl = H.combat_get_custom_slot(state.combat.slot)
	local acts = sl and sl.actions or {}
	if #acts == 0 then
		return H.combat_cast_burst(me, target, chk, dist, now)
	end
	if sl.opt_linken and chk.linken then
		if H.combat_pop_linken(me, target, chk, dist, now) then
			return true
		end
	end
	local move_cur_on = (ui.combat_move_cursor_fight and ui.combat_move_cursor_fight:Get() == true)
	for i = 1, #acts do
		local aid = acts[i]
		local next_req_r = nil
		if aid == "blink" then
			for k = i + 1, #acts do
				local sk, rk = H.combat_action_status(me, target, chk, dist, acts[k], now)
				if (sk == "ready" or sk == "out_of_range") and rk and rk > 0 then
					next_req_r = rk
					break
				end
			end
		end
		local st, req_r = H.combat_action_status(me, target, chk, dist, aid, now, next_req_r)
		if st == "ready" then
			if H.combat_exec_action(me, target, chk, dist, aid, now, next_req_r) then
				return true
			end
		elseif st == "wait" then
			return true
		elseif st == "out_of_range" then
			if sl.opt_blink then
				local bpos = H.combat_find_safe_blink_pos(me, target, "custom", now, req_r)
				if bpos then
					local blk = H.find_blink(me)
					if blk and H.cast_pos(me, blk, bpos, true, "tnk_cmb") then
						state.combat.last_blink_at = now
						state.combat.last_cast_at = now
						state.combat.next_order_at = now + 0.08
						return true
					end
				end
			end
			if sl.opt_hitrun or move_cur_on then
				if H.combat_hit_and_run(me, target, chk, "custom", dist, now, req_r) then
					return true
				end
			end
			break
		end
	end
	if sl.opt_rearm and H.combat_try_rearm(me, now, false) then
		return true
	end
	if sl.opt_hitrun or move_cur_on then
		return H.combat_hit_and_run(me, target, chk, "custom", dist, now)
	end
	return false
end

function H.tick_auto_blind(me, now)
	if not (ui.combat_enable and ui.combat_enable:Get()) then return false end
	if not (ui.blind_enable and ui.blind_enable:Get()) then return false end
	if H.combat_is_busy(me, now) then return false end
	if (now - (state.combat.last_blind_at or -999)) < 0.35 then return false end
	if H.is_ext_cast_yielding(now) then return false end
	local laser = NPC.GetAbility(me, "tinker_laser")
	if not laser or not H.can_cast(laser, me) then return false end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end
	local l_rng = H.combat_cast_range(me, laser, 600)
	local my_team = Entity.GetTeamNum(me)
	local resp_lotus = ui.combat_respect_lotus and ui.combat_respect_lotus:Get()
	local prot_self = ui.blind_self and ui.blind_self:Get()
	local prot_allies = ui.blind_allies and ui.blind_allies:Get()
	local ally_thr = ((ui.blind_ally_hp and ui.blind_ally_hp:Get()) or 65) / 100
	local enemies = Heroes.InRadius(me_pos, l_rng + 15, my_team, Enum.TeamType.TEAM_ENEMY) or {}
	if #enemies == 0 then return false end
	local allies = prot_allies and (Heroes.InRadius(me_pos, l_rng + 450, my_team, Enum.TeamType.TEAM_FRIEND) or {}) or {}

	for i = 1, #enemies do
		local eh = enemies[i]
		local chk = H.combat_target_checks(me, eh)
		if chk.valid and not chk.linken and not (resp_lotus and chk.lotus) then
			if NPC.IsAttacking(eh) and not NPC.HasModifier(eh, "modifier_tinker_laser_blind") then
				local un = NPC.GetUnitName(eh) or ""
				local dmg_est = (NPC.GetTrueDamage and NPC.GetTrueDamage(eh)) or 0
				if K.PHYS_CORES[un] or dmg_est >= 90 then
					local trig = false
					local d_me = H.dist2d(me_pos, chk.pos)
					if prot_self and d_me <= (H.get_attack_range(eh) + 120) and NPC.FindRotationAngle(eh, me_pos) <= 0.55 then
						trig = true
					elseif prot_allies then
						for j = 1, #allies do
							local ah = allies[j]
							if ah and ah ~= me and Entity.IsAlive(ah) then
								local ahp = (Entity.GetHealth(ah) or 1) / math.max(1, Entity.GetMaxHealth(ah) or 1)
								local ap = Entity.GetAbsOrigin(ah)
								if ahp <= ally_thr and ap and H.dist2d(chk.pos, ap) <= (H.get_attack_range(eh) + 120) and NPC.FindRotationAngle(eh, ap) <= 0.55 then
									trig = true
									break
								end
							end
						end
					end
					local cd_bl = Ability.GetCooldown(laser) or 0
					if trig and H.cast_target(me, laser, eh, true, "tnk_bld") then
						state.combat.last_blind_at = now
						H.mark_laser_pending(me, laser, eh, cd_bl, d_me, l_rng, now)
						return true
					end
				end
			end
		end
	end
	return false
end

function H.combat_action_icon_path(a, me)
	if not a then return nil end
	if me and a.pair then
		for i = 1, #a.pair do
			local it = NPC.GetItem(me, a.pair[i][1], true)
			if it then return a.pair[i][2] end
		end
	end
	return a.icon
end

function H.combat_max_visible_slots()
	if (ui.combat_show_custom and ui.combat_show_custom:Get()) or (state.combat.slot and state.combat.slot >= 5) then
		return #K.COMBAT_SLOTS
	end
	return 4
end

function H.draw_combat_world(me, now)
	if not (ui.combat_enable and ui.combat_enable:Get()) then return end
	if not (ui.combat_world_vis and ui.combat_world_vis:Get()) then return end
	H.ensure_render()
	local c = state.combat
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return end
	local th = H.panel_theme()
	local pri = th.primary
	local s_info = K.COMBAT_SLOTS[c.slot] or K.COMBAT_SLOTS[1]

	if s_info.kind == "siege" or (c.active and c.resolved_style == "siege") then
		local turrets = NPC.GetAbility(me, "tinker_deploy_turrets")
		if turrets and (Ability.GetLevel(turrets) or 0) > 0 then
			local t_rng = H.combat_cast_range(me, turrets, K.TURRET_CAST_BASE)
			local t_lvl = H.clamp(Ability.GetLevel(turrets) or 1, 1, 4)
			local s_rad = K.TURRET_SEARCH_RAD[t_lvl] or 800
			local ratio = ((ui.combat_art_ratio and ui.combat_art_ratio:Get()) or 75) / 100
			H.world_dashed_circle(me_pos, t_rng, H.panel_alpha(pri, 0.30), 1.2)
			H.world_dashed_circle(me_pos, (t_rng - 18) + (s_rad * ratio), H.panel_alpha(pri, 0.55), 1.6)
		end
	end

	if c.active and c.target and Entity.IsAlive(c.target) then
		local tp = Entity.GetAbsOrigin(c.target)
		if tp then
			H.world_circle(tp, 68, H.panel_alpha(pri, 0.85), 2.1)
		end
	end
end

function H.combat_bar_tip(slot, anchor, y, h, theme, scr)
	local tip = R.combat_tip
	local want = slot and ui.combat_bar_tips:Get()
	local no_bind = (ui.combat_key and ui.combat_key:Get() == Enum.ButtonCode.KEY_NONE) or false
	local fade = H.hud_motion("combat_tip", want and tip and tip.slot == slot and tip.no_bind == no_bind, 0.15)
	if fade == 0 then
		R.combat_tip = nil
		if not want then return end
		local item = K.COMBAT_SLOTS[slot]
		local width = math.min(304, scr.x - 16)
		local lines = H.upd_wrap_lines(R.font_n, 11, L(item.desc), width - 24)
		local warn_lines = no_bind and H.upd_wrap_lines(R.font_b, 11, L("tnk_cbar_nobind_tip"), width - 24) or nil
		tip = { slot = slot, anchor = anchor, no_bind = no_bind, title = L(item.key), icon = item.icon, w = width, lines = lines, warn_lines = warn_lines }
		R.combat_tip = tip
		fade = H.hud_motion("combat_tip", true, 0.15)
	end
	local warn_h = (tip.warn_lines and #tip.warn_lines > 0) and (#tip.warn_lines * 15 + 6) or 0
	local height = 37 + #tip.lines * 15 + warn_h
	local tx = math.floor(H.clamp(tip.anchor - tip.w * 0.5, 8, math.max(8, scr.x - tip.w - 8)))
	local below = y + h + height <= scr.y - 8 or y < scr.y * 0.5
	local edge = below and y + h or y
	local ty = math.floor(edge + (below and -(1 - fade) * height or -fade * height))
	local clip_y = below and edge or math.max(8, edge - height)
	local clip_b = below and math.min(scr.y - 8, edge + height) or edge
	Render.PushClip(Vec2(tx, clip_y), Vec2(tx + tip.w, clip_b), true)
	H.panel_frame(tx, ty, tip.w, height, theme, theme.left_tabs_background, 7, 0.98 * fade, false, true)
	Render.SetGlobalAlpha(fade)
	local ic = tip.icon and H.img(tip.icon)
	if ic then H.draw_icon_sq(ic, tx + 12, ty + 9, 17, tip.icon:find("/items/", 1, true) ~= nil, 255, 4, 0) end
	Render.Text(R.font_b, 12, tip.title, Vec2(tx + (ic and 36 or 12), ty + 10), theme.active_widgets_text)
	H.panel_fill(tx + 12, ty + 29, tip.w - 24, 1, H.panel_alpha(theme.primary_widgets_text, 0.25), 0)
	for i, line in ipairs(tip.lines) do
		Render.Text(R.font_n, 11, line, Vec2(tx + 12, ty + 33 + (i - 1) * 15), theme.primary_widgets_text)
	end
	if tip.warn_lines and #tip.warn_lines > 0 then
		local wy0 = ty + 33 + #tip.lines * 15 + 4
		for i, wline in ipairs(tip.warn_lines) do
			Render.Text(R.font_b, 11, wline, Vec2(tx + 12, wy0 + (i - 1) * 15), Color(245, 92, 84, 255))
		end
	end
	Render.ResetGlobalAlpha()
	Render.PopClip()
end

function H.draw_combat_bar(now)
	if not (ui.combat_enable and ui.combat_enable:Get() and ui.combat_bar_show and ui.combat_bar_show:Get()) then
		R.combat_tip = nil
		state.hud.combat_rect, state.hud.combat_grip = nil, nil
		if R.hud_motion then R.hud_motion.combat_tip = nil end
		return
	end
	H.ensure_render()
	H.load_farm_prefs()
	local th = H.panel_theme()
	local pri = th.primary
	local scr = Render.ScreenSize()
	local c = state.combat
	local n_slots = H.combat_max_visible_slots()
	if c.slot < 1 or c.slot > #K.COMBAT_SLOTS then
		H.combat_set_slot(1, false, now)
	end
	local layout = (ui.combat_bar_style and ui.combat_bar_style:Get()) or 0
	local pad_x = (layout == 2) and 5 or 7
	local gap = (layout == 0) and 5 or 4
	local h = (layout == 0) and 48 or ((layout == 1) and 34 or 26)
	local btn_h = (layout == 0) and 36 or ((layout == 1) and 24 or 18)
	local rad_outer = (layout == 1) and 17 or ((layout == 0) and 8 or 6)
	local gw = layout == 0 and 28 or 22
	local total_w = pad_x * 2 - gap
	local widths = {}
	for i = 1, n_slots do
		local w
		if layout == 0 then
			local lbl = L(K.COMBAT_SLOTS[i].short)
			local tsz = H.text_size(R.font_b, 9, lbl)
			w = math.max(44, math.ceil(tsz.x) + 10)
		elseif layout == 1 then
			local lbl = L(K.COMBAT_SLOTS[i].short)
			local tsz = H.text_size(R.font_b, 10, lbl)
			w = math.max(52, math.ceil(tsz.x) + 26)
		else
			local lbl = tostring(i) .. ":" .. L(K.COMBAT_SLOTS[i].short)
			local tsz = H.text_size(R.font_b, 10, lbl)
			w = math.max(36, math.ceil(tsz.x) + 10)
		end
		widths[i] = w
		total_w = total_w + w + gap
	end
	local extra_w = gw + gap
	local x = math.floor(H.clamp(state.hud.combat_pos.x, 8, math.max(8, scr.x - total_w - extra_w - 8)))
	local y = math.floor(H.clamp(state.hud.combat_pos.y, 26, math.max(26, scr.y - h - 8)))
	state.hud.combat_pos.x, state.hud.combat_pos.y = x, y
	local usable = not Input.IsInputCaptured()
	local near = usable and Input.IsCursorInRect(x - 12, y - 10, total_w + extra_w + 24, h + 20)
	local reveal = H.hud_motion("combat_wrench", near, 0.16)
	local extend = math.floor(extra_w * reveal + 0.5)
	local w = total_w + extend
	state.hud.combat_rect = { x = x, y = y, w = w, h = h }
	state.hud.combat_btns = {}
	state.hud.combat_hover_slot = nil
	local dragging = state.hud.drag_target == "combat"
	local sr = state.hud.status_rect
	local over_status = sr and Input.IsCursorInRect(sr.x, sr.y, sr.w, sr.h)
	local grip_hover = usable and (not over_status) and Input.IsCursorInRect(x, y - 16, w, 17)
	local grip = H.hud_motion("combat_grip", dragging or grip_hover, 0.15)
	local shown = math.floor(16 * grip + 0.5)
	state.hud.combat_grip = shown > 0 and { x = x, y = y - shown, w = w, h = shown } or nil

	H.panel_frame(x, y - shown, w, h + shown, th, th.main_background, rad_outer, 0.94, false, false)
	if shown > 0 then
		local ink = H.panel_alpha(pri, grip)
		local lx, ly = x + math.floor((w - 36) * 0.5), y - math.floor(shown * 0.5)
		H.panel_fill(lx - 3, ly - 2, 42, 6, H.panel_alpha(ink, 0.2), 3)
		H.panel_fill(lx, ly, 36, 2, ink, 1)
	end

	local hover_x
	local cx = x + pad_x
	local by = y + math.floor((h - btn_h) * 0.5)
	for i = 1, n_slots do
		local si = K.COMBAT_SLOTS[i]
		local bw = widths[i]
		local is_sel = (c.slot == i)
		local hov = near and Input.IsCursorInRect(cx, by, bw, btn_h)
		if hov then state.hud.combat_hover_slot, hover_x = i, cx + bw * 0.5 end
		local sel = H.hud_motion("combat_slot_" .. i, is_sel, 0.18)
		local card_rad = (layout == 1) and 12 or ((layout == 0) and 6 or 4)
		local bg = hov and th.button_active_background or th.button_background
		H.panel_fill(cx, by, bw, btn_h, H.panel_alpha(bg, layout == 2 and 0.45 or 0.72), card_rad)
		H.panel_fill(cx, by, bw, btn_h, H.panel_alpha(pri, sel * (c.active and 0.34 or 0.20)), card_rad)
		Render.Rect(Vec2(cx, by), Vec2(cx + bw, by + btn_h), H.hud_mix(th.outline, pri, sel), card_rad, Enum.DrawFlags.RoundCornersAll, 1)

		if layout == 0 then
			local ic = si.icon and H.img(si.icon) or nil
			local ic_sz = 19
			local ic_x = cx + math.floor((bw - ic_sz) * 0.5)
			local ic_y = by + 3
			if ic then
				H.draw_icon_sq(ic, ic_x, ic_y, ic_sz, si.icon:find("/items/", 1, true) ~= nil, math.floor(195 + sel * 60), 4, (1 - sel) * 0.35)
			end
			Render.Text(R.font_b, 9, tostring(i), Vec2(cx + 4, by + 2), H.hud_mix(H.panel_alpha(th.section_group_text, 0.85), pri, sel))
			local lbl = L(si.short)
			local tsz = H.text_size(R.font_b, 9, lbl)
			local tc = H.hud_mix(th.primary_widgets_text, th.active_widgets_text, sel)
			Render.Text(R.font_b, 9, lbl, Vec2(cx + math.floor((bw - tsz.x) * 0.5), by + 23), tc)
		elseif layout == 1 then
			local ic = si.icon and H.img(si.icon) or nil
			if ic then
				H.draw_icon_sq(ic, cx + 4, by + 4, 16, si.icon:find("/items/", 1, true) ~= nil, math.floor(190 + sel * 65), 8, (1 - sel) * 0.4)
			end
			local lbl = L(si.short)
			local tc = H.hud_mix(th.primary_widgets_text, th.active_widgets_text, sel)
			Render.Text(R.font_b, 10, lbl, Vec2(cx + 23, by + 6), tc)
		else
			local lbl = tostring(i) .. ":" .. L(si.short)
			local tsz = H.text_size(R.font_b, 10, lbl)
			local tc = H.hud_mix(th.primary_widgets_text, pri, sel)
			Render.Text(R.font_b, 10, lbl, Vec2(cx + math.floor((bw - tsz.x) * 0.5), by + 3), tc)
		end
		state.hud.combat_btns[#state.hud.combat_btns + 1] = { id = "slot_" .. tostring(i), slot = i, x = cx, y = by, w = bw, h = btn_h }
		cx = cx + bw + gap
	end

	if extend > gap then
		Render.PushClip(Vec2(cx, by), Vec2(x + w - pad_x, by + btn_h), true)
		local open = ui.combat_builder_open:Get()
		local hover = near and Input.IsCursorInRect(cx, by, gw, btn_h)
		local icon = "\u{f08e}"
		local size = H.text_size(R.font_fa, 12, icon)
		Render.Text(R.font_fa, 12, icon, Vec2(cx + math.floor((gw - size.x) * 0.5), by + math.floor((btn_h - size.y) * 0.5)),
			H.panel_alpha((hover or open) and pri or th.primary_widgets_text, reveal))
		Render.PopClip()
		if near then
			state.hud.combat_btns[#state.hud.combat_btns + 1] = { id = "toggle_builder", x = cx, y = by, w = extend - gap, h = btn_h }
		end
	end
	if ui.combat_key and ui.combat_key:Get() == Enum.ButtonCode.KEY_NONE and not state.hud.combat_hover_slot then
		local nb_lbl = L("tnk_cbar_nobind")
		local nb_sz = H.text_size(R.font_b, 9, nb_lbl)
		local nb_w = math.max(66, math.ceil(nb_sz.x) + 16)
		local nb_x = x + math.floor((w - nb_w) * 0.5)
		local nb_y = y + h + 3
		H.panel_fill(nb_x, nb_y, nb_w, 16, Color(42, 16, 18, 232), 8)
		Render.Rect(Vec2(nb_x, nb_y), Vec2(nb_x + nb_w, nb_y + 16), Color(245, 92, 84, 215), 8, Enum.DrawFlags.RoundCornersAll, 1.0)
		Render.Text(R.font_b, 9, nb_lbl, Vec2(nb_x + math.floor((nb_w - nb_sz.x) * 0.5), nb_y + 3), Color(255, 130, 122, 255))
	end
	H.combat_bar_tip(state.hud.combat_hover_slot, hover_x, y, h, th, scr)
end

function H.combat_bar_on_key(data)
	if not state.is_hero_active or not data then return true end
	if data.key == Enum.ButtonCode.KEY_MOUSE1 and data.event == Enum.EKeyEvent.EKeyEvent_KEY_UP then
		if R.combat_bar_swallow_up then
			R.combat_bar_swallow_up = false
			return false
		end
	end
	if not (ui.combat_enable and ui.combat_enable:Get()) then return true end
	if not (ui.combat_bar_show and ui.combat_bar_show:Get()) then return true end
	if Input.IsInputCaptured() then return true end
	if ui.hide_under_menu and ui.hide_under_menu:Get() and Menu and type(Menu.Opened) == "function" and Menu.Opened() then
		return true
	end
	local rect = state.hud.combat_rect
	if not rect then return true end
	local mx, my = Input.GetCursorPos()
	local grip = state.hud.combat_grip
	if grip and data.key == Enum.ButtonCode.KEY_MOUSE1 and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN
		and my <= rect.y + 2 and Input.IsCursorInRect(grip.x, grip.y, grip.w, grip.h + 2) then
		state.hud.drag_target = "combat"
		state.hud.drag_ox, state.hud.drag_oy = mx - rect.x, my - rect.y
		return false
	end
	local inside = (mx >= rect.x and mx <= rect.x + rect.w and my >= rect.y and my <= rect.y + rect.h)
	if not inside then return true end

	if ui.combat_bar_wheel and ui.combat_bar_wheel:Get() then
		local is_up = (data.event == Enum.EKeyEvent.EKeyEvent_SCROLL_UP)
			or (data.key == Enum.ButtonCode.KEY_MWHEELUP and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN)
		local is_dn = (data.event == Enum.EKeyEvent.EKeyEvent_SCROLL_DOWN)
			or (data.key == Enum.ButtonCode.KEY_MWHEELDOWN and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN)
		local max_s = H.combat_max_visible_slots()
		if is_up then
			local prv = ((state.combat.slot - 2) % max_s) + 1
			H.combat_set_slot(prv, false, GameRules.GetGameTime())
			return false
		elseif is_dn then
			local nxt = (state.combat.slot % max_s) + 1
			H.combat_set_slot(nxt, false, GameRules.GetGameTime())
			return false
		end
	end

	if data.key == Enum.ButtonCode.KEY_MOUSE1 and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
		local btns = state.hud.combat_btns or {}
		for i = 1, #btns do
			local b = btns[i]
			if mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h then
				if b.slot then
					H.combat_set_slot(b.slot, false, GameRules.GetGameTime())
					if b.slot >= 5 then
						state.combat.builder_slot = b.slot
					end
					H.log_dbg("COMBAT SLOT -> " .. tostring(b.slot))
					R.combat_bar_swallow_up = true
					return false
				elseif b.id == "toggle_builder" and ui.combat_builder_open then
					ui.combat_builder_open:Set(not ui.combat_builder_open:Get())
					R.combat_bar_swallow_up = true
					return false
				end
			end
		end
	end
	return true
end

function H.builder_queue_tile(tile, qx, qy, size, me, theme, alpha, index)
	local a = H.combat_act_by_id(tile.id)
	if not a then return end
	local x, y = qx + tile.x, qy + tile.y
	local inset = (1 - alpha) * (tile.still and 0 or 4)
	local ip = H.combat_action_icon_path(a, me)
	local ic = ip and H.img(ip)
	if ic then H.draw_icon_sq(ic, x + inset, y + inset, size - inset * 2, ip:find("/items/", 1, true) ~= nil, math.floor(alpha * 255), 5, 0) end
	if not index then return end
	H.panel_fill(x + 1, y + 1, 13, 12, Color(10, 12, 16, math.floor(205 * alpha)), 3)
	Render.Text(R.font_builder, 10, tostring(index), Vec2(x + 3, y + 1), H.panel_alpha(theme.primary, alpha))
	if a.tag then
		H.panel_fill(x + size - 17, y + size - 12, 16, 11, Color(10, 12, 16, math.floor(210 * alpha)), 3)
		Render.Text(R.font_builder, 9, a.tag, Vec2(x + size - 15, y + size - 12), H.panel_alpha(theme.primary, alpha))
	end
	return x, y, a
end

function H.builder_drop_index(grid, mx, my)
	if not grid then return end
	local step = grid.size + grid.gap
	local x, y = mx - grid.x, my - grid.y
	if x < 0 or y < 0 or x >= 8 * step or y >= 2 * step then return end
	return math.min(grid.count, math.floor(y / step) * 8 + math.floor(x / step) + 1)
end

function H.finish_builder_drag()
	local drag = R.builder_drag
	R.builder_drag, R.builder_lmb = nil, nil
	if not drag or not ui.combat_builder_open:Get() or drag.slot ~= state.combat.builder_slot then return end
	local grid = R.builder_grid
	if not grid or grid.slot ~= drag.slot then return end
	local mx, my = Input.GetCursorPos()
	local to = H.builder_drop_index(grid, mx, my)
	local actions = H.combat_get_custom_slot(drag.slot).actions
	if not to or to == drag.from or #actions ~= grid.count or actions[drag.from] ~= drag.id then return end
	table.insert(actions, to, table.remove(actions, drag.from))
	local queue = R.builder_queue
	if queue and queue.slot == drag.slot and #queue.tiles == #actions then
		local item = table.remove(queue.tiles, drag.from)
		item.x, item.y = mx - grid.x - grid.size * 0.5, my - grid.y - grid.size * 0.5
		table.insert(queue.tiles, to, item)
	end
	H.combat_save_custom_slots()
end

function H.builder_queue(slot, acts, qx, qy, size, gap, me, theme, btns, interactive)
	local queue = R.builder_queue
	local switching = queue and queue.slot ~= slot
	local changed = not queue or switching or #acts ~= #queue.tiles
	if not changed then
		for i, id in ipairs(acts) do
			if id ~= queue.tiles[i].id then changed = true break end
		end
	end
	local step = size + gap
	local grid = { slot = slot, x = qx, y = qy, size = size, gap = gap, count = #acts }
	R.builder_grid = grid
	local drag = interactive and R.builder_drag
	if drag and (drag.slot ~= slot or acts[drag.from] ~= drag.id) then drag = nil end
	local mx, my = Input.GetCursorPos()
	local to = drag and H.builder_drop_index(grid, mx, my)
	if changed then
		local prior = queue and queue.tiles or {}
		local ghosts = {}
		queue = { slot = slot, tiles = {}, ghosts = ghosts }
		R.builder_queue = queue
		for i, id in ipairs(acts) do
			local x, y = ((i - 1) % 8) * step, math.floor((i - 1) / 8) * step
			local prev
			if not switching then
				for _, old in ipairs(prior) do
					if not old.used and not old.removed and old.id == id then prev = old break end
				end
			end
			if prev then prev.used = true end
			queue.tiles[i] = { id = id, x = prev and prev.x or x, y = prev and prev.y or y,
				alpha = prev and prev.alpha or 0, still = switching }
		end
		for _, old in ipairs(prior) do
			if not old.used and old.alpha > 0 then
				old.still = switching
				ghosts[#ghosts + 1] = old
			end
		end
	end
	for i = 1, 16 do
		H.panel_fill(qx + ((i - 1) % 8) * step, qy + math.floor((i - 1) / 8) * step, size, size, theme.input_text_bg, 5)
	end
	for i = #queue.ghosts, 1, -1 do
		local tile = queue.ghosts[i]
		tile.alpha = math.max(0, tile.alpha - R.hud_dt / 0.16)
		if tile.alpha == 0 then table.remove(queue.ghosts, i)
		else H.builder_queue_tile(tile, qx, qy, size, me, theme, tile.alpha) end
	end
	local ease = 1 - math.exp(-20 * R.hud_dt)
	local hover
	for i, tile in ipairs(queue.tiles) do
		local target = i
		if to then
			if i == drag.from then target = to
			elseif i > drag.from and i <= to then target = i - 1
			elseif i < drag.from and i >= to then target = i + 1 end
		end
		local tx, ty = ((target - 1) % 8) * step, math.floor((target - 1) / 8) * step
		tile.x = tile.x + (tx - tile.x) * ease
		tile.y = tile.y + (ty - tile.y) * ease
		tile.alpha = math.min(1, tile.alpha + R.hud_dt / 0.16)
		local x, y, a
		if not drag or i ~= drag.from then x, y, a = H.builder_queue_tile(tile, qx, qy, size, me, theme, tile.alpha, i) end
		if a and interactive and not drag then
			if Input.IsCursorInRect(x, y, size, size) then
				Render.Rect(Vec2(x, y), Vec2(x + size, y + size), theme.primary, 5, Enum.DrawFlags.RoundCornersAll, 1.25)
				hover = "#" .. tostring(i) .. " " .. L(a.key)
			end
			btns[#btns + 1] = { id = "qslot", idx = i, x = x, y = y, w = size, h = size }
		end
	end
	if drag then
		H.builder_queue_tile({ id = drag.id, x = 0, y = 0, still = true }, mx - size * 0.5, my - size * 0.5, size, me, theme, 0.9)
	end
	return hover
end

function H.draw_combo_builder_content(opacity, interactive)
	H.ensure_render()
	H.load_farm_prefs()
	H.combat_load_custom_slots()
	local me = Heroes.GetLocal()
	local th = H.panel_theme()
	local pri = th.primary
	local scr = Render.ScreenSize()
	local pad = 10
	local gap = 5
	local isz = 34
	local cols = 9
	local opts = {
		{ k = "opt_blink", lbl = L("tnk_bld_opt_blink") },
		{ k = "opt_linken", lbl = L("tnk_bld_opt_linken") },
		{ k = "opt_hitrun", lbl = L("tnk_bld_opt_hitrun") },
		{ k = "opt_rearm", lbl = L("tnk_bld_opt_rearm") },
		{ k = "clear", lbl = L("tnk_bld_clear") },
		{ k = "reset", lbl = L("tnk_bld_default") },
	}
	local row_w = 0
	for _, option in ipairs(opts) do
		option.w = math.max(48, math.ceil(H.text_size(R.font_builder, 11, option.lbl).x) + 16)
		row_w = row_w + option.w
	end
	local w = math.max(422, 2 * pad + row_w + (#opts - 1) * gap)
	local header_h = 28
	local pal_rows = math.ceil(#K.BUILDER_ACTIONS / cols)
	local pal_h = 24 + pal_rows * (isz + gap) + 6
	local q_rows = 2
	local qh = 24 + q_rows * (isz + gap) + 6
	local h = header_h + 8 + 24 + 8 + 24 + 8 + pal_h + 8 + qh + pad
	local x = math.floor(H.clamp(state.hud.builder_pos.x, 8, math.max(8, scr.x - w - 8)))
	local limit_y = math.max(8, scr.y - h - 8)
	local base_y = math.floor(H.clamp(state.hud.builder_pos.y, 8, limit_y))
	local y = math.min(limit_y, base_y + math.floor((1 - opacity) * 7))
	state.hud.builder_pos.x = x
	state.hud.builder_pos.y = base_y
	state.hud.builder_rect = { x = x, y = y, base_y = base_y, w = w, h = h }
	state.hud.builder_btns = {}
	local btns = state.hud.builder_btns
	H.panel_frame(x, y, w, h, th, th.main_background, 8, 0.96 * opacity, false, false)
	Render.SetGlobalAlpha(opacity)
	H.panel_fill(x, y, w, header_h, th.left_tabs_background, 8)

	local mx, my = Input.GetCursorPos()
	local bsid = H.clamp(state.combat.builder_slot or 5, 5, 7)
	state.combat.builder_slot = bsid
	local sl = H.combat_get_custom_slot(bsid)
	local hover_lbl = nil

	Render.Text(R.font_fa, 12, "\u{f013}", Vec2(x + pad, y + 8), pri)
	Render.Text(R.font_builder, 15, L("tnk_bld_title"), Vec2(x + pad + 18, y + 6), th.active_widgets_text)
	local cx_btn = x + w - 26
	local chov = (mx >= cx_btn and mx <= cx_btn + 20 and my >= y + 4 and my <= y + 24)
	Render.Text(R.font_fa, 12, "\u{f00d}", Vec2(cx_btn + 5, y + 8), chov and pri or th.primary_widgets_text)
	btns[#btns + 1] = { id = "close", x = cx_btn, y = y + 4, w = 20, h = 20 }

	local cy = y + header_h + 8
	local tab_w = math.floor((w - pad * 2 - 12) / 3)
	for idx = 1, 3 do
		local sid = 4 + idx
		local tx = x + pad + (idx - 1) * (tab_w + 6)
		local is_s = (bsid == sid)
		local fade = H.hud_motion("builder_tab_" .. sid, is_s, 0.16)
		local hov = (mx >= tx and mx <= tx + tab_w and my >= cy and my <= cy + 24)
		H.panel_fill(tx, cy, tab_w, 24, H.hud_mix(hov and th.button_active_background or th.button_background, pri, fade), 5)
		local tlbl = L(K.COMBAT_SLOTS[sid].key)
		local tsz = H.text_size(R.font_builder, 11, tlbl)
		Render.Text(R.font_builder, 11, tlbl, Vec2(tx + math.floor((tab_w - tsz.x) * 0.5), cy + 5), H.hud_mix(th.primary_widgets_text, th.active_widgets_text, fade))
		btns[#btns + 1] = { id = "tab", sid = sid, x = tx, y = cy, w = tab_w, h = 24 }
	end

	cy = cy + 24 + 8
	local ox = x + pad
	for _, option in ipairs(opts) do
		local id = option.k
		local action = id == "clear" or id == "reset"
		local hover = interactive and Input.IsCursorInRect(ox, cy, option.w, 22)
		local selected = H.hud_motion("builder_opt_" .. id, not action and sl[id] == true, 0.17)
		local accent = id == "clear" and th.indication_inactive or pri
		local tint = id == "clear" and (hover and 0.30 or 0.17) or selected * 0.24
		H.panel_fill(ox, cy, option.w, 22, hover and th.button_active_background or th.button_background, 5)
		H.panel_fill(ox, cy, option.w, 22, H.panel_alpha(accent, tint), 5)
		local label = H.text_size(R.font_builder, 11, option.lbl)
		Render.Text(R.font_builder, 11, option.lbl, Vec2(ox + math.floor((option.w - label.x) * 0.5), cy + 5),
			H.hud_mix(th.primary_widgets_text, th.active_widgets_text, selected))
		btns[#btns + 1] = { id = action and id or "opt", key = id, x = ox, y = cy, w = option.w, h = 22 }
		ox = ox + option.w + gap
	end

	cy = cy + 22 + 8
	H.panel_fill(x + pad, cy, w - pad * 2, pal_h, th.group_background, 7)
	local title = L("tnk_bld_palette")
	Render.Text(R.font_builder, 12, title, Vec2(x + math.floor((w - H.text_size(R.font_builder, 12, title).x) * 0.5), cy + 5), th.section_group_text)
	local gx0 = x + math.floor((w - (cols * isz + (cols - 1) * gap)) * 0.5)
	local gy0 = cy + 22
	for i = 1, #K.BUILDER_ACTIONS do
		local a = K.BUILDER_ACTIONS[i]
		local ix = gx0 + ((i - 1) % cols) * (isz + gap)
		local iy = gy0 + math.floor((i - 1) / cols) * (isz + gap)
		local hov = (mx >= ix and mx <= ix + isz and my >= iy and my <= iy + isz)
		H.panel_fill(ix, iy, isz, isz, th.input_text_bg, 5)
		local ip = H.combat_action_icon_path(a, me)
		local ic = ip and H.img(ip) or nil
		if ic then
			H.draw_icon_sq(ic, ix, iy, isz, ip:find("/items/", 1, true) ~= nil, hov and 255 or 230, 5, 0)
		end
		if a.tag then
			H.panel_fill(ix + 1, iy + isz - 12, 16, 11, Color(10, 12, 16, 210), 3)
			Render.Text(R.font_builder, 9, a.tag, Vec2(ix + 3, iy + isz - 12), pri)
		end
		Render.Rect(Vec2(ix, iy), Vec2(ix + isz, iy + isz), hov and pri or H.panel_alpha(th.outline, 0.75), 5, Enum.DrawFlags.RoundCornersAll, hov and 1.5 or 1.0)
		if hov then hover_lbl = L(a.key) end
		btns[#btns + 1] = { id = "add", aid = a.id, x = ix, y = iy, w = isz, h = isz }
	end

	cy = cy + pal_h + 8
	H.panel_fill(x + pad, cy, w - pad * 2, qh, th.group_background, 7)
	local queue_title = L(K.COMBAT_SLOTS[bsid].key) .. "  |  " .. L("tnk_bld_hint_icons")
	Render.Text(R.font_builder, 12, queue_title, Vec2(x + math.floor((w - H.text_size(R.font_builder, 12, queue_title).x) * 0.5), cy + 5), th.section_group_text)
	local qcols = 8
	local qx0 = x + math.floor((w - (qcols * isz + (qcols - 1) * gap)) * 0.5)
	local qy0 = cy + 22
	local acts = sl.actions or {}
	hover_lbl = H.builder_queue(bsid, acts, qx0, qy0, isz, gap, me, th, btns, interactive) or hover_lbl
	if #acts == 0 then
		local esz = H.text_size(R.font_builder, 11, L("tnk_bld_empty"))
		Render.Text(R.font_builder, 11, L("tnk_bld_empty"), Vec2(x + math.floor((w - esz.x) * 0.5), qy0 + 26), H.panel_alpha(th.primary_widgets_text, 0.80))
	end

	if hover_lbl and not R.builder_drag then
		local tsz = H.text_size(R.font_builder, 11, hover_lbl)
		local tw = math.ceil(tsz.x) + 16
		local tx = math.floor(H.clamp(mx + 12, 8, math.max(8, scr.x - tw - 8)))
		local ty = math.floor(H.clamp(my - 26, 8, math.max(8, scr.y - 26)))
		H.panel_frame(tx, ty, tw, 22, th, th.left_tabs_background, 5, 0.96, false, true)
		Render.Text(R.font_builder, 11, hover_lbl, Vec2(tx + 8, ty + 4), th.active_widgets_text)
	end
end

function H.draw_combo_builder(now)
	local open = ui.combat_enable:Get() and ui.combat_builder_open:Get()
	local fade = H.hud_motion("window_builder", open, open and 0.22 or 0.16)
	if fade > 0 then
		H.draw_combo_builder_content(fade, open)
		Render.ResetGlobalAlpha()
	else
		R.builder_queue = nil
	end
	if not open then
		state.hud.builder_rect = nil
		state.hud.builder_btns = {}
	end
end

function H.combo_builder_on_key(data)
	if not data then return true end
	if data.key == Enum.ButtonCode.KEY_MOUSE1 and R.builder_lmb then
		if data.event == Enum.EKeyEvent.EKeyEvent_KEY_UP then
			local dragged = R.builder_drag ~= nil
			H.finish_builder_drag()
			if dragged then return false end
		elseif data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN then
			return false
		end
	end
	if not state.is_hero_active then return true end
	if not (ui.combat_enable and ui.combat_enable:Get()) then return true end
	if not (ui.combat_builder_open and ui.combat_builder_open:Get()) then return true end
	if Input.IsInputCaptured() then return true end
	if data.event ~= Enum.EKeyEvent.EKeyEvent_KEY_DOWN then return true end
	local is_lmb = (data.key == Enum.ButtonCode.KEY_MOUSE1)
	local is_rmb = (data.key == Enum.ButtonCode.KEY_MOUSE2)
	if not is_lmb and not is_rmb then return true end
	local rect = state.hud.builder_rect
	if not rect then return true end
	local mx, my = Input.GetCursorPos()
	if not (mx >= rect.x and mx <= rect.x + rect.w and my >= rect.y and my <= rect.y + rect.h) then
		return true
	end
	if is_lmb then R.builder_lmb = true end
	local bsid = H.clamp(state.combat.builder_slot or 5, 5, 7)
	local sl = H.combat_get_custom_slot(bsid)
	local btns = state.hud.builder_btns or {}
	for i = 1, #btns do
		local b = btns[i]
		if mx >= b.x and mx <= b.x + b.w and my >= b.y and my <= b.y + b.h then
			if b.id == "qslot" then
				if is_rmb and sl.actions[b.idx] and not R.builder_drag then
					local queue = R.builder_queue
					if queue and queue.slot == bsid and #queue.tiles == #sl.actions and queue.tiles[b.idx] then
						queue.tiles[b.idx].removed = true
					end
					table.remove(sl.actions, b.idx)
					H.combat_save_custom_slots()
				elseif is_lmb and sl.actions[b.idx] then
					R.builder_drag = { slot = bsid, from = b.idx, id = sl.actions[b.idx] }
				end
				return false
			elseif is_lmb then
				if b.id == "close" then
					ui.combat_builder_open:Set(false)
				elseif b.id == "tab" then
					state.combat.builder_slot = b.sid
					if ui.combat_show_custom and ui.combat_show_custom:Get() then
						H.combat_set_slot(b.sid, false, GameRules.GetGameTime())
					end
				elseif b.id == "add" then
					if #(sl.actions or {}) < 16 then
						sl.actions[#sl.actions + 1] = b.aid
						H.combat_save_custom_slots()
					end
				elseif b.id == "opt" then
					sl[b.key] = not sl[b.key]
					H.combat_save_custom_slots()
				elseif b.id == "clear" then
					sl.actions = {}
					H.combat_save_custom_slots()
				elseif b.id == "reset" then
					H.combat_reset_custom_slot(bsid)
				end
				return false
			end
		end
	end
	if is_lmb and my <= rect.y + 30 then
		state.hud.drag_target = "builder"
		state.hud.drag_ox = mx - rect.x
		state.hud.drag_oy = my - rect.base_y
		return false
	end
	return false
end

function H.is_my_hero_hud_active(me)
	if not me then return false end
	local pl = Players.GetLocal()
	if not pl then return false end
	local sel = Player.GetSelectedUnits(pl)
	if type(sel) ~= "table" or #sel == 0 or sel[1] ~= me then
		return false
	end
	if R.lower_hud_panel and R.lower_hud_panel:IsValid() and not R.lower_hud_panel:IsVisible() then
		return false
	end
	return true
end

function H.refresh_inv_rects(scr, now)
	local has_inv = next(R.inv_rects) ~= nil
	local ttl = has_inv and 2.5 or 0.65
	if (now >= (R.inv_rects_at or 0)) and (now - (R.inv_rects_at or 0) < ttl) and R.inv_rects_w == scr.x then return end
	R.inv_rects_at = now
	R.inv_rects_w = scr.x
	R.inv_rects = {}
	R.inv_panels = {}
	if not Panorama or type(Panorama.GetPanelByPath) ~= "function" then return end
	local hud = Panorama.GetPanelByPath({ "DotaHud", "Hud", "HUDElements", "lower_hud" })
	R.lower_hud_panel = hud
	for slot = 0, 5 do
		local name = "inventory_slot_" .. slot
		local p = hud and hud:FindChildTraverse(name) or (Panorama.GetPanelByName and Panorama.GetPanelByName(name, false))
		if p and p:IsValid() and p:IsVisible() then
			local b = p:GetBounds()
			if b and b.w and b.w > 12 and b.h > 12 and b.x >= 0 and b.x < scr.x and b.y >= 0 and b.y < scr.y then
				R.inv_rects[slot] = { x = b.x, y = b.y, w = b.w, h = b.h }
				R.inv_panels[slot] = p
			end
		end
	end
end

function H.draw_inventory_badges(me, scr, now)
	R.inv_hits = {}
	if not (ui.combat_enable and ui.combat_enable:Get()) then return end
	if not (ui.inv_item_badges and ui.inv_item_badges:Get()) then return end
	if Menu and type(Menu.Opened) == "function" and Menu.Opened() then return end
	if not H.is_my_hero_hud_active(me) then return end
	H.ensure_render()
	H.refresh_inv_rects(scr, now)
	local need_cache = (not R.inv_badge_cache_at) or (now - R.inv_badge_cache_at) >= 0.10 or now < R.inv_badge_cache_at
	if need_cache then
		R.inv_badge_cache_at = now
		local nc = {}
		for slot = 0, 5 do
			local it = NPC.GetItemByIndex(me, slot)
			if it then
				local info = K.HUD_INV_ITEMS[Ability.GetName(it) or ""]
				if info and ui[info.w] then
					local is_on = false
					if info.blink then
						is_on = (ui[info.w]:Get() ~= 2)
					elseif info.item then
						is_on = (ui[info.w]:Get(info.item) == true)
					else
						is_on = (ui[info.w]:Get() == true)
					end
					nc[slot] = { info = info, on = is_on }
				end
			end
		end
		R.inv_badge_cache = nc
	end
	if not R.inv_badge_cache or next(R.inv_badge_cache) == nil then return end
	local th = H.panel_theme()
	local accent = th.primary
	local fsz = math.max(9, math.floor(scr.y / 102))
	local on_lbl = L("tnk_badge_on")
	local off_lbl = L("tnk_badge_off")
	local bw_fixed = math.max(30, math.floor(math.max(H.text_size(R.font_b, fsz, on_lbl).x, H.text_size(R.font_b, fsz, off_lbl).x) + 10))
	local ctrl_req = ui.inv_ctrl_toggle and ui.inv_ctrl_toggle:Get()
	local ctrl_down = ctrl_req and H.ctrl_held()
	local alt_down = (not ctrl_req) and (Input.IsKeyDown(Enum.ButtonCode.KEY_LALT, true) or Input.IsKeyDown(Enum.ButtonCode.KEY_RALT, true))
	local mx, my = Input.GetCursorPos()
	for slot = 0, 5 do
		local b = R.inv_rects[slot]
		local entry = R.inv_badge_cache[slot]
		local sp = R.inv_panels and R.inv_panels[slot]
		local sp_vis = (not sp) or (not sp:IsValid()) or sp:IsVisible()
		if b and entry and sp_vis then
			local info = entry.info
			local is_on = entry.on
			local lbl = is_on and on_lbl or off_lbl
			local bw = bw_fixed
			local tsz = H.text_size(R.font_b, fsz, lbl)
			local bh = math.max(15, math.floor(tsz.y + 4))
			local bx = math.floor(b.x + b.w - bw - 1)
			local by = math.floor(b.y + 1)
			local full_slot = ctrl_req or alt_down
			local hx, hy, hw, hh = full_slot and b.x or (bx - 4), full_slot and b.y or (by - 3), full_slot and b.w or (bw + 8), full_slot and b.h or (bh + 6)
			local hov = (not ctrl_req or ctrl_down) and (mx >= hx and mx <= hx + hw and my >= hy and my <= hy + hh)
			H.panel_fill(bx, by, bw, bh, H.panel_alpha(th.main_background, 0.92), 3)
			if is_on then
				H.panel_fill(bx, by, bw, bh, H.panel_alpha(accent, 0.16), 3)
			end
			Render.Rect(Vec2(bx, by), Vec2(bx + bw, by + bh), hov and accent or (is_on and H.panel_alpha(accent, 0.58) or th.outline), 3, Enum.DrawFlags.RoundCornersAll, 1.0)
			Render.Text(R.font_b, fsz, lbl, Vec2(bx + math.floor((bw - tsz.x) * 0.5), by + math.floor((bh - tsz.y) * 0.5)), is_on and accent or th.primary_widgets_text)
			if not ctrl_req or ctrl_down then
				R.inv_hits[#R.inv_hits + 1] = { x = hx, y = hy, w = hw, h = hh, slot = slot, info = info }
			end
		end
	end
end

function H.inv_badges_on_key(data)
	if not state.is_hero_active or not data then return true end
	if not (ui.combat_enable and ui.combat_enable:Get()) then return true end
	if not (ui.inv_item_badges and ui.inv_item_badges:Get()) then return true end
	if data.key ~= Enum.ButtonCode.KEY_MOUSE1 then return true end
	if data.event == Enum.EKeyEvent.EKeyEvent_KEY_UP then
		if R.inv_swallow_up then
			R.inv_swallow_up = false
			return false
		end
		return true
	end
	if data.event ~= Enum.EKeyEvent.EKeyEvent_KEY_DOWN then return true end
	if Input.IsInputCaptured() then return true end
	if Menu and type(Menu.Opened) == "function" and Menu.Opened() then return true end
	local hits = R.inv_hits or {}
	if #hits == 0 then return true end
	local mx, my = Input.GetCursorPos()
	for i = 1, #hits do
		local h = hits[i]
		if mx >= h.x and mx <= h.x + h.w and my >= h.y and my <= h.y + h.h then
			local clk = os.clock()
			local wkey = h.info.item or h.info.w
			local same_w = (R.inv_last_w == wkey)
			if (clk - (R.inv_last_at or 0)) >= (same_w and 0.16 or 0.06) then
				local w = ui[h.info.w]
				if w then
					local new_on
					if h.info.blink then
						local nv = (w:Get() == 2) and 0 or 2
						w:Set(nv)
						new_on = (nv ~= 2)
					elseif h.info.item then
						new_on = not (w:Get(h.info.item) == true)
						w:Set(h.info.item, new_on)
						if (w:Get(h.info.item) == true) ~= new_on and type(w.Set) == "function" and type(w.ListEnabled) == "function" then
							local cur_list = w:ListEnabled() or {}
							local next_list = {}
							local inserted = false
							for li = 1, #cur_list do
								local id_l = cur_list[li]
								if id_l == h.info.item then
									if new_on then
										next_list[#next_list + 1] = id_l
										inserted = true
									end
								else
									next_list[#next_list + 1] = id_l
								end
							end
							if new_on and not inserted then
								next_list[#next_list + 1] = h.info.item
							end
							w:Set(next_list)
							new_on = (w:Get(h.info.item) == true)
						end
					else
						new_on = not (w:Get() == true)
						w:Set(new_on)
					end
					refresh_disabled()
					if R.inv_badge_cache and h.slot ~= nil and R.inv_badge_cache[h.slot] then
						R.inv_badge_cache[h.slot].on = new_on
					end
					R.inv_badge_cache_at = -999
					R.inv_last_at = clk
					R.inv_last_w = wkey
					H.log_dbg("INV BADGE " .. tostring(wkey) .. " -> " .. tostring(new_on))
				end
			end
			R.inv_swallow_up = true
			return false
		end
	end
	return true
end

function H.cfg_schema()
	local schema = {
		{ k = "pm", w = "pause_manual", t = "b", def = true },
		{ k = "pms", w = "manual_pause_sec", t = "f", def = 2.5 },
		{ k = "ra", w = "respect_allies", t = "b", def = true },
		{ k = "alp", w = "ally_lane_policy", t = "i", def = 1 },
		{ k = "alr", w = "ally_lane_radius", t = "i", def = 1600 },
		{ k = "us", w = "umbrella_synergy", t = "b", def = true },
		{ k = "fm", w = "farm_mode", t = "i", def = 0 },
		{ k = "fp", w = "farm_preset", t = "i", def = 0 },
		{ k = "sla", w = "side_lanes_auto", t = "b", def = false },
		{ k = "slm", w = "side_lanes_min", t = "i", def = 12 },
		{ k = "dm", w = "dmg_margin", t = "i", def = 20 },
		{ k = "as", w = "auto_stack", t = "b", def = true },
		{ k = "mcs", w = "max_camp_stacks", t = "i", def = 2 },
		{ k = "ssl", w = "stack_stop_lvl", t = "i", def = 16 },
		{ k = "pw", w = "precast_wave", t = "b", def = true },
		{ k = "pmw", w = "precast_max_wait", t = "i", def = 9 },
		{ k = "wp", w = "wait_precast", t = "b", def = true },
		{ k = "cr", w = "chain_routing", t = "b", def = true },
		{ k = "gw", w = "grab_wisdom", t = "b", def = true },
		{ k = "gwe", w = "grab_wisdom_enemy", t = "b", def = true },
		{ k = "gwd", w = "grab_wisdom_dist", t = "i", def = 2300 },
		{ k = "td", w = "tower_defend", t = "b", def = true },
		{ k = "tdm", w = "tower_defend_min", t = "i", def = 6 },
		{ k = "tdx", w = "tower_defend_mult", t = "i", def = 260 },
		{ k = "uf", w = "use_finishers", t = "b", def = true },
		{ k = "fs", w = "fin_shiva", t = "b", def = true },
		{ k = "fls", w = "fin_laser", t = "b", def = true },
		{ k = "fll", w = "fin_laser_min_lvl", t = "i", def = 12 },
		{ k = "fa", w = "fin_aa", t = "b", def = true },
		{ k = "fah", w = "fin_aa_max_hits", t = "i", def = 3 },
		{ k = "fal", w = "fin_aa_max_lvl", t = "i", def = 14 },
		{ k = "ckh", w = "camp_kite_hp", t = "i", def = 58 },
		{ k = "ab", w = "auto_bottle", t = "b", def = true },
		{ k = "bc", w = "bottle_channel", t = "b", def = true },
		{ k = "bft", w = "bottle_fountain_tp", t = "b", def = true },
		{ k = "mci", w = "manual_channel_items", t = "b", def = true },
		{ k = "an", w = false, t = "b", def = true },
		{ k = "ns", w = false, t = "b", def = true },
		{ k = "nm", w = false, t = "b", def = true },
		{ k = "ne", w = false, t = "b", def = true },
		{ k = "nf", w = false, t = "b", def = true },
		{ k = "bt", w = "blink_travel", t = "b", def = true },
		{ k = "bhd", w = "blink_hold_dark", t = "b", def = true },
		{ k = "fmn", w = "fountain_mana", t = "i", def = 90 },
		{ k = "fhp", w = "fountain_hp", t = "i", def = 88 },
		{ k = "fad", w = "fountain_adaptive", t = "b", def = true },
		{ k = "bbt", w = "blink_before_tp", t = "b", def = true },
		{ k = "se", w = "smart_escape", t = "b", def = true },
		{ k = "eb", w = "esc_blink", t = "b", def = true },
		{ k = "etj", w = "esc_turret_jump", t = "b", def = true },
		{ k = "ew", w = "esc_warp", t = "b", def = true },
		{ k = "el", w = "esc_laser", t = "b", def = true },
		{ k = "ei", w = "esc_items", t = "b", def = true },
		{ k = "evw", w = "esc_vis_warn", t = "b", def = true },
		{ k = "efo", w = "esc_farm_only", t = "b", def = true },
		{ k = "es", w = "esc_seq", t = "i", def = 0 },
		{ k = "edm", w = "esc_dir_mode", t = "i", def = 0 },
		{ k = "ert", w = "esc_rearm_turrets", t = "b", def = true },
		{ k = "egb", w = "esc_glimmer_break", t = "f", def = 0.4 },
		{ k = "cl", w = "caution_level", t = "i", def = 1 },
		{ k = "ems", w = "enemy_mem_sec", t = "i", def = 28 },
		{ k = "dr", w = "danger_radius", t = "i", def = 1450 },
		{ k = "wd", w = "ward_detect", t = "b", def = true },
		{ k = "hs", w = "hud_status", t = "b", def = true },
		{ k = "hum", w = "hide_under_menu", t = "b", def = true },
		{ k = "hcd", w = "hud_ctrl_drag", t = "b", def = true },
		{ k = "hg", w = "hud_gpm", t = "b", def = true },
		{ k = "gm", w = "gpm_mode", t = "i", def = 0 },
		{ k = "gs", w = "gpm_source", t = "i", def = 0 },
		{ k = "gsc", w = "gpm_show_cs", t = "b", def = true },
		{ k = "gsx", w = "gpm_show_xpm", t = "b", def = true },
		{ k = "gss", w = "gpm_show_stacks", t = "b", def = true },
		{ k = "wv", w = "world_visuals", t = "b", def = true },
		{ k = "vr", w = "vis_route", t = "b", def = true },
		{ k = "vmb", w = "vis_march_box", t = "b", def = true },
		{ k = "vb", w = "vis_badge", t = "b", def = true },
		{ k = "ver", w = "vis_enemy_rings", t = "b", def = false },
		{ k = "vel", w = "vis_escape_line", t = "b", def = true },
		{ k = "uis", w = "ui_style", t = "i", def = 1 },
		{ k = "ht", w = "hud_toasts", t = "b", def = true },
		{ k = "de", w = "dodge_enable", t = "b", def = true },
		{ k = "dis", w = "dodge_invis_safe", t = "b", def = true },
		{ k = "dpt", w = "dodge_preserve_tp", t = "b", def = true },
		{ k = "dsd", w = "dodge_safe_dir", t = "b", def = true },
		{ k = "dbl", w = "dodge_blinks", t = "b", def = true },
		{ k = "dul", w = "dodge_ults", t = "b", def = true },
		{ k = "dst", w = "dodge_stuns", t = "b", def = true },
		{ k = "dch", w = "dodge_charges", t = "b", def = true },
		{ k = "dme", w = "dodge_melee", t = "b", def = true },
		{ k = "dmm", w = "dodge_melee_min", t = "i", def = 8 },
		{ k = "ce", w = "combat_enable", t = "b", def = true },
		{ k = "csl", w = "combat_slot", t = "i", def = 0 },
		{ k = "ctm", w = "combat_target_mode", t = "i", def = 0 },
		{ k = "ctl", w = "combat_target_lock", t = "b", def = true },
		{ k = "ctr", w = "combat_target_radius", t = "i", def = 950 },
		{ k = "chr", w = "combat_hitrun", t = "b", def = true },
		{ k = "ckd", w = "combat_keep_dist", t = "i", def = 68 },
		{ k = "cmc", w = "combat_move_cursor", t = "b", def = true },
		{ k = "cmcf", w = "combat_move_cursor_fight", t = "b", def = false },
		{ k = "cbm", w = "combat_blink_mode", t = "i", def = 0 },
		{ k = "cbc", w = "combat_blink_cursor", t = "b", def = false },
		{ k = "cbs", w = "combat_blink_safe_dist", t = "i", def = 520 },
		{ k = "cbt", w = "combat_blink_trees", t = "b", def = false },
		{ k = "car", w = "combat_art_ratio", t = "i", def = 75 },
		{ k = "cmp", w = "combat_march_policy", t = "i", def = 0 },
		{ k = "cbr", w = "combat_bar_show", t = "b", def = true },
		{ k = "cbw", w = "combat_bar_wheel", t = "b", def = true },
		{ k = "cbi", w = "combat_bar_tips", t = "b", def = true },
		{ k = "cbsl", w = "combat_bar_style", t = "i", def = 0 },
		{ k = "csc", w = "combat_show_custom", t = "b", def = false },
		{ k = "iib", w = "inv_item_badges", t = "b", def = true },
		{ k = "ict", w = "inv_ctrl_toggle", t = "b", def = false },
		{ k = "cwv", w = "combat_world_vis", t = "b", def = true },
		{ k = "clp", w = "combat_linken_pop", t = "b", def = true },
		{ k = "lf", w = "combat_linken_pop", item = "tnk_lnk_force", master = "clp", t = "b", def = true },
		{ k = "la", w = "combat_linken_pop", item = "tnk_lnk_atos", master = "clp", t = "b", def = true },
		{ k = "le", w = "combat_linken_pop", item = "tnk_lnk_eul", master = "clp", t = "b", def = true },
		{ k = "ln", w = "combat_linken_pop", item = "tnk_lnk_nullifier", master = "clp", t = "b", def = true },
		{ k = "lw", w = "combat_linken_pop", item = "tnk_lnk_warp", master = "clp", t = "b", def = true },
		{ k = "leb", w = "combat_linken_pop", item = "tnk_lnk_eblade", master = "clp", t = "b", def = true },
		{ k = "lo", w = "combat_linken_pop", item = "tnk_lnk_orchid", master = "clp", t = "b", def = true },
		{ k = "ll", w = "combat_linken_pop", item = "tnk_lnk_laser", master = "clp", t = "b", def = true },
		{ k = "ld", w = "combat_linken_pop", item = "tnk_lnk_dagon", master = "clp", t = "b", def = false },
		{ k = "lh", w = "combat_linken_pop", item = "tnk_lnk_hex", master = "clp", t = "b", def = false },
		{ k = "crb", w = "combat_respect_bkb", t = "b", def = true },
		{ k = "crl", w = "combat_respect_lotus", t = "b", def = true },
		{ k = "crm", w = "combat_respect_bm", t = "b", def = true },
		{ k = "cui", w = "cmb_use_items", t = "b", def = true },
		{ k = "cih", w = "cmb_use_items", item = "tnk_ci_hex", master = "cui", t = "b", def = true },
		{ k = "cie", w = "cmb_use_items", item = "tnk_ci_eblade", master = "cui", t = "b", def = true },
		{ k = "cid", w = "cmb_use_items", item = "tnk_ci_dagon", master = "cui", t = "b", def = true },
		{ k = "cisf", w = "cmb_use_items", item = "tnk_ci_starforge", master = "cui", t = "b", def = true },
		{ k = "cic", w = "cmb_use_items", item = "tnk_ci_caduceus", master = "cui", t = "b", def = true },
		{ k = "cis", w = "cmb_use_items", item = "tnk_ci_shiva", master = "cui", t = "b", def = true },
		{ k = "cio", w = "cmb_use_items", item = "tnk_ci_orchid", master = "cui", t = "b", def = true },
		{ k = "cia", w = "cmb_use_items", item = "tnk_ci_atos", master = "cui", t = "b", def = true },
		{ k = "cin", w = "cmb_use_items", item = "tnk_ci_nullifier", master = "cui", t = "b", def = true },
		{ k = "cif", w = "cmb_use_items", item = "tnk_ci_force", master = "cui", t = "b", def = true },
		{ k = "cieu", w = "cmb_use_items", item = "tnk_ci_eul", master = "cui", t = "b", def = true },
		{ k = "cib", w = "cmb_use_items", item = "tnk_ci_bkb", master = "cui", t = "b", def = false },
		{ k = "ciu", w = "cmb_use_items", item = "tnk_ci_sustain", master = "cui", t = "b", def = true },
		{ k = "cix", w = "cmb_use_items", item = "tnk_ci_neutrals", master = "cui", t = "b", def = true },
		{ k = "ctu", w = "cmb_turret_mode", t = "i", def = 0 },
		{ k = "cgr", w = "combat_glimmer_rearm", t = "b", def = true },
		{ k = "ctp", w = "combat_turret_pull", t = "b", def = true },
		{ k = "cwn", w = "combat_warp_no_cc", t = "b", def = true },
		{ k = "ble", w = "blind_enable", t = "b", def = true },
		{ k = "bls", w = "blind_self", t = "b", def = true },
		{ k = "bla", w = "blind_allies", t = "b", def = true },
		{ k = "blh", w = "blind_ally_hp", t = "i", def = 65 },
		{ k = "fsl", w = "farm_strict_lock", t = "b", def = false },
		{ k = "fsf", w = "farm_stop_on_fight", t = "b", def = true },
		{ k = "afr", w = "antifail_rearm", t = "b", def = true },
		{ k = "aft", w = "antifail_tp", t = "b", def = true },
		{ k = "afq", w = "antifail_queue", t = "b", def = true },
		{ k = "afs", w = "antifail_stop_mode", t = "i", def = 0 },
		{ k = "msgl", w = "mspam_glimmer", t = "b", def = true },
		{ k = "msbl", w = "mspam_blink", t = "b", def = false },
		{ k = "msbt", w = "mspam_bottle", t = "b", def = true },
		{ k = "hed", w = "hud_edge_dock", t = "b", def = true },
		{ k = "mvs", w = "map_visual_style", t = "i", def = 0 },
		{ k = "mst", w = "map_show_tooltips", t = "b", def = true },
		{ k = "mtw", w = "map_show_towers", t = "b", def = true },
		{ k = "eiv", w = "esc_invis_warn", t = "b", def = true },
		{ k = "fas", w = "farm_assist", t = "b", def = true },
		{ k = "fasc", w = "farm_assist_click", t = "b", def = true },
		{ k = "fash", w = "farm_assist_hint", t = "b", def = true },
	}
	local ids = {}
	for id in pairs(K.AUTO_NEUTRAL_ITEMS) do ids[#ids + 1] = id end
	table.sort(ids)
	for _, id in ipairs(ids) do
		local item = K.AUTO_NEUTRAL_ITEMS[id]
		schema[#schema + 1] = { k = "n_" .. id:sub(6), w = "auto_neutrals", item = item[1],
			master = "an", legacy = item, t = "b", def = true }
	end
	return schema
end

function H.cfg_crc16(s)
	local crc = 0xFFFF
	for i = 1, #s do
		crc = crc ~ string.byte(s, i)
		for _ = 1, 8 do
			if (crc & 1) ~= 0 then
				crc = (crc >> 1) ~ 0xA001
			else
				crc = crc >> 1
			end
		end
	end
	return string.format("%04X", crc & 0xFFFF)
end

function H.cfg_clean_name(name)
	local s = tostring(name or ""):gsub("[\r\n:;=%|]", ""):gsub("^%s+", ""):gsub("%s+$", "")
	if #s > 28 then s = s:sub(1, 28) end
	return s
end

function H.cfg_set_status(text)
	if ui.cfg_status then
		local s = tostring(text or "")
		ui.cfg_status:ForceLocalization(s)
		ui.cfg_status:Name(s)
	end
end

function H.cfg_capture_current()
	H.combat_load_custom_slots()
	local sch = H.cfg_schema()
	local snap = {}
	for i = 1, #sch do
		local e = sch[i]
		local w = ui[e.w]
		if w then
			if e.item then
				snap[e.k] = w:Get(e.item)
			elseif e.k ~= "clp" and e.k ~= "cui" then
				snap[e.k] = w:Get()
			end
		end
	end
	snap._cs = H.combat_encode_custom()
	return snap
end

function H.cfg_ensure_std()
	if not state.cfg.std_snap then
		local sch = H.cfg_schema()
		local snap = {}
		for i = 1, #sch do
			snap[sch[i].k] = sch[i].def
		end
		local parts = {}
		for sid = 5, 7 do
			local sl = H.combat_copy_default_slot(sid)
			local codes = {}
			for i = 1, #sl.actions do
				local a = H.combat_act_by_id(sl.actions[i])
				if a then codes[#codes + 1] = a.code end
			end
			parts[#parts + 1] = tostring(sid) .. ":15:" .. table.concat(codes)
		end
		snap._cs = table.concat(parts, "|")
		state.cfg.std_snap = snap
	end
end

function H.cfg_apply_snapshot(snap)
	if type(snap) ~= "table" then return end
	H.cfg_ensure_std()
	local std = state.cfg.std_snap
	local sch = H.cfg_schema()
	for i = 1, #sch do
		local e = sch[i]
		local w = ui[e.w]
		if w then
			local v = snap[e.k]
			if v == nil and e.legacy then
				v = snap[e.legacy[2]] ~= false or (e.legacy[3] ~= nil and snap[e.legacy[3]] ~= false)
			end
			if v == nil then v = std[e.k] end
			if v ~= nil then
				if e.item then
					w:Set(e.item, snap[e.master] ~= false and (v == true or v == 1 or v == "1"))
				elseif e.t == "b" and e.k ~= "clp" and e.k ~= "cui" then
					w:Set(v == true or v == 1 or v == "1")
				elseif e.t == "i" then
					local n = tonumber(v)
					if n then w:Set(math.floor(n + 0.5)) end
				elseif e.t == "f" then
					local n = tonumber(v)
					if n then w:Set(n) end
				end
			end
		end
	end
	if type(snap._cs) == "string" and snap._cs ~= "" then
		if H.combat_decode_custom(snap._cs) then
			H.combat_save_custom_slots()
		end
	end
	if ui.combat_slot then
		state.combat.slot = H.clamp((ui.combat_slot:Get() or 0) + 1, 1, #K.COMBAT_SLOTS)
	end
	refresh_disabled()
end

function H.cfg_encode(name, snap)
	H.cfg_ensure_std()
	local std = state.cfg.std_snap
	local nm = H.cfg_clean_name(name)
	if nm == "" then nm = "Config" end
	local sch = H.cfg_schema()
	local kv = {}
	for i = 1, #sch do
		local e = sch[i]
		local v = snap[e.k]
		if v ~= nil and v ~= std[e.k] then
			if e.t == "b" then
				kv[#kv + 1] = e.k .. "=" .. (v and "1" or "0")
			elseif e.t == "i" then
				kv[#kv + 1] = e.k .. "=" .. tostring(math.floor(tonumber(v) or 0))
			elseif e.t == "f" then
				kv[#kv + 1] = e.k .. "=" .. string.format("%.2f", tonumber(v) or 0)
			end
		end
	end
	if type(snap._cs) == "string" and snap._cs ~= "" and snap._cs ~= std._cs then
		kv[#kv + 1] = "_cs=" .. snap._cs
	end
	local body = K.CFG_PREFIX .. "#" .. nm .. "#" .. table.concat(kv, ",")
	return body .. "#" .. H.cfg_crc16(body)
end

function H.cfg_decode(code)
	if type(code) ~= "string" then return nil, nil end
	local trim = code:gsub("^%s+", ""):gsub("%s+$", "")
	local body, crc = trim:match("^(.*)#([0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f])$")
	if not body or not crc then return nil, nil end
	if H.cfg_crc16(body) ~= crc:upper() then return nil, nil end
	local pref, nm, payload = body:match("^([^#]+)#([^#]+)#(.*)$")
	if pref ~= K.CFG_PREFIX or not nm or nm == "" then return nil, nil end
	local sch = H.cfg_schema()
	local by_k = {}
	for i = 1, #sch do by_k[sch[i].k] = sch[i] end
	local snap = {}
	if payload and payload ~= "" then
		for pair in payload:gmatch("[^,]+") do
			local k, v = pair:match("^([^=]+)=(.*)$")
			if k == "_cs" then
				snap._cs = v
			elseif k and by_k[k] then
				local et = by_k[k].t
				if et == "b" then
					snap[k] = (v == "1" or v == "true")
				elseif et == "i" then
					local n = tonumber(v)
					if n then snap[k] = math.floor(n + 0.5) end
				elseif et == "f" then
					local n = tonumber(v)
					if n then snap[k] = n end
				end
			end
		end
	end
	return H.cfg_clean_name(nm), snap
end

function H.cfg_refresh_dropdown(sel_name)
	if not ui.cfg_preset then return end
	local items = { "tnk_cfg_std" }
	local sel_idx = 0
	local target_lo = type(sel_name) == "string" and sel_name:lower() or nil
	for i = 1, #state.cfg.presets do
		local p = state.cfg.presets[i]
		items[#items + 1] = p.name
		if target_lo and p.name:lower() == target_lo then
			sel_idx = i
		end
	end
	if sel_name == nil then
		sel_idx = H.clamp(ui.cfg_preset:Get() or 0, 0, #items - 1)
	end
	ui.cfg_preset:Update(items, sel_idx)
end

function H.cfg_save_store()
	local lines = {}
	for i = 1, #state.cfg.presets do
		local p = state.cfg.presets[i]
		if type(p.code) == "string" and p.code ~= "" then
			lines[#lines + 1] = p.code
		end
	end
	local joined = table.concat(lines, "\n")
	if io and type(io.open) == "function" then
		local f = io.open(K.CFG_FILE, "w")
		if f then
			f:write(joined .. (joined ~= "" and "\n" or ""))
			f:close()
		end
	end
	H.upd_kv_set("user_presets", joined)
	if ui.cfg_presets_backup then
		ui.cfg_presets_backup:Set(table.concat(lines, ";"))
	end
end

function H.cfg_load_store()
	if state.cfg.loaded then return end
	state.cfg.loaded = true
	H.cfg_ensure_std()
	state.cfg.presets = {}
	local sources = {}
	if io and type(io.open) == "function" then
		local f = io.open(K.CFG_FILE, "r")
		if f then
			local raw = f:read("*a")
			f:close()
			if type(raw) == "string" and raw ~= "" then
				sources[#sources + 1] = raw
			end
		end
	end
	local kv_raw = tostring(H.upd_kv_get("user_presets", "") or "")
	if kv_raw ~= "" then sources[#sources + 1] = kv_raw end
	if ui.cfg_presets_backup then
		local braw = tostring(ui.cfg_presets_backup:Get() or "")
		if braw ~= "" then sources[#sources + 1] = braw end
	end
	local seen = {}
	for s = 1, #sources do
		local chunk = sources[s]:gsub(";", "\n")
		for line in chunk:gmatch("[^\r\n]+") do
			local nm, snap = H.cfg_decode(line)
			if nm and snap and nm:lower() ~= "standard" and not seen[nm:lower()] then
				seen[nm:lower()] = true
				state.cfg.presets[#state.cfg.presets + 1] = { name = nm, code = line:gsub("^%s+", ""):gsub("%s+$", ""), snap = snap }
			end
		end
	end
	H.cfg_refresh_dropdown()
end

function H.cfg_bind_callbacks()
	if ui.cfg_load then
		ui.cfg_load:SetCallback(function()
			H.cfg_load_store()
			local idx = ui.cfg_preset and ui.cfg_preset:Get() or 0
			if idx <= 0 then
				H.cfg_apply_snapshot(state.cfg.std_snap)
				H.cfg_set_status(string.format(L("tnk_cfg_st_loaded"), "Standard"))
				return
			end
			local p = state.cfg.presets[idx]
			if not p then
				H.cfg_set_status(L("tnk_cfg_st_err_sel"))
				return
			end
			H.cfg_apply_snapshot(p.snap)
			if ui.cfg_name then ui.cfg_name:Set(p.name) end
			if ui.cfg_code then ui.cfg_code:Set(p.code) end
			H.cfg_set_status(string.format(L("tnk_cfg_st_loaded"), p.name))
		end)
	end
	if ui.cfg_save then
		ui.cfg_save:SetCallback(function()
			H.cfg_load_store()
			local nm = H.cfg_clean_name(ui.cfg_name and ui.cfg_name:Get() or "")
			if nm == "" then
				H.cfg_set_status(L("tnk_cfg_st_err_name"))
				return
			end
			if nm:lower() == "standard" then
				H.cfg_set_status(L("tnk_cfg_st_err_std"))
				return
			end
			local snap = H.cfg_capture_current()
			local code = H.cfg_encode(nm, snap)
			local found = nil
			for i = 1, #state.cfg.presets do
				if state.cfg.presets[i].name:lower() == nm:lower() then
					found = i
					break
				end
			end
			if found then
				state.cfg.presets[found] = { name = nm, code = code, snap = snap }
			else
				state.cfg.presets[#state.cfg.presets + 1] = { name = nm, code = code, snap = snap }
			end
			H.cfg_save_store()
			H.cfg_refresh_dropdown(nm)
			if ui.cfg_code then ui.cfg_code:Set(code) end
			H.cfg_set_status(string.format(L("tnk_cfg_st_saved"), nm))
		end)
	end
	if ui.cfg_rename then
		ui.cfg_rename:SetCallback(function()
			H.cfg_load_store()
			local idx = ui.cfg_preset and ui.cfg_preset:Get() or 0
			if idx <= 0 then
				H.cfg_set_status(L("tnk_cfg_st_err_std"))
				return
			end
			local p = state.cfg.presets[idx]
			if not p then
				H.cfg_set_status(L("tnk_cfg_st_err_sel"))
				return
			end
			local nm = H.cfg_clean_name(ui.cfg_name and ui.cfg_name:Get() or "")
			if nm == "" then
				H.cfg_set_status(L("tnk_cfg_st_err_name"))
				return
			end
			if nm:lower() == "standard" then
				H.cfg_set_status(L("tnk_cfg_st_err_std"))
				return
			end
			p.name = nm
			p.code = H.cfg_encode(nm, p.snap)
			H.cfg_save_store()
			H.cfg_refresh_dropdown(nm)
			if ui.cfg_code then ui.cfg_code:Set(p.code) end
			H.cfg_set_status(string.format(L("tnk_cfg_st_renamed"), nm))
		end)
	end
	if ui.cfg_delete then
		ui.cfg_delete:SetCallback(function()
			H.cfg_load_store()
			local idx = ui.cfg_preset and ui.cfg_preset:Get() or 0
			if idx <= 0 then
				H.cfg_set_status(L("tnk_cfg_st_err_std"))
				return
			end
			local p = state.cfg.presets[idx]
			if not p then
				H.cfg_set_status(L("tnk_cfg_st_err_sel"))
				return
			end
			local dname = p.name
			table.remove(state.cfg.presets, idx)
			H.cfg_save_store()
			H.cfg_refresh_dropdown()
			H.cfg_set_status(string.format(L("tnk_cfg_st_deleted"), dname))
		end)
	end
	if ui.cfg_reset_std then
		ui.cfg_reset_std:SetCallback(function()
			H.cfg_load_store()
			for sid = 5, 7 do
				state.combat.custom_slots[sid] = H.combat_copy_default_slot(sid)
			end
			H.combat_save_custom_slots()
			H.cfg_apply_snapshot(state.cfg.std_snap)
			H.cfg_refresh_dropdown()
			H.cfg_set_status(L("tnk_cfg_st_reset"))
		end)
	end
	if ui.cfg_export then
		ui.cfg_export:SetCallback(function()
			H.cfg_load_store()
			local idx = ui.cfg_preset and ui.cfg_preset:Get() or 0
			local code = ""
			if idx > 0 and state.cfg.presets[idx] then
				code = state.cfg.presets[idx].code
			else
				local nm = H.cfg_clean_name(ui.cfg_name and ui.cfg_name:Get() or "")
				if nm == "" or nm:lower() == "standard" then nm = "MyTinker" end
				code = H.cfg_encode(nm, H.cfg_capture_current())
			end
			if ui.cfg_code then ui.cfg_code:Set(code) end
			H.cfg_set_status(string.format(L("tnk_cfg_st_exported"), #code))
		end)
	end
	if ui.cfg_import then
		ui.cfg_import:SetCallback(function()
			H.cfg_load_store()
			local raw = ui.cfg_code and ui.cfg_code:Get() or ""
			local nm, snap = H.cfg_decode(raw)
			if not nm or not snap then
				H.cfg_set_status(L("tnk_cfg_st_err_code"))
				return
			end
			if nm:lower() == "standard" then nm = "Imported" end
			local code = H.cfg_encode(nm, snap)
			local found = nil
			for i = 1, #state.cfg.presets do
				if state.cfg.presets[i].name:lower() == nm:lower() then
					found = i
					break
				end
			end
			if found then
				state.cfg.presets[found] = { name = nm, code = code, snap = snap }
			else
				state.cfg.presets[#state.cfg.presets + 1] = { name = nm, code = code, snap = snap }
			end
			H.cfg_save_store()
			H.cfg_apply_snapshot(snap)
			H.cfg_refresh_dropdown(nm)
			if ui.cfg_name then ui.cfg_name:Set(nm) end
			if ui.cfg_code then ui.cfg_code:Set(code) end
			H.cfg_set_status(string.format(L("tnk_cfg_st_imported"), nm))
		end)
	end
end

H.cfg_bind_callbacks()

function H.parse_gui_json_subkeys(raw, tab_name)
	local out = {}
	if type(raw) ~= "string" or raw == "" or type(tab_name) ~= "string" then
		return out
	end
	local head_s = '"Heroes/Hero List/' .. K.TAB_NAME .. '/' .. tab_name .. '/'
	local prefix = head_s .. 'tnk_'
	local base_off = #head_s
	local pos = 1
	local raw_len = #raw
	while true do
		local s, e = raw:find(prefix, pos, true)
		if not s then break end
		local q_end = raw:find('"', s + 1, true)
		if not q_end then break end
		local colon = raw:find(":", q_end + 1, true)
		local ok_colon = colon and (colon == q_end + 1 or raw:sub(q_end + 1, colon - 1):match("^%s*$") ~= nil)
		if ok_colon then
			local subpath = raw:sub(s + base_off, q_end - 1)
			local vpos = raw:find("%S", colon + 1)
			if vpos and vpos <= raw_len then
				local ch = raw:sub(vpos, vpos)
				if ch == "{" then
					local b_end = raw:find("}", vpos + 1, true)
					if b_end then
						local blk = raw:sub(vpos + 1, b_end - 1)
						local tbl = {}
						for k_s, b_s in blk:gmatch('"([^"]+)"%s*:%s*(%a+)') do
							if b_s == "true" or b_s == "false" then
								tbl[k_s] = (b_s == "true")
							end
						end
						out[subpath] = { kind = "obj", val = tbl }
						pos = b_end + 1
					else
						pos = e + 1
					end
				elseif ch == "[" then
					local a_end = raw:find("]", vpos + 1, true)
					if a_end then
						local blk = raw:sub(vpos + 1, a_end - 1)
						local arr = {}
						for ns in blk:gmatch("%-?%d+%.?%d*") do
							arr[#arr + 1] = tonumber(ns)
						end
						out[subpath] = { kind = "arr", val = arr }
						pos = a_end + 1
					else
						pos = e + 1
					end
				elseif ch == '"' then
					local i = vpos + 1
					local esc = false
					local str_end = nil
					while i <= raw_len do
						local c = raw:sub(i, i)
						if esc then
							esc = false
						elseif c == "\\" then
							esc = true
						elseif c == '"' then
							str_end = i
							break
						end
						i = i + 1
					end
					if str_end then
						out[subpath] = { kind = "str", val = raw:sub(vpos + 1, str_end - 1) }
						pos = str_end + 1
					else
						pos = e + 1
					end
				elseif raw:sub(vpos, vpos + 3) == "true" then
					out[subpath] = { kind = "bool", val = true }
					pos = vpos + 4
				elseif raw:sub(vpos, vpos + 4) == "false" then
					out[subpath] = { kind = "bool", val = false }
					pos = vpos + 5
				else
					local n_end = raw:find("[^%-%d%.eE%+]", vpos)
					local num_s = raw:sub(vpos, n_end and (n_end - 1) or raw_len)
					local nv = tonumber(num_s)
					if nv then
						out[subpath] = { kind = "num", val = nv }
						pos = vpos + #num_s
					else
						pos = e + 1
					end
				end
			else
				pos = e + 1
			end
		else
			pos = e + 1
		end
	end
	return out
end

function H.migrate_legacy_tab_settings()
	if state.legacy_mig_done then return end
	state.legacy_mig_done = true
	if not io or type(io.open) ~= "function" then return end
	local _, cdir = H.upd_scripts_dir()
	local raw = nil
	local cands = {}
	if cdir and cdir ~= "" and cdir ~= "." then
		cands[#cands + 1] = cdir .. "/gui.json"
	end
	cands[#cands + 1] = "gui.json"
	for i = 1, #cands do
		local f = io.open(cands[i], "rb")
		if f then
			raw = f:read("*a")
			f:close()
			if type(raw) == "string" and raw ~= "" then break end
			raw = nil
		end
	end
	if type(raw) ~= "string" or raw == "" then return end

	local cmb_maps = {
		H.parse_gui_json_subkeys(raw, "Боевая логика"),
		H.parse_gui_json_subkeys(raw, "Combat"),
		H.parse_gui_json_subkeys(raw, "tnk_tab_combat"),
	}
	local cur_farm_tab = L("tnk_tab_farm")
	local farm_maps = {
		H.parse_gui_json_subkeys(raw, "Main Settings"),
	}
	if cur_farm_tab ~= "Auto Farm" then
		farm_maps[#farm_maps + 1] = H.parse_gui_json_subkeys(raw, "Auto Farm")
	end
	if cur_farm_tab ~= "Автофарм" then
		farm_maps[#farm_maps + 1] = H.parse_gui_json_subkeys(raw, "Автофарм")
	end
	local cur_dodge_tab = L("tnk_tab_dodge")
	local dodge_maps = {}
	local dodge_cands = { "Turret Dodger", "tnk_tab_dodge", "Додж турелями" }
	for i = 1, #dodge_cands do
		if dodge_cands[i] ~= cur_dodge_tab then
			dodge_maps[#dodge_maps + 1] = H.parse_gui_json_subkeys(raw, dodge_cands[i])
		end
	end

	local changed = 0
	local function set_bind_safe(w, arr)
		if not w or type(arr) ~= "table" or (arr[1] or 0) <= 0 then return false end
		local k1 = math.floor(arr[1])
		local k2 = (arr[2] and arr[2] > 0) and math.floor(arr[2]) or Enum.ButtonCode.KEY_NONE
		w:Set(k1, k2)
		return true
	end
	local function find_bind(maps, subpath)
		for i = 1, #maps do
			local ov = maps[i][subpath]
			if ov and ov.kind == "arr" and type(ov.val) == "table" and (ov.val[1] or 0) > 0 then
				return ov.val
			end
		end
		return nil
	end

	if ui.combat_key and ui.combat_key:Get(0) == Enum.ButtonCode.KEY_NONE then
		if set_bind_safe(ui.combat_key, find_bind(cmb_maps, "tnk_group_combat/tnk_combat_key")) then
			changed = changed + 1
		end
	end
	if ui.combat_slot_next and ui.combat_slot_next:Get(0) == Enum.ButtonCode.KEY_NONE then
		if set_bind_safe(ui.combat_slot_next, find_bind(cmb_maps, "tnk_group_combat/tnk_combat_slot_next")) then
			changed = changed + 1
		end
	end
	if ui.combat_slot_prev and ui.combat_slot_prev:Get(0) == Enum.ButtonCode.KEY_NONE then
		if set_bind_safe(ui.combat_slot_prev, find_bind(cmb_maps, "tnk_group_combat/tnk_combat_slot_prev")) then
			changed = changed + 1
		end
	end
	if ui.escape_key and ui.escape_key:Get(0) == Enum.ButtonCode.KEY_NONE then
		if set_bind_safe(ui.escape_key, find_bind(farm_maps, "tnk_group_safety/tnk_escape_key")) then
			changed = changed + 1
		end
	end
	if ui.map_key and ui.map_key:Get(0) == Enum.ButtonCode.KEY_NONE then
		if set_bind_safe(ui.map_key, find_bind(farm_maps, "tnk_group_visuals/tnk_map_key")) then
			changed = changed + 1
		end
	end
	if ui.dodge_panel_key and ui.dodge_panel_key:Get(0) == Enum.ButtonCode.KEY_NONE then
		if set_bind_safe(ui.dodge_panel_key, find_bind(dodge_maps, "tnk_group_dodge/tnk_dodge_panel_key")) then
			changed = changed + 1
		end
	end
	if ui.farm_key and ui.farm_key:Get(0) == Enum.ButtonCode.KEY_6 then
		local fb = find_bind(farm_maps, "tnk_group_main/tnk_farm_key")
		if fb and (fb[1] ~= Enum.ButtonCode.KEY_6 or (fb[2] or 0) > 0) then
			if set_bind_safe(ui.farm_key, fb) then
				changed = changed + 1
			end
		end
	end

	if H.upd_kv_get("mig_v104_tabs", "") ~= "1" then
		local num_specs = {
			{ "tnk_group_main/tnk_dmg_margin", ui.dmg_margin, 20, -20, 60 },
			{ "tnk_group_safety/tnk_enemy_mem_sec", ui.enemy_mem_sec, 28, 10, 45 },
			{ "tnk_group_main/tnk_precast_max_wait", ui.precast_max_wait, 9, 3, 12 },
			{ "tnk_group_safety/tnk_danger_radius", ui.danger_radius, 1450, 900, 2400 },
		}
		for i = 1, #num_specs do
			local sp = num_specs[i]
			local subpath, w, def, lo, hi = sp[1], sp[2], sp[3], sp[4], sp[5]
			if w and math.abs((w:Get() or def) - def) < 0.001 then
				for mi = 1, #farm_maps do
					local ov = farm_maps[mi][subpath]
					if ov and ov.kind == "num" and math.abs(ov.val - def) >= 0.001 then
						w:Set(math.floor(H.clamp(ov.val, lo, hi) + 0.5))
						changed = changed + 1
						break
					end
				end
			end
		end
		H.upd_kv_set("mig_v104_tabs", "1")
	end

	if changed > 0 then
		refresh_disabled()
		state.binds_hero_sig = nil
		if Log and type(Log.Write) == "function" then
			Log.Write("[Tinker Pro] Restored " .. tostring(changed) .. " legacy binds/settings")
		end
	end
end

function H.tick_combat(me, now)
	local c = state.combat
	if not (ui.combat_enable and ui.combat_enable:Get()) then
		c.active = false
		c.target = nil
		c.laser_pending = nil
		c.starforge_until = 0
		c.sf_impact_until = 0
		return false
	end
	if ui.combat_slot then
		local uis = (ui.combat_slot:Get() or 0) + 1
		if uis > #K.COMBAT_SLOTS then
			uis = #K.COMBAT_SLOTS
			ui.combat_slot:Set(uis - 1)
		end
		if uis >= 1 and uis <= #K.COMBAT_SLOTS and uis ~= c.slot then
			c.slot = uis
		end
	end
	local key_held = (not Input.IsInputCaptured())
		and ui.combat_key
		and ui.combat_key:Get() ~= Enum.ButtonCode.KEY_NONE
		and ui.combat_key:IsDown()
	if not key_held then
		c.active = false
		c.target = nil
		c.laser_pending = nil
		c.starforge_until = 0
		c.sf_impact_until = 0
		c.custom_step = 1
		c.status_text = ""
		return false
	end
	c.active = true
	H.combat_glimmer_in_rearm(me, now)
	if NPC.HasModifier(me, "modifier_wind_waker") then
		if now >= (c.next_move_at or 0) then
			local mp = Entity.GetAbsOrigin(me)
			local fpos = H.get_fountains(me) or Vector(-7456, -6938, 393)
			local zones = H.combat_danger_zones(me, now)
			if mp then
				local near_e = Heroes.InRadius(mp, 800, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY) or {}
				local ref_p = (#near_e > 0 and Entity.GetAbsOrigin(near_e[1])) or nil
				local dest = H.find_escape_dir_pos(me, mp, ref_p or mp, 420, (not ref_p) and fpos or nil, now)
				if dest and not H.pos_in_danger_zone(dest, zones, 75) then
					H.move_to(me, dest, true, "tnk_cmb")
					c.next_move_at = now + 0.14
				end
			end
		end
		return true
	end
	if H.combat_is_busy(me, now) then
		return true
	end
	if now < (c.next_order_at or 0) then
		return true
	end
	if H.is_ext_cast_yielding(now) then
		return true
	end

	local target, chk = H.combat_find_target(me, now)
	H.combat_update_target_vel(target, chk, now)
	if H.try_combat_danger_escape(me, target, now) then
		return true
	end
	local me_pos = Entity.GetAbsOrigin(me)
	local slot_info = K.COMBAT_SLOTS[c.slot] or K.COMBAT_SLOTS[1]
	local style = slot_info.kind
	c.resolved_style = style
	c.status_text = L(slot_info.short)

	local cur_blk_on = (ui.combat_blink_cursor and ui.combat_blink_cursor:Get() == true)
	local bmode = ui.combat_blink_mode and ui.combat_blink_mode:Get() or 0
	if cur_blk_on and bmode ~= 2 and (now - (c.last_blink_at or -999)) >= 0.25 then
		local wait_eb_c = target and (c.eblade_tgt == target) and (now < (c.eblade_flight_until or 0)) and chk and chk.valid and (not chk.ethereal) and (ui.cmb_use_items and ui.cmb_use_items:Get("tnk_ci_dagon"))
		if not wait_eb_c then
			local cb_pos = H.combat_find_cursor_blink_pos(me, now)
			if cb_pos then
				local blink = H.find_blink(me)
				if blink and H.cast_pos(me, blink, cb_pos, true, "tnk_cmb") then
					c.last_blink_at = now
					c.last_cast_at = now
					c.next_order_at = now + 0.07
					c.status_text = "BLINK"
					return true
				end
			end
		end
	end

	if not target or not chk or not me_pos then
		if me_pos and (style == "dynamic" or style == "burst" or style == "lock") then
			local pc = H.combat_try_starforge_precast(me, now)
			if pc == "cast" or pc == "wait" then
				c.status_text = "PRE-CAST"
				return true
			end
		end
		if style == "siege" and me_pos then
			H.combat_cast_siege(me, nil, nil, 9999, now)
			return true
		end
		c.status_text = "NO TARGET"
		H.combat_hit_and_run(me, nil, nil, "burst", 9999, now)
		return true
	end
	local dist = H.dist2d(me_pos, chk.pos)

	if style == "dynamic" then
		H.combat_cast_dynamic(me, target, chk, dist, now)
	elseif style == "lock" then
		H.combat_cast_lock(me, target, chk, dist, now)
	elseif style == "siege" then
		H.combat_cast_siege(me, target, chk, dist, now)
	elseif style == "custom" then
		H.combat_cast_custom(me, target, chk, dist, now)
	else
		H.combat_cast_burst(me, target, chk, dist, now)
	end
	return true
end

local NON_INT_ORDERS = {
	[Enum.UnitOrder.DOTA_UNIT_ORDER_TRAIN_ABILITY] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_PURCHASE_ITEM] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_SELL_ITEM] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_DISASSEMBLE_ITEM] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_ITEM] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TOGGLE_AUTO] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_TAUNT] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_BUYBACK] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_GLYPH] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_EJECT_ITEM_FROM_STASH] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_PING_ABILITY] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_RADAR] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_SET_ITEM_COMBINE_LOCK] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_CONTINUE] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_VECTOR_TARGET_CANCELED] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_RIVER_PAINT] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_PREGAME_ADJUST_ITEM_ASSIGNMENT] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_DROP_ITEM_AT_FOUNTAIN] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_TAKE_ITEM_FROM_NEUTRAL_ITEM_STASH] = true,
	[Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TOGGLE_ALT] = true,
}

function H.get_antifail_chan_kind(me, now)
	if not me or not (ui.antifail_rearm and ui.antifail_rearm:Get()) then
		return nil
	end
	local t = now or GameRules.GetGameTime() or 0
	local rearm = NPC.GetAbility(me, "tinker_rearm")
	if NPC.HasModifier(me, "modifier_tinker_rearm")
		or (rearm and (Ability.IsChannelling(rearm) or Ability.IsInAbilityPhase(rearm)))
	then
		return "rearm"
	end
	if state.rearm_pending and (not state.rearm_pending.saw_chan) and (t - (state.rearm_pending.started_at or 0)) < 0.72 then
		return "rearm"
	end
	if ui.antifail_tp and ui.antifail_tp:Get() then
		local keen = NPC.GetAbility(me, "tinker_keen_teleport")
		local tp = NPC.GetItem(me, "item_tpscroll", true)
		if NPC.HasModifier(me, "modifier_teleporting")
			or (keen and (Ability.IsChannelling(keen) or Ability.IsInAbilityPhase(keen)))
			or (tp and (Ability.IsChannelling(tp) or Ability.IsInAbilityPhase(tp)))
		then
			return "tp"
		end
	end
	return nil
end

function H.is_non_interrupting_order(order)
	return NON_INT_ORDERS[order] == true
end

function H.is_channel_safe_ability(me, ab, target)
	if not me or not ab then return false end
	local nm = Ability.GetName(ab) or ""
	if nm == "item_bottle" or nm == "item_mana_draught" or nm == "item_shivas_guard" or nm == "item_phase_boots" then
		return true
	end
	if (nm == "item_invis_sword" or nm == "item_silver_edge" or nm == "item_shadow_amulet") and (target == nil or target == me) then
		return true
	end
	local flags = Ability.GetBehavior(ab)
	local b_ign = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_IGNORE_CHANNEL
	local b_dcc = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_DONT_CANCEL_CHANNEL
	if not (H.has_behavior(flags, b_ign) or H.has_behavior(flags, b_dcc)) then
		return false
	end
	if not H.has_behavior(flags, Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_UNIT_TARGET) then
		return true
	end
	if target == nil or target == me then
		return true
	end
	local me_pos = Entity.GetAbsOrigin(me)
	local t_pos = Entity.GetAbsOrigin(target)
	if not me_pos or not t_pos then return false end
	local max_r = (Ability.GetCastRange(ab) or 600) + H.get_cast_range_bonus(me)
	return H.dist2d(me_pos, t_pos) <= max_r
end

function H.antifail_ab_label(ab, nm)
	local raw = nm or (ab and Ability.GetName(ab)) or ""
	if raw == "" then return "Action" end
	local short = raw:gsub("^item_", ""):gsub("^tinker_", ""):gsub("_", " ")
	short = short:gsub("(%a)([%w']*)", function(a, b) return a:upper() .. b end)
	if #short > 18 then
		short = short:sub(1, 16) .. ".."
	end
	return short
end

function H.antifail_find_bind_ab(me, key)
	if not me or not key or key == Enum.ButtonCode.KEY_NONE then return nil end
	for i = 0, 15 do
		local ab = NPC.GetAbilityByIndex(me, i)
		if ab and Ability.GetLevel(ab) >= 1 and not Ability.IsPassive(ab) then
			local nm = Ability.GetName(ab) or ""
			if nm ~= "tinker_rearm" then
				local bind = Ability.GetKeybind(ab)
				if type(bind) == "string" and bind ~= "" then
					local kcode = Enum.ButtonCode["KEY_" .. bind:upper()]
					if kcode and kcode == key then return ab end
				end
			end
		end
	end
	local item_slots = { 0, 1, 2, 3, 4, 5, 15, 16, 17 }
	for si = 1, #item_slots do
		local it = NPC.GetItemByIndex(me, item_slots[si])
		if it then
			local bind = Ability.GetKeybind(it)
			if type(bind) == "string" and bind ~= "" then
				local kcode = Enum.ButtonCode["KEY_" .. bind:upper()]
				if kcode and kcode == key then return it end
			end
		end
	end
	return nil
end

function H.antifail_on_key(data)
	if not state.is_hero_active or not data or data.event ~= Enum.EKeyEvent.EKeyEvent_KEY_DOWN then return true end
	if Input.IsInputCaptured() or H.channel_mod_held() then return true end
	if not (ui.antifail_rearm and ui.antifail_rearm:Get()) or not (ui.antifail_queue and ui.antifail_queue:Get()) then return true end
	if state.farm_active then return true end
	local me = Heroes.GetLocal()
	if not me or not Entity.IsAlive(me) then return true end
	local now = GameRules.GetGameTime()
	if H.get_antifail_chan_kind(me, now) ~= "rearm" then return true end
	local ab = H.antifail_find_bind_ab(me, data.key)
	if not ab or Ability.IsReady(ab) then return true end

	local nm = Ability.GetName(ab) or ""
	local flags = Ability.GetBehavior(ab)
	local b_pass = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_PASSIVE
	local b_tog = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_TOGGLE
	if H.has_behavior(flags, b_pass) or H.has_behavior(flags, b_tog) then
		return true
	end
	local b_nt = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_NO_TARGET
	local b_pt = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_POINT
	local b_ut = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_UNIT_TARGET
	local b_opt = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_OPTIONAL_UNIT_TARGET
	local b_self = Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_CAN_SELF_CAST

	local is_ut = H.has_behavior(flags, b_ut) or H.has_behavior(flags, b_opt)
	local is_pt = H.has_behavior(flags, b_pt) or H.has_behavior(flags, Enum.AbilityBehavior.DOTA_ABILITY_BEHAVIOR_AOE)
	local is_nt = H.has_behavior(flags, b_nt)

	local ord, tgt, pos = nil, nil, nil
	local tap_prev = state.af_last_tap
	local dbl_self = tap_prev and tap_prev.ab == ab and (now - (tap_prev.at or 0)) <= 0.35
	state.af_last_tap = { ab = ab, at = now }

	if is_ut then
		local tteam = Ability.GetTargetTeam(ab)
		local my_team = Entity.GetTeamNum(me)
		local can_self = H.has_behavior(flags, b_self) or H.has_behavior(flags, b_opt)
			or tteam == Enum.TargetTeam.DOTA_UNIT_TARGET_TEAM_FRIENDLY
			or tteam == Enum.TargetTeam.DOTA_UNIT_TARGET_TEAM_BOTH
		if dbl_self and can_self then
			ord = Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET
			tgt = me
			pos = Entity.GetAbsOrigin(me)
		else
			local cp = Input.GetWorldCursorPos()
			if not cp then return true end
			local best_u, best_d = nil, 260
			if tteam == Enum.TargetTeam.DOTA_UNIT_TARGET_TEAM_FRIENDLY or tteam == Enum.TargetTeam.DOTA_UNIT_TARGET_TEAM_BOTH then
				local tt = (tteam == Enum.TargetTeam.DOTA_UNIT_TARGET_TEAM_BOTH) and Enum.TeamType.TEAM_BOTH or Enum.TeamType.TEAM_FRIEND
				local hs = Heroes.InRadius(cp, 260, my_team, tt) or {}
				for i = 1, #hs do
					local h = hs[i]
					if h and Entity.IsAlive(h) then
						local hp_u = Entity.GetAbsOrigin(h)
						local d = hp_u and H.dist2d(cp, hp_u) or 9999
						if d < best_d then
							best_d = d
							best_u = h
						end
					end
				end
			else
				local hs = Heroes.InRadius(cp, 260, my_team, Enum.TeamType.TEAM_ENEMY) or {}
				for i = 1, #hs do
					local h = hs[i]
					if h and Entity.IsAlive(h) and not NPC.HasState(h, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE) then
						local hp_u = Entity.GetAbsOrigin(h)
						local d = hp_u and H.dist2d(cp, hp_u) or 9999
						if d < best_d then
							best_d = d
							best_u = h
						end
					end
				end
				if not best_u then
					local us = NPCs.InRadius(cp, 260, my_team, Enum.TeamType.TEAM_ENEMY) or {}
					for i = 1, #us do
						local u = us[i]
						if u and Entity.IsAlive(u) and not NPC.HasState(u, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE) then
							local up = Entity.GetAbsOrigin(u)
							local d = up and H.dist2d(cp, up) or 9999
							if d < best_d then
								best_d = d
								best_u = u
							end
						end
					end
				end
			end
			if best_u then
				ord = Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET
				tgt = best_u
				pos = Entity.GetAbsOrigin(best_u)
			elseif H.has_behavior(flags, b_opt) then
				ord = Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET
				tgt = me
				pos = Entity.GetAbsOrigin(me)
			elseif is_pt then
				ord = Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_POSITION
				pos = cp
			else
				return true
			end
		end
	elseif is_nt then
		ord = Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_NO_TARGET
	elseif is_pt then
		local cp = Input.GetWorldCursorPos()
		if not cp then return true end
		ord = Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_POSITION
		pos = cp
	else
		return true
	end

	state.chan_queue = {
		order = ord,
		ab = ab,
		ab_name = nm,
		label = H.antifail_ab_label(ab, nm),
		target = tgt,
		pos = pos,
		at = now,
		expires_at = now + 4.0,
		chan_kind = "rearm",
		done_at = nil,
	}
	return true
end

function H.tick_channel_queue(me, now)
	local q = state.chan_queue
	if not q then return false end
	if now > (q.expires_at or 0) or not me or not Entity.IsAlive(me) or state.escape.active or state.farm_active or H.is_disabled_self(me) then
		state.chan_queue = nil
		return false
	end
	if H.get_antifail_chan_kind(me, now) ~= nil or NPC.IsChannellingAbility(me) or NPC.HasModifier(me, "modifier_teleporting") then
		q.done_at = nil
		return false
	end
	if q.ab then
		if not Entity.IsAbility(q.ab) then
			state.chan_queue = nil
			return false
		end
		if not H.can_cast(q.ab, me) or Ability.CanBeExecuted(q.ab) ~= -1 then
			q.done_at = q.done_at or now
			if (now - q.done_at) <= 0.18 then
				return true
			end
			state.chan_queue = nil
			return false
		end
	end
	if q.order == Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET
		or q.order == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_TARGET
		or q.order == Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_TARGET
	then
		if not q.target or not Entity.IsAlive(q.target) then
			state.chan_queue = nil
			return false
		end
		q.pos = Entity.GetAbsOrigin(q.target) or q.pos
	end
	H.issue_order(me, q.order, q.target, q.pos or Vector(0, 0, 0), q.ab, false, true, "tnk_q")
	state.chan_queue = nil
	return true
end

function H.draw_chan_queue_visual(me, now)
	local q = state.chan_queue
	if not q or not me or not Entity.IsAlive(me) then return end
	if now > (q.expires_at or 0) or state.escape.active then return end
	H.ensure_render()
	local theme = H.panel_theme()
	local ac = theme.primary
	local me_pos = Entity.GetAbsOrigin(me)
	local draw_pos = (q.target and Entity.IsAlive(q.target)) and Entity.GetAbsOrigin(q.target) or q.pos
	if me_pos and draw_pos then
		local s1, ok1 = Render.WorldToScreen(me_pos)
		local s2, ok2 = Render.WorldToScreen(draw_pos)
		if ok1 and ok2 then
			Render.Line(s1, s2, Color(ac.r, ac.g, ac.b, 145), 1.5)
		end
		H.world_circle(draw_pos, 46, Color(ac.r, ac.g, ac.b, 210), 1.8)
	end
	if me_pos then
		local hs, hok = Render.WorldToScreen(Vector(me_pos.x, me_pos.y, me_pos.z + 178))
		if hok then
			local txt = L("tnk_queue_next") .. ": " .. tostring(q.label or "Action")
			local ic = nil
			if q.ab_name and q.ab_name ~= "" then
				if q.ab_name:sub(1, 5) == "item_" then
					ic = H.img("panorama/images/items/" .. q.ab_name:sub(6) .. "_png.vtex_c")
				else
					ic = H.img("panorama/images/spellicons/" .. q.ab_name .. "_png.vtex_c")
				end
			end
			local tsz = H.text_size(R.font_b, 11, txt)
			local ic_w = ic and 18 or 0
			local pw = math.ceil(ic_w + tsz.x + 16)
			local ph = 22
			local bx = math.floor(hs.x - pw * 0.5)
			local by = math.floor(hs.y - ph)
			H.panel_fill(bx, by, pw, ph, H.panel_alpha(theme.main_background, 0.92), 6)
			Render.Rect(Vec2(bx, by), Vec2(bx + pw, by + ph), Color(ac.r, ac.g, ac.b, 215), 6, Enum.DrawFlags.RoundCornersAll, 1.2)
			local tx = bx + 8
			if ic then
				Render.Image(ic, Vec2(tx, by + 4), Vec2(14, 14), Color(255, 255, 255, 255), 3, Enum.DrawFlags.RoundCornersAll, Vec2(0, 0), Vec2(1, 1), 0)
				tx = tx + 18
			end
			Render.Text(R.font_b, 11, txt, Vec2(tx, by + 4), Color(238, 244, 252, 255))
		end
	end
end

function H.tick_march_spam(me, now)
	local ms = state.mspam
	local held = (ui.combat_enable and ui.combat_enable:Get() == true)
		and (ui.march_spam_key and ui.march_spam_key:Get() ~= Enum.ButtonCode.KEY_NONE and ui.march_spam_key:IsDown())
		and (not Input.IsInputCaptured())
		and me ~= nil and Entity.IsAlive(me)
	if not held then
		ms.active = false
		return false
	end
	ms.active = true
	if state.escape.active or H.is_disabled_self(me) then
		return false
	end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return false end
	local rearm = NPC.GetAbility(me, "tinker_rearm")
	local is_rearming = NPC.HasModifier(me, "modifier_tinker_rearm")
		or (rearm and (Ability.IsChannelling(rearm) or Ability.IsInAbilityPhase(rearm)))
	if is_rearming then
		if ui.mspam_glimmer and ui.mspam_glimmer:Get() then
			local glim = NPC.GetItem(me, "item_glimmer_cape", true)
			if glim and H.can_cast(glim, me) and not NPC.HasModifier(me, "modifier_item_glimmer_cape_fade") and not NPC.HasModifier(me, "modifier_invisible") then
				local near_en = Heroes.InRadius(me_pos, 1400, Entity.GetTeamNum(me), Enum.TeamType.TEAM_ENEMY) or {}
				if #near_en > 0 then
					H.cast_during_channel(me, glim, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, me, now)
				end
			end
		end
		if ui.mspam_bottle and ui.mspam_bottle:Get() and (now - (ms.last_sip_at or -999)) >= 0.35 then
			local hp = Entity.GetHealth(me) or 0
			local max_hp = math.max(1, Entity.GetMaxHealth(me) or 1)
			local mana = NPC.GetMana(me) or 0
			local max_mana = math.max(1, NPC.GetMaxMana(me) or 1)
			local bottle = NPC.GetItem(me, "item_bottle", true)
			if bottle and Ability.CanBeExecuted(bottle) == -1 and Item.GetCurrentCharges(bottle) > 0 and not NPC.HasModifier(me, "modifier_bottle_regeneration") and (hp < max_hp * 0.92 or mana < max_mana * 0.92) then
				if H.cast_during_channel(me, bottle, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET, me, now) then
					ms.last_sip_at = now
				end
			else
				local drg = NPC.GetItem(me, "item_mana_draught", true)
				if drg and Ability.CanBeExecuted(drg) == -1 and mana < max_mana * 0.88 then
					if H.cast_during_channel(me, drg, Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_NO_TARGET, nil, now) then
						ms.last_sip_at = now
					end
				end
			end
		end
		return true
	end
	if H.is_channeling(me, now) or now < (ms.next_order_at or 0) then
		return true
	end
	local rot = Entity.GetRotation(me)
	local fwd = rot and rot:GetForward() or Vector(1, 0, 0)
	local cp = Input.GetWorldCursorPos() or H.vec_ground(me_pos.x + fwd.x * 400, me_pos.y + fwd.y * 400, me_pos.z)

	if ui.mspam_blink and ui.mspam_blink:Get() then
		local blk = H.find_blink(me)
		if blk and H.can_cast(blk, me) and (now - (ms.last_blink_at or -999)) >= 0.45 then
			local cdist = H.dist2d(me_pos, cp)
			if cdist >= 320 then
				local b_max = (Ability.GetCastRange(blk) or 1200) - 30
				local b_lim = math.min(1150, math.max(900, b_max > 0 and b_max or 1150))
				local step = math.min(cdist, b_lim)
				local nx, ny = H.norm2d(cp.x - me_pos.x, cp.y - me_pos.y)
				local bpos = H.vec_ground(me_pos.x + nx * step, me_pos.y + ny * step, me_pos.z)
				local zones = H.combat_danger_zones(me, now)
				if bpos and H.is_traversable_clean(bpos) and not H.pos_in_danger_zone(bpos, zones, 80) then
					if H.cast_pos(me, blk, bpos, true, "tnk_mspam") then
						ms.last_blink_at = now
						ms.next_order_at = now + 0.08
						return true
					end
				end
			end
		end
	end

	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	if march and H.can_cast(march, me) then
		local nx, ny = H.norm2d(cp.x - me_pos.x, cp.y - me_pos.y)
		local mpos = H.vec_ground(me_pos.x + nx * 220, me_pos.y + ny * 220, me_pos.z)
		if mpos and H.cast_pos(me, march, mpos, true, "tnk_mspam") then
			ms.next_order_at = now + 0.14
			return true
		end
	elseif march and Ability.GetLevel(march) >= 1 and Ability.GetCooldown(march) > 0.25 then
		if rearm and H.can_cast(rearm, me) and H.start_rearm_cast(me, rearm, now, "tnk_mspam") then
			ms.next_order_at = now + 0.22
			return true
		end
	end
	return true
end

function H.tick_ks_hint()
	if not ui.ks_hint_lbl then return end
	if not (Menu and type(Menu.Opened) == "function" and Menu.Opened()) then
		return
	end
	local clk = os.clock()
	if (clk - (state.ks_hint_at or -999)) < 0.65 then return end
	state.ks_hint_at = clk
	local ks_w = state.ks_hint_w
	if not ks_w and type(Menu.Find) == "function" then
		ks_w = Menu.Find("General", "Main", "Kill Stealer", "Main", "Main Settings", "Enable")
		state.ks_hint_w = ks_w
	end
	local ks_on = false
	if ks_w and type(ks_w.Get) == "function" then
		ks_on = (ks_w:Get() == true)
	end
	ui.ks_hint_lbl:Visible(ks_on)
end

function H.start_farm_assist(me, hb, now)
	local as = state.assist
	if not as or not hb or not hb.pair then return end
	as.active = true
	as.pair = hb.pair
	as.stand_pos = hb.stand_pos or hb.pair.stand_pos
	as.use_safe_stand = (hb.use_safe == true)
	as.casts_done = 0
	as.casts_want = H.clamp(hb.m_req or 2, 2, 6)
	as.cast_idx = 0
	as.next_order_at = 0
	as.arrived_at = 0
	as.started_at = now
end

function H.tick_farm_assist(me, now)
	local as = state.assist
	if not as then return end
	local on = (ui.farm_assist and ui.farm_assist:Get() == true) and (not state.farm_active)
	if not on then
		as.active = false
		as.pair = nil
		as.best_hint = nil
		return
	end
	if state.escape.active or (state.combat and state.combat.active) or (state.mspam and state.mspam.active) or H.is_disabled_self(me) then
		as.active = false
		as.pair = nil
		return
	end
	if (ui.farm_assist_hint and ui.farm_assist_hint:Get() == true) and (not as.active) then
		if (now - (as.best_hint_at or -999)) >= 0.65 then
			as.best_hint_at = now
			local march_h = NPC.GetAbility(me, "tinker_march_of_the_machines")
			if march_h and Ability.GetLevel(march_h) >= 1 and (not H.in_fountain(me) or H.fountain_ready_to_leave(me, 3.0)) then
				as.best_hint = H.pick_best_target(me, now)
			else
				as.best_hint = nil
			end
		end
	elseif not (ui.farm_assist_hint and ui.farm_assist_hint:Get()) then
		as.best_hint = nil
	end

	if not as.active or not as.pair or not as.stand_pos then return end
	if not (ui.farm_assist_click and ui.farm_assist_click:Get()) then
		as.active = false
		as.pair = nil
		return
	end
	if (now - (as.started_at or now)) > 16.0 then
		as.active = false
		as.pair = nil
		return
	end
	if H.is_channeling(me, now) or now < (as.next_order_at or 0) then
		return
	end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return end
	local pr = as.pair
	local c1, c2 = pr.c1, pr.c2
	local d = H.dist2d(me_pos, as.stand_pos)
	if d > 115 then
		local blk = H.find_blink(me)
		if ui.blink_travel and ui.blink_travel:Get() and blk and H.can_cast(blk, me) and d >= 420 and d <= 1180 then
			if H.is_traversable_clean(as.stand_pos) and H.eval_risk_at(as.stand_pos, now) < 55 and H.cast_pos(me, blk, as.stand_pos, true, "tnk_ast") then
				as.next_order_at = now + 0.14
				return
			end
		end
		H.move_to_smart(me, as.stand_pos, now)
		as.next_order_at = now + 0.16
		return
	end

	if (as.arrived_at or 0) <= 0 then
		as.arrived_at = now
	end
	local lc1 = H.get_camp_live_creeps(c1)
	local lc2 = H.get_camp_live_creeps(c2)
	local all_lc = {}
	for i = 1, #lc1 do all_lc[#all_lc + 1] = lc1[i] end
	for i = 1, #lc2 do all_lc[#all_lc + 1] = lc2[i] end
	local vis1 = FogOfWar.IsPointVisible(c1.pos)
	local vis2 = FogOfWar.IsPointVisible(c2.pos)
	if #all_lc == 0 and vis1 and vis2 and (as.casts_done > 0 or (now - as.arrived_at) >= 0.45) then
		as.active = false
		as.pair = nil
		return
	end
	if #all_lc > 0 then
		local res = H.analyze_creeps_clear(me, all_lc, now, "pair")
		if as.casts_done >= 2 and res.marches_needed == 0 and (res.overkill_ratio or 0) >= 1.35 then
			as.active = false
			as.pair = nil
			return
		end
		if res.marches_needed > 0 then
			as.casts_want = H.clamp(as.casts_done + res.marches_needed, 2, 6)
		end
	elseif as.casts_done >= as.casts_want then
		as.active = false
		as.pair = nil
		return
	end

	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	local rearm = NPC.GetAbility(me, "tinker_rearm")
	if not march or Ability.GetLevel(march) < 1 then
		as.active = false
		as.pair = nil
		return
	end
	if H.can_cast(march, me) then
		local d_list = (as.use_safe_stand and pr.dirs_safe) or pr.dirs
		local n_d = math.max(1, #d_list)
		local idx = ((as.cast_idx or 0) % n_d) + 1
		local dvec = d_list[idx]
		local off = dvec.off or (as.use_safe_stand and pr.cast_off_safe) or pr.cast_off or K.MARCH_PAIR_CAST_OFFSET
		local cp = Vector(me_pos.x + dvec.x * off, me_pos.y + dvec.y * off, me_pos.z)
		if H.cast_pos(me, march, cp, true, "tnk_ast") then
			H.record_march(me, cp, now)
			as.casts_done = (as.casts_done or 0) + 1
			as.cast_idx = (as.cast_idx or 0) + 1
			as.next_order_at = now + 0.48
			if as.casts_done >= as.casts_want and #all_lc == 0 then
				as.active = false
				as.pair = nil
			end
			return
		end
	elseif as.casts_done < as.casts_want and rearm and Ability.GetLevel(rearm) >= 1 and H.can_cast(rearm, me) then
		local m_cost = Ability.GetManaCost(march) or 120
		local r_cost = Ability.GetManaCost(rearm) or 100
		if (NPC.GetMana(me) or 0) >= (m_cost + r_cost) then
			if H.start_rearm_cast(me, rearm, now, "tnk_ast") then
				as.next_order_at = now + 0.36
				return
			end
		else
			as.active = false
			as.pair = nil
			return
		end
	else
		as.active = false
		as.pair = nil
		return
	end
end

function H.draw_farm_assist(me, now)
	local as = state.assist
	if not as then return end
	as.hits = {}
	if state.farm_active or not (ui.farm_assist and ui.farm_assist:Get()) then return end
	if not me or not Entity.IsAlive(me) then return end
	local march = NPC.GetAbility(me, "tinker_march_of_the_machines")
	if not march or Ability.GetLevel(march) < 1 then return end
	local me_pos = Entity.GetAbsOrigin(me)
	if not me_pos then return end
	H.ensure_render()
	local scr = Render.ScreenSize()
	local theme = H.panel_theme()
	local ac = theme.primary
	local mx, my = Input.GetCursorPos()
	local f = state.farm
	local dt = H.dota_time(now)
	local sec = dt % 60
	local hero_lvl = (NPC.GetCurrentLevel and NPC.GetCurrentLevel(me)) or 1
	local hp_pct = (Entity.GetHealth(me) or 0) / math.max(1, Entity.GetMaxHealth(me) or 1) * 100
	local click_on = (ui.farm_assist_click and ui.farm_assist_click:Get() == true)
	local hint_on = (ui.farm_assist_hint and ui.farm_assist_hint:Get() == true)
	local bh = hint_on and as.best_hint or nil
	local me_s, me_ok = Render.WorldToScreen(me_pos)

	if as.active and as.stand_pos then
		local ts, tok = Render.WorldToScreen(as.stand_pos)
		if me_ok and tok then
			Render.Line(me_s, ts, Color(ac.r, ac.g, ac.b, 205), 2.0)
		end
		if as.pair and as.pair.dirs then
			local d_list = (as.use_safe_stand and as.pair.dirs_safe) or as.pair.dirs
			local dvec = d_list[((as.cast_idx or 0) % math.max(1, #d_list)) + 1]
			local off = dvec.off or (as.use_safe_stand and as.pair.cast_off_safe) or as.pair.cast_off or K.MARCH_PAIR_CAST_OFFSET
			local cp = Vector(as.stand_pos.x + dvec.x * off, as.stand_pos.y + dvec.y * off, as.stand_pos.z)
			H.draw_world_march_box(cp, dvec.x, dvec.y, Color(ac.r, ac.g, ac.b, 145))
		end
	elseif bh and bh.stand_pos then
		local bs, bok = Render.WorldToScreen(bh.stand_pos)
		local is_stack = (bh.kind == "stack")
		local hcol = is_stack and Color(245, 200, 75, 195) or Color(ac.r, ac.g, ac.b, 175)
		if me_ok and bok and H.dist2d(me_pos, bh.stand_pos) <= 4500 then
			Render.Line(me_s, bs, Color(hcol.r, hcol.g, hcol.b, 125), 1.6)
		end
		if bok and bs.x >= -140 and bs.x <= scr.x + 140 and bs.y >= -140 and bs.y <= scr.y + 140 then
			H.world_circle(bh.stand_pos, 82, hcol, 1.8)
			if not (click_on and bh.kind == "pair" and bh.pair) then
				local lbl = is_stack and string.format(L("tnk_assist_stack_fmt"), 51) or (L("tnk_assist_best") .. (bh.label and (" " .. bh.label) or ""))
				local tsz = H.text_size(R.font_b, 11, lbl)
				local bw = math.ceil(tsz.x + 16)
				local bh_px = 21
				local bx = math.floor(bs.x - bw * 0.5)
				local by = math.floor(bs.y - bh_px - 10)
				H.panel_fill(bx, by, bw, bh_px, H.panel_alpha(theme.main_background, 0.88), 6)
				Render.Rect(Vec2(bx, by), Vec2(bx + bw, by + bh_px), hcol, 6, Enum.DrawFlags.RoundCornersAll, 1.2)
				Render.Text(R.font_b, 11, lbl, Vec2(bx + 8, by + 4), Color(242, 246, 252, 255))
			end
		end
	end

	if not click_on then return end
	local pairs_list = f.pairs or {}
	for i = 1, #pairs_list do
		local pr = pairs_list[i]
		local c1, c2 = pr.c1, pr.c2
		if not f.camp_disabled[c1.id] and not f.camp_disabled[c2.id] then
			local cl1 = H.is_camp_cleared(c1, now)
			local cl2 = H.is_camp_cleared(c2, now)
			local is_act = (as.active and as.pair and as.pair.id == pr.id)
			local is_best = (bh and bh.pair and bh.pair.id == pr.id)
			if is_act or is_best or (not cl1) or (not cl2) or (dt >= 52 and sec >= 52.0) then
				local st1 = (c1.jcm and c1.jcm.stacks_cache and c1.jcm.stacks_cache.count) or (f.camp_seen[c1.id] and f.camp_seen[c1.id].stacks) or 1
				local st2 = (c2.jcm and c2.jcm.stacks_cache and c2.jcm.stacks_cache.count) or (f.camp_seen[c2.id] and f.camp_seen[c2.id].stacks) or 1
				local max_st = math.max(st1, st2)
				local is_tri = (c1.tier == 3 or c2.tier == 3)
				local use_safe = is_tri and pr.stand_pos_safe ~= nil and (hero_lvl < 16 or hp_pct < 75 or max_st >= 2)
				local sp = use_safe and pr.stand_pos_safe or pr.stand_pos
				local d_me = H.dist2d(me_pos, sp)
				if is_act or is_best or d_me <= 3600 then
					local sc_p, ok = Render.WorldToScreen(sp)
					if ok and sc_p.x >= -120 and sc_p.x <= scr.x + 120 and sc_p.y >= -120 and sc_p.y <= scr.y + 120 then
						local e1 = (not cl1) and H.estimate_fog_camp_clear(me, c1, now, true) or nil
						local e2 = (not cl2) and H.estimate_fog_camp_clear(me, c2, now, true) or nil
						local m_req = math.max(2, math.max(e1 and e1.marches_needed or 0, e2 and e2.marches_needed or 0))
						local txt
						if is_act then
							txt = string.format("x2 %d/%dW", as.casts_done or 0, as.casts_want or m_req)
						elseif max_st >= 2 then
							txt = string.format("x2 %dW [%dx]", m_req, max_st)
						else
							txt = string.format("x2 %dW", m_req)
						end
						local tsz = H.text_size(R.font_b, 11, txt)
						local bw = math.ceil(tsz.x + 16)
						local bh_px = 22
						local bx = math.floor(sc_p.x - bw * 0.5)
						local by = math.floor(sc_p.y - bh_px * 0.5)
						local hov = (mx >= bx and mx <= bx + bw and my >= by and my <= by + bh_px)
						local ring_a = (is_act or hov) and 215 or (is_best and 175 or 95)
						local bcol = (is_act or hov) and Color(ac.r, ac.g, ac.b, 235)
							or (is_best and Color(115, 224, 138, 220) or Color(175, 188, 206, 135))
						H.world_circle(sp, 68, Color(bcol.r, bcol.g, bcol.b, ring_a), (is_act or hov) and 1.9 or 1.3)
						if hov and not is_act and pr.dirs and pr.dirs[1] then
							local dl = (use_safe and pr.dirs_safe) or pr.dirs
							local dv = dl[1]
							local off = dv.off or (use_safe and pr.cast_off_safe) or pr.cast_off or K.MARCH_PAIR_CAST_OFFSET
							H.draw_world_march_box(Vector(sp.x + dv.x * off, sp.y + dv.y * off, sp.z), dv.x, dv.y, Color(ac.r, ac.g, ac.b, 120))
						end
						H.panel_fill(bx, by, bw, bh_px, H.panel_alpha(theme.main_background, (hov or is_act) and 0.94 or 0.84), 6)
						Render.Rect(Vec2(bx, by), Vec2(bx + bw, by + bh_px), bcol, 6, Enum.DrawFlags.RoundCornersAll, (is_act or hov or is_best) and 1.4 or 1.0)
						Render.Text(R.font_b, 11, txt, Vec2(bx + 8, by + 4), (is_act or hov) and Color(255, 255, 255, 255) or Color(224, 232, 244, 245))
						if is_best and not is_act then
							local tag = (bh.kind == "stack") and string.format(L("tnk_assist_stack_fmt"), 51) or L("tnk_assist_best")
							local tg_col = (bh.kind == "stack") and Color(245, 200, 75, 245) or Color(115, 224, 138, 245)
							local tgsz = H.text_size(R.font_b, 10, tag)
							local tw = math.ceil(tgsz.x + 12)
							local tx = math.floor(sc_p.x - tw * 0.5)
							local ty = by - 18
							H.panel_fill(tx, ty, tw, 16, H.panel_alpha(theme.main_background, 0.92), 5)
							Render.Rect(Vec2(tx, ty), Vec2(tx + tw, ty + 16), tg_col, 5, Enum.DrawFlags.RoundCornersAll, 1.0)
							Render.Text(R.font_b, 10, tag, Vec2(tx + 6, ty + 2), tg_col)
						end
						as.hits[#as.hits + 1] = {
							x = bx,
							y = by,
							w = bw,
							h = bh_px,
							pair = pr,
							stand_pos = sp,
							use_safe = use_safe,
							m_req = m_req,
						}
					end
				end
			end
		end
	end
end

function script.OnUpdate()
	local me = Heroes.GetLocal()
	H.sync_hero_binds(me)
	local farm_on = (ui.enable and ui.enable:Get() == true)
	local cmb_on = (ui.combat_enable and ui.combat_enable:Get() == true)
	local ddg_on = (ui.dodge_enable and ui.dodge_enable:Get() == true)
	local af_on = (ui.antifail_rearm and ui.antifail_rearm:Get() == true)
	if (not farm_on and not cmb_on and not ddg_on and not af_on) or not me or NPC.GetUnitName(me) ~= K.HERO_NAME then
		state.is_hero_active = false
		return
	end
	state.is_hero_active = true
	if GameRules.IsPaused() then
		return
	end
	local now = GameRules.GetGameTime()
	if state.last_game_time and (now + 5.0) < state.last_game_time then
		H.reset_match_state()
		state.is_hero_active = true
	end
	state.last_game_time = now
	if state.farm.camps_init then
		local cur_tm = Entity.GetTeamNum(me)
		if cur_tm and state.farm.my_team and cur_tm ~= state.farm.my_team then
			local f_sw = state.farm
			f_sw.my_team = cur_tm
			f_sw.fountain_pos = nil
			f_sw.enemy_fountain_pos = nil
			f_sw.towers_at = -999
			f_sw.towers_cache = {}
			f_sw.outposts_cache = {}
			f_sw.keen_bad_anchors = {}
			f_sw.keen_direct_ent = {}
			f_sw.cleared = {}
			f_sw.camp_dying_until = {}
			f_sw.retreating_home = false
			f_sw.fsm = "IDLE"
			state.threat.enemies = {}
			if state.dodge then state.dodge.enemy_abs = {} end
			H.set_farm_target(nil, now)
			H.load_side_camp_prefs(cur_tm)
		end
	end
	H.tick_channel_halt_restore(now)
	if not Entity.IsAlive(me) then
		if not state.farm.was_dead then
			local dp_me = Entity.GetAbsOrigin(me)
			if dp_me and not H.in_fountain(me) then
				H.add_danger_hotspot(dp_me, now, 24.0, 1850)
			end
		end
		state.farm.was_dead = true
		state.farm.retreating_home = false
		state.chan_queue = nil
		state.mspam.active = false
		if state.assist then
			state.assist.active = false
			state.assist.pair = nil
		end
		state.threat.danger_now = false
		state.threat.escape_until = 0
		state.escape.active = false
		state.escape.manual = false
		state.escape.status_text = ""
		state.escape.next_order_at = 0
		return
	end
	if state.farm.was_dead then
		local f = state.farm
		f.was_dead = false
		f.retreating_home = false
		H.set_farm_target(nil, now)
		f.fsm = "FOUNTAIN"
		f.status_text = L("tnk_pill_fountain")
		f.target_badge = ""
		f.tp_kite_since = 0
		f.camp_kite_cd = 0
		f.next_decide_at = 0
		f.next_order_at = 0
		f.cast_lock_until = 0
		f.manual_pause_until = 0
		f.keen_try = nil
		f.keen_direct_ent = {}
		f.hazard_zones = {}
		f._hz_idx = {}
		state.rearm_pending = nil
		state.combat.laser_pending = nil
		state.threat.danger_now = false
		state.threat.escape_until = 0
		state.escape.active = false
		state.escape.manual = false
		state.escape.status_text = ""
		state.escape.next_order_at = 0
		state.ext_cast_yield_until = 0
		state.ext_move_yield_until = 0
		if state.farm_active and NPC.HasState(me, Enum.ModifierState.MODIFIER_STATE_INVULNERABLE) then
			local rp = Entity.GetAbsOrigin(me)
			if rp then
				H.move_to(me, rp:Extend2D(Vector(0, 0, rp.z), 45), true, "tnk_farm")
			end
		end
	end

	local srv_tick = (GlobalVars and type(GlobalVars.GetServerTick) == "function") and GlobalVars.GetServerTick() or nil
	local new_sim_tick
	if srv_tick and srv_tick > 0 then
		new_sim_tick = (srv_tick ~= state.last_sim_tick) or (state.last_sim_now == nil) or (now < state.last_sim_now) or ((now - state.last_sim_now) >= 0.04)
	else
		new_sim_tick = (state.last_sim_now == nil) or (now ~= state.last_sim_now)
	end
	if new_sim_tick then
		state.last_sim_tick = srv_tick
		state.last_sim_now = now
	end

	local captured = Input.IsInputCaptured()
	if not captured then
		if farm_on then
			if ui.farm_key and ui.farm_key:Get() ~= Enum.ButtonCode.KEY_NONE then
				local bt = ui.farm_key:IsToggled()
				if bt ~= state.farm_active then
					state.farm_active = bt
					state.farm.retreating_home = false
					if state.farm_active then
						state.farm.manual_pause_until = 0
						state.farm.next_decide_at = 0
						state.farm.next_order_at = 0
						state.farm.target = nil
						if not state.farm.sess_init then
							H.reset_gpm_session(now)
						end
					end
				end
			end
			if ui.map_key and ui.map_key:IsPressed() and ui.hud_map then
				ui.hud_map:Set(not ui.hud_map:Get())
			end
		else
			state.farm_active = false
		end
		if state.farm_active and cmb_on and (not captured)
			and ui.farm_stop_on_fight and ui.farm_stop_on_fight:Get()
			and ui.combat_key and ui.combat_key:Get() ~= Enum.ButtonCode.KEY_NONE
			and ui.combat_key:IsDown()
		then
			H.disable_autofarm(now)
		end
		if ddg_on and ui.dodge_panel_key and ui.dodge_panel_key:IsPressed() and ui.dodge_panel_open then
			ui.dodge_panel_open:Set(not ui.dodge_panel_open:Get())
		end
		if cmb_on then
			local max_s = H.combat_max_visible_slots()
			if ui.combat_slot_next and ui.combat_slot_next:IsPressed() then
				local nxt = (state.combat.slot % max_s) + 1
				H.combat_set_slot(nxt, true, now)
			elseif ui.combat_slot_prev and ui.combat_slot_prev:IsPressed() then
				local prv = ((state.combat.slot - 2) % max_s) + 1
				H.combat_set_slot(prv, true, now)
			end
		end
	end

	if new_sim_tick then
		H.tick_background(me, now)
		if ddg_on then
			H.tick_turret_dodge(me, now)
		end
	end

	if farm_on then
		if H.tick_smart_escape(me, now) then
			state.farm.status_text = L("tnk_st_escape") .. " (" .. tostring(state.threat.escape_reason) .. ")"
			return
		end
		if H.tick_channel_queue(me, now) then
			return
		end
		H.tick_bottle(me, now)
		H.tick_neutrals(me, now)
	else
		state.farm_active = false
		state.escape.active = false
		state.escape.manual = false
		if H.tick_channel_queue(me, now) then
			return
		end
	end
	if cmb_on then
		if H.tick_march_spam(me, now) then
			return
		end
		if H.tick_combat(me, now) then
			return
		end
		if H.tick_auto_blind(me, now) then
			return
		end
	else
		state.mspam.active = false
		state.combat.active = false
		state.combat.target = nil
	end
	if farm_on then
		H.tick_autofarm(me, now)
		if not state.farm_active then
			H.tick_farm_assist(me, now)
		elseif state.assist then
			state.assist.active = false
			state.assist.pair = nil
		end
	else
		if state.farm.target ~= nil then
			H.set_farm_target(nil, now)
		end
		if state.assist then
			state.assist.active = false
			state.assist.pair = nil
		end
	end
end

function script.OnDraw()
	if not state.is_hero_active then
		return
	end
	local me = Heroes.GetLocal()
	if not me then return end
	R.panel_time = os.clock()
	R.hud_dt = H.clamp(GlobalVars.GetAbsFrameTime(), 0, 0.05)
	if ui.hide_under_menu and ui.hide_under_menu:Get() and Menu and type(Menu.Opened) == "function" and Menu.Opened() then
		state.hud.drag_target, state.hud.status_press = nil, nil
		R.inv_hits = {}
		state.hud.combat_btns = {}
		if state.assist then
			state.assist.hits = {}
			state.assist.press = nil
		end
		return
	end
	if R.builder_lmb and not Input.IsKeyDown(Enum.ButtonCode.KEY_MOUSE1, true) then H.finish_builder_drag() end
	local now = GameRules.GetGameTime()
	local h_s = state.hud
	local press_s = h_s.status_press
	if press_s and h_s.status_folded and not h_s.drag_target and H.can_drag_hud() and Input.IsKeyDown(Enum.ButtonCode.KEY_MOUSE1, true) then
		local mx_s, my_s = Input.GetCursorPos()
		if math.abs(mx_s - press_s.x) > 4 or math.abs(my_s - press_s.y) > 4 then
			h_s.status_press, h_s.drag_target = nil, "status"
			h_s.drag_ox, h_s.drag_oy = press_s.x - h_s.status_pos.x, press_s.y - h_s.status_pos.y
		end
	end
	if state.hud.drag_target then
		if Input.IsKeyDown(Enum.ButtonCode.KEY_MOUSE1, true) then
			local mx, my = Input.GetCursorPos()
			if state.hud.drag_target == "status" then
				state.hud.status_pos.x = mx - state.hud.drag_ox
				state.hud.status_pos.y = my - state.hud.drag_oy
			elseif state.hud.drag_target == "combat" then
				state.hud.combat_pos.x = mx - state.hud.drag_ox
				state.hud.combat_pos.y = my - state.hud.drag_oy
			elseif state.hud.drag_target == "map" then
				state.hud.map_pos.x = mx - state.hud.drag_ox
				state.hud.map_pos.y = my - state.hud.drag_oy
			elseif state.hud.drag_target == "gpm" then
				state.hud.gpm_pos.x = mx - state.hud.drag_ox
				state.hud.gpm_pos.y = my - state.hud.drag_oy
			elseif state.hud.drag_target == "dodge" then
				state.dodge.panel_pos.x = mx - state.hud.drag_ox
				state.dodge.panel_pos.y = my - state.hud.drag_oy
			elseif state.hud.drag_target == "builder" then
				state.hud.builder_pos.x = mx - state.hud.drag_ox
				state.hud.builder_pos.y = my - state.hud.drag_oy
			end
		else
			state.hud.drag_target = nil
			H.save_hud_pos()
		end
	end
	local scr = Render.ScreenSize()
	local farm_on = (ui.enable and ui.enable:Get() == true)
	if farm_on then
		H.draw_world_visuals(me, now)
		H.draw_farm_assist(me, now)
	elseif state.assist then
		state.assist.hits = {}
	end
	H.draw_combat_world(me, now)
	H.draw_chan_queue_visual(me, now)
	if farm_on then
		H.draw_status_hud()
		H.draw_gpm_card()
	else
		state.hud.status_rect = nil
		state.hud.status_btns = {}
		state.hud.gpm_rect = nil
		state.hud.gpm_btns = {}
	end
	H.draw_combat_bar(now)
	H.draw_combo_builder(now)
	H.draw_inventory_badges(me, scr, now)
	if farm_on then
		H.draw_farm_map(now)
	else
		state.hud.map_rect, state.hud.hover_camp, state.hud.hover_pair, state.hud.map_press = nil, nil, nil, nil
		state.hud.map_btns = {}
	end
	H.draw_dodge_panel(now)
	H.draw_toasts(scr, now)
end

function script.OnFrame()
	H.upd_draw_card()
end

function script.OnUpdateEx()
	H.sync_hero_binds((Heroes and Heroes.GetLocal) and Heroes.GetLocal() or nil)
	H.cfg_load_store()
	if not state.legacy_mig_done then
		H.migrate_legacy_tab_settings()
	end
	H.refresh_multiselect_tooltips()
	H.tick_ks_hint()
	H.upd_tick()
end

function script.OnKeyEvent(data)
	if data and data.event == Enum.EKeyEvent.EKeyEvent_KEY_DOWN and not Input.IsInputCaptured() then
		state.last_user_input_at = GameRules.GetGameTime()
	end
	if not H.upd_on_key(data) then
		return false
	end
	if not H.inv_badges_on_key(data) then
		return false
	end
	if not H.toasts_on_key(data) then
		return false
	end
	if not H.dodge_panel_on_key(data) then
		return false
	end
	if not H.combo_builder_on_key(data) then
		return false
	end
	if not H.combat_bar_on_key(data) then
		return false
	end
	if not H.hud_on_key(data) then
		return false
	end
	if not H.channel_items_on_key(data) then
		return false
	end
	if not H.antifail_on_key(data) then
		return false
	end
	return true
end

function script.OnPrepareUnitOrders(data)
	if not state.is_hero_active or not data then return true end
	H.dodge_on_order(data)
	local me = Heroes.GetLocal()
	if not me then return true end
	local now = GameRules.GetGameTime()
	local ident = tostring(data.identifier or "")
	if ident:sub(1, 4) == "tnk_" then
		return true
	end
	local me_ord = (data.npc == me)
	if not me_ord and not data.npc then
		if data.orderIssuer == Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_HERO_ONLY then
			me_ord = true
		elseif data.orderIssuer == Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_SELECTED_UNITS then
			local pl = data.player or Players.GetLocal()
			local sel = pl and Player.GetSelectedUnits(pl) or nil
			if sel then
				for i = 1, #sel do
					if sel[i] == me then
						me_ord = true
						break
					end
				end
			end
		elseif data.ability then
			local ab_nm = Ability.GetName(data.ability)
			if ab_nm and (NPC.GetAbility(me, ab_nm) == data.ability or NPC.GetItem(me, ab_nm, true) == data.ability) then
				me_ord = true
			end
		end
	end
	if not me_ord then
		return true
	end
	local is_cast_ord = (data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_NO_TARGET
		or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_POSITION
		or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET
		or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION
		or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TOGGLE)
	local is_move_ord = (data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_POSITION
		or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_TARGET
		or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_DIRECTION
		or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_MOVE
		or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_TARGET
		or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_STOP
		or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_HOLD_POSITION)
	local is_stop_ord = (data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_STOP
		or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_HOLD_POSITION)
	local syn_on = (ui.umbrella_synergy and ui.umbrella_synergy:Get() == true)
	local is_ext_script_ord = (ident ~= "") or (data.orderIssuer == Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_PASSED_UNIT_ONLY and data.showEffects ~= true)
	local is_manual_in = (not syn_on) or ((not is_ext_script_ord) and ((now - (state.last_user_input_at or -999)) <= 0.35 or data.orderIssuer == Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_SELECTED_UNITS or data.orderIssuer == Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_HERO_ONLY or (data.showEffects == true)))
	local is_manual_in_af = (not is_ext_script_ord) and ((now - (state.last_user_input_at or -999)) <= 0.35 or data.orderIssuer == Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_SELECTED_UNITS or data.orderIssuer == Enum.PlayerOrderIssuer.DOTA_ORDER_ISSUER_HERO_ONLY or (data.showEffects == true))

	if state.assist and state.assist.active and (not is_ext_script_ord) and (is_cast_ord or is_move_ord) then
		state.assist.active = false
		state.assist.pair = nil
	end

	local strict_lock_ord = (ui.farm_strict_lock and ui.farm_strict_lock:Get() == true)
	if state.farm_active and (not strict_lock_ord) and is_manual_in and is_cast_ord
		and ui.farm_stop_on_fight and ui.farm_stop_on_fight:Get()
	then
		local ab_sf = data.ability and Ability.GetName(data.ability) or ""
		local is_manual_tp = (ab_sf == "tinker_keen_teleport" or ab_sf == "item_tpscroll")
		local is_enemy_cast = (data.target ~= nil and data.target ~= me and Entity.IsHero(data.target) and not Entity.IsSameTeam(me, data.target) and Entity.IsAlive(data.target))
		if is_manual_tp or is_enemy_cast then
			H.disable_autofarm(now)
		end
	end

	local af_kind = H.get_antifail_chan_kind(me, now)
	if af_kind and (not data.queue) and not H.is_non_interrupting_order(data.order) then
		if is_cast_ord and data.ability and H.is_channel_safe_ability(me, data.ability, data.target) then
			return true
		end
		if is_stop_ord then
			if not is_manual_in_af then
				return false
			end
			local stop_mode = (ui.antifail_stop_mode and ui.antifail_stop_mode:Get()) or 0
			if stop_mode == 1 then
				state.af_stop_at = 0
				state.chan_queue = nil
				state.rearm_pending = nil
				if state.farm then
					state.farm.tp_auto_active = false
					state.farm.tp_dest_pos = nil
					state.farm.tp_dest_key = nil
				end
				return true
			elseif stop_mode == 0 and (now - (state.af_stop_at or 0)) <= 0.45 then
				state.af_stop_at = 0
				state.chan_queue = nil
				state.rearm_pending = nil
				if state.farm then
					state.farm.tp_auto_active = false
					state.farm.tp_dest_pos = nil
					state.farm.tp_dest_key = nil
				end
				return true
			end
			state.af_stop_at = now
			return false
		end
		if is_manual_in_af and ui.antifail_queue and ui.antifail_queue:Get() and not state.farm_active then
			local can_buf = (data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_NO_TARGET
				or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_POSITION
				or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_CAST_TARGET
				or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_VECTOR_TARGET_POSITION
				or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_POSITION
				or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_MOVE
				or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_TARGET
				or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_TARGET)
			if can_buf then
				local ab_nm = data.ability and (Ability.GetName(data.ability) or "") or ""
				if not (af_kind == "rearm" and ab_nm == "tinker_rearm") then
					local q_lbl = data.ability and H.antifail_ab_label(data.ability, ab_nm)
						or ((data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_MOVE or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_TARGET) and "Attack" or "Move")
					local q_pos = nil
					if data.position and (data.position.x ~= 0 or data.position.y ~= 0) then
						q_pos = data.position
					elseif data.target and Entity.IsAlive(data.target) then
						q_pos = Entity.GetAbsOrigin(data.target)
					end
					state.chan_queue = {
						order = data.order,
						ab = data.ability,
						ab_name = ab_nm,
						label = q_lbl,
						target = data.target,
						pos = q_pos,
						at = now,
						expires_at = now + 4.0,
						chan_kind = af_kind,
						done_at = nil,
					}
				end
			end
		end
		return false
	end

	if state.farm_active and (ui.farm_strict_lock and ui.farm_strict_lock:Get() == true)
		and not state.escape.active and not state.escape.manual
		and not (state.combat and state.combat.active)
		and not (state.mspam and state.mspam.active)
	then
		if H.is_non_interrupting_order(data.order) then
			return true
		end
		if data.ability then
			local btl = NPC.GetItem(me, "item_bottle", true)
			local mng = NPC.GetItem(me, "item_enchanted_mango", true)
			local drg = NPC.GetItem(me, "item_mana_draught", true)
			if data.ability == btl or data.ability == mng or data.ability == drg then
				return true
			end
		end
		return false
	end

	if (state.escape.active or state.escape.manual or (state.combat and state.combat.active)) and H.is_channeling(me, now) then
		if data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_POSITION
			or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_TARGET
			or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_MOVE
			or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_TARGET
		then
			return false
		end
	end
	if not is_manual_in then
		if is_cast_ord and data.order ~= Enum.UnitOrder.DOTA_UNIT_ORDER_HOLD_POSITION then
			local cp_ext = (data.ability and Ability.GetCastPoint(data.ability, true)) or 0.05
			state.ext_cast_yield_until = math.max(state.ext_cast_yield_until or 0, now + math.max(0.32, cp_ext + 0.22))
			state.ext_move_yield_until = math.max(state.ext_move_yield_until or 0, now + 0.30)
			if data.target and data.target ~= me and Entity.IsHero(data.target) and not Entity.IsSameTeam(me, data.target) then
				state.ext_disable_tgt = data.target
				state.ext_disable_until = math.max(state.ext_disable_until or 0, now + 0.65)
			elseif data.target == me then
				state.ext_save_until = math.max(state.ext_save_until or 0, now + 0.55)
			elseif data.ability then
				local anm = Ability.GetName(data.ability) or ""
				if anm == "item_black_king_bar" or anm == "item_ghost" or anm == "item_crellas_crozier" or anm == "item_blink" or anm == "item_arcane_blink" or anm == "item_swift_blink" or anm == "item_overwhelming_blink" or anm == "item_glimmer_cape" then
					state.ext_save_until = math.max(state.ext_save_until or 0, now + 0.55)
				end
			end
		elseif is_move_ord then
			state.ext_move_yield_until = math.max(state.ext_move_yield_until or 0, now + 0.35)
		end
		return true
	end
	if not state.farm_active or not (ui.pause_manual and ui.pause_manual:Get()) then return true end
	if data.ability then
		local btl = NPC.GetItem(me, "item_bottle", true)
		local mng = NPC.GetItem(me, "item_enchanted_mango", true)
		local drg = NPC.GetItem(me, "item_mana_draught", true)
		if data.ability == btl or data.ability == mng or data.ability == drg then
			return true
		end
	end
	if is_cast_ord or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_MOVE_TO_POSITION
		or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_MOVE
		or data.order == Enum.UnitOrder.DOTA_UNIT_ORDER_ATTACK_TARGET
	then
		local pause_s = ui.manual_pause_sec and ui.manual_pause_sec:Get() or 2.5
		state.farm.manual_pause_until = now + pause_s
	end
	return true
end

function script.OnProjectile(data)
	if not state.is_hero_active or not data then return end
	local me = Heroes.GetLocal()
	if me and data.isAttack and data.source == me then
		state.farm.stack_proj_launched = true
	end
	H.dodge_on_projectile(data)
end

function script.OnLinearProjectileCreate(data)
	if not state.is_hero_active or not data then return end
	H.dodge_on_linear_proj(data)
end

function script.OnEntityHurt(data)
	if not state.is_hero_active or not data then return end
	H.dodge_on_hurt(data)
end

function script.OnParticleCreate(data)
	if not state.is_hero_active or not data then return end
	local nm = data.name or ""
	local me = Heroes.GetLocal()
	local owner = data.entity or data.entityForModifiers
	if nm:find("teleport_end", 1, true) then
		if me and owner and Entity.IsSameTeam(me, owner) then
			return
		end
		state.threat._tp_idx = state.threat._tp_idx or {}
		state.threat._tp_idx[data.index] = { at = GameRules.GetGameTime(), owner = owner }
	elseif nm:find("radigull", 1, true) or (nm:find("egg", 1, true) and not nm:find("phoenix", 1, true) and not nm:find("teleport", 1, true)) then
		state.farm._hz_idx = state.farm._hz_idx or {}
		state.farm._hz_idx[data.index] = GameRules.GetGameTime()
	else
		local low = nm:lower()
		local rev_d, dmg_d = H.get_global_reveal_durations(low)
		if (rev_d > 0 or dmg_d > 0) and not (me and owner and Entity.IsSameTeam(me, owner)) then
			local t_gp = GameRules.GetGameTime()
			if rev_d > 0 then
				state.threat.global_reveal_until = math.max(state.threat.global_reveal_until or 0, t_gp + rev_d)
			end
			if dmg_d > 0 then
				state.threat.global_dmg_until = math.max(state.threat.global_dmg_until or 0, t_gp + dmg_d)
			end
		end
		local is_invis_pt = low:find("shadow_blade", 1, true)
			or low:find("silver_edge", 1, true)
			or low:find("invis_sword", 1, true)
			or low:find("vendetta", 1, true)
			or low:find("shukuchi", 1, true)
			or low:find("skeleton_walk", 1, true)
			or low:find("shadow_dance", 1, true)
			or low:find("moonlight_shadow", 1, true)
			or low:find("smoke_of_deceit", 1, true)
			or low:find("glimmer_cape", 1, true)
			or low:find("windwalk", 1, true)
			or low:find("riki_blink", 1, true)
		if is_invis_pt and not (me and owner and Entity.IsSameTeam(me, owner)) then
			state.threat._invis_pt_idx = state.threat._invis_pt_idx or {}
			state.threat._invis_pt_idx[data.index] = { at = GameRules.GetGameTime(), owner = owner }
		elseif me and owner and owner ~= me and Entity.IsHero(owner) and not Entity.IsSameTeam(me, owner) and Entity.IsAlive(owner) and Entity.IsDormant(owner) and not H.is_global_fx_name(low) then
			state.threat._fog_idx = state.threat._fog_idx or {}
			state.threat._fog_idx[data.index] = { hero = owner, at = GameRules.GetGameTime() }
		end
	end
end

function script.OnParticleUpdate(data)
	if not state.is_hero_active or not data then return end
	local hz_map = state.farm._hz_idx
	if hz_map and hz_map[data.index] then
		if data.controlPoint == 0 and data.position then
			hz_map[data.index] = nil
			local me = Heroes.GetLocal()
			local mp = me and Entity.GetAbsOrigin(me) or nil
			if mp and H.dist2d(mp, data.position) <= 850 then
				local now_h = GameRules.GetGameTime()
				state.farm.hazard_zones = state.farm.hazard_zones or {}
				local list_h = state.farm.hazard_zones
				list_h[#list_h + 1] = { pos = data.position, created = now_h, expires = now_h + 2.35 }
			end
		end
		return
	end
	local iv_map = state.threat._invis_pt_idx
	local iv_rec = iv_map and iv_map[data.index] or nil
	if iv_rec then
		if data.controlPoint == 0 and data.position then
			iv_map[data.index] = nil
			local me = Heroes.GetLocal()
			if me and not (iv_rec.owner and Entity.IsSameTeam(me, iv_rec.owner)) then
				local now_iv = GameRules.GetGameTime()
				local mp_iv = Entity.GetAbsOrigin(me)
				if mp_iv and H.dist2d(mp_iv, data.position) <= 2800 then
					H.record_invis_cast(data.position, now_iv, iv_rec.owner)
				end
				if iv_rec.owner and Entity.IsHero(iv_rec.owner) and Entity.IsAlive(iv_rec.owner) and Entity.IsDormant(iv_rec.owner) then
					H.record_fog_enemy_pos(me, iv_rec.owner, data.position, now_iv)
				end
			end
		end
		return
	end
	local fg_map = state.threat._fog_idx
	local frec = fg_map and fg_map[data.index] or nil
	if frec then
		if data.controlPoint == 0 and data.position then
			fg_map[data.index] = nil
			local me = Heroes.GetLocal()
			if me and frec.hero then
				H.record_fog_enemy_pos(me, frec.hero, data.position, GameRules.GetGameTime())
			end
		end
		return
	end
	local idx_map = state.threat._tp_idx
	local rec = idx_map and idx_map[data.index] or nil
	if not rec then return end
	if data.controlPoint == 0 and data.position then
		idx_map[data.index] = nil
		local me = Heroes.GetLocal()
		if not me then return end
		if (state.threat.total_alive or 0) == 0 then return end
		if rec.owner and Entity.IsSameTeam(me, rec.owner) then return end
		local now = GameRules.GetGameTime()
		local p = data.position
		local fpos = H.get_fountains(me)
		if fpos and H.dist2d(p, fpos) < 1200 then return end
		local towers = H.update_towers(me, now)
		for i = 1, #towers do
			if towers[i].is_ally and towers[i].pos and H.dist2d(p, towers[i].pos) < 750 then
				return
			end
		end
		local outposts = state.farm.outposts_cache or {}
		for i = 1, #outposts do
			if outposts[i].is_ally and outposts[i].pos and H.dist2d(p, outposts[i].pos) < 750 then
				return
			end
		end
		local my_team = Entity.GetTeamNum(me)
		local ally_tping = NPC.HasModifier(me, "modifier_teleporting") or ((now - (state.farm.tp_started_at or -999)) < 3.6)
		if not ally_tping then
			local all_h = Heroes.GetAll() or {}
			for i = 1, #all_h do
				local h = all_h[i]
				if h and Entity.IsAlive(h) and Entity.GetTeamNum(h) == my_team and NPC.HasModifier(h, "modifier_teleporting") then
					ally_tping = true
					break
				end
			end
		end
		if ally_tping then
			local en_tping = false
			local all_h = Heroes.GetAll() or {}
			for i = 1, #all_h do
				local h = all_h[i]
				if h and Entity.IsAlive(h) and Entity.GetTeamNum(h) ~= my_team and NPC.HasModifier(h, "modifier_teleporting") then
					en_tping = true
					break
				end
			end
			if not en_tping then
				local al_cr = NPCs.InRadius(p, 650, my_team, Enum.TeamType.TEAM_FRIEND, false, true) or {}
				local mp_p = Entity.GetAbsOrigin(me)
				if #al_cr > 0 or (mp_p and H.dist2d(mp_p, p) < 400) then
					return
				end
			end
		end
		local mp_tp = Entity.GetAbsOrigin(me)
		if mp_tp and H.dist2d(mp_tp, p) < 2200 then
			local list = state.threat.tp_alerts
			list[#list + 1] = { pos = p, until_t = now + 4.0 }
			H.push_toast("tp", L("tnk_toast_tp"), "", p, nil, "panorama/images/items/tpscroll_png.vtex_c", 4.0, now)
		end
	end
end

function script.OnParticleUpdateEntity(data)
	if not state.is_hero_active or not data or not data.entity or not data.position then return end
	local me = Heroes.GetLocal()
	if not me then return end
	local ent = data.entity
	if ent ~= me and Entity.IsHero(ent) and not Entity.IsSameTeam(me, ent) and Entity.IsAlive(ent) and Entity.IsDormant(ent) then
		H.record_fog_enemy_pos(me, ent, data.position, GameRules.GetGameTime())
	end
end

function script.OnStartSound(data)
	if not state.is_hero_active or not data then return end
	local me = Heroes.GetLocal()
	if not me then return end
	local now = GameRules.GetGameTime()
	local src = data.source
	local h = nil
	if src then
		if Entity.IsHero(src) then
			h = src
		elseif Entity.GetOwner then
			local own = Entity.GetOwner(src)
			if own and Entity.IsHero(own) then
				h = own
			end
		end
	end
	local is_ally_src = (src == me) or (h == me) or (src and Entity.IsSameTeam(me, src)) or (h and Entity.IsSameTeam(me, h))
	local snm_all = (data.name or ""):lower()
	if not is_ally_src then
		local rev_s, dmg_s = H.get_global_reveal_durations(snm_all)
		if rev_s > 0 then
			state.threat.global_reveal_until = math.max(state.threat.global_reveal_until or 0, now + rev_s)
		end
		if dmg_s > 0 then
			state.threat.global_dmg_until = math.max(state.threat.global_dmg_until or 0, now + dmg_s)
		end
		if snm_all ~= "" and (
			snm_all:find("invis_sword", 1, true)
			or snm_all:find("silver_edge", 1, true)
			or snm_all:find("shadow_blade", 1, true)
			or snm_all:find("shadow_walk", 1, true)
			or snm_all:find("vendetta", 1, true)
			or snm_all:find("shukuchi", 1, true)
			or snm_all:find("skeleton_walk", 1, true)
			or snm_all:find("moonlight_shadow", 1, true)
			or snm_all:find("shadow_dance", 1, true)
			or snm_all:find("smoke_of_deceit", 1, true)
			or snm_all:find("glimmer_cape", 1, true)
			or snm_all:find("riki_smoke", 1, true)
			or snm_all:find("riki_tricks", 1, true)
			or snm_all:find("slark_dark_pact", 1, true)
			or snm_all:find("slark_pounce", 1, true)
		) then
			local mp = Entity.GetAbsOrigin(me)
			local near_snd = (not data.position) or (not mp) or H.dist2d(mp, data.position) <= 2800
			if near_snd then
				if data.position then
					H.record_invis_cast(data.position, now, h)
				else
					state.threat.invis_alert_until = now + 14.0
				end
			end
		end
	end
	if data.position and h and h ~= me and not Entity.IsSameTeam(me, h) and Entity.IsAlive(h) and Entity.IsDormant(h) and not H.is_global_fx_name(snm_all) then
		H.record_fog_enemy_pos(me, h, data.position, now)
	end
end

function script.OnGameEnd()
	H.reset_match_state()
end

function script.OnScriptsLoaded()
	H.upd_dedup_on_load()
	H.migrate_legacy_tab_settings()
	H.refresh_multiselect_tooltips()
	H.upd_refresh_ui()
	H.sync_hero_binds((Heroes and Heroes.GetLocal) and Heroes.GetLocal() or nil)
end

return script
