require("data.internal.logging")
require("data.common")
require("data.types")
require("data.constants")

DU_DEBUG = false
DU_DEBUG_FILE = false


-----
-- Checks
-----

---@generic T: table
---@param tbl? T
---@return T|table<T>
function ensure_table(tbl) return type(tbl) == "table" and tbl[1] and tbl or {tbl} end

---@param string string
---@param substrings string[]
---@return boolean
function contains_any_substring(string, substrings)
  for _, substring in ipairs(substrings) do
    if string.find(string, substring, 1, true) then return true end
  end
  return false
end

---@generic T: any
---@param value T
---@param list T[]
---@return boolean
function is_in_list(value, list, debug)
  for _, list_value in ipairs(list) do
    if value == list_value then
      if debug then debug_log(value .. " is in list") end
      return true
    end
  end
  return false
end


-----
-- Debugging
-----

---@param str? LocalisedString
function debug_log(str)
  if not DU_DEBUG then return end
  util_internals.update_mod_name()
  if not DU_DEBUG_FILE then
    log {"", {"", tostring(util_internals.current_mod_name) .. ": "}, str}
    return
  end
  helpers.write_file(util_internals.prefix .. util_internals.current_mod_name .. ".txt",
    {"", {"", {"", tostring(util_internals.current_mod_name) .. ": "}, str}, "\n"}, true)
end

---@param string LocalisedString
function debug_print(string, sound)
  if not game or not DU_DEBUG then return end
  debug_log(string)
  game.print(string, {sound = sound and defines.print_sound.use_player_settings or defines.print_sound.never})
end

---@param tbl? table
---@param indent? number
function log_table(tbl, indent)
  if not tbl or not ensure_table(tbl) then -- todo
    debug_log("Not a table")
    return
  end
  if not indent then indent = 0 end
  for k, v in pairs(tbl) do
    formatting = string.rep("  ", indent) .. k .. ": "
    if type(v) == "table" then
      debug_log(formatting)
      log_table(v, indent + 1)
    else
      debug_log(formatting .. tostring(v))
    end
  end
end


-----
-- Settings
-----

---@generic T: ModSettingValue
---@param name string
---@param default T
---@param options? T[]
---@return T
function setup_setting(name, default, options)
  local setting = settings.startup[name]
  if not setting then
    debug_log("Setting: " .. name .. " not found; using default: " .. tostring(default))
    return default
  end
  if options and not (table.concat(options, ","):find(tostring(setting.value)) ~= nil) then
    debug_log("Setting: " .. name .. " not found in options; using default: " .. tostring(default))
    return default
  end
  debug_log("Setting " .. name .. " to " .. tostring(setting.value))
  return setting.value
end

---@generic T: ModSettingValue
---@param name string
---@param default T
---@param options? T[]
---@return T
function map_setting(name, default, options)
  if not settings or not settings.global then error("Calling runtime map setting without settings.global instance!") end
  local setting = settings.global[name]
  if not setting then
    debug_log("Setting: " .. name .. " not found; using default: " .. tostring(default))
    return default
  end
  if options and not (table.concat(options, ","):find(tostring(setting.value)) ~= nil) then
    debug_log("Setting: " .. name .. " not found in options; using default: " .. tostring(default))
    return default
  end
  debug_log("Setting " .. name .. " to " .. tostring(setting.value))
  return setting.value
end

---Uses a switch to get a setting out of a list of the original cases and matching results
---@generic T: ModSettingValue, R
---@param name string
---@param default T
---@param setting_cases T[]
---@param results R[]
---@return R
function translate_setting_options(name, default, setting_cases, results)
  return switch(setup_setting(name, default, setting_cases), setting_cases, results)
end

---@generic T: ModSettingValue
---@param name string
---@param default T
---@param player PlayerIdentification
---@return T
function player_setting(name, default, player)
  if not game then error("Calling runtime player setting without game instance!") end
  local setting = settings.get_player_settings(player)[name]
  if setting then
    return setting.value
  else
    debug_log("Setting: " .. name .. " not found; using default: " .. tostring(default))
    return default
  end
end


