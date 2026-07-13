local STAGE_NAMES = {
  "settings",
  "settings-updates",
  "settings-final-fixes",
  "data",
  "data-updates",
  "data-final-fixes",
  "control",
}

util_internals = {}
util_internals.prefix = "data-utils/"
util_internals.current_mod_name = nil

-- Reset log files
util_internals.init_utils = function()
  -- Cannot read files to only create files for used mods
  if not DU_DEBUG or not DU_DEBUG_FILE then return end
  for name, mod in pairs(mods) do
    helpers.write_file(util_internals.prefix .. name .. ".txt", "")
  end
end

local function get_stage()
  local level = 1
  while true do
    local info = debug.getinfo(level, "S")
    if not info then break end
    local source = info.source:gsub("^@", "")
    local mod_name, path = source:match("__(.-)__/(.+)$")
    if mod_name and path then
      local is_root = not path:match("/") -- no slashes = root
      local filename = path:match("^([^/]+)%.lua$") or path
      if is_root and contains_any_substring(filename, STAGE_NAMES) then
        return filename
      end
    end
    level = level + 1
  end
  return "unknown"
end

local function get_mod_info()
  local level = 1
  while true do
    local info = debug.getinfo(level, "S")
    if not info then break end
    if info.what == "main" and info.source then -- will not always find main in control stage
      local mod_name = info.source:match("__(.-)__")
      if mod_name then
        local filename = info.source:match("__.-__/(.+)$") or info.source:match("([^/]+)$")
        return mod_name, filename
      end
    end
    level = level + 1
  end
end

util_internals.update_mod_name = function()
  local name, file
  if script then
    name = script.mod_name
  else
    name, file = get_mod_info() -- todo perf check
    -- log("File: " .. tostring(file))
  end

  if name == util_internals.current_mod_name then return end
  util_internals.current_mod_name = name

  name = tostring(name)
  local first_ln = "\n"

  local stage = get_stage()
  local str = "### " .. tostring(stage):upper() .. " STAGE ###"
  if not DU_DEBUG_FILE then
    log(str)
    return
  end
  helpers.write_file(util_internals.prefix .. name .. ".txt",
    first_ln .. string.rep("#", str:len()) .. "\n" .. str .. "\n" .. string.rep("#", str:len()) .. "\n\n", true)
end