-----
-- Utils
-----

-- Table

-- todo smart traversal that first checks for tbl[key] then checks for tbl[1] and checks ipairs for [i][key]

---@generic K, V
---@param tbl table<K, table<uint, V>>
---@param key K
---@param value V
function insert(tbl, key, value)
  local err = "Failed to insert! " .. tostring(key) .. " to " .. tostring(value)
  if not tbl or not key then
    if DU_DEBUG then
      error(err)
    else
      debug_log(err); return
    end
  end
  if not tbl[key] then tbl[key] = {} end
  table.insert(tbl[key], value)
end

---@param key string
---@param print_prefix? string
---@return table
local function get_key_path(key, print_prefix)
  local key_path = {}
  if type(key) == "string" then for k in key:gmatch("([^.]+)") do table.insert(key_path, k) end end
  if #key_path == 0 then
    debug_log("Nonstring key found! UNTESTED " .. "Look into " .. tostring(print_prefix) .. " at " .. tostring(key))
    key_path = {key}
  end
  return key_path
end

---@param tbl table<string, any>
---@param path table<uint, string|number>
---@param print? boolean -- whether to print error
---@return any, boolean -- success
local function get_nested(tbl, path, print)
  if type(tbl) ~= "table" then return tbl, false end
  local current = tbl
  for i = 1, #path do
    current = current[path[i]] or current[tonumber(path[i])]
    if not current then
      if i < #path then
        if print then debug_log(string.format("Pathing failed! '%s' is invalid in '%s'", path[i], table.concat(path, "."))) end
        return nil, false
      end
      return nil, true
    end
  end
  return current, true
end

local function set_nested(tbl, path, value)
  local current = tbl
  for i = 1, #path - 1 do
    current = current[path[i]] or current[tonumber(path[i])]
    if not current then error(string.format("Path failed! '%s' is invalid in '%s'", path[i], table.concat(path, "."))) end
  end
  current[path[#path]] = value
end

---@alias PathString string -- string containing a period

---@generic K:number|string|PathString
---@param tbl {name?:string, [K]:number, any:any} -- PathString invalidates
---@param key K -- "dot.notation" for deeper path
---@param mult number
---@param fn? fun(v: number, m: number, t?:table): number
---@param print_prefix? string
---@param silent? boolean
---@param max? number
function adjust_attr(tbl, key, mult, fn, print_prefix, silent, max)
  if not tbl then
    debug_log("Error: Not adjusting attribute for " .. tostring(print_prefix) .. ". Table not found in adjust_attr!")
    return
  end
  print_prefix = print_prefix or tbl.name or " "
  if mult == 1 and not fn then return end
  fn = fn or function(v, m) return v * m end
  local key_path = get_key_path(key, print_prefix)
  local init = get_nested(tbl, key_path)
  if type(init) ~= "number" then
    debug_log("Error: Not adjusting attribute for " .. tostring(print_prefix) .. ". Cannot mult if not a number!")
    return
  end
  local new = max and math.min(fn(init, mult, tbl), max) or fn(init, mult, tbl)
  if new == init then return end

  -- if #key_path > 0 then set_nested(tbl, key_path, new) else tbl[key] = new end
  set_nested(tbl, key_path, new)
  if not print_prefix or silent then return end
  local changed = init < new and " increased" or " decreased"
  debug_log(print_prefix .. " " .. key .. changed .. " from " .. init .. " to " .. new)
end

---@generic K:any|PathString, V:any
---@param tbl {name?:string,[K]?:V} -- PathString invalidates -- table<{name?:string,[K]?:V}>
---@param key K -- "dot.notation" for deeper path, path must exist up until last entry
---@param val V -- care using table reference
---@param print_prefix? string
---@param silent_table? {silent?:true, unchanged?:true}
---@param no_insert? boolean
function set_attr(tbl, key, val, print_prefix, silent_table, no_insert)
  if not tbl then
    debug_log("Error: Not setting attribute for " .. tostring(print_prefix) .. ". Table not found in set_attr!")
    return
  end
  print_prefix = print_prefix or tbl.name or " "
  local key_path = get_key_path(key, print_prefix)
  local init, success = get_nested(tbl, key_path)
  if not success then
    debug_log("Error: Not setting attribute for " .. tostring(print_prefix or tbl.name) .. ". Couldn't get_nested!")
    return
  end
  if no_insert and init == nil then
    if not print_prefix or (silent_table and silent_table.silent) then return end
    debug_log(print_prefix .. " not inserting " .. tostring(val) .. " to " .. tostring(key))
    return
  end

  local changed = " set to "
  if init == val then
    if silent_table and (silent_table.silent or silent_table.unchanged) then return end
    changed = " unchanged from "
  end

  set_nested(tbl, key_path, val)

  if not print_prefix or (silent_table and silent_table.silent) then return end
  if init == val or not init then
    debug_log(print_prefix .. " " .. tostring(key) .. changed .. tostring(val))
    return
  end
  changed = type(val) ~= "number" and " changed" or init < val and " increased" or " decreased"
  debug_log(print_prefix .. " " .. tostring(key) .. changed .. " from " .. tostring(init) .. " to " .. tostring(val))
end

-- todo don't have the logging stuff in stuff that should be clean
---@generic T:table
---@param tbl T -- table<K, any>
---@param key_val T -- table<K, any> -- Partial
---@param print_prefix? string
---@param silent_table? {silent?:true, unchanged?:true, prefix?:true}
---@param no_insert? boolean
function set_attribs(tbl, key_val, print_prefix, silent_table, no_insert)
  if not tbl then
    debug_log("Error: Not setting attributes for " .. tostring(print_prefix) .. ". Table not found in set_attribs!")
    return
  end
  silent_table = silent_table or {}
  if not silent_table.silent and not silent_table.prefix and table_size(key_val) > 1 then
    debug_log("Updating " .. tostring(print_prefix or tbl.name) .. ":")
    print_prefix = " "
  end
  if silent_table.prefix then print_prefix = "  " .. tostring(tbl.name) end
  for k, v in pairs(key_val) do set_attr(tbl, k, v, print_prefix, silent_table, no_insert) end
end

---@generic T:table
---@param tbl T
---@param key_mult T -- table<K, any> -- Partial
---@param fn? fun(v: number, m: number, t?:table): number
---@param print_prefix? string
---@param silent_table? {silent?:true, unchanged?:true, prefix?:true}?
function adjust_attribs(tbl, key_mult, fn, print_prefix, silent_table)
  if not tbl then
    debug_log("Error: Not adjusting attributes for " .. tostring(print_prefix) .. ". Table not found in adjust_attribs!")
    return
  end
  silent_table = silent_table or {}
  if not silent_table.silent and not silent_table.prefix and table_size(key_mult) > 1 then
    -- debug_log(tostring(print_prefix or tbl.name) .. ":")
    debug_log("Adjusting " .. tostring(print_prefix or tbl.name) .. ":")
    print_prefix = " "
  end
  if silent_table.prefix then print_prefix = "  " .. tostring(tbl.name) end
  -- if silent_table.prefix then print_prefix = " " end -- don't love how this works for ingredients vs normal indent
  for key, mult in pairs(key_mult) do adjust_attr(tbl, key, mult, fn, print_prefix, silent_table.silent) end
end

-- I accidentally recreated the example.
-- Calling table_size directly is twice as fast.
---@param tbl? table
---@return uint
function table_length(tbl)
  if type(tbl) ~= "table" then return 0 end
  return table_size(tbl)
end

-- pop
---@generic T: any
---@param list T[]
---@return T?
function get_next(list)
  return #list == 0 and nil or table.remove(list, 1)
end

-- Remove elements from a table and return it
---@generic T
---@param tbl table<uint, T>
---@param filter fun(param): boolean
---@param debug? boolean
---@return table<uint, T>
function filter_table(tbl, filter, debug)
  local i = 1
  while i <= #tbl do
    if filter(tbl[i]) then
      if debug then debug_log("tbl[" .. i .. "] " .. tostring(tbl[i]["name"]) .. " removed") end
      tbl[i] = tbl[#tbl]
      tbl[#tbl] = nil
    else
      if debug then debug_log("tbl[" .. i .. "] " .. tostring(tbl[i]["name"])) end
      i = i + 1
    end
  end
  return tbl
end

---@generic V, K
---@param tbl table<K, V>
---@param value V
---@return K?
function get_key(tbl, value)
  for k, v in pairs(tbl) do if v == value then return k end end
  return nil
end

---@param tbl table<uint, table<string>>
---@param key string
---@return boolean
function has_key(tbl, key)
  if not tbl then return false end
  for _, inner_tbl in ipairs(tbl) do if inner_tbl[key] ~= nil then return true end end
  return false
end

---@generic T
---@param tbl table<uint, T>
---@param value T
---@return boolean
function has_value(tbl, value)
  for _, v in ipairs(tbl) do if v == value then return true end end
  return false
end

---@generic T
---@param tbl table<uint, table<string, T>>
---@param key string
---@param value T
---@return boolean
function has_key_value(tbl, key, value)
  if not tbl then return false end
  for _, inner_tbl in ipairs(tbl) do if inner_tbl[key] == value then return true end end
  return false
end

---@generic CK, CV, NK, NV, T:InnerTable
---@param tbl table<uint, T<CK, CV, NK, NV>>
---@param check_k_vals T<CK, CV> -- all key value pairs must be present
---@param mod_k_vals T<NK, NV> -- pairs to adjust
---@param fn? fun(res_value: number, mult: number, tbl?:table): number
---@param print_prefix? string
---@param silent_table? {silent?:true, unchanged?:true, prefix?:true}?
---@param multiple? boolean
function find_adjust_values(tbl, check_k_vals, mod_k_vals, fn, print_prefix, silent_table, multiple)
  if not tbl then
    debug_log("Error: Not adjusting values for " .. tostring(print_prefix) .. ". Table not found in find_adjust_values!")
    return
  end
  if not check_k_vals then check_k_vals = {} end
  for i, inner_tbl in ipairs(tbl) do
    if type(inner_tbl) ~= "table" then goto continue end
    for check_key, check_value in pairs(check_k_vals) do
      local key_path = get_key_path(check_key, print_prefix)
      if get_nested(inner_tbl, key_path) ~= check_value then goto continue end
    end
    adjust_attribs(inner_tbl, mod_k_vals, fn, print_prefix, silent_table)
    if not multiple then return end
    ::continue::
  end
end

-- Find and set key value pairs into an unknown array index where all check_table key value pairs match
-- If insert is true then the new key value pairs will be added alongside the check pair if the check pair does not exist.
---@generic CK, CV, NK, NV, T:InnerTable
---@param tbl table<uint, T<CK, CV, NK, NV>>
---@param check_k_vals T<CK, CV> -- all key value pairs must be present
---@param new_k_vals T<NK, NV>
---@param print_prefix? string
---@param no_insert? boolean
---@param silent_table? {silent?:true, unchanged?:true, prefix?:true}?
---@returns T<CK, CV, NK, NV> -- new key_values+check
function find_set_values(tbl, check_k_vals, new_k_vals, print_prefix, no_insert, silent_table)
  if not tbl then
    debug_log("Error: Not setting values for " .. tostring(print_prefix) .. ". Table not found in find_set_values!")
    return
  end
  if not check_k_vals then check_k_vals = {} end
  for i, inner_tbl in ipairs(tbl) do
    if type(inner_tbl) ~= "table" then goto continue end
    for check_key, check_value in pairs(check_k_vals) do
      local key_path = get_key_path(check_key, print_prefix)
      if get_nested(inner_tbl, key_path) ~= check_value then goto continue end
    end
    set_attribs(inner_tbl, new_k_vals, print_prefix, silent_table) -- silent_prefix = false
    if true then return inner_tbl end
    ::continue::
  end
  silent_table = silent_table or {}
  if no_insert then return end
  if not silent_table.silent then debug_log("Inserting " .. tostring(print_prefix) .. ":") end
  table.insert(tbl, {})                                               -- unnecessary?
  set_attribs(tbl[#tbl], check_k_vals, print_prefix, {silent = true}) -- Silently set all the required check pairs
  set_attribs(tbl[#tbl], new_k_vals, print_prefix, {silent = true})   -- Silently set all the target value pairs
  if not silent_table.silent then log_table(tbl[#tbl], 1) end         -- print whole thing
  return tbl[#tbl]
end

-- todo keypath
-- needs desc
---@generic CK:string, CV:string, NK, NV, T:InnerTable
---@param key string
---@param tbl table<string, T<CK, CV, NK, NV>[]> -- tbl table<string, data.PrototypeBase<uint, T<CK, CV, NK, NV>>>
---@param check_string CK
---@param prop_table PropTable<CV, T<NK, NV>> -- table<CV, T<NK, NV>> -- Using PropTable type doesn't help much
---@param print_prefix? string -- optional?
---@param no_insert? boolean
---@param silent_table? {silent?:true, unchanged?:true, prefix?:true}?
function update_properties(key, tbl, check_string, prop_table, print_prefix, no_insert, silent_table)
  if not silent_table or silent_table and silent_table.silent then
    debug_log("Updating " .. tostring(tbl.name or "noname") .. " " .. tostring(print_prefix or key) .. ":")
  end
  if not tbl[key] then
    if not silent_table or not silent_table.silent then debug_log("New " .. print_prefix or key .. " table") end
    tbl[key] = {}
  end
  for check_value, key_values in pairs(prop_table) do
    find_set_values(tbl[key], {[check_string] = check_value}, key_values,
      tostring(check_value) .. " " .. tostring(print_prefix), no_insert, silent_table)
  end
  if silent_table and silent_table.silent then return end
end


-- String

---@param text string
---@param size uint
---@return string
function add_newlines(text, size)
  local result, current_line = "", ""
  for word in string.gmatch(text, "%S+") do
    if #current_line + #word + 1 <= size then
      current_line = current_line == "" and word or current_line .. " " .. word
    else
      result = result .. current_line .. "\n"
      current_line = word
      debug_log(result)
    end
  end
  return result .. current_line -- No newline after last line
end

---@param ticks MapTick
---@return string
function ticks_to_time(ticks)
  if ticks == 0 then return "0 ticks" end
  local parts = {}
  local units = {{"year", 1892160000}, {"day", 5184000}, {"hour", 216000}, {"minute", 3600}, {"second", 60}, {"tick", 1}}
  for _, u in ipairs(units) do
    if ticks >= u[2] then
      local v = math.floor(ticks / u[2])
      local unit_name = (v > 1) and u[1] .. "s" or u[1]
      table.insert(parts, v .. " " .. unit_name)
      ticks = ticks % u[2]
    end
  end
  local last = table.remove(parts)
  return #parts > 0 and table.concat(parts, ", ") .. " and " .. last or last
end

--- @param path string
--- @return string
function strip_path(path)
  return path:match("([^\\/]+)$")
end

--- @param input string|number
--- @param decimal_count integer
--- @return string
function set_precision(input, decimal_count)
  return string.format("%." .. decimal_count .. "f", tonumber(input))
end

---@param name string
---@param mod_prefix string
---@param old string
---@param new string
---@return string
function modded_rename(name, mod_prefix, old, new)
  return mod_prefix .. name:gsub(old, new)
end


-- Math

---@param x number
---@param min number
---@param max number
---@return number
function clamp(x, min, max) return math.max(min, math.min(max, x)) end

---@param x number
---@param rounding number
---@return number
function round_down(x, rounding) return math.floor(x * rounding) / rounding end

---@param x number
---@param rounding number
---@return number
function round_up(x, rounding) return math.ceil(x * rounding) / rounding end

---@param x number
---@param rounding number
---@return number
function round(x, rounding)
  local step = x * rounding
  local min = math.floor(step)
  local max = math.ceil(step)
  if math.abs(step - min) < math.abs(step - max) then return min / rounding end
  return max / rounding
end

---@param x number
---@return -1|1
function sign(x) return x == 0 and 1 or x / math.abs(x) end

---@param a number
---@param b number
---@return number
function positive_mod(a, b) return (a % b + b) % b end

---@param a number
---@param b number
---@return number
function orient_diff(a, b) return ((a - b + 0.5) % 1) - 0.5 end

---@param vec MapPosition.0
---@param mult number
---@return MapPosition.0
function vec_mult(vec, mult)
  return {x = vec.x * mult, y = vec.y * mult}
end

---@param vec1 MapPosition.0
---@param vec2 MapPosition.0
---@return MapPosition.0
function vec_sub(vec1, vec2)
  return {x = vec1.x - vec2.x, y = vec1.y - vec2.y}
end


-----
-- Algo
-----

---@generic V, R
---@param val V
---@param cases V[]
---@param results R[]
---@param default R?
---@return R
function switch(val, cases, results, default)
  for i, case in ipairs(cases) do if val == case then return results[i] end end
  return default
end

---@generic T
---@param tbl table<uint, T>
---@param size uint
---@param skip? function
---@param tick? MapTick
---@return table<uint, T>
function reservoirFromTable(tbl, size, skip, tick, debug)
  local keys, n = {}, 0
  for key, val in pairs(tbl) do
    if skip and skip(val, tick) then goto continue end
    n = n + 1
    if n <= size then
      keys[n] = key
    else
      local j = math.random(n)
      if j <= size then keys[j] = key end
    end
    ::continue::
  end
  if debug then debug_log("Reservoir size: " .. n) end
  return keys
end


-----
-- Prototype
-----

---@param entity_prototypes? table<string, data.EntityPrototype>
---@param flag EntityPrototypeFlag
function add_flags(entity_prototypes, flag)
  if not entity_prototypes then return end
  for name, proto in pairs(entity_prototypes) do
    if proto.flags and has_value(proto.flags, flag) then goto continue end
    debug_log("Inserting " .. flag .. " flag to " .. name)
    insert(proto, "flags", flag)
    ::continue::
  end
end

---@param entity_prototypes? table<string, data.EntityPrototype>
---@param layer data.CollisionLayerID
function add_collision_layer(entity_prototypes, layer)
  if not entity_prototypes then return end
  for name, proto in pairs(entity_prototypes) do
    set_attr(proto, "collision_mask.layers." .. layer, true)
  end
end


-----
-- Runtime
-----

---@class Delta
---@field vx number
---@field vy number

---@param e? LuaEntity
---@return string
function get_gps_location(e)
  if not e or not e.valid or not e.position or not e.position.x or not e.surface or not e.surface.name then return "" end
  return string.format("[gps=%s,%s,%s]", e.position.x, e.position.y, e.surface.name)
end

---@param pos MapPosition.0
---@param surface_name surface_name
---@return string
function get_gps_pos_location(pos, surface_name)
  if not pos or not pos.x or type(surface_name) ~= "string" then return "" end
  return string.format("[gps=%s,%s,%s]", pos.x, pos.y, tostring(surface_name))
end

---@param fn function
---@param iterations uint
---@param silent boolean
---@param msg string?
---@return LuaProfiler?
function profile(fn, iterations, silent, msg)
  if not game then return end
  local profiler = game.create_profiler()
  for i = 1, iterations do fn() end
  profiler.stop()
  profiler.divide(iterations)
  if silent then
    debug_log {"", {"", msg and msg .. " " or ""}, profiler}
  else
    debug_print {"", {"", msg and msg .. " " or ""}, profiler}
  end
  return profiler
end

---@param pos1 MapPosition.0
---@param pos2 MapPosition.0
---@return number
function get_distance_pos_sq_unsafe(pos1, pos2)
  local x1, y1, x2, y2 = pos1.x, pos1.y, pos2.x, pos2.y
  return (x1 - x2) * (x1 - x2) + (y1 - y2) * (y1 - y2)
end

---@param pos1 MapPosition
---@param pos2 MapPosition
---@return number
function get_distance_pos_sq(pos1, pos2)
  local x1, y1 = (pos1[1] or pos1.x), (pos1[2] or pos1.y)
  local x2, y2 = (pos2[1] or pos2.x), (pos2[2] or pos2.y)
  return (x1 - x2) * (x1 - x2) + (y1 - y2) * (y1 - y2)
end

---@param pos1 MapPosition
---@param pos2 MapPosition
---@return number
function get_distance_pos(pos1, pos2)
  local x1, y1 = (pos1[1] or pos1.x), (pos1[2] or pos1.y)
  local x2, y2 = (pos2[1] or pos2.x), (pos2[2] or pos2.y)
  return math.sqrt((x1 - x2) * (x1 - x2) + (y1 - y2) * (y1 - y2))
end

-- Slightly fasterer
---@param entity1 LuaEntity
---@param entity2 LuaEntity
---@return number
function get_distance_e_sq_unsafe(entity1, entity2)
  local pos1, pos2 = entity1.position, entity2.position
  local x1, y1, x2, y2 = pos1.x, pos1.y, pos2.x, pos2.y
  return (x1 - x2) * (x1 - x2) + (y1 - y2) * (y1 - y2)
end

-- Slightly faster
---@param entity1 LuaEntity
---@param entity2 LuaEntity
---@return number
function get_distance_e_sq(entity1, entity2)
  if not entity1 or not entity1.valid or not entity1.position then return 0 end
  if not entity2 or not entity2.valid or not entity2.position then return 0 end

  local pos1, pos2 = entity1.position, entity2.position
  local x1, y1 = (pos1[1] or pos1.x), (pos1[2] or pos1.y)
  local x2, y2 = (pos2[1] or pos2.x), (pos2[2] or pos2.y)
  return (x1 - x2) * (x1 - x2) + (y1 - y2) * (y1 - y2)
end

---@param entity1 LuaEntity
---@param entity2 LuaEntity
---@return number
function get_distance_e_unsafe(entity1, entity2)
  local pos1, pos2 = entity1.position, entity2.position
  local x1, y1, x2, y2 = pos1.x, pos1.y, pos2.x, pos2.y
  return math.sqrt((x1 - x2) * (x1 - x2) + (y1 - y2) * (y1 - y2))
end

---@param entity1 LuaEntity
---@param entity2 LuaEntity
---@return number
function get_distance_e(entity1, entity2)
  if not entity1 or not entity1.valid or not entity1.position then return 0 end
  if not entity2 or not entity2.valid or not entity2.position then return 0 end

  local pos1, pos2 = entity1.position, entity2.position
  local x1, y1 = (pos1[1] or pos1.x), (pos1[2] or pos1.y)
  local x2, y2 = (pos2[1] or pos2.x), (pos2[2] or pos2.y)
  return math.sqrt((x1 - x2) * (x1 - x2) + (y1 - y2) * (y1 - y2))
end

---@param e? LuaEntity
---@param statuses defines.entity_status[]
---@return boolean
function is_working(e, statuses)
  if not game or not e or not e.valid or not e.status then return false end
  for _, working_status in pairs(statuses) do if e.status == working_status then return true end end
  return false
end

---@param new_colour Color
---@param colour? Color
---@param modify? boolean
---@return Color
function set_colour(new_colour, colour, modify)
  local colour = colour or {r = 1, g = 1, b = 1}

  if #new_colour == 4 and not colour[4] and not colour.a then
    if colour[1] then
      colour[4] = new_colour[4]
    elseif colour.a then
      colour.a = new_colour.a
    end
  end

  local i = 1
  for name, _ in pairs(colour) do
    if modify then
      colour[name] = clamp(0, colour[name] + (new_colour[i] or 0), 1)
    else
      colour[name] = clamp(0, new_colour[i] or colour[name], 1)
    end
    i = i + 1
  end
  return colour
end

---@param location MapPosition
---@return [number, number]
function get_location(location) return {location[1] or location.x or 0, location[2] or location.y or 0} end

---@param player LuaPlayer
---@param title string
---@param error_message string
---@param size? int
function show_error(player, title, error_message, size)
  if not script or not player then return end
  size = size or 100
  -- Limit to one error
  -- if player.gui.screen.error_window then player.gui.screen.error_window.destroy() end

  local error_window = player.gui.screen.add {
    type = "frame",
    name = "error_window",
    direction = "vertical",
    caption = title,
  }
  -- error_window.style.natural_width = size
  -- error_window.style.natural_height = size
  -- error_window.style.vertically_squashable = true

  local content = error_window.add {
    type = "label",
    direction = "vertical",
    caption = add_newlines(error_message, size),
    -- style = "bold_label"
  }
  content.style.vertically_stretchable = true
  content.style.single_line = false
  content.style.vertically_squashable = true

  -- content.style.top_padding = 2

  local inner = error_window.add {
    type = "flow",
    direction = "horizontal",
  }
  inner.style.horizontal_align = "right"
  inner.style.horizontally_stretchable = true

  inner.add {
    type = "button",
    name = "close_error_button",
    -- style = "bold_label"
    caption = "Close",
  }.style.top_margin = 3

  -- Center the window on screen
  error_window.force_auto_center()

  -- Event listener for close button
  script.on_event(defines.events.on_gui_click, function(event)
    if event.element.name == "close_error_button" then error_window.destroy() end
  end)
end

---@generic T: Validable
---@param value T?
---@return T?
function validate(value)
  ---@cast value Validable
  if not script then error("Calling validate out of runtime!") end
  return value and value.valid == true and value or nil -- todo check for validate relying on false instead of nil
end

---@param delta Delta
---@return number
function get_speed_sq(delta)
  return delta.vx * delta.vx + delta.vy * delta.vy
end

---@param delta Delta
---@return number
function get_speed(delta)
  return math.sqrt(delta.vx * delta.vx + delta.vy * delta.vy)
end

---@param entity LuaEntity
---@param distance number
---@param relative_angle number -- in rad
---@returns MapPosition.0
function get_offset_position_e(entity, distance, relative_angle)
  -- relative_angle in rad 0 = front, math.pi/2 = right
  local angle = entity.orientation * 2 * math.pi + relative_angle

  local offset_x = math.sin(angle) * distance
  local offset_y = -math.cos(angle) * distance

  return {x = entity.position.x + offset_x, y = entity.position.y + offset_y}
end

---@param position MapPosition.0
---@param orientation RealOrientation
---@param distance number
---@param relative_angle number -- in rad
---@returns MapPosition.0
function get_offset_position(position, orientation, distance, relative_angle)
  -- relative_angle in rad 0 = front, math.pi/2 = right
  local angle = orientation * 2 * math.pi + relative_angle

  local offset_x = math.sin(angle) * distance
  local offset_y = -math.cos(angle) * distance

  return {x = position.x + offset_x, y = position.y + offset_y}
end

---@param position MapPosition.0
---@param orientation RealOrientation
---@param offset_x number
---@param offset_y number
---@returns MapPosition.0
function get_rotated_offset_position(position, orientation, offset_x, offset_y)
  local angle = orientation * 2 * math.pi

  local cos_angle = math.cos(angle)
  local sin_angle = math.sin(angle)

  local rotated_x = offset_x * cos_angle - offset_y * sin_angle
  local rotated_y = offset_x * sin_angle + offset_y * cos_angle

  return {x = position.x + rotated_x, y = position.y + rotated_y}
end

---@generic T
---@param tbl table<string, T>
---@param key string
---@param expected_default T
function assert_default(tbl, key, expected_default)
  if not DU_DEBUG then return end
  assert(tbl[key] == expected_default, key .. "'s default " ..
    key .. " has been changed from " .. tostring(expected_default) .. " to " .. tostring(tbl[key]) .. "!")
end

-- from factorio core.utils
---@generic T:table
---@param tbl T
---@returns T
function deep_copy(tbl)
  local lookup_table = {}
  local function _copy(old_table)
    if type(old_table) ~= "table" then
      return old_table
    elseif lookup_table[old_table] then
      return lookup_table[old_table]
    end
    local new_table = {}
    lookup_table[old_table] = new_table
    for index, value in pairs(old_table) do
      new_table[_copy(index)] = _copy(value)
    end
    return setmetatable(new_table, getmetatable(old_table))
  end
  return _copy(tbl)
end
